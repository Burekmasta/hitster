import Foundation

struct SupabaseConfig {
    static let projectURL = URL(string: "https://smzlvlrndmjmqjjkmjpo.supabase.co")!
    static let anonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InNtemx2bHJuZG1qbXFqamttanBvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjczODIzNTQsImV4cCI6MjA4Mjk1ODM1NH0.5ndntIM6kX_2DnT5wSS9_C0wDB_fxH0JLPm8tlSM1uU"
    static let table = "songs"
}

struct SupabaseSongDTO: Codable, Identifiable, Equatable {
    let id: Int64
    let created_at: String
    let title: String
    let artist: String
    let year: Int
    let url: String
}

enum SupabaseError: Error, LocalizedError {
    case invalidResponse
    case http(Int, String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Ungültige Serverantwort"
        case .http(let code, let message): return "HTTP \(code): \(message)"
        case .decoding(let msg): return "Decoding-Fehler: \(msg)"
        }
    }
}

final class SupabaseSongsService {
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.httpAdditionalHeaders = [
            "apikey": SupabaseConfig.anonKey,
            "Authorization": "Bearer \(SupabaseConfig.anonKey)",
            "Content-Type": "application/json",
            "Accept": "application/json"
        ]
        return URLSession(configuration: config)
    }()

    private func endpoint(_ path: String, query: String? = nil) -> URL {
        var url = SupabaseConfig.projectURL.appendingPathComponent("rest/v1").appendingPathComponent(path)
        if let q = query, var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            comps.percentEncodedQuery = q
            url = comps.url ?? url
        }
        return url
    }

    private func mapRow(_ row: [String: Any]) throws -> SupabaseSongDTO {
        func require<T>(_ key: String, _ transform: (Any) -> T?) throws -> T {
            guard let raw = row[key], let value = transform(raw) else {
                throw SupabaseError.decoding("Feld fehlt oder falscher Typ: \(key)")
            }
            return value
        }
        let id: Int64 = try require("id") {
            if let i = $0 as? Int64 { return i }
            if let i = $0 as? Int { return Int64(i) }
            if let s = $0 as? String, let i = Int64(s) { return i }
            return nil
        }
        let createdAt: String = try require("created_at") { $0 as? String }
        let title: String = try require("title") { $0 as? String }
        let artist: String = try require("artist") { $0 as? String }
        let year: Int = try require("year") {
            if let i = $0 as? Int { return i }
            if let s = $0 as? String, let i = Int(s) { return i }
            return nil
        }
        let url: String = try require("url") { $0 as? String }
        return SupabaseSongDTO(id: id, created_at: createdAt, title: title, artist: artist, year: year, url: url)
    }

    private func decodeRowsArray(_ data: Data) throws -> [SupabaseSongDTO] {
        let any = try JSONSerialization.jsonObject(with: data, options: [])
        guard let arr = any as? [Any] else {
            let raw = String(data: data, encoding: .utf8) ?? "<non-utf8>"
            print("[Supabase] Expected array, got: \(raw)")
            throw SupabaseError.decoding("Antwort ist kein Array")
        }
        var result: [SupabaseSongDTO] = []
        for (idx, el) in arr.enumerated() {
            guard let dict = el as? [String: Any] else {
                throw SupabaseError.decoding("Element \(idx) ist kein Objekt")
            }
            result.append(try mapRow(dict))
        }
        return result
    }

    // MARK: - CRUD
    func fetchSongs() async throws -> [SupabaseSongDTO] {
        // Select all ordered by created_at
        let url = endpoint(SupabaseConfig.table, query: "select=*&order=created_at.asc")
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw SupabaseError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw SupabaseError.http(http.statusCode, body)
        }
        do {
            return try decodeRowsArray(data)
        } catch {
            let raw = String(data: data, encoding: .utf8) ?? "<non-utf8>"
            print("[Supabase] Decode fetchSongs failed: \(error). Raw: \n\(raw)")
            throw error
        }
    }

    func createSong(title: String, artist: String, year: Int, url: String) async throws -> SupabaseSongDTO {
        // Let Supabase generate id via uuid() default; we only send provided fields
        let urlEndpoint = endpoint(SupabaseConfig.table)
        var req = URLRequest(url: urlEndpoint)
        req.httpMethod = "POST"
        req.addValue("return=representation", forHTTPHeaderField: "Prefer")
        let payload: [String: Any] = [
            "title": title,
            "artist": artist,
            "year": year,
            "url": url
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw SupabaseError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw SupabaseError.http(http.statusCode, body)
        }
        do {
            let arr = try decodeRowsArray(data)
            guard let first = arr.first else { throw SupabaseError.decoding("Leere Antwort bei createSong") }
            return first
        } catch {
            let raw = String(data: data, encoding: .utf8) ?? "<non-utf8>"
            print("[Supabase] Decode createSong failed: \(error). Raw: \n\(raw)")
            throw error
        }
    }

    func updateSong(id: Int64, title: String, artist: String, year: Int, url: String) async throws -> SupabaseSongDTO {
        // PATCH with filter id=eq.id
        let query = "id=eq.\(id)"
        let urlEndpoint = endpoint(SupabaseConfig.table, query: query)
        var req = URLRequest(url: urlEndpoint)
        req.httpMethod = "PATCH"
        req.addValue("return=representation", forHTTPHeaderField: "Prefer")
        let payload: [String: Any] = [
            "title": title,
            "artist": artist,
            "year": year,
            "url": url
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw SupabaseError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw SupabaseError.http(http.statusCode, body)
        }
        do {
            let arr = try decodeRowsArray(data)
            guard let first = arr.first else { throw SupabaseError.decoding("Leere Antwort bei updateSong") }
            return first
        } catch {
            let raw = String(data: data, encoding: .utf8) ?? "<non-utf8>"
            print("[Supabase] Decode updateSong failed: \(error). Raw: \n\(raw)")
            throw error
        }
    }

    func deleteSong(id: Int64) async throws {
        let query = "id=eq.\(id)"
        let urlEndpoint = endpoint(SupabaseConfig.table, query: query)
        var req = URLRequest(url: urlEndpoint)
        req.httpMethod = "DELETE"
        let (_, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw SupabaseError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw SupabaseError.http(http.statusCode, "Delete failed")
        }
    }
}

//
//  ContentView.swift
//
//
//  Created by Denis Huseinbasic on 01.01.26.
//

import AVFoundation
import SwiftUI
import MusicKit

struct ManagedSong: Identifiable, Equatable {
    // Local UI identity
    let id: UUID
    // Backend identity (Supabase id)
    var backendID: Int64
    var link: String
    var title: String
    var artist: String
    var year: Int
}

struct AppBackground: ViewModifier {
    func body(content: Content) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 34/255, green: 34/255, blue: 38/255),
                    Color(red: 48/255, green: 50/255, blue: 56/255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            content
        }
    }
}

extension View {
    func appBackground() -> some View {
        self.modifier(AppBackground())
    }
}

extension Color {
    static let appGreen = Color(red: 130/255, green: 170/255, blue: 90/255)
}

struct GlassButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 12
    var padding: EdgeInsets = EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.thinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 8)
            )
            .foregroundStyle(.white)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

struct ContentView: View {
    @State private var isAuthorized = false
    @State private var scannedSong: Song? = nil
    @State private var isPlaying = false
    @State private var showingScanner = false
    @State private var musicError: String? = nil
    @State private var showSettings = false
    @State private var managedSongs: [ManagedSong] = []

    private var backgroundColor: Color { Color(red: 40/255, green: 40/255, blue: 45/255) }
    private var mainColor: Color { Color(red: 130/255, green: 170/255, blue: 90/255) }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                VStack(spacing: 24) {
                    Text("Huseinbasic / Gairing Musikspiel")
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.top, max(12, proxy.safeAreaInsets.top + 8))

                    if let song = scannedSong {
                        VStack(spacing: 10) {
                            Text("Song erkannt! 🎵")
                                .font(.title2)
                                .foregroundStyle(.white.opacity(0.75))
                        }

                        Button(action: { togglePlayPause() }) {
                            ZStack {
                                Circle()
                                    .fill(.thinMaterial)
                                    .overlay(Circle().stroke(Color.white.opacity(0.08), lineWidth: 1))
                                    .frame(width: 112, height: 112)
                                    .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 8)

                                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                    .resizable()
                                    .scaledToFit()
                                    .foregroundStyle(.white)
                                    .frame(width: 52, height: 52)
                            }
                        }
                        .contentShape(Rectangle())
                        .buttonStyle(.plain)
                        .padding(.bottom)

                        Button {
                            nextSong()
                        } label: {
                            Text("Nächster Song")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(.thinMaterial)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                        )
                                        .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 8)
                                )
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal)

                    } else {
                        VStack {
                            Spacer(minLength: 0)
                            VStack(spacing: 12) {
                                Text("QR-Code scannen und loslegen")
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.7))
                                    .padding(.top, 6)

                                Button {
                                    showingScanner = true
                                } label: {
                                    Label {
                                        Text("QR-Code scannen")
                                            .font(.headline)
                                    } icon: {
                                        Image(systemName: "qrcode.viewfinder")
                                            .font(.headline)
                                    }
                                }
                                .buttonStyle(GlassButtonStyle(cornerRadius: 28))
                            }
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .padding(.top, 16)
                            Spacer(minLength: 0)
                        }
                    }

                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.horizontal, 20)
                .padding(.bottom, max(0, proxy.safeAreaInsets.bottom))
            }
            .background(
                ZStack {
                    Image("bg_bosnia")
                        .resizable()
                        .scaledToFill()
                        .ignoresSafeArea()
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .opacity(0.25)
                        .ignoresSafeArea()
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.35),
                            Color.black.opacity(0.15)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                }
            )
            .sheet(isPresented: $showingScanner) {
                QRCodeScannerView { scanned in
                    showingScanner = false
                    handleScannedCode(scanned)
                }
                .presentationDragIndicator(.visible)
                .interactiveDismissDisabled(false)
                .presentationDetents([.large])
            }
            .alert(isPresented: Binding<Bool>(
                get: { musicError != nil },
                set: { _ in musicError = nil }
            )) {
                Alert(
                    title: Text("Musik-Fehler"),
                    message: Text(musicError ?? ""),
                    dismissButton: .default(Text("OK"))
                )
            }
            .onAppear {
                Task { await requestMusicAuthorization() }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(.white)
                    }
                }
            }
            .navigationDestination(isPresented: $showSettings) {
                SettingsView(managedSongs: $managedSongs)
                    .navigationTitle("Einstellungen")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    func requestMusicAuthorization() async {
        let status = await MusicAuthorization.request()
        isAuthorized = (status == .authorized)
        if !isAuthorized {
            musicError = "Apple Music-Zugriff abgelehnt."
        }
    }

    func handleScannedCode(_ code: String) {
        // Extrahiere Song-ID (entweder direkt oder aus Apple Music Link)
        guard let songID = extractSongID(from: code) else {
            musicError = "Keinen Apple Music Song gefunden."
            return
        }
        Task {
            do {
                // Prefer a direct catalog lookup by the Apple Music song ID (more reliable than text search)
                let request = MusicCatalogResourceRequest<Song>(matching: \.id, equalTo: MusicItemID(songID))
                let response = try await request.response()
                if let song = response.items.first {
                    scannedSong = song
                    ApplicationMusicPlayer.shared.queue = [song]
                    try await ApplicationMusicPlayer.shared.play()
                    isPlaying = true
                } else {
                    musicError = "Der QR‑Code konnte keinem bekannten Song zugeordnet werden. (ID: \(songID))"
                }
            } catch {
                // Surface a more descriptive error to help diagnose issues (e.g., auth, subscription, region)
                musicError = "Fehler beim Starten des Songs (ID: \(songID)): \(error.localizedDescription)"
            }
        }
    }

    func extractSongID(from code: String) -> String? {
        // Probiere, aus einem Apple Music Link oder einer rohen Song-ID die ID zu extrahieren
        if let url = URL(string: code), let components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            if let lastPath = url.pathComponents.last, lastPath.allSatisfy({ $0.isNumber }) {
                return lastPath
            }
        }
        // Oder: Code ist direkt nur die ID
        if code.allSatisfy({ $0.isNumber }) {
            return code
        }
        return nil
    }

    func togglePlayPause() {
        Task {
            do {
                if isPlaying {
                    try await ApplicationMusicPlayer.shared.pause()
                    isPlaying = false
                } else {
                    try await ApplicationMusicPlayer.shared.play()
                    isPlaying = true
                }
            } catch {
                musicError = "Fehler beim Steuern der Wiedergabe: \(error.localizedDescription)"
            }
        }
    }
    
    func nextSong() {
        Task { @MainActor in
            do {
                try await ApplicationMusicPlayer.shared.stop()
            } catch {
                // ignore stop error
            }
            isPlaying = false
            scannedSong = nil
            showingScanner = true
        }
    }
}

struct QRCodeScannerView: UIViewControllerRepresentable {
    var completion: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> ScannerController {
        let controller = ScannerController()
        controller.completion = completion
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: ScannerController, context: Context) {}

    class Coordinator: NSObject, ScannerControllerDelegate {
        let parent: QRCodeScannerView
        init(parent: QRCodeScannerView) {
            self.parent = parent
        }
        func didFind(code: String) {
            parent.completion(code)
        }
    }
}

protocol ScannerControllerDelegate: AnyObject {
    func didFind(code: String)
}

class ScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var captureSession: AVCaptureSession!
    var previewLayer: AVCaptureVideoPreviewLayer!
    var completion: ((String) -> Void)?
    weak var delegate: ScannerControllerDelegate?
    var isScanning = true

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let closeButton = UIButton(type: .system)
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = .white
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(closeButton)
        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12)
        ])

        captureSession = AVCaptureSession()
        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else { return }
        let videoInput: AVCaptureDeviceInput
        do {
            videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
        } catch {
            return
        }
        if (captureSession.canAddInput(videoInput)) {
            captureSession.addInput(videoInput)
        } else {
            return
        }
        let metadataOutput = AVCaptureMetadataOutput()
        if (captureSession.canAddOutput(metadataOutput)) {
            captureSession.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        } else {
            return
        }
        previewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        previewLayer.frame = view.bounds
        previewLayer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(previewLayer)
        
        // Create a square scanning area overlay
        let overlay = UIView(frame: view.bounds)
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        overlay.isUserInteractionEnabled = false

        // Determine square size (80% of min dimension)
        let minSide = min(view.bounds.width, view.bounds.height)
        let squareSize = minSide * 0.75
        let squareOrigin = CGPoint(x: (view.bounds.width - squareSize) / 2, y: (view.bounds.height - squareSize) / 2)
        let squareRect = CGRect(origin: squareOrigin, size: CGSize(width: squareSize, height: squareSize))

        // Mask overlay to cut out the square
        let path = UIBezierPath(rect: overlay.bounds)
        let squarePath = UIBezierPath(roundedRect: squareRect, cornerRadius: 12)
        path.append(squarePath)
        path.usesEvenOddFillRule = true
        let maskLayer = CAShapeLayer()
        maskLayer.path = path.cgPath
        maskLayer.fillRule = .evenOdd
        overlay.layer.mask = maskLayer

        // Add border/corners guide
        let border = CAShapeLayer()
        border.path = UIBezierPath(roundedRect: squareRect, cornerRadius: 12).cgPath
        border.strokeColor = UIColor.white.withAlphaComponent(0.9).cgColor
        border.lineWidth = 2
        border.fillColor = UIColor.clear.cgColor
        overlay.layer.addSublayer(border)

        view.addSubview(overlay)

        // Configure rectOfInterest to limit detection to the square
        // rectOfInterest is in metadata coordinates (0-1) with origin top-left in portrait after converting via previewLayer
        let metadataRect = previewLayer.metadataOutputRectConverted(fromLayerRect: squareRect)
        if let output = captureSession.outputs.compactMap({ $0 as? AVCaptureMetadataOutput }).first {
            output.rectOfInterest = metadataRect
        }

        captureSession.startRunning()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        previewLayer?.frame = view.bounds
        
        // Update overlay layout if present
        if let overlay = view.subviews.first(where: { $0.layer.mask is CAShapeLayer }) {
            overlay.frame = view.bounds
            let minSide = min(view.bounds.width, view.bounds.height)
            let squareSize = minSide * 0.75
            let squareOrigin = CGPoint(x: (view.bounds.width - squareSize) / 2, y: (view.bounds.height - squareSize) / 2)
            let squareRect = CGRect(origin: squareOrigin, size: CGSize(width: squareSize, height: squareSize))

            let path = UIBezierPath(rect: overlay.bounds)
            let squarePath = UIBezierPath(roundedRect: squareRect, cornerRadius: 12)
            path.append(squarePath)
            path.usesEvenOddFillRule = true
            if let maskLayer = overlay.layer.mask as? CAShapeLayer {
                maskLayer.path = path.cgPath
            }
            if let border = overlay.layer.sublayers?.first(where: { ($0 as? CAShapeLayer)?.fillColor == UIColor.clear.cgColor }) as? CAShapeLayer {
                border.path = UIBezierPath(roundedRect: squareRect, cornerRadius: 12).cgPath
            }
            // Update rectOfInterest
            if let output = captureSession.outputs.compactMap({ $0 as? AVCaptureMetadataOutput }).first, let previewLayer = previewLayer {
                let metadataRect = previewLayer.metadataOutputRectConverted(fromLayerRect: squareRect)
                output.rectOfInterest = metadataRect
            }
        }
    }
    
    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        previewLayer?.frame = view.bounds
        
        // Update overlay layout if present
        if let overlay = view.subviews.first(where: { $0.layer.mask is CAShapeLayer }) {
            overlay.frame = view.bounds
            let minSide = min(view.bounds.width, view.bounds.height)
            let squareSize = minSide * 0.75
            let squareOrigin = CGPoint(x: (view.bounds.width - squareSize) / 2, y: (view.bounds.height - squareSize) / 2)
            let squareRect = CGRect(origin: squareOrigin, size: CGSize(width: squareSize, height: squareSize))

            let path = UIBezierPath(rect: overlay.bounds)
            let squarePath = UIBezierPath(roundedRect: squareRect, cornerRadius: 12)
            path.append(squarePath)
            path.usesEvenOddFillRule = true
            if let maskLayer = overlay.layer.mask as? CAShapeLayer {
                maskLayer.path = path.cgPath
            }
            if let border = overlay.layer.sublayers?.first(where: { ($0 as? CAShapeLayer)?.fillColor == UIColor.clear.cgColor }) as? CAShapeLayer {
                border.path = UIBezierPath(roundedRect: squareRect, cornerRadius: 12).cgPath
            }
            // Update rectOfInterest
            if let output = captureSession.outputs.compactMap({ $0 as? AVCaptureMetadataOutput }).first, let previewLayer = previewLayer {
                let metadataRect = previewLayer.metadataOutputRectConverted(fromLayerRect: squareRect)
                output.rectOfInterest = metadataRect
            }
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard isScanning else { return }
        if let metadataObject = metadataObjects.first as? AVMetadataMachineReadableCodeObject, let stringValue = metadataObject.stringValue {
            isScanning = false
            captureSession?.stopRunning()
            delegate?.didFind(code: stringValue)
            completion?(stringValue)
            dismiss(animated: true)
        }
    }

    @objc private func closeTapped() {
        isScanning = false
        captureSession?.stopRunning()
        dismiss(animated: true)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        captureSession?.stopRunning()
    }

    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
}

struct SettingsView: View {
    @Binding var managedSongs: [ManagedSong]
    @State private var newLink: String = ""
    @State private var editingSong: ManagedSong? = nil
    @State private var editedTitle: String = ""
    @State private var editedArtist: String = ""
    @State private var editedYear: String = ""
    @State private var editedLink: String = ""
    @State private var lastExtractedID: String? = nil
    @State private var lastResultCount: Int = 0
    @State private var lastExactMatch: Bool = false
    @State private var lastError: String? = nil

    @State private var authStatusText: String = "unknown"
    @State private var storefrontText: String = "unknown"
    
    @State private var selectedSongIDs: Set<UUID> = []
    
    @State private var searchTerm: String = ""
    @State private var isSearching: Bool = false
    @State private var searchResults: [Song] = []
    @State private var searchError: String? = nil

    @State private var searchTask: Task<Void, Never>? = nil
    @State private var addConfirmMessage: String? = nil

    private let songsService = SupabaseSongsService()

    struct UUIDStringWrapper: Identifiable {
        let id: UUID
        let text: String
    }

    private func extractSongID(from code: String) -> String? {
        if let url = URL(string: code), let _ = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            if let lastPath = url.pathComponents.last, lastPath.allSatisfy({ $0.isNumber }) {
                return lastPath
            }
        }
        if code.allSatisfy({ $0.isNumber }) {
            return code
        }
        return nil
    }

    var body: some View {
        VStack(spacing: 16) {
            // Search songs in Apple Music
            VStack(alignment: .leading, spacing: 8) {
                Text("Song suchen")
                    .font(.headline)
                HStack(spacing: 10) {
                    TextField("Titel, Interpret...", text: $searchTerm)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(.secondarySystemBackground)))
                        .onChange(of: searchTerm) { newValue in
                            let term = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                            // Cancel previous debounce task
                            searchTask?.cancel()
                            guard !term.isEmpty else {
                                // Clear results when empty
                                searchResults = []
                                searchError = nil
                                return
                            }
                            searchTask = Task { @MainActor in
                                // Debounce ~400ms
                                try? await Task.sleep(nanoseconds: 400_000_000)
                                if Task.isCancelled { return }
                                await performSearch()
                            }
                        }
                    Button {
                        Task { await performSearch() }
                    } label: {
                        if isSearching {
                            ProgressView()
                                .progressViewStyle(.circular)
                        } else {
                            Image(systemName: "magnifyingglass")
                                .font(.title3)
                        }
                    }
                    .disabled(searchTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSearching)
                }
                if let err = searchError {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                if !searchResults.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(searchResults.prefix(10)) { song in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(song.title) — \(song.artistName)")
                                        .font(.subheadline)
                                    if let date = song.releaseDate {
                                        let year = Calendar.current.component(.year, from: date)
                                        Text("\(year)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Button {
                                    addManagedSong(from: song)
                                } label: {
                                    Text("Hinzufügen")
                                        .font(.caption)
                                        .padding(.vertical, 6)
                                        .padding(.horizontal, 10)
                                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.appGreen))
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color(.tertiarySystemBackground)))
                        }
                    }
                }
            }
            .padding(.horizontal)
            .alert(item: Binding(
                get: {
                    addConfirmMessage.map { UUIDStringWrapper(id: UUID(), text: $0) }
                },
                set: { _ in addConfirmMessage = nil }
            )) { wrapper in
                Alert(title: Text("Hinzugefügt"), message: Text(wrapper.text), dismissButton: .default(Text("OK")))
            }

            // Add new song
            VStack(alignment: .leading, spacing: 8) {
                Text("Apple Music Link hinzufügen")
                    .font(.headline)
                    .foregroundStyle(.primary)
                HStack(spacing: 10) {
                    TextField("https://music.apple.com/...", text: $newLink)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .textContentType(.URL)
                        .keyboardType(.URL)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(.secondarySystemBackground)))
                    Button {
                        addSong()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundStyle(Color.appGreen)
                    }
                    .disabled(newLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(.horizontal)

            // List of managed songs
            List {
                ForEach(managedSongs) { song in
                    if editingSong?.id == song.id {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Titel")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField("Songtitel", text: $editedTitle)
                                    .textInputAutocapitalization(.words)
                                    .autocorrectionDisabled(false)
                            }
                            HStack {
                                Text("Interpret")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField("Interpret", text: $editedArtist)
                                    .textInputAutocapitalization(.words)
                                    .autocorrectionDisabled(false)
                            }
                            HStack {
                                Text("Jahr")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField("1989", text: $editedYear)
                                    .keyboardType(.numberPad)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled(true)
                            }
                            HStack {
                                Text("Link")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                TextField("https://music.apple.com/...", text: $editedLink)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled(true)
                                    .textContentType(.URL)
                                    .keyboardType(.URL)
                            }
                            HStack {
                                Button("Speichern") { saveEdit() }
                                    .buttonStyle(.borderedProminent)
                                Button("Abbrechen") { cancelEdit() }
                                    .foregroundStyle(.red)
                            }
                        }
                    } else {
                        HStack(alignment: .center, spacing: 12) {
                            Button {
                                if selectedSongIDs.contains(song.id) { selectedSongIDs.remove(song.id) } else { selectedSongIDs.insert(song.id) }
                            } label: {
                                Image(systemName: selectedSongIDs.contains(song.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(Color.appGreen)
                                    .padding(.trailing, 4)
                            }
                            .buttonStyle(.borderless)
                            .contentShape(Rectangle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(song.title) — \(song.artist)")
                                    .font(.headline)
                                Text("\(song.year)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(song.link)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Button {
                                startEdit(song)
                            } label: {
                                Image(systemName: "pencil")
                            }
                            .buttonStyle(.borderless)
                        }
                        .contentShape(Rectangle())
                    }
                }
                .onDelete(perform: deleteSongs)
            }
            .scrollContentBackground(.hidden)
            .background(Color.clear)

            Button {
                let selected = managedSongs.filter { selectedSongIDs.contains($0.id) }
                printCards(songs: selected)
            } label: {
                Text("Ausgewählte drucken")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(.thinMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 8)
                    )
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
            .disabled(selectedSongIDs.isEmpty)

            Button {
                printCards(songs: managedSongs)
            } label: {
                Text("Alle drucken")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(.thinMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 8)
                    )
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
        }
        .preferredColorScheme(.dark)
        .tint(Color.appGreen)
        .appBackground()
        .task {
            await refreshAuthAndStorefront()
            await loadSongsFromBackend()
        }
    }

    private func normalizedTitle(_ t: String?) -> String { let v = (t ?? "").trimmingCharacters(in: .whitespacesAndNewlines); return v.isEmpty ? "Unbekannter Titel" : v }
    private func normalizedArtist(_ a: String?) -> String { let v = (a ?? "").trimmingCharacters(in: .whitespacesAndNewlines); return v.isEmpty ? "Unbekannter Artist" : v }
    private func normalizedYear(_ y: String?) -> Int { Int((y ?? "0").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0 }
    private func normalizedYear(_ y: Int?) -> Int { y ?? 0 }
    private func normalizedURL(_ u: String) -> String {
        let trimmed = u.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), let scheme = url.scheme, (scheme == "http" || scheme == "https"), !(url.host?.isEmpty ?? true) {
            return trimmed
        }
        // Fallback: versuche Apple Music Song-ID zu extrahieren und baue gültige URL
        if let id = extractSongID(from: trimmed) {
            return "https://music.apple.com/song/\(id)"
        }
        return trimmed
    }

    private func mapDTO(_ dto: SupabaseSongDTO) -> ManagedSong {
        ManagedSong(
            id: UUID(),
            backendID: dto.id,
            link: dto.url,
            title: dto.title,
            artist: dto.artist,
            year: dto.year
        )
    }

    private func loadSongsFromBackend() async {
        do {
            let dtos = try await songsService.fetchSongs()
            await MainActor.run {
                self.managedSongs = dtos.map(mapDTO)
                self.selectedSongIDs = []
            }
        } catch {
            await MainActor.run {
                self.lastError = "Laden fehlgeschlagen: \(error.localizedDescription)"
            }
        }
    }

    private func addSong() {
        let trimmed = newLink.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        Task {
            let meta = await fetchMetadata(for: trimmed)
            let safeTitle = normalizedTitle(meta?.title)
            let safeArtist = normalizedArtist(meta?.artist)
            let safeYear = normalizedYear(meta?.year)
            let safeURL = normalizedURL(trimmed)
            do {
                let dto = try await songsService.createSong(title: safeTitle, artist: safeArtist, year: safeYear, url: safeURL)
                let managed = mapDTO(dto)
                await MainActor.run {
                    self.managedSongs.append(managed)
                    self.newLink = ""
                }
            } catch {
                await MainActor.run {
                    self.lastError = "Erstellen fehlgeschlagen: \(error.localizedDescription)"
                }
            }
        }
    }

    private func deleteSongs(at offsets: IndexSet) {
        let items = offsets.map { managedSongs[$0] }
        Task {
            for item in items {
                do { try await songsService.deleteSong(id: item.backendID) } catch {
                    await MainActor.run { lastError = "Löschen fehlgeschlagen: \(error.localizedDescription)" }
                }
            }
            await MainActor.run {
                managedSongs.remove(atOffsets: offsets)
            }
        }
    }

    private func startEdit(_ song: ManagedSong) {
        editingSong = song
        editedTitle = song.title
        editedArtist = song.artist
        editedYear = String(song.year)
        editedLink = song.link
    }

    private func saveEdit() {
        guard let song = editingSong, let idx = managedSongs.firstIndex(of: song) else { return }
        let safeTitle = normalizedTitle(editedTitle)
        let safeArtist = normalizedArtist(editedArtist)
        let safeYear = normalizedYear(editedYear)
        let safeURL = normalizedURL(editedLink)
        Task {
            do {
                let dto = try await songsService.updateSong(id: managedSongs[idx].backendID, title: safeTitle, artist: safeArtist, year: safeYear, url: safeURL)
                let updated = mapDTO(dto)
                await MainActor.run {
                    managedSongs[idx] = updated
                    editingSong = nil
                    editedLink = ""
                    editedTitle = ""
                    editedArtist = ""
                    editedYear = ""
                }
            } catch {
                await MainActor.run {
                    lastError = "Aktualisieren fehlgeschlagen: \(error.localizedDescription)"
                }
            }
        }
    }

    private func cancelEdit() {
        editingSong = nil
        editedLink = ""
        editedTitle = ""
        editedArtist = ""
        editedYear = ""
    }
    
    private func performSearch() async {
        let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        await MainActor.run {
            isSearching = true
            searchError = nil
            searchResults = []
        }
        do {
            let request = MusicCatalogSearchRequest(term: term, types: [Song.self])
            let response = try await request.response()
            let songs = Array(response.songs)
            await MainActor.run {
                searchResults = songs
                isSearching = false
            }
        } catch {
            await MainActor.run {
                searchError = "Suche fehlgeschlagen: \(error.localizedDescription)"
                isSearching = false
            }
        }
    }
    
    private func addManagedSong(from song: Song) {
        let title = song.title
        let artist = song.artistName
        var yearInt = 0
        if let releaseDate = song.releaseDate {
            let comps = Calendar.current.dateComponents([.year], from: releaseDate)
            yearInt = comps.year ?? 0
        }
        let link = normalizedURL("https://music.apple.com/song/\(song.id.rawValue)")
        Task {
            do {
                let dto = try await songsService.createSong(title: title, artist: artist, year: yearInt, url: link)
                let managed = mapDTO(dto)
                await MainActor.run {
                    managedSongs.append(managed)
                    addConfirmMessage = "\(title) — \(artist) hinzugefügt"
                    searchTerm = ""
                    searchResults = []
                }
            } catch {
                await MainActor.run {
                    searchError = "Erstellen fehlgeschlagen: \(error.localizedDescription)"
                }
            }
        }
    }

    private func printCards(songs: [ManagedSong]) {
        guard !songs.isEmpty else { return }
        let pdfData = generateCardsPDF(for: songs)
        let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent("Spielkarten.pdf")
        do {
            try pdfData.write(to: tmpURL)
            let pc = UIPrintInteractionController.shared
            pc.printingItem = tmpURL
            pc.present(animated: true, completionHandler: nil)
        } catch {
            print("Failed to write PDF: \(error)")
        }
    }
    
    private func makeQRCode(from string: String, scale: CGFloat = 6) -> UIImage? {
        let data = Data(string.utf8)
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let outputImage = filter.outputImage else { return nil }
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        let scaled = outputImage.transformed(by: transform)
        let context = CIContext()
        if let cg = context.createCGImage(scaled, from: scaled.extent) {
            return UIImage(cgImage: cg)
        }
        return nil
    }
    
    private func generateCardsPDF(for songs: [ManagedSong]) -> Data {
        // DIN A4 at 72 dpi: 595x842 pt. We'll use margins and a 3x3 grid (9 cards/page) in portrait.
        let pageSize = CGSize(width: 595, height: 842)
        let margin: CGFloat = 24
        let cols = 3
        let rows = 3
        let hGap: CGFloat = 12
        let vGap: CGFloat = 12
        let cardWidth = (pageSize.width - 2*margin - CGFloat(cols-1)*hGap) / CGFloat(cols)
        let cardHeight = (pageSize.height - 2*margin - CGFloat(rows-1)*vGap) / CGFloat(rows)

        let format = UIGraphicsPDFRendererFormat()
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize), format: format)

        // Prepare pages as grids; we need fronts and backs aligned. We'll render fronts first, then backs in reverse column order for duplex alignment.
        let fronts = paginate(items: songs, perPage: cols*rows)
        let backs = fronts.map { $0 } // same grouping

        let data = renderer.pdfData { ctx in
            // FRONT PAGES
            for pageSongs in fronts {
                ctx.beginPage()
                drawGridGuides(pageSize: pageSize, margin: margin, cols: cols, rows: rows, hGap: hGap, vGap: vGap)
                for (index, song) in pageSongs.enumerated() {
                    let frame = frameFor(index: index, margin: margin, cols: cols, rows: rows, hGap: hGap, vGap: vGap, cardWidth: cardWidth, cardHeight: cardHeight)
                    drawFrontCard(in: frame, song: song)
                }
            }
            // BACK PAGES (mirror horizontally for duplex)
            for pageSongs in backs {
                ctx.beginPage()
                drawGridGuides(pageSize: pageSize, margin: margin, cols: cols, rows: rows, hGap: hGap, vGap: vGap)
                for (index, song) in pageSongs.enumerated() {
                    // Mirror columns: so back aligns when flipping on long edge
                    let mirroredIndex = mirroredColumnIndex(index: index, cols: cols, rows: rows)
                    let frame = frameFor(index: mirroredIndex, margin: margin, cols: cols, rows: rows, hGap: hGap, vGap: vGap, cardWidth: cardWidth, cardHeight: cardHeight)
                    drawBackCard(in: frame, song: song)
                }
            }
        }
        return data
    }

    private func paginate<T>(items: [T], perPage: Int) -> [[T]] {
        guard perPage > 0 else { return [] }
        var pages: [[T]] = []
        var idx = 0
        while idx < items.count {
            let end = min(idx + perPage, items.count)
            pages.append(Array(items[idx..<end]))
            idx = end
        }
        return pages
    }

    private func frameFor(index: Int, margin: CGFloat, cols: Int, rows: Int, hGap: CGFloat, vGap: CGFloat, cardWidth: CGFloat, cardHeight: CGFloat) -> CGRect {
        let col = index % cols
        let row = index / cols
        let x = margin + CGFloat(col) * (cardWidth + hGap)
        let y = margin + CGFloat(row) * (cardHeight + vGap)
        return CGRect(x: x, y: y, width: cardWidth, height: cardHeight)
    }

    private func mirroredColumnIndex(index: Int, cols: Int, rows: Int) -> Int {
        let col = index % cols
        let row = index / cols
        let mirroredCol = (cols - 1) - col
        return row * cols + mirroredCol
    }

    private func drawGridGuides(pageSize: CGSize, margin: CGFloat, cols: Int, rows: Int, hGap: CGFloat, vGap: CGFloat) {
        let ctx = UIGraphicsGetCurrentContext()
        ctx?.setStrokeColor(UIColor.gray.withAlphaComponent(0.2).cgColor)
        ctx?.setLineWidth(0.5)
        let cardWidth = (pageSize.width - 2*margin - CGFloat(cols-1)*hGap) / CGFloat(cols)
        let cardHeight = (pageSize.height - 2*margin - CGFloat(rows-1)*vGap) / CGFloat(rows)
        for r in 0..<rows {
            for c in 0..<cols {
                let x = margin + CGFloat(c) * (cardWidth + hGap)
                let y = margin + CGFloat(r) * (cardHeight + vGap)
                let rect = CGRect(x: x, y: y, width: cardWidth, height: cardHeight)
                ctx?.stroke(rect)
            }
        }
    }

    private func drawFrontCard(in rect: CGRect, song: ManagedSong) {
        // Background
        UIColor.white.setFill()
        UIBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 4), cornerRadius: 8).fill()
        // Texts
        let inset = rect.insetBy(dx: 12, dy: 12)
        let artist = song.artist as NSString
        let title = song.title as NSString
        let year = String(song.year) as NSString
        let artistAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 14),
            .foregroundColor: UIColor.black
        ]
        let yearAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 18, weight: .medium),
            .foregroundColor: UIColor.black
        ]
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 14),
            .foregroundColor: UIColor.black
        ]
        // Artist top
        artist.draw(in: CGRect(x: inset.minX, y: inset.minY, width: inset.width, height: 20), withAttributes: artistAttrs)
        // Year center
        let yearSize = year.size(withAttributes: yearAttrs)
        year.draw(at: CGPoint(x: inset.midX - yearSize.width/2, y: inset.midY - yearSize.height/2), withAttributes: yearAttrs)
        // Title bottom
        let titleRect = CGRect(x: inset.minX, y: inset.maxY - 22, width: inset.width, height: 20)
        title.draw(in: titleRect, withAttributes: titleAttrs)
    }

    private func drawBackCard(in rect: CGRect, song: ManagedSong) {
        // Background
        UIColor.white.setFill()
        UIBezierPath(roundedRect: rect.insetBy(dx: 4, dy: 4), cornerRadius: 8).fill()
        // QR Code centered
        let link = song.link
        if let qr = makeQRCode(from: link, scale: 5) {
            let maxQR = min(rect.width, rect.height) * 0.6
            let qrSize = CGSize(width: maxQR, height: maxQR)
            let qrOrigin = CGPoint(x: rect.midX - qrSize.width/2, y: rect.midY - qrSize.height/2)
            qr.draw(in: CGRect(origin: qrOrigin, size: qrSize))
        }
    }

    private func fetchMetadata(for link: String) async -> (title: String?, artist: String?, year: String?)? {
        // Reset debug
        await MainActor.run {
            lastExtractedID = nil
            lastResultCount = 0
            lastExactMatch = false
            lastError = nil
        }

        // Extract Apple Music song ID with robust logic
        var songID: String? = nil
        if let url = URL(string: link), let components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            if let queryItems = components.queryItems, let iValue = queryItems.first(where: { $0.name.lowercased() == "i" })?.value, iValue.allSatisfy({ $0.isNumber }) {
                songID = iValue
            }
            if songID == nil, let last = url.pathComponents.last, last.allSatisfy({ $0.isNumber }) {
                songID = last
            }
            if songID == nil {
                let digits = link.split(whereSeparator: { !$0.isNumber })
                if let longest = digits.max(by: { $1.count > $0.count }), longest.count >= 6 {
                    songID = String(longest)
                }
            }
        } else if link.allSatisfy({ $0.isNumber }) {
            songID = link
        }

        func tuple(from song: Song) -> (title: String?, artist: String?, year: String?) {
            let title = song.title
            let artist = song.artistName
            var year: String? = nil
            if let releaseDate = song.releaseDate {
                let comps = Calendar.current.dateComponents([.year], from: releaseDate)
                year = comps.year.map { String($0) }
            }
            return (title, artist, year)
        }

        // Attempt 1: Search by extracted ID
        if let id = songID {
            do {
                let hintTerm = (storefrontText.lowercased().contains("de")) ? " de" : ""
                let search = MusicCatalogSearchRequest(term: id + hintTerm, types: [Song.self])
                let response = try await search.response()
                let songs = Array(response.songs)
                let exact = songs.first(where: { $0.id.rawValue == id })
                await MainActor.run {
                    lastExtractedID = id
                    lastResultCount = songs.count
                    lastExactMatch = (exact != nil)
                }
                if let song = exact ?? songs.first {
                    return tuple(from: song)
                }
            } catch {
                await MainActor.run { lastError = "Search by ID failed: \(error.localizedDescription)" }
            }
        }

        // Attempt 2: Search by full link term
        do {
            let hintTerm = (storefrontText.lowercased().contains("de")) ? " de" : ""
            let search = MusicCatalogSearchRequest(term: link + hintTerm, types: [Song.self])
            let response = try await search.response()
            let songs = Array(response.songs)
            await MainActor.run {
                lastExtractedID = songID
                lastResultCount = songs.count
                lastExactMatch = false
            }
            if let song = songs.first {
                return tuple(from: song)
            }
        } catch {
            await MainActor.run { lastError = "Search by link failed: \(error.localizedDescription)" }
        }

        // Attempt 3: Return placeholder to test UI flow
        let placeholderTitle = "(Platzhalter) Aus Link"
        let placeholderArtist = URL(string: link)?.lastPathComponent.replacingOccurrences(of: "-", with: " ")
        let placeholderYear: String? = nil
        await MainActor.run {
            if lastExtractedID == nil { lastExtractedID = "–" }
            lastError = lastError ?? "Keine Ergebnisse – Platzhalter genutzt"
        }
        return (placeholderTitle, placeholderArtist, placeholderYear)
    }

    private func refreshAuthAndStorefront() async {
        // Authorization status
        let status = await MusicAuthorization.currentStatus
        let statusText: String
        switch status {
        case .authorized: statusText = "authorized"
        case .denied: statusText = "denied"
        case .restricted: statusText = "restricted"
        case .notDetermined: statusText = "notDetermined"
        @unknown default: statusText = "unknown"
        }
        // Storefront (best effort): derive from device locale to avoid fragile MusicKit APIs
        var sfText = "unknown"
        if let region = Locale.current.region?.identifier, !region.isEmpty {
            sfText = region // e.g., "DE", "US"
        } else if let regionCode = Locale.current.regionCode, !regionCode.isEmpty {
            sfText = regionCode
        }
        await MainActor.run {
            authStatusText = statusText
            storefrontText = sfText
        }
    }
}

#Preview {
    ContentView()
}


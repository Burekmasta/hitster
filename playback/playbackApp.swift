import SwiftUI

@main
struct playbackApp: App {
    var body: some Scene {
        WindowGroup {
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

                ContentView()
            }
        }
    }
}

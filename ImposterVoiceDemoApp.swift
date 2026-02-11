import SwiftUI

@main
struct ImposterVoiceDemoApp: App {
    @StateObject private var agoraManager = AgoraManager()

    var body: some Scene {
        WindowGroup {
            MainMenuView()
                .environmentObject(agoraManager)
        }
    }
}

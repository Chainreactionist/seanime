import SwiftUI

@main
struct AniwatchApp: App {
    @StateObject private var serverManager = ServerManager()
    @StateObject private var webViewStore = WebViewStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(serverManager: serverManager, webViewStore: webViewStore)
                .preferredColorScheme(.dark)
                .task {
                    serverManager.startIfNeeded()
                }
                .onChange(of: scenePhase) { newPhase in
                    switch newPhase {
                    case .active:
                        serverManager.handleDidBecomeActive()
                        webViewStore.handleDidBecomeActive(serverURL: serverManager.serverURL)
                    case .background:
                        serverManager.handleDidEnterBackground()
                    default:
                        break
                    }
                }
        }
    }
}

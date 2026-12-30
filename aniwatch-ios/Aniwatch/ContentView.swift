import SwiftUI
import UIKit

extension UIDevice {
    static let deviceDidShakeNotification = Notification.Name("aniwatch.deviceDidShake")
}

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: UIDevice.deviceDidShakeNotification, object: nil)
        }
        super.motionEnded(motion, with: event)
    }
}

struct ContentView: View {
    @ObservedObject var serverManager: ServerManager
    @ObservedObject var webViewStore: WebViewStore
    @State private var selectedTab: Int = 0
    @State private var showDiagnostics: Bool = false

    var body: some View {
        ZStack {
            AniwatchTheme.canvas
                .ignoresSafeArea()

            switch serverManager.phase {
            case .starting:
                splashView

            case .ready:
                TabView(selection: $selectedTab) {
                    HomeView()
                        .tabItem {
                            Label("Home", systemImage: "house.fill")
                        }
                        .tag(0)

                    DiscoverView()
                        .tabItem {
                            Label("Discover", systemImage: "safari.fill")
                        }
                        .tag(1)

                    SearchView()
                        .tabItem {
                            Label("Search", systemImage: "magnifyingglass")
                        }
                        .tag(2)

                    ExtensionsView(serverManager: serverManager)
                        .tabItem {
                            Label("Extensions", systemImage: "puzzlepiece.extension.fill")
                        }
                        .tag(3)

                    SettingsView(serverManager: serverManager, webViewStore: webViewStore)
                        .tabItem {
                            Label("Settings", systemImage: "gearshape.fill")
                        }
                        .tag(4)
                }
                .tint(AniwatchTheme.accentSoft)
                .sensoryFeedback(.selection, trigger: selectedTab)

            case .failed(let message):
                errorView(
                    title: "Aniwatch Server Error",
                    message: message,
                    onRetry: { serverManager.retryStartup() }
                )
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.deviceDidShakeNotification)) { _ in
            showDiagnostics = true
        }
        .sheet(isPresented: $showDiagnostics) {
            DiagnosticsSheet(serverManager: serverManager, webViewStore: webViewStore)
                .preferredColorScheme(.dark)
        }
    }

    private var splashView: some View {
        VStack(spacing: 20) {
            Image("LaunchLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            Text("Aniwatch")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)

            HStack(spacing: 10) {
                ProgressView()
                    .tint(.white)
                Text(serverManager.statusMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(32)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("aniwatch.splash")
    }

    private func errorView(title: String, message: String, onRetry: @escaping () -> Void) -> some View {
        VStack(spacing: 18) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundStyle(.orange)

            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)

            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            HStack(spacing: 12) {
                Button("Retry", action: onRetry)
                    .buttonStyle(.borderedProminent)
                    .tint(AniwatchTheme.accent)

                Button("Diagnostics") {
                    showDiagnostics = true
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AniwatchTheme.canvas)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aniwatch.error")
    }
}

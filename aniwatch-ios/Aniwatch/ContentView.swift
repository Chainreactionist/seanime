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

private struct IdentifiableURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct ContentView: View {
    @ObservedObject var serverManager: ServerManager
    @ObservedObject var webViewStore: WebViewStore
    @State private var showDiagnostics = false

    private let backgroundColor = Color(red: 12.0 / 255.0, green: 12.0 / 255.0, blue: 12.0 / 255.0)

    var body: some View {
        ZStack {
            backgroundColor
                .ignoresSafeArea()

            switch serverManager.phase {
            case .starting:
                splashView

            case .ready:
                ZStack {
                    AniwatchWebView(webView: webViewStore.webView)
                        .onAppear {
                            webViewStore.loadIfNeeded(serverManager.serverURL)
                        }

                    if let loadError = webViewStore.loadError {
                        errorView(
                            title: "Could not load Aniwatch",
                            message: loadError,
                            onRetry: { webViewStore.reload() }
                        )
                    }
                }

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
        .sheet(item: Binding(
            get: { webViewStore.externalSheetURL.map(IdentifiableURL.init) },
            set: { webViewStore.externalSheetURL = $0?.url }
        )) { item in
            SafariSheet(url: item.url)
                .ignoresSafeArea()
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
                    .tint(Color(red: 97.0 / 255.0, green: 82.0 / 255.0, blue: 223.0 / 255.0))

                Button("Diagnostics") {
                    showDiagnostics = true
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(backgroundColor)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aniwatch.error")
    }
}

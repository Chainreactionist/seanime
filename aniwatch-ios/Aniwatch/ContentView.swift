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
                VStack(spacing: 0) {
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

                    NativeTabBar(
                        currentPath: webViewStore.currentPath,
                        onSelect: { path in
                            let generator = UIImpactFeedbackGenerator(style: .light)
                            generator.impactOccurred()
                            webViewStore.navigate(toPath: path)
                        }
                    )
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

private struct NativeTabItem: Identifiable {
    let id: String
    let title: String
    let icon: String
    let path: String
}

private struct NativeTabBar: View {
    let currentPath: String
    let onSelect: (String) -> Void

    private let items: [NativeTabItem] = [
        NativeTabItem(id: "home", title: "Home", icon: "house.fill", path: "/"),
        NativeTabItem(id: "discover", title: "Discover", icon: "safari.fill", path: "/discover"),
        NativeTabItem(id: "search", title: "Search", icon: "magnifyingglass", path: "/search"),
        NativeTabItem(id: "manga", title: "Manga", icon: "book.fill", path: "/manga"),
        NativeTabItem(id: "settings", title: "Settings", icon: "gearshape.fill", path: "/settings"),
    ]

    private let activeColor = Color(red: 159.0 / 255.0, green: 146.0 / 255.0, blue: 255.0 / 255.0)
    private let barBackground = Color(red: 16.0 / 255.0, green: 16.0 / 255.0, blue: 18.0 / 255.0)

    private func isActive(_ item: NativeTabItem) -> Bool {
        if item.path == "/" {
            return currentPath == "/" || currentPath.isEmpty
        }
        return currentPath.hasPrefix(item.path)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let active = isActive(item)
                Button {
                    onSelect(item.path)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 18, weight: active ? .semibold : .regular))
                        Text(item.title)
                            .font(.system(size: 10, weight: active ? .semibold : .medium))
                    }
                    .foregroundStyle(active ? activeColor : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("aniwatch.tab.\(item.id)")
            }
        }
        .padding(.horizontal, 4)
        .background(barBackground.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Divider().background(Color.white.opacity(0.08))
        }
    }
}


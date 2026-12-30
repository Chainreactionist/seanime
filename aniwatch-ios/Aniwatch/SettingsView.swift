import SwiftUI

struct SettingsView: View {
    @ObservedObject var serverManager: ServerManager
    @ObservedObject var webViewStore: WebViewStore

    @AppStorage("aniwatch.preferEnglishDub") private var preferEnglishDub: Bool = true
    @AppStorage("aniwatch.preferEnglishCaptions") private var preferEnglishCaptions: Bool = true

    @State private var showDiagnostics: Bool = false
    @State private var showWebFallback: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Prefer English Dub", isOn: $preferEnglishDub)
                        .tint(AniwatchTheme.accent)
                    Toggle("English Dialogue Captions", isOn: $preferEnglishCaptions)
                        .tint(AniwatchTheme.accent)
                } header: {
                    Text("Aniwatch Playback Defaults")
                } footer: {
                    Text("Matches your Mac Aniwatch defaults: automatically selects English dubbed audio and dialogue captions when available.")
                }

                Section {
                    Toggle("Background Download Keep-Alive", isOn: $serverManager.backgroundKeepAlive)
                        .tint(AniwatchTheme.accent)
                } header: {
                    Text("Background")
                } footer: {
                    Text("Keeps the local Go server alive in the background using silent audio.")
                }

                Section("Local Server") {
                    HStack {
                        Text("Address")
                        Spacer()
                        Text(serverManager.serverURL.absoluteString)
                            .font(.footnote.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    if let version = serverManager.serverVersion {
                        HStack {
                            Text("Version")
                            Spacer()
                            Text("v\(version)")
                                .font(.footnote.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        showDiagnostics = true
                    } label: {
                        Label("Server Diagnostics & Logs", systemImage: "stethoscope")
                    }
                    Button {
                        showWebFallback = true
                    } label: {
                        Label("Open Full Web Interface", systemImage: "globe")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(AniwatchTheme.canvas)
            .navigationTitle("Settings")
            .sheet(isPresented: $showDiagnostics) {
                DiagnosticsSheet(serverManager: serverManager, webViewStore: webViewStore)
                    .preferredColorScheme(.dark)
            }
            .sheet(isPresented: $showWebFallback) {
                NavigationStack {
                    AniwatchWebView(webView: webViewStore.webView)
                        .onAppear {
                            webViewStore.loadIfNeeded(serverManager.serverURL)
                        }
                        .navigationTitle("Aniwatch Web")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Done") { showWebFallback = false }
                            }
                        }
                }
                .preferredColorScheme(.dark)
            }
        }
    }
}

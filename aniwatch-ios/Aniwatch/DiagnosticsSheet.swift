import SwiftUI
import UIKit

struct DiagnosticsSheet: View {
    @ObservedObject var serverManager: ServerManager
    @ObservedObject var webViewStore: WebViewStore
    @Environment(\.dismiss) private var dismiss

    @State private var logsText: String = ""
    @State private var crashText: String = ""
    @State private var copiedURL: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section("Server") {
                    HStack {
                        Text("Status")
                        Spacer()
                        statusBadge
                    }
                    HStack {
                        Text("Local URL")
                        Spacer()
                        Text(serverManager.serverURL.absoluteString)
                            .font(.footnote.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    if let version = serverManager.serverVersion {
                        HStack {
                            Text("Server Version")
                            Spacer()
                            Text(version)
                                .font(.footnote.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        UIPasteboard.general.string = serverManager.serverURL.absoluteString
                        copiedURL = true
                    } label: {
                        Label(copiedURL ? "Copied Server URL" : "Copy Server URL", systemImage: copiedURL ? "checkmark" : "doc.on.doc")
                    }
                    Button {
                        UIApplication.shared.open(serverManager.serverURL)
                    } label: {
                        Label("Open in Safari", systemImage: "safari")
                    }
                }

                Section {
                    Toggle("Background Download Keep-Alive", isOn: $serverManager.backgroundKeepAlive)
                } header: {
                    Text("Background")
                } footer: {
                    Text("Keeps the local server active for background downloads using silent audio. Turn off when watching videos if you want Picture-in-Picture.")
                }

                Section("Web Interface") {
                    Button {
                        webViewStore.reload()
                        dismiss()
                    } label: {
                        Label("Reload Page", systemImage: "arrow.clockwise")
                    }
                    Button {
                        webViewStore.goHome()
                        dismiss()
                    } label: {
                        Label("Go to Home", systemImage: "house")
                    }
                    Button {
                        webViewStore.clearCacheAndReload()
                        dismiss()
                    } label: {
                        Label("Clear Web Cache & Reload", systemImage: "trash")
                    }
                }

                Section("Recent Server Logs") {
                    ScrollView(.horizontal, showsIndicators: true) {
                        Text(logsText)
                            .font(.caption2.monospaced())
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 220)
                }

                Section("Crash Reports") {
                    ScrollView(.horizontal, showsIndicators: true) {
                        Text(crashText)
                            .font(.caption2.monospaced())
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 160)
                }
            }
            .navigationTitle("Aniwatch Diagnostics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Refresh") {
                        refreshLogs()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                refreshLogs()
            }
        }
    }

    @ViewBuilder
    private var statusBadge: some View {
        switch serverManager.phase {
        case .starting:
            Label("Starting", systemImage: "clock")
                .font(.footnote)
                .foregroundStyle(.orange)
        case .ready:
            Label("Running", systemImage: "checkmark.circle.fill")
                .font(.footnote)
                .foregroundStyle(.green)
        case .failed:
            Label("Failed", systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
        }
    }

    private func refreshLogs() {
        logsText = serverManager.readRecentLogs()
        crashText = serverManager.readCrashReports()
    }
}

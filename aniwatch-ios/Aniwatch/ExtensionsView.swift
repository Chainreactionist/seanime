import SwiftUI

struct ExtensionsView: View {
    @ObservedObject var serverManager: ServerManager

    enum Tab: String, CaseIterable {
        case installed = "Installed"
        case marketplace = "Marketplace"
    }

    @State private var selectedTab: Tab = .installed
    @State private var installed: [InstalledExtension] = []
    @State private var marketplace: [MarketplaceExtension] = []
    @State private var searchText: String = ""
    @State private var isLoading: Bool = true
    @State private var installingIDs: Set<String> = []
    @State private var refreshingStarters: Bool = false

    private var installedIDs: Set<String> {
        Set(installed.map(\.id))
    }

    private var filteredMarketplace: [MarketplaceExtension] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = marketplace.filter {
            $0.type == "onlinestream-provider" || $0.type == "manga-provider" || $0.type == "anime-torrent-provider"
        }
        guard !trimmed.isEmpty else { return base }
        return base.filter {
            $0.name.lowercased().contains(trimmed) || ($0.description?.lowercased().contains(trimmed) ?? false)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("View", selection: $selectedTab) {
                    ForEach(Tab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .sensoryFeedback(.selection, trigger: selectedTab)

                List {
                    if selectedTab == .installed {
                        Section {
                            Button {
                                refreshingStarters = true
                                Task {
                                    _ = await serverManager.installStarterProviders()
                                    await loadData()
                                    refreshingStarters = false
                                }
                            } label: {
                                HStack {
                                    Label("Install / Refresh Starter Providers", systemImage: "sparkles")
                                        .foregroundStyle(AniwatchTheme.accentSoft)
                                    Spacer()
                                    if refreshingStarters {
                                        ProgressView()
                                    }
                                }
                            }
                            .disabled(refreshingStarters)
                        }

                        Section("Installed (\(installed.count))") {
                            if installed.isEmpty && !isLoading {
                                Text("No extensions installed yet.")
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(installed) { ext in
                                    HStack(spacing: 12) {
                                        Image(systemName: iconName(for: ext.type))
                                            .font(.title3)
                                            .foregroundStyle(AniwatchTheme.accentSoft)
                                            .frame(width: 34, height: 34)
                                            .background(AniwatchTheme.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(ext.name)
                                                .font(.subheadline.weight(.semibold))
                                            Text([ext.type, ext.version.map { "v\($0)" }].compactMap { $0 }.joined(separator: " • "))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    } else {
                        Section("Community Marketplace (\(filteredMarketplace.count))") {
                            ForEach(filteredMarketplace.prefix(80)) { ext in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(ext.name)
                                            .font(.subheadline.weight(.semibold))
                                        Text(ext.type ?? "provider")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    if installedIDs.contains(ext.id) {
                                        Label("Installed", systemImage: "checkmark.circle.fill")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.green)
                                    } else if installingIDs.contains(ext.id) {
                                        ProgressView().controlSize(.small)
                                    } else {
                                        Button("Install") {
                                            Task { await install(ext) }
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .tint(AniwatchTheme.accent)
                                        .controlSize(.small)
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(AniwatchTheme.canvas)
            }
            .background(AniwatchTheme.canvas)
            .navigationTitle("Extensions")
            .searchable(text: $searchText, prompt: "Search providers")
            .refreshable {
                await loadData()
            }
            .task {
                await loadData()
            }
        }
    }

    private func iconName(for type: String?) -> String {
        switch type {
        case "onlinestream-provider": return "play.tv.fill"
        case "manga-provider": return "book.fill"
        case "anime-torrent-provider": return "arrow.down.circle.fill"
        default: return "puzzlepiece.extension.fill"
        }
    }

    private func loadData() async {
        isLoading = true
        async let inst = try? AniwatchAPI.shared.listInstalledExtensions()
        async let mkt = try? AniwatchAPI.shared.fetchCommunityMarketplace()
        let (instRes, mktRes) = await (inst, mkt)
        if let instRes { installed = instRes }
        if let mktRes { marketplace = mktRes }
        isLoading = false
    }

    private func install(_ ext: MarketplaceExtension) async {
        installingIDs.insert(ext.id)
        defer { installingIDs.remove(ext.id) }
        try? await AniwatchAPI.shared.installExtension(manifestURI: ext.manifestURI)
        if let refreshed = try? await AniwatchAPI.shared.listInstalledExtensions() {
            installed = refreshed
        }
    }
}

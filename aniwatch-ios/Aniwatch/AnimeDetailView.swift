import SwiftUI

private struct SafariTarget: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct AnimeDetailView: View {
    let media: AnimeMedia

    @AppStorage("aniwatch.preferEnglishDub") private var preferEnglishDub: Bool = true
    @State private var useDub: Bool = true
    @State private var synopsisExpanded: Bool = false

    @State private var providers: [OnlineStreamProvider] = []
    @State private var selectedProviderID: String = ""
    @State private var episodes: [OnlineStreamEpisode] = []
    @State private var isLoadingEpisodes: Bool = false
    @State private var episodeError: String?

    @State private var loadingEpisodeNumber: Int?
    @State private var playbackSession: PlaybackSession?
    @State private var playbackError: String?

    @State private var streamingLinks: [ExternalStreamingLink]?
    @State private var isLoadingLinks: Bool = false
    @State private var safariTarget: SafariTarget?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                headerBanner
                synopsisSection
                episodesSection
                watchOnlineSection
            }
            .padding(.bottom, 40)
        }
        .background(AniwatchTheme.canvas)
        .navigationTitle(media.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $playbackSession) { session in
            NativeVideoPlayerSheet(session: session)
        }
        .sheet(item: $safariTarget) { target in
            SafariSheet(url: target.url)
                .ignoresSafeArea()
        }
        .alert("Playback Error", isPresented: Binding(
            get: { playbackError != nil },
            set: { if !$0 { playbackError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(playbackError ?? "")
        }
        .task {
            useDub = preferEnglishDub
            await loadProvidersAndEpisodes()
        }
    }

    private var headerBanner: some View {
        ZStack(alignment: .bottomLeading) {
            ArtworkImage(urlString: media.heroURL, cornerRadius: 0)
                .frame(height: 250)
                .frame(maxWidth: .infinity)
                .clipped()

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.45), AniwatchTheme.canvas],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom, spacing: 14) {
                ArtworkImage(urlString: media.posterURL, cornerRadius: 12)
                    .frame(width: 96, height: 140)
                    .shadow(color: .black.opacity(0.5), radius: 12, y: 6)

                VStack(alignment: .leading, spacing: 6) {
                    Text(media.displayTitle)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(3)

                    if !media.metadataLine.isEmpty {
                        Text(media.metadataLine)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 8) {
                        if let score = media.averageScore {
                            Label("\(score)%", systemImage: "star.fill")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(AniwatchTheme.accent, in: Capsule())
                        }
                        if let firstGenre = media.genres?.first {
                            Text(firstGenre)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    private var synopsisSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(media.cleanDescription)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(synopsisExpanded ? nil : 3)
                .animation(AniwatchMotion.subtle, value: synopsisExpanded)

            Button(synopsisExpanded ? "Show less" : "Read more") {
                withAnimation(AniwatchMotion.subtle) {
                    synopsisExpanded.toggle()
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(AniwatchTheme.accentSoft)
        }
        .padding(.horizontal, 16)
    }

    private var episodesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Episodes")
                    .font(.title3.weight(.bold))
                Spacer()
                if !providers.isEmpty {
                    Menu {
                        ForEach(providers) { prov in
                            Button {
                                selectedProviderID = prov.id
                                Task { await loadEpisodes() }
                            } label: {
                                Label(prov.name, systemImage: prov.id == selectedProviderID ? "checkmark" : "tv")
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(providers.first(where: { $0.id == selectedProviderID })?.name ?? "Provider")
                                .font(.caption.weight(.semibold))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                        }
                        .foregroundStyle(AniwatchTheme.accentSoft)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AniwatchTheme.surfaceElevated, in: Capsule())
                    }
                }
            }
            .padding(.horizontal, 16)

            Picker("Audio", selection: $useDub) {
                Text("Dub").tag(true)
                Text("Sub").tag(false)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .sensoryFeedback(.selection, trigger: useDub)
            .onChange(of: useDub) { _, _ in
                Task { await loadEpisodes() }
            }

            if isLoadingEpisodes {
                VStack(spacing: 10) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AniwatchTheme.surfaceElevated)
                            .frame(height: 64)
                            .aniwatchShimmer()
                    }
                }
                .padding(.horizontal, 16)
            } else if providers.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Installing starter streaming providers…")
                        .font(.subheadline.weight(.semibold))
                    Text("Open the Extensions tab or pull to refresh in a moment if providers are still downloading.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AniwatchTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
            } else if let episodeError {
                VStack(alignment: .leading, spacing: 8) {
                    Text(episodeError)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Retry") {
                        Task { await loadEpisodes() }
                    }
                    .buttonStyle(.bordered)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AniwatchTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
            } else if episodes.isEmpty {
                Text("No \(useDub ? "dubbed" : "subbed") episodes found on this provider. Try switching to \(useDub ? "Sub" : "Dub") or another provider above.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AniwatchTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.horizontal, 16)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(episodes) { ep in
                        Button {
                            Task { await playEpisode(ep) }
                        } label: {
                            HStack(spacing: 12) {
                                Text("\(ep.number)")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(AniwatchTheme.accentSoft)
                                    .frame(width: 36, height: 36)
                                    .background(AniwatchTheme.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ep.displayTitle)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("Episode \(ep.number) • \(useDub ? "English Dub" : "Subbed")")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if loadingEpisodeNumber == ep.number {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "play.fill")
                                        .font(.subheadline)
                                        .foregroundStyle(.white)
                                        .frame(width: 34, height: 34)
                                        .background(AniwatchTheme.accent, in: Circle())
                                }
                            }
                            .padding(12)
                            .background(AniwatchTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(AniwatchTheme.hairline, lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(AniwatchPressStyle())
                        .disabled(loadingEpisodeNumber != nil)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var watchOnlineSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Watch Online", subtitle: "Official & free streaming links")

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    if let encoded = media.displayTitle.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                       let tubiURL = URL(string: "https://tubitv.com/search/\(encoded)") {
                        Button {
                            safariTarget = SafariTarget(url: tubiURL)
                        } label: {
                            Label("Search Tubi", systemImage: "arrow.up.right")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .background(AniwatchTheme.accent, in: Capsule())
                        }
                        .buttonStyle(AniwatchPressStyle())
                    }

                    if let dubsURL = URL(string: "https://tubitv.com/explore/anime/dubbed") {
                        Button {
                            safariTarget = SafariTarget(url: dubsURL)
                        } label: {
                            Label("Free Dubs", systemImage: "arrow.up.right")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .background(AniwatchTheme.surfaceElevated, in: Capsule())
                        }
                        .buttonStyle(AniwatchPressStyle())
                    }
                }

                if let streamingLinks {
                    if streamingLinks.isEmpty {
                        Text("AniList lists no external streaming links for this title.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(streamingLinks) { link in
                                    if let url = URL(string: link.url) {
                                        Button {
                                            safariTarget = SafariTarget(url: url)
                                        } label: {
                                            Label(link.site, systemImage: "arrow.up.right")
                                                .font(.caption.weight(.medium))
                                                .foregroundStyle(.primary)
                                                .padding(.horizontal, 12)
                                                .frame(minHeight: 38)
                                                .background(AniwatchTheme.surfaceElevated, in: Capsule())
                                        }
                                        .buttonStyle(AniwatchPressStyle())
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Button {
                        Task { await loadStreamingLinks() }
                    } label: {
                        HStack(spacing: 8) {
                            if isLoadingLinks {
                                ProgressView().controlSize(.small)
                            }
                            Text("Find services on AniList")
                                .font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(AniwatchTheme.accentSoft)
                        .frame(minHeight: 44)
                    }
                    .disabled(isLoadingLinks)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AniwatchTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(AniwatchTheme.hairline, lineWidth: 0.5)
            )
            .padding(.horizontal, 16)
        }
    }

    private func loadProvidersAndEpisodes() async {
        do {
            let list = try await AniwatchAPI.shared.listOnlineStreamProviders()
            providers = list
            if selectedProviderID.isEmpty, let first = list.first {
                selectedProviderID = first.id
            }
            if !selectedProviderID.isEmpty {
                await loadEpisodes()
            }
        } catch {
            episodeError = error.localizedDescription
        }
    }

    private func loadEpisodes() async {
        guard !selectedProviderID.isEmpty else { return }
        isLoadingEpisodes = true
        episodeError = nil
        do {
            let fetched = try await AniwatchAPI.shared.fetchEpisodes(
                mediaId: media.id,
                provider: selectedProviderID,
                dub: useDub
            )
            withAnimation(AniwatchMotion.subtle) {
                episodes = fetched
                isLoadingEpisodes = false
            }
        } catch {
            episodeError = error.localizedDescription
            isLoadingEpisodes = false
        }
    }

    private func playEpisode(_ episode: OnlineStreamEpisode) async {
        guard !selectedProviderID.isEmpty else { return }
        loadingEpisodeNumber = episode.number
        defer { loadingEpisodeNumber = nil }
        do {
            let src = try await AniwatchAPI.shared.fetchEpisodeSource(
                mediaId: media.id,
                episodeNumber: episode.number,
                provider: selectedProviderID,
                dub: useDub
            )
            guard let sources = src.videoSources, !sources.isEmpty else {
                playbackError = "No video streams returned by this provider. Try another provider or switch Sub/Dub."
                return
            }
            playbackSession = PlaybackSession(
                animeTitle: media.displayTitle,
                episodeNumber: episode.number,
                episodeTitle: episode.displayTitle,
                sources: sources
            )
        } catch {
            playbackError = error.localizedDescription
        }
    }

    private func loadStreamingLinks() async {
        isLoadingLinks = true
        defer { isLoadingLinks = false }
        if let links = try? await AniwatchAPI.shared.fetchAniListStreamingLinks(mediaId: media.id) {
            withAnimation(AniwatchMotion.subtle) {
                streamingLinks = links
            }
        } else {
            streamingLinks = []
        }
    }
}

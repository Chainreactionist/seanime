import SwiftUI

struct HomeView: View {
    @State private var trending: [AnimeMedia] = []
    @State private var airing: [AnimeMedia] = []
    @State private var popular: [AnimeMedia] = []
    @State private var isLoading: Bool = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if isLoading && trending.isEmpty {
                        heroSkeleton
                        rowSkeleton(title: "Airing This Season")
                        rowSkeleton(title: "Popular All Time")
                    } else if let errorMessage, trending.isEmpty {
                        ContentUnavailableView {
                            Label("Could Not Load Feed", systemImage: "wifi.exclamationmark")
                        } description: {
                            Text(errorMessage)
                        } actions: {
                            Button("Retry") {
                                Task { await loadFeed() }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AniwatchTheme.accent)
                        }
                        .padding(.top, 80)
                    } else {
                        if !trending.isEmpty {
                            heroCarousel
                        }
                        if !airing.isEmpty {
                            mediaRow(title: "Airing This Season", subtitle: "Currently releasing episodes", items: airing)
                        }
                        if !popular.isEmpty {
                            mediaRow(title: "Popular All Time", subtitle: "Top fan favorites on AniList", items: popular)
                        }
                    }
                }
                .padding(.bottom, 32)
            }
            .background(AniwatchTheme.canvas)
            .navigationTitle("Aniwatch")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: AnimeMedia.self) { media in
                AnimeDetailView(media: media)
            }
            .refreshable {
                await loadFeed()
            }
            .task {
                if trending.isEmpty {
                    await loadFeed()
                }
            }
        }
    }

    private var heroCarousel: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Trending Right Now", subtitle: "Updated live from AniList")

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(trending.prefix(8).enumerated()), id: \.element.id) { index, media in
                        NavigationLink(value: media) {
                            HeroCard(media: media)
                        }
                        .buttonStyle(AniwatchPressStyle())
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                        .animation(AniwatchMotion.stagger(index), value: trending.count)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 16)
            }
            .scrollTargetBehavior(.viewAligned)
        }
    }

    private func mediaRow(title: String, subtitle: String, items: [AnimeMedia]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: title, subtitle: subtitle)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(items) { media in
                        NavigationLink(value: media) {
                            PosterCard(media: media, width: 136)
                        }
                        .buttonStyle(AniwatchPressStyle())
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 16)
            }
            .scrollTargetBehavior(.viewAligned)
        }
    }

    private var heroSkeleton: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(AniwatchTheme.surfaceElevated)
            .frame(height: 230)
            .aniwatchShimmer()
            .padding(.horizontal, 16)
    }

    private func rowSkeleton(title: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: title)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AniwatchTheme.surfaceElevated)
                            .frame(width: 136, height: 196)
                            .aniwatchShimmer()
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func loadFeed() async {
        isLoading = true
        errorMessage = nil
        do {
            async let t = AniwatchAPI.shared.listAnime(sort: ["TRENDING_DESC"], perPage: 12)
            async let a = AniwatchAPI.shared.listAnime(sort: ["TRENDING_DESC"], status: ["RELEASING"], perPage: 14)
            async let p = AniwatchAPI.shared.listAnime(sort: ["POPULARITY_DESC"], perPage: 14)
            let (tRes, aRes, pRes) = try await (t, a, p)
            withAnimation(AniwatchMotion.subtle) {
                trending = tRes
                airing = aRes
                popular = pRes
                isLoading = false
            }
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
}

private struct HeroCard: View {
    let media: AnimeMedia

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            ArtworkImage(urlString: media.heroURL, cornerRadius: 22)
                .frame(width: 326, height: 220)

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.35), Color.black.opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    if let score = media.averageScore {
                        Label("\(score)%", systemImage: "star.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    if !media.metadataLine.isEmpty {
                        Text(media.metadataLine)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }

                Text(media.displayTitle)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(16)
        }
        .frame(width: 326, height: 220)
    }
}

struct PosterCard: View {
    let media: AnimeMedia
    var width: CGFloat? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                ArtworkImage(urlString: media.posterURL, cornerRadius: 14)
                    .frame(width: width, height: width.map { $0 * 1.48 })
                    .aspectRatio(2.0 / 3.0, contentMode: .fit)

                if let score = media.averageScore {
                    Text("\(score)%")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(6)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(media.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if !media.metadataLine.isEmpty {
                    Text(media.metadataLine)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .frame(width: width)
    }
}

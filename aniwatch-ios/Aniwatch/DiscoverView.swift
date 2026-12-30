import SwiftUI

struct DiscoverView: View {
    private let genres = ["All", "Action", "Adventure", "Comedy", "Drama", "Fantasy", "Sci-Fi", "Romance", "Thriller"]

    @State private var selectedGenre: String = "All"
    @State private var items: [AnimeMedia] = []
    @State private var isLoading: Bool = true
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.adaptive(minimum: 150), spacing: 14, alignment: .top),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    genreBar

                    if isLoading && items.isEmpty {
                        LazyVGrid(columns: columns, spacing: 18) {
                            ForEach(0..<6, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(AniwatchTheme.surfaceElevated)
                                    .aspectRatio(2.0 / 3.0, contentMode: .fit)
                                    .aniwatchShimmer()
                            }
                        }
                        .padding(.horizontal, 16)
                    } else if let errorMessage, items.isEmpty {
                        ContentUnavailableView {
                            Label("Could Not Load Discover", systemImage: "safari")
                        } description: {
                            Text(errorMessage)
                        } actions: {
                            Button("Retry") {
                                Task { await loadGenre(selectedGenre) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AniwatchTheme.accent)
                        }
                        .padding(.top, 60)
                    } else {
                        LazyVGrid(columns: columns, spacing: 18) {
                            ForEach(items) { media in
                                NavigationLink(value: media) {
                                    PosterCard(media: media)
                                }
                                .buttonStyle(AniwatchPressStyle())
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.vertical, 8)
                .padding(.bottom, 24)
            }
            .background(AniwatchTheme.canvas)
            .navigationTitle("Discover")
            .navigationDestination(for: AnimeMedia.self) { media in
                AnimeDetailView(media: media)
            }
            .refreshable {
                await loadGenre(selectedGenre)
            }
            .task(id: selectedGenre) {
                await loadGenre(selectedGenre)
            }
        }
    }

    private var genreBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(genres, id: \.self) { genre in
                    let isSelected = genre == selectedGenre
                    Button {
                        withAnimation(AniwatchMotion.subtle) {
                            selectedGenre = genre
                        }
                    } label: {
                        Text(genre)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? .white : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? AniwatchTheme.accent : AniwatchTheme.surfaceElevated,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(AniwatchPressStyle())
                }
            }
            .padding(.horizontal, 16)
        }
        .sensoryFeedback(.selection, trigger: selectedGenre)
    }

    private func loadGenre(_ genre: String) async {
        isLoading = true
        errorMessage = nil
        do {
            let filter = genre == "All" ? nil : [genre]
            let fetched = try await AniwatchAPI.shared.listAnime(
                sort: ["TRENDING_DESC"],
                genres: filter,
                perPage: 24
            )
            withAnimation(AniwatchMotion.subtle) {
                items = fetched
                isLoading = false
            }
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
}

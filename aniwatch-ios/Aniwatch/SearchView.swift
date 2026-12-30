import SwiftUI

struct SearchView: View {
    @State private var query: String = ""
    @State private var results: [AnimeMedia] = []
    @State private var isSearching: Bool = false
    @State private var errorMessage: String?

    private let suggestions = ["Frieren", "One Piece", "Jujutsu Kaisen", "Solo Leveling", "Dan Da Dan", "Attack on Titan"]

    private let columns = [
        GridItem(.adaptive(minimum: 150), spacing: 14, alignment: .top),
    ]

    var body: some View {
        NavigationStack {
            Group {
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    suggestionsView
                } else if isSearching && results.isEmpty {
                    VStack(spacing: 12) {
                        ProgressView().tint(.white)
                        Text("Searching AniList…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 18) {
                            ForEach(results) { media in
                                NavigationLink(value: media) {
                                    PosterCard(media: media)
                                }
                                .buttonStyle(AniwatchPressStyle())
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .background(AniwatchTheme.canvas)
            .navigationTitle("Search")
            .navigationDestination(for: AnimeMedia.self) { media in
                AnimeDetailView(media: media)
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Anime title")
            .task(id: query) {
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    results = []
                    return
                }
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard !Task.isCancelled else { return }
                await performSearch(trimmed)
            }
        }
    }

    private var suggestionsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionHeader(title: "Popular Searches", subtitle: "Tap a title to search instantly")

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                    ForEach(suggestions, id: \.self) { term in
                        Button {
                            query = term
                        } label: {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                    .font(.caption)
                                    .foregroundStyle(AniwatchTheme.accentSoft)
                                Text(term)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(AniwatchTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(AniwatchPressStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.top, 12)
        }
    }

    private func performSearch(_ text: String) async {
        isSearching = true
        errorMessage = nil
        do {
            let found = try await AniwatchAPI.shared.listAnime(search: text, sort: ["SEARCH_MATCH"], perPage: 24)
            withAnimation(AniwatchMotion.subtle) {
                results = found
                isSearching = false
            }
        } catch {
            errorMessage = error.localizedDescription
            isSearching = false
        }
    }
}

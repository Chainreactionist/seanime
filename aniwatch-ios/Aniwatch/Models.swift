import Foundation

// MARK: - Generic Seanime API Envelope

struct APIEnvelope<T: Decodable>: Decodable {
    let data: T?
    let error: String?
}

// MARK: - AniList Media Models

struct AnimeMedia: Identifiable, Hashable, Decodable {
    let id: Int
    let title: MediaTitle?
    let coverImage: MediaCoverImage?
    let bannerImage: String?
    let description: String?
    let episodes: Int?
    let averageScore: Int?
    let seasonYear: Int?
    let season: String?
    let status: String?
    let format: String?
    let genres: [String]?

    var displayTitle: String {
        title?.english ?? title?.userPreferred ?? title?.romaji ?? title?.native ?? "Untitled"
    }

    var posterURL: String? {
        coverImage?.extraLarge ?? coverImage?.large ?? coverImage?.medium
    }

    var heroURL: String? {
        bannerImage ?? posterURL
    }

    var cleanDescription: String {
        guard let description else { return "No synopsis available." }
        return description
            .replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#039;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var metadataLine: String {
        var parts: [String] = []
        if let seasonYear { parts.append(String(seasonYear)) }
        if let format { parts.append(format.replacingOccurrences(of: "_", with: " ")) }
        if let episodes { parts.append("\(episodes) ep") }
        return parts.joined(separator: " • ")
    }
}

struct MediaTitle: Hashable, Decodable {
    let romaji: String?
    let english: String?
    let native: String?
    let userPreferred: String?
}

struct MediaCoverImage: Hashable, Decodable {
    let extraLarge: String?
    let large: String?
    let medium: String?
    let color: String?
}

struct ListAnimeResponse: Decodable {
    let Page: AnimePage?
}

struct AnimePage: Decodable {
    let media: [AnimeMedia]?
}

// MARK: - Online Streaming Models

struct OnlineStreamProvider: Identifiable, Hashable, Decodable {
    let id: String
    let name: String
    let lang: String?
    let episodeServers: [String]?
    let supportsDub: Bool?
}

struct OnlineStreamEpisodeList: Decodable {
    let episodes: [OnlineStreamEpisode]?
}

struct OnlineStreamEpisode: Identifiable, Hashable, Decodable {
    let number: Int
    let title: String?
    let image: String?
    let description: String?
    let isFiller: Bool?

    var id: Int { number }

    var displayTitle: String {
        if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title
        }
        return "Episode \(number)"
    }
}

struct OnlineStreamEpisodeSource: Decodable {
    let number: Int?
    let videoSources: [OnlineStreamVideoSource]?
}

struct OnlineStreamVideoSource: Identifiable, Hashable, Decodable {
    let server: String?
    let headers: [String: String]?
    let url: String
    let quality: String?
    let type: String?
    let subtitles: [OnlineStreamSubtitle]?

    var id: String { "\(server ?? "srv")-\(quality ?? "auto")-\(url)" }

    var displayLabel: String {
        [server, quality].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " • ")
    }
}

struct OnlineStreamSubtitle: Identifiable, Hashable, Decodable {
    let id: String?
    let url: String
    let language: String?
    let isDefault: Bool?

    var stableID: String { id ?? url }
}

// MARK: - External Streaming Links (AniList)

struct ExternalStreamingLink: Identifiable, Hashable, Decodable {
    let site: String
    let url: String
    let type: String?

    var id: String { url }
}

// MARK: - Extensions & Marketplace

struct InstalledExtension: Identifiable, Hashable, Decodable {
    let id: String
    let name: String
    let version: String?
    let type: String?
    let lang: String?
    let author: String?
    let description: String?
    let icon: String?
}

struct MarketplaceExtension: Identifiable, Hashable, Decodable {
    let id: String
    let name: String
    let description: String?
    let author: String?
    let manifestURI: String
    let icon: String?
    let type: String?
    let lang: String?
}

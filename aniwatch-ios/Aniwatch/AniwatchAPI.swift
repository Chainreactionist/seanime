import Foundation

actor AniwatchAPI {
    static let shared = AniwatchAPI()

    private let baseURL = URL(string: "http://127.0.0.1:43212")!
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 35
        return URLSession(configuration: config)
    }()

    private let decoder = JSONDecoder()

    // MARK: - Anime Discovery & Search

    func listAnime(
        search: String? = nil,
        sort: [String] = ["TRENDING_DESC"],
        status: [String]? = nil,
        genres: [String]? = nil,
        page: Int = 1,
        perPage: Int = 20
    ) async throws -> [AnimeMedia] {
        var payload: [String: Any] = [
            "page": page,
            "perPage": perPage,
            "sort": sort,
        ]
        if let search, !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            payload["search"] = search.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let status, !status.isEmpty {
            payload["status"] = status
        }
        if let genres, !genres.isEmpty {
            payload["genres"] = genres
        }

        let response: ListAnimeResponse = try await post(path: "/api/v1/anilist/list-anime", body: payload)
        return response.Page?.media ?? []
    }

    // MARK: - Online Streaming

    func listOnlineStreamProviders() async throws -> [OnlineStreamProvider] {
        try await get(path: "/api/v1/extensions/list/onlinestream-provider")
    }

    func fetchEpisodes(mediaId: Int, provider: String, dub: Bool) async throws -> [OnlineStreamEpisode] {
        let body: [String: Any] = [
            "mediaId": mediaId,
            "provider": provider,
            "dub": dub,
        ]
        let list: OnlineStreamEpisodeList = try await post(path: "/api/v1/onlinestream/episode-list", body: body)
        return list.episodes ?? []
    }

    func fetchEpisodeSource(mediaId: Int, episodeNumber: Int, provider: String, dub: Bool) async throws -> OnlineStreamEpisodeSource {
        let body: [String: Any] = [
            "mediaId": mediaId,
            "episodeNumber": episodeNumber,
            "provider": provider,
            "dub": dub,
        ]
        return try await post(path: "/api/v1/onlinestream/episode-source", body: body)
    }

    // MARK: - Extensions & Community Marketplace

    func listInstalledExtensions() async throws -> [InstalledExtension] {
        try await get(path: "/api/v1/extensions/list")
    }

    func installExtension(manifestURI: String) async throws {
        let body: [String: Any] = ["manifestUri": manifestURI]
        let _: [String: String]? = try? await post(path: "/api/v1/extensions/external/install", body: body)
    }

    func fetchCommunityMarketplace() async throws -> [MarketplaceExtension] {
        let url = URL(string: "https://raw.githubusercontent.com/Bas1874/Seanime-Marketplace/main/Marketplace/Main.json")!
        let (data, _) = try await session.data(from: url)
        let all = try decoder.decode([MarketplaceExtension].self, from: data)
        return all.filter { ext in
            let lang = (ext.lang ?? "").lowercased()
            return lang == "en" || lang == "multi" || lang.isEmpty
        }
    }

    // MARK: - Direct AniList Streaming Links (Aniwatch Mac parity)

    func fetchAniListStreamingLinks(mediaId: Int) async throws -> [ExternalStreamingLink] {
        let url = URL(string: "https://graphql.anilist.co/")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "query": "query ($id: Int!) { Media(id: $id, type: ANIME) { externalLinks { site type url } } }",
            "variables": ["id": mediaId],
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await session.data(for: req)
        struct GQLResponse: Decodable {
            struct DataBox: Decodable {
                struct MediaBox: Decodable {
                    let externalLinks: [ExternalStreamingLink]?
                }
                let Media: MediaBox?
            }
            let data: DataBox?
        }
        let decoded = try decoder.decode(GQLResponse.self, from: data)
        return (decoded.data?.Media?.externalLinks ?? []).filter {
            $0.type == "STREAMING" && ($0.url.hasPrefix("https://") || $0.url.hasPrefix("http://"))
        }
    }

    // MARK: - HTTP Helpers

    private func get<T: Decodable>(path: String) async throws -> T {
        let url = baseURL.appendingPathComponent(path.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue(baseURL.absoluteString, forHTTPHeaderField: "Origin")
        return try await execute(req)
    }

    private func post<T: Decodable>(path: String, body: [String: Any]) async throws -> T {
        let url = baseURL.appendingPathComponent(path.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(baseURL.absoluteString, forHTTPHeaderField: "Origin")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await execute(req)
    }

    private func execute<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        if !(200..<300).contains(http.statusCode) {
            if let envelope = try? decoder.decode(APIEnvelope<T>.self, from: data), let err = envelope.error {
                throw NSError(domain: "AniwatchAPI", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: err])
            }
            throw NSError(domain: "AniwatchAPI", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        let envelope = try decoder.decode(APIEnvelope<T>.self, from: data)
        if let err = envelope.error, !err.isEmpty {
            throw NSError(domain: "AniwatchAPI", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: err])
        }
        guard let value = envelope.data else {
            throw NSError(domain: "AniwatchAPI", code: -1, userInfo: [NSLocalizedDescriptionKey: "Empty response data"])
        }
        return value
    }
}

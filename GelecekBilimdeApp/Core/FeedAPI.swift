//
//  FeedAPI.swift
//  GelecekBilimdeApp
//
//  Gelecek Bilimde backend'inin bilim akışı uç noktaları.
//

import Foundation

struct FeedQuery: Equatable {
    var type: FeedItemType?
    var category: String?
    var language: String?
    var city: String?
    var onlineOnly = false
    var search = ""
    /// Akışta gösterilmeyecek kaynakların adları (boşsa tüm kaynaklar). Seçim cihazda saklanır.
    var excludedSources: Set<String> = Set(UserDefaults.standard.stringArray(forKey: FeedQuery.excludedSourcesKey) ?? [])
    /// Yalnızca cihaza indirilen yayınlar (çevrim dışı çalışır).
    var downloadedOnly = false
    /// Sana göre: içerikler cihazdaki ilgi modeline göre sıralanır.
    var forYou = false

    static let excludedSourcesKey = "feed.excludedSources"

    /// Arama metni hariç filtreler (filtre değişikliğini aramadan ayırt etmek için).
    var withoutSearch: FeedQuery {
        var copy = self
        copy.search = ""
        return copy
    }
}

enum FeedAPIError: LocalizedError {
    case notConfigured
    case badResponse(Int)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            "Akış sunucusu adresi yapılandırılmamış (FEED_API_BASE_URL)."
        case .badResponse(let code):
            "Sunucu yanıt vermedi (HTTP \(code))."
        }
    }
}

final class FeedAPI {

    static let shared = FeedAPI()

    private let session: URLSession
    private let decoder: JSONDecoder
    private let baseURL: URL?

    init(session: URLSession = .shared, bundle: Bundle = .main) {
        self.session = session
        let configured = (bundle.object(forInfoDictionaryKey: "FEED_API_BASE_URL") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.baseURL = configured.isEmpty ? nil : URL(string: configured)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: value) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: value) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Geçersiz tarih: \(value)")
        }
        self.decoder = decoder
    }

    /// Backend adresi tanımlı değilse akış kaynakların RSS akışlarından cihazda oluşturulur (Android ile aynı).
    var usesBackend: Bool { baseURL != nil }

    func fetchFeed(query: FeedQuery, page: Int, size: Int = 20, forceRefresh: Bool = false,
                   sources: [FeedFilters.Source] = []) async throws -> FeedPage {
        if query.downloadedOnly {
            let search = query.search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let papers = PaperStore.list().filter { search.isEmpty || $0.title.lowercased().contains(search) }
            return FeedPage(content: papers, pageNumber: 1, totalPageCount: 1)
        }
        // Sana göre sıralaması cihazda yapılır (ilgi modeli cihazdan çıkmaz).
        guard baseURL != nil, !query.forYou else {
            return try await RssFeedRepository.shared.search(query, page: page, size: size, forceRefresh: forceRefresh)
        }
        var items: [URLQueryItem] = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "size", value: String(size))
        ]
        if let type = query.type { items.append(URLQueryItem(name: "type", value: type.rawValue)) }
        if let category = query.category { items.append(URLQueryItem(name: "category", value: category)) }
        if let language = query.language { items.append(URLQueryItem(name: "language", value: language)) }
        if !query.excludedSources.isEmpty {
            for source in sources where !query.excludedSources.contains(source.name) {
                items.append(URLQueryItem(name: "sourceId", value: source.id))
            }
        }
        if let city = query.city { items.append(URLQueryItem(name: "city", value: city)) }
        if query.onlineOnly { items.append(URLQueryItem(name: "online", value: "true")) }
        let search = query.search.trimmingCharacters(in: .whitespacesAndNewlines)
        if !search.isEmpty { items.append(URLQueryItem(name: "q", value: search)) }

        return try await get("api/v1/feed", queryItems: items)
    }

    func fetchFilters() async throws -> FeedFilters {
        guard baseURL != nil else { return RssFeedRepository.filters() }
        return try await get("api/v1/feed/filters", queryItems: [])
    }

    private func get<T: Decodable>(_ path: String, queryItems: [URLQueryItem]) async throws -> T {
        guard let baseURL else { throw FeedAPIError.notConfigured }
        guard var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw URLError(.badURL)
        }
        components.queryItems = queryItems.isEmpty ? nil : queryItems
        guard let url = components.url else { throw URLError(.badURL) }

        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw FeedAPIError.badResponse(http.statusCode)
        }
        return try decoder.decode(SuccessEnvelope<T>.self, from: data).result
    }
}

//
//  FeedModels.swift
//  GelecekBilimdeApp
//
//  Backend'in /api/v1/feed yanıt modelleri.
//

import Foundation

enum FeedItemType: String, Codable, CaseIterable, Identifiable {
    case article = "ARTICLE"
    case news = "NEWS"
    case paper = "PAPER"
    case video = "VIDEO"
    case event = "EVENT"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .article: "Makale"
        case .news: "Haber"
        case .paper: "Bilimsel Yayın"
        case .video: "Video"
        case .event: "Etkinlik"
        }
    }

    var systemImage: String {
        switch self {
        case .article: "doc.text"
        case .news: "newspaper"
        case .paper: "graduationcap"
        case .video: "play.rectangle"
        case .event: "calendar"
        }
    }
}

struct FeedItem: Decodable, Identifiable, Hashable {
    let id: String
    let type: FeedItemType
    let title: String
    let summary: String?
    let url: URL
    let imageUrl: URL?
    let language: String
    let category: String
    let categoryLabel: String?
    let sourceName: String?
    let publishedAt: Date
    let eventStartAt: Date?
    let eventEndAt: Date?
    let eventCity: String?
    let online: Bool?
    /// Yazar(lar), ör. "Mattolini vd." (cihazdaki RSS kipinde; backend göndermezse boş)
    var author: String? = nil
    /// Dergi duyurusuysa "Düzeltme" / "Geri çekme"
    var notice: String? = nil
    /// Okuma sayfası: tüm yazarlar ve paragraflı tam metin (cihazdaki RSS kipinde)
    var authors: String? = nil
    var content: String? = nil
    /// Yayın künyesi, ör. "2611.35552 · astro-ph.GA" ve yazarın notu ("18 pages, 7 figures")
    var paperInfo: String? = nil
    var comment: String? = nil
    /// Kaynağın etiketleri (arXiv'de alan kodları: "astro-ph.GA")
    var tags: [String]? = nil
    /// Sana göre: eşleşen ilgi kelimeleri ("eşleşen: galaxy, jwst")
    var reason: String? = nil
}

struct FeedPage: Decodable {
    let content: [FeedItem]
    let pageNumber: Int?
    let totalPageCount: Int?
}

struct FeedFilters: Decodable {
    struct Option: Decodable, Hashable, Identifiable {
        let value: String
        let label: String
        var id: String { value }
    }

    struct Source: Decodable, Hashable, Identifiable {
        let id: String
        let name: String
        let language: String
        let type: String
    }

    let categories: [Option]
    let languages: [Option]
    let sources: [Source]
    let eventCities: [String]
}

/// Backend'in tüm başarılı yanıtlarını saran zarf.
struct SuccessEnvelope<T: Decodable>: Decodable {
    let isSuccess: Bool?
    let result: T
}

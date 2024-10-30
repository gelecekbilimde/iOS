//
//  ArticleListRequest.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import Foundation

struct ArticleRequest: Requestable {
    let id: Int? // Yeni id parametresi
    let page: Int?
    let categories: Int?
    let before: String?
    let after: String?
    
    init(id: Int?, page: Int?, categories: Int?, selectedDay: Date?) {
        self.id = id
        self.page = page
        self.categories = categories
        
        let selectedDayComponents = selectedDay?.gbAPIComponent()
        self.before = selectedDayComponents?.before
        self.after = selectedDayComponents?.after
    }

    func urlRequest() throws -> URLRequest {
        try ApiServiceProvider.returnUrlRequest(
            method: .get,
            path: Endpoints.GelecekBilimde.posts.endpoint,
            data: self
        )
    }
}

struct ArticleResult: Decodable, Hashable, Identifiable {
    static func == (lhs: ArticleResult, rhs: ArticleResult) -> Bool {
        lhs.id == rhs.id
    }
    
    let id: Int
    let date: Date?
    let title: String?
    let featuredImageUrls: [String: [FeaturedImageURL]]?
    let description: String?
    let content: Rendered?
    let authorInfo: AuthorInfo?
    var isBookmarked: Bool
    
    enum CodingKeys: String, CodingKey {
        case id, title, date
        case featuredImageUrls = "featured_image_urls_v2"
        case excerpt
        case content
        case authorInfo = "author_info_v2"
    }
    
    var coverUrl: URL? {
        guard let featuredImageUrls,
              let thumbnail = featuredImageUrls["medium_large"],
              case .string(let str) = thumbnail.first
        else { return nil }
        
        return URL(string: str)
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(Int.self, forKey: .id)
        self.title = try container.decodeIfPresent(Rendered.self, forKey: .title)?.rendered?.convertHTMLEntities()
        self.date = try DateFormatter.apiFormatter.date(from: container.decodeIfPresent(String.self, forKey: .date) ?? "")
        self.featuredImageUrls = try container.decodeIfPresent([String : [FeaturedImageURL]].self, forKey: .featuredImageUrls)
        self.description = try container.decodeIfPresent(Rendered.self, forKey: .excerpt)?.rendered?.convertHTMLEntities()
        self.content = try container.decodeIfPresent(Rendered.self, forKey: .content)
        self.authorInfo = try container.decodeIfPresent(AuthorInfo.self, forKey: .authorInfo)
        self.isBookmarked = false
    }
}

struct Rendered: Decodable, Hashable {
    let rendered: String?
}

struct AuthorInfo: Decodable, Hashable {
    let name: String?
    let url: String?
}

enum FeaturedImageURL: Codable, Hashable {
    case bool(Bool)
    case integer(Int)
    case string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let x = try? container.decode(Bool.self) {
            self = .bool(x)
            return
        }
        if let x = try? container.decode(Int.self) {
            self = .integer(x)
            return
        }
        if let x = try? container.decode(String.self) {
            self = .string(x)
            return
        }
        throw DecodingError.typeMismatch(FeaturedImageURL.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Wrong type for FeaturedImageURL"))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .bool(let x):
            try container.encode(x)
        case .integer(let x):
            try container.encode(x)
        case .string(let x):
            try container.encode(x)
        }
    }
}


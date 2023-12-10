//
//  ArticleListRequest.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import Foundation

struct ArticleListRequest: Requestable {
    let page: Int? 
    let category: String?

    func urlRequest() throws -> URLRequest {
        try ApiServiceProvider.returnUrlRequest(
            method: .get,
            path: Endpoints.GelecekBilimde.posts.endpoint,
            data: self
        )
    }
}

struct Article: Decodable {
    let id: Int
//    let date: Date?
    let title: Rendered?
    let featuredImageUrls: [String: [FeaturedImageURL]]?
    
    enum CodingKeys: String, CodingKey {
        case id, title
        case featuredImageUrls = "featured_image_urls"
    }
    
    var coverUrl: URL? {
        guard let featuredImageUrls,
              let thumbnail = featuredImageUrls["medium_large"],
              case .string(let str) = thumbnail.first
        else { return nil }
        
        
        return URL(string: str)
    }
    
//    @MainActor
//    var titleConverted: String? {
//        title?.rendered?.convertHTMLEntities()
//    }
}

struct Rendered: Decodable {
    let rendered: String?
}

enum FeaturedImageURL: Codable {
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

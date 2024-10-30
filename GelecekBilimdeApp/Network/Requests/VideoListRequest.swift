//
//  VideoListRequest.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 06/01/2024.
//

import Foundation

struct VideoListRequest: Requestable {
    
    let part: String
    let playlistId: String
    let key: String
    let maxResults: Int
    
    init(maxResults: Int = 50) {
        self.part = "snippet"
        self.playlistId = Secrets.playlistId.rawValue
        self.key = Secrets.youtubeApi.rawValue
        self.maxResults = maxResults
    }
    
    func urlRequest() throws -> URLRequest {
        try ApiServiceProvider.returnUrlRequest(
            method: .get,
            baseUrl: Endpoints.YoutubeAPI.base,
            path: Endpoints.YoutubeAPI.playlistItems.endpoint,
            data: self
        )
    }
}

struct VideoListResponse: Decodable {
    let items: [Item]?
    
    struct Item: Decodable {
        let kind, etag, id: String?
        let snippet: Snippet?
    }
    
    struct Snippet: Decodable {
        let publishedAt: String?
        let channelID, title, description: String?
        let thumbnails: Thumbnails?
        let channelTitle: String?
//        let position: Int?
        let resourceID: ResourceID?
        let videoOwnerChannelTitle: String?

        enum CodingKeys: String, CodingKey {
            case publishedAt
            case channelID = "channelId"
            case title, description, thumbnails, channelTitle
//            case playlistID = "playlistId"
//            case position
            case resourceID = "resourceId"
            case videoOwnerChannelTitle
//            case videoOwnerChannelID = "videoOwnerChannelId"
        }
    }
    
    struct Thumbnails: Codable {
        let thumbnailsDefault, medium, high, standard: Default?
        let maxres: Default?

        enum CodingKeys: String, CodingKey {
            case thumbnailsDefault = "default"
            case medium, high, standard, maxres
        }
        
        var maxresThumbnail: Default? {
            // maxres varsa döndür, yoksa thumbnailsDefault'ı döndür
            return maxres ?? thumbnailsDefault
        }
    }

    
    struct ResourceID: Codable {
        let kind, videoID: String?

        enum CodingKeys: String, CodingKey {
            case kind
            case videoID = "videoId"
        }
    }
    
    // MARK: - Default
    struct Default: Codable {
        let url: String?
        let width, height: Int?
    }
}


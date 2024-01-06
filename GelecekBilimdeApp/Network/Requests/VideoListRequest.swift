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
    
    init?(maxResults: Int = 50) {
        guard let dict = Bundle.main.infoDictionary,
              let playlistId = dict["PLAYLIST_ID"] as? String,
              let apiKey = dict["YOUTUBE_API_KEY"] as? String else { return nil }
              
        self.part = "snippet"
        self.playlistId = playlistId
        self.key = apiKey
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

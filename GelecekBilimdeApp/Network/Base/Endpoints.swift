//
//  Endpoints.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import Foundation

enum Endpoints {
    
    enum GelecekBilimde {
        static let base = "https://www.gelecekbilimde.net/wp-json/wp/v2"
        
        case posts
        case postDetail(Int)
        
        var endpoint: String {
            switch self {
            case .posts: "/posts"
            case .postDetail(let id): "/posts/\(id)"
            }
        }
    }
    
    enum YoutubeAPI {
        static let base = "https://www.googleapis.com/youtube/v3"
        
        case playlistItems
        
        var endpoint: String {
            switch self {
            case .playlistItems: "/playlistItems"
            }
        }
    }
}

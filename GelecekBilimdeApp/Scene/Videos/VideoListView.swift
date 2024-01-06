//
//  VideoListView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import SwiftUI

struct VideoListRequest: Requestable {
    
    let part: String
    let playlistId: String
    let key: String
    
    init?() {
        guard let dict = Bundle.main.infoDictionary,
              let playlistId = dict["PLAYLIST_ID"] as? String,
              let apiKey = dict["YOUTUBE_API_KEY"] as? String else { return nil }
              
        self.part = "snippet"
        self.playlistId = playlistId
        self.key = apiKey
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

struct VideoListResponse: Decodable { }

final class VideoListService: ObservableObject {
    
    
    func fetchData() async {
        
        let request = VideoListRequest()
        guard let request else { return }
        
        do {
            let data: VideoListResponse = try await BaseAPI.shared.execute(request: try request.urlRequest())
            print(data)
        } catch {
            return
        }
    }
}

struct VideoListView: View {
    
    @StateObject var service = VideoListService()
    
    var body: some View {
        StyledList {
            
        }
    }
}

#Preview {
    VideoListView()
}

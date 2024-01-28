//
//  VideoListView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import SwiftUI

final class VideoListService: ObservableObject {
    
    @Published var items: [VideoListResponse.Item] = []
    
    @MainActor
    func fetchData() async {
        
        let request = VideoListRequest()
        guard let request else { return }
        
        do {
            let data: VideoListResponse = try await BaseAPI.shared.execute(request: try request.urlRequest())
            self.items = data.items ?? []
        } catch {
            return
        }
    }
}

struct VideoListView: View {
    
    @StateObject var service = VideoListService()
    @Environment(\.openURL) var openURL
    
    var body: some View {
        NavigationView {
            StyledList {
                ForEach(service.items, id: \.id) { item in
                    Button {
                        if let videoId = item.snippet?.resourceID?.videoID,
                           let videoUrl = URL(string: "https://www.youtube.com/watch?v=\(videoId)") {
                            openURL(videoUrl)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            if let snippet = item.snippet,
                               let thumbnails = snippet.thumbnails,
                               let url = thumbnails.thumbnailsDefault?.url {
                                ZStack(alignment: .topTrailing) {
                                    RemoteImage(url: URL(string: url)) {
                                        $0.scaledToFill()
                                    } placeholder: {
                                        Color.gray.opacity(0.5)
                                    }
                                    .frame(height: 240)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    
                                    Image(.icons8PlayButton)
                                        .renderingMode(.template)
                                        .resizable()
                                        .frame(width: 24, height: 24)
                                        .foregroundStyle(Color.red)
                                        .padding([.trailing, .top], 16)
                                }
                            }
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.snippet?.title ?? "")
                                    .font(.headline)
                                Text(item.snippet?.description ?? "")
                                    .font(.caption)
                                    .lineLimit(2)
                            }
                            .padding(.bottom, 16)
                        }
                    }

                
                }
            }
            .navigationTitle("Youtube Videoları")
            .task { await service.fetchData() }
        }
    }
}

#Preview {
    VideoListView()
}

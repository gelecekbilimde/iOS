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
    
    var body: some View {
        StyledList {
            ForEach(service.items, id: \.id) { item in
                Text(item.snippet?.title ?? "")
            }
        }
        .task { await service.fetchData() }
    }
}

#Preview {
    VideoListView()
}

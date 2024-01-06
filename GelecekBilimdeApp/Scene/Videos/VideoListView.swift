//
//  VideoListView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import SwiftUI

final class VideoListService: ObservableObject { }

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

//
//  BookmarkView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

final class BookmarkService: ObservableObject {
    
    @Published var items: [ArticleItem] = []
    @Published var error: Error? = nil
    
    @MainActor
    func fetchInitialData() async {
        do {
            let data = try await LocalStorageManager.shared.fetchAllBookmarks().map { ArticleItem($0) }
            self.items = data
        } catch {
            self.error = error
            return
        }
    }
}

struct BookmarkView: View {
    
    @StateObject var service = BookmarkService()
    
    var body: some View {
        NavigationView {
            StyledList {
                if service.items.isEmpty {
                    
                } else {
                    ForEach($service.items, id: \.id) { item in
                        ArticleCardView(article: item)
                    }
                }
            }
            .task {
                await service.fetchInitialData()
            }
            .navigationTitle("Bookmarks")
        }
    }
}

#Preview {
    BookmarkView()
}

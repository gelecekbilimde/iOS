//
//  BookmarkView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI

final class BookmarkService: ObservableObject {
    
    @Published var items: [BookmarkItem] = []
    @Published var error: Error? = nil
    
    private var fetchedForFirstTime: Bool = false
    
    @MainActor
    func fetchInitialData() async {
        guard !fetchedForFirstTime else { return }
        defer { fetchedForFirstTime = true }
        
        do {
            let data = try await LocalStorageManager.shared.fetchAllBookmarks()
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
                    ForEach(service.items, id: \._id) { item in
                        Text("\(item.title ?? "")")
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

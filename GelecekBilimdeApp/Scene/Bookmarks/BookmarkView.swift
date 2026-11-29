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
    
    var items: [Binding<ArticleItem>] {
        $service.items.filter { $0.wrappedValue.isBookmarked }
    }
    
    var body: some View {
        NavigationStack {
            StyledList {
                if items.isEmpty {
                    if #available(iOS 17.0, *) {
                        ContentUnavailableView("Herhangi bir sonuc bulunamadi", systemImage: "magnifyingglass")
                    } else {
                        VStack {
                            Image(systemName: "magnifyingglass")
                                .resizable()
                                .frame(width: 56, height: 56)
                            Text("Herhangi bir sonuc bulunamadi")
                                .font(.title)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    ForEach(items, id: \.id) { item in
                        ArticleCardView(article: item)
                            .background(
                                NavigationLink(destination: ArticleDetailView(id: item.id), label: {
                                    EmptyView()
                                        .frame(width: 0)
                                })
                            )
                    }
                }
            }
            .animation(.easeInOut, value: service.items)
            .task {
                await service.fetchInitialData()
            }
            .navigationTitle("Kaydedilenler")
        }
    }
}

#Preview {
    BookmarkView()
}

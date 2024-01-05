//
//  BookmarkManager.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 05/01/2024.
//

import Foundation

final class BookmarkManager {
    
    private let localStorage: LocalStorageManager
    
    static let shared = BookmarkManager()
    
    private init(localStorage: LocalStorageManager = .shared) {
        self.localStorage = localStorage
    }
    
    @MainActor
    func addBookmarkState(to rawData: [Article]) async -> [Article] {
        // Every time we fetch new data from remote, we update their bookmark state.
        do {
            let bookmarkedArticles = try await localStorage.fetchAllBookmarks()
            
            let updatedData: [Article] = rawData.map { article in
                let isBookmarked = bookmarkedArticles.contains(where: { bookmarked in
                    bookmarked._id == article.id
                })
                return .init(from: article, isBookmarked: isBookmarked)
            }
            
            return updatedData
        } catch {
            return rawData
        }
    }
    
    @MainActor
    func toggleBookmark(for item: Article) async -> Article {
        let isBookmarked = item.isBookmarked
        
        if isBookmarked {
            do {
                try await localStorage.deleteFromBookmarks(item)
                return .init(from: item, isBookmarked: !isBookmarked)

            } catch {
                return item
            }
        } else {
            do {
                try await localStorage.addToBookmarks(item)
                return .init(from: item, isBookmarked: !isBookmarked)

            } catch {
                return item
            }
        }
    }
}

extension Article {
    
    init(from prev: Article, isBookmarked: Bool) {
        self.id = prev.id
        self.content = prev.content
        self.date = prev.date
        self.description = prev.description
        self.title = prev.title
        self.authorInfo = prev.authorInfo
        self.featuredImageUrls = prev.featuredImageUrls
        self.isBookmarked = isBookmarked
    }
}

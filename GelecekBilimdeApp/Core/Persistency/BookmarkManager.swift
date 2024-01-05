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
    func addBookmarkState(to rawData: [ArticleItem]) async -> [ArticleItem] {
        // Every time we fetch new data from remote, we update their bookmark state.
        do {
            let bookmarkedArticles = try await localStorage.fetchAllBookmarks()
            
            let updatedData: [ArticleItem] = rawData.map { article in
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
    func toggleBookmark(for item: ArticleItem) async -> ArticleItem {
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

extension ArticleItem {
    
    init(from prev: ArticleItem, isBookmarked: Bool) {
        self.init(
            id: prev.id,
            date: prev.date,
            title: prev.title,
            coverUrl: prev.coverUrl,
            description: prev.description,
            content: prev.content,
            authorName: prev.authorName,
            isBookmarked: isBookmarked
        )
    }
}

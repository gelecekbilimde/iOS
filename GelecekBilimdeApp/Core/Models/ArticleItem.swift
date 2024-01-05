//
//  ArticleItem.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 05/01/2024.
//

import Foundation

struct ArticleItem: Identifiable, Hashable, Equatable {
    static func == (lhs: ArticleItem, rhs: ArticleItem) -> Bool {
        lhs.id == rhs.id
    }
    
    let id: Int
    let date: Date?
    let title: String?
    let coverUrl: URL?
    let description: String?
    let content: String?
    let authorName: String?
    var isBookmarked: Bool
    
    init(
        id: Int,
        date: Date?,
        title: String?,
        coverUrl: URL?,
        description: String?,
        content: String?,
        authorName: String?,
        isBookmarked: Bool
    ) {
        self.id = id
        self.date = date
        self.title = title
        self.coverUrl = coverUrl
        self.description = description
        self.content = content
        self.authorName = authorName
        self.isBookmarked = isBookmarked
    }
}

extension ArticleItem {
    
    init(_ raw: ArticleResult) {
        self.init(
            id: raw.id,
            date: raw.date,
            title: raw.title,
            coverUrl: raw.coverUrl,
            description: raw.description,
            content: raw.content?.rendered,
            authorName: raw.authorInfo?.name,
            isBookmarked: raw.isBookmarked
        )
    }
    
    init(_ bookmark: BookmarkItem) {
        self.init(
            id: bookmark._id,
            date: bookmark.date,
            title: bookmark.title,
            coverUrl: bookmark.imgUrl.flatMap { URL(string: $0) },
            description: bookmark.subDescription,
            content: bookmark.content,
            authorName: bookmark.authorName,
            isBookmarked: true
        )
    }
}

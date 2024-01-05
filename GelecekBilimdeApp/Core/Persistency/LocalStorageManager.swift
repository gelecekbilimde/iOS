//
//  LocalStorageManager.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 23/12/2023.
//

import Foundation
import RealmSwift

class BookmarkItem: Object {
    @Persisted(primaryKey: true) var _id: Int
    @Persisted var date: Date?
    @Persisted var title: String?
    @Persisted var imgUrl: String?
    @Persisted var authorName: String?
    @Persisted var content: String?
    @Persisted var subDescription: String?
    
    convenience init(article: ArticleItem) {
        self.init()
        self.__id = .init(wrappedValue: article.id)
        self.date = article.date
        self.title = article.title
        self.imgUrl = article.coverUrl?.absoluteString
        self.content = article.content
        self.subDescription = article.description
    }
}

final class LocalStorageManager {
    
    static let shared = LocalStorageManager()
    private init() { }
    
    @MainActor
    func addToBookmarks(_ article: ArticleItem) async throws {
        let realm = try await Realm(actor: MainActor.shared)

        try await realm.asyncWrite {
            realm.add(BookmarkItem(article: article))
        }
    }
    
    @MainActor
    func deleteFromBookmarks(_ article: ArticleItem) async throws {
        let realm = try await Realm(actor: MainActor.shared)
        
        
        let bookmarkedItem = realm.objects(BookmarkItem.self).where {
            $0._id == article.id
        }.first
        
        guard let bookmarkedItem else { return }
        
        try await realm.asyncWrite {
            realm.delete(bookmarkedItem)
        }
    }
    
    @MainActor
    func deleteFromBookmarks(_ bookmarkItem: BookmarkItem) async throws {
        let realm = try await Realm(actor: MainActor.shared)

        try await realm.asyncWrite {
            realm.delete(bookmarkItem)
        }
    }
    
    @MainActor
    func fetchAllBookmarks() async throws -> [BookmarkItem] {
        let realm = try await Realm(actor: MainActor.shared)

        let data = realm.objects(BookmarkItem.self)
        
        return data.map { $0 }.reversed()
    }
}

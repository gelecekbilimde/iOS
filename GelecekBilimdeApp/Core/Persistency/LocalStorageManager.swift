//
//  LocalStorageManager.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 23/12/2023.
//

import Foundation

/// Cihazda saklanan yer imi. Realm yerine Application Support altındaki
/// bir JSON dosyasında tutulur.
struct BookmarkItem: Codable, Equatable {
    let _id: Int
    var date: Date?
    var title: String?
    var imgUrl: String?
    var authorName: String?
    var content: String?
    var subDescription: String?

    init(article: ArticleItem) {
        self._id = article.id
        self.date = article.date
        self.title = article.title
        self.imgUrl = article.coverUrl?.absoluteString
        self.authorName = article.authorName
        self.content = article.content
        self.subDescription = article.description
    }
}

final class LocalStorageManager {

    static let shared = LocalStorageManager()

    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private init(fileManager: FileManager = .default) {
        let directory = (try? fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? fileManager.temporaryDirectory
        self.fileURL = directory.appendingPathComponent("bookmarks.json")
    }

    @MainActor
    func addToBookmarks(_ article: ArticleItem) async throws {
        var items = try load()
        items.removeAll { $0._id == article.id }
        items.append(BookmarkItem(article: article))
        try save(items)
    }

    @MainActor
    func deleteFromBookmarks(_ article: ArticleItem) async throws {
        var items = try load()
        items.removeAll { $0._id == article.id }
        try save(items)
    }

    @MainActor
    func deleteFromBookmarks(_ bookmarkItem: BookmarkItem) async throws {
        var items = try load()
        items.removeAll { $0._id == bookmarkItem._id }
        try save(items)
    }

    /// En son eklenen yer imi en başta olacak şekilde döner.
    @MainActor
    func fetchAllBookmarks() async throws -> [BookmarkItem] {
        try load().reversed()
    }

    /// Yedek için tüm yer imleri (eklenme sırasıyla).
    func exportBookmarks() -> [BookmarkItem] { (try? load()) ?? [] }

    /// Yedekten gelen yer imlerini mevcutlarla birleştirir; aynı yazı iki kez eklenmez. Eklenen sayıyı döner.
    @discardableResult
    func importBookmarks(_ restored: [BookmarkItem]) throws -> Int {
        var items = try load()
        var added = 0
        for item in restored where !items.contains(where: { $0._id == item._id }) {
            items.append(item)
            added += 1
        }
        try save(items)
        return added
    }

    // MARK: - Dosya işlemleri

    private func load() throws -> [BookmarkItem] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([BookmarkItem].self, from: data)
    }

    private func save(_ items: [BookmarkItem]) throws {
        let data = try encoder.encode(items)
        try data.write(to: fileURL, options: .atomic)
    }
}

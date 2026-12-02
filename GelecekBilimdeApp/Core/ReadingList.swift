//
//  ReadingList.swift
//  GelecekBilimdeApp
//
//  Akıştan "sonra oku" için kaydedilen içerikler (Kaydedilenler > Akış). En yeni başta. Android 3.4.1'deki
//  ReadingList ile aynı davranış. UserDefaults'ta JSON olarak saklanır; Yedekle / Otomatik yedekle bunu da içerir.
//

import Foundation

enum ReadingList {

    static let key = "okuma_listesi"
    static let changedNotification = Notification.Name("ReadingListChanged")

    static func encode(_ items: [FeedItem]) -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(items.map(StoredFeedItem.init(item:))) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }

    static func decode(_ json: String?) -> [FeedItem] {
        guard let json, !json.isEmpty else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return ((try? decoder.decode([StoredFeedItem].self, from: Data(json.utf8))) ?? []).map(\.item)
    }

    static func contains(_ items: [FeedItem], _ item: FeedItem) -> Bool { items.contains { $0.url == item.url } }

    /// Kayıtlı değilse başa ekler, kayıtlıysa kaldırır.
    static func toggled(_ items: [FeedItem], _ item: FeedItem) -> [FeedItem] {
        contains(items, item) ? items.filter { $0.url != item.url } : [item] + items
    }

    static func all(defaults: UserDefaults = .standard) -> [FeedItem] { decode(defaults.string(forKey: key)) }

    static func isSaved(_ item: FeedItem, defaults: UserDefaults = .standard) -> Bool { contains(all(defaults: defaults), item) }

    /// Kaydeder ya da kaldırır; yeni durum (kayıtlı mı) döner.
    @discardableResult
    static func toggle(_ item: FeedItem, defaults: UserDefaults = .standard) -> Bool {
        let updated = toggled(all(defaults: defaults), item)
        defaults.set(encode(updated), forKey: key)
        NotificationCenter.default.post(name: changedNotification, object: nil)
        return contains(updated, item)
    }
}

/// FeedItem yalnızca Decodable (backend modeli); diskte saklamak için sade bir kopya.
/// İndirilen yayınların bilgisi (PaperStore) ve okuma listesi bunu kullanır.
struct StoredFeedItem: Codable {
    let id, title, type, language, category: String
    let summary, categoryLabel, sourceName, author, authors, content, paperInfo, comment: String?
    let url: URL
    let imageUrl: URL?
    let publishedAt: Date
    let tags: [String]?

    init(item: FeedItem) {
        id = item.id; title = item.title; type = item.type.rawValue; language = item.language
        category = item.category; summary = item.summary; categoryLabel = item.categoryLabel
        sourceName = item.sourceName; author = item.author; authors = item.authors; content = item.content
        paperInfo = item.paperInfo; comment = item.comment; url = item.url; imageUrl = item.imageUrl
        publishedAt = item.publishedAt; tags = item.tags
    }

    var item: FeedItem {
        FeedItem(id: id, type: FeedItemType(rawValue: type) ?? .paper, title: title, summary: summary, url: url,
                 imageUrl: imageUrl, language: language, category: category, categoryLabel: categoryLabel,
                 sourceName: sourceName, publishedAt: publishedAt, eventStartAt: nil, eventEndAt: nil,
                 eventCity: nil, online: nil, author: author, notice: nil, authors: authors, content: content,
                 paperInfo: paperInfo, comment: comment, tags: tags)
    }
}

//
//  Backup.swift
//  GelecekBilimdeApp
//
//  Yedekle / geri yükle: ayarlar, kişisel akış modeli ve Kaydedilenler tek bir JSON dosyasında.
//  Hesap ve sunucu yok; dosya başka bir telefona taşınarak her şey geri yüklenir. İndirilen PDF'ler yedeğe
//  girmez (yeniden indirilebilir). Kişisel akış modeli Android yedeğiyle aynı biçimdedir.
//

import Foundation
import SwiftUI
import UniformTypeIdentifiers

enum BackupManager {

    static let appID = "gelecekbilimde"
    static let formatVersion = 1
    static let platform = "ios"

    /// Yedeklenen ayarlar: akış, arXiv, DergiPark, görünüm, okuma ve bildirim tercihleri.
    static let keys: [String] = [
        FeedQuery.excludedSourcesKey,
        DergiPark.disabledKey, DergiPark.customKey,
        ArxivFields.fieldsKey, ArxivFields.notifyKey, ArxivFields.notifySourcesKey, ArxivFields.notifyTopicsKey,
        AppTheme.storageKey, "readerSettings", ReadingList.key,
        "notifications.hasChosen", "notifications.newVideos", "notifications.liveStreams", "notifications.newArticles"
    ]

    struct Summary {
        let settings: Int
        let bookmarks: Int
        let model: Bool
    }

    enum Failure: LocalizedError {
        case unreadable, notOurs
        var errorDescription: String? {
            switch self {
            case .unreadable: "Yedek dosyası okunamadı."
            case .notOurs: "Bu bir Gelecek Bilimde yedeği değil."
            }
        }
    }

    static func export(defaults: UserDefaults = .standard) throws -> Data {
        var prefs: [String: Any] = [:]
        for key in keys {
            guard let value = defaults.object(forKey: key) else { continue }
            if let data = value as? Data {
                prefs[key] = ["data": data.base64EncodedString()]
            } else if JSONSerialization.isValidJSONObject([value]) {
                prefs[key] = value
            }
        }
        var root: [String: Any] = [
            "app": appID,
            "format": formatVersion,
            "platform": platform,
            "createdAt": Int(Date().timeIntervalSince1970 * 1000),
            "prefs": [platform: prefs]
        ]
        if let model = InterestModel.shared.exportJSON() { root["interestModel"] = model }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let bookmarks = try encoder.encode(LocalStorageManager.shared.exportBookmarks())
        root["bookmarks"] = ["articles": try JSONSerialization.jsonObject(with: bookmarks)]
        return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    /// Yedeği geri yükler: ayarlar ve model yedektekiyle değiştirilir, Kaydedilenler birleştirilir.
    /// Android yedeğinden yalnızca kişisel akış modeli alınır (ayar adları ve Kaydedilenler biçimi farklı).
    @MainActor
    static func restore(_ data: Data, defaults: UserDefaults = .standard) throws -> Summary {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { throw Failure.unreadable }
        guard root["app"] as? String == appID else { throw Failure.notOurs }

        var settings = 0
        if let prefs = (root["prefs"] as? [String: Any])?[platform] as? [String: Any] {
            for key in keys { defaults.removeObject(forKey: key) }
            for (key, value) in prefs where keys.contains(key) {
                if let wrapped = value as? [String: Any], let base64 = wrapped["data"] as? String {
                    guard let decoded = Data(base64Encoded: base64) else { continue }
                    defaults.set(decoded, forKey: key)
                } else {
                    defaults.set(value, forKey: key)
                }
                settings += 1
            }
            // Bildirim tercihleri cihazda değişti: aboneliklere ve arka plan denetimine yansıt.
            defaults.removeObject(forKey: ArxivFields.seenKey)
            NotificationPreferences.shared.reloadFromDefaults()
            NewPapers.schedule()
        }

        let model = root["interestModel"].map { InterestModel.shared.importJSON($0) } ?? false

        var bookmarks = 0
        if let articles = (root["bookmarks"] as? [String: Any])?["articles"] as? [Any],
           root["platform"] as? String == platform,
           let json = try? JSONSerialization.data(withJSONObject: articles) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if let items = try? decoder.decode([BookmarkItem].self, from: json) {
                bookmarks = (try? LocalStorageManager.shared.importBookmarks(items)) ?? 0
            }
        }
        FeedSettings.changed()
        return Summary(settings: settings, bookmarks: bookmarks, model: model)
    }

    static func fileName(date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return "gelecekbilimde-yedek-\(f.string(from: date))"
    }
}

/// fileExporter için JSON belgesi.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

//
//  NewPapers.swift
//  GelecekBilimdeApp
//
//  Bilimsel yayın kaynaklarında (arXiv, Nature, bioRxiv, medRxiv, DergiPark…) seçilen konularda yeni yayın var mı
//  diye arka planda bakar ve yerel bildirim gösterir (Android'deki NewPapersWorker). Sunucu gerekmez.
//  İlk denetim yalnızca mevcut yayınları "görüldü" sayar, bildirim göndermez.
//  iOS arka plan yenilemenin ne zaman çalışacağına kendisi karar verir; en erken 6 saatte bir istenir.
//

import Foundation
import BackgroundTasks
import UserNotifications

enum NewPapers {

    /// Info.plist BGTaskSchedulerPermittedIdentifiers: $(PRODUCT_BUNDLE_IDENTIFIER)
    static var taskIdentifier: String { Bundle.main.bundleIdentifier ?? "com.gelecekbilimde.GelecekBilimde" }
    private static let maxSeen = 1000
    private static let maxEntries = 25
    /// Bildirime dokunulunca açılan yayın adresi.
    static let paperURLKey = "paperURL"

    /// Uygulama açılırken (didFinishLaunching) bir kez çağrılmalı.
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            schedule()
            let work = Task {
                // Aynı arka plan yenileme otomatik yedeği de yazar (Ayarlar > Otomatik yedekle).
                let backedUp = await MainActor.run { AutoBackup.runIfDue() }
                let ok = await check()
                task.setTaskCompleted(success: ok && backedUp)
            }
            task.expirationHandler = { work.cancel() }
        }
    }

    /// Bildirim ya da otomatik yedek açıksa bir sonraki arka plan yenilemeyi ister; ikisi de kapalıysa iptal eder.
    static func schedule() {
        guard ArxivFields.notify() || AutoBackup.isEnabled() else {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskIdentifier)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    /// Ayarlardan açılınca: bildirim izni istenir, mevcut yayınlar görüldü sayılır ve denetim zamanlanır.
    @MainActor
    static func enable(_ enabled: Bool) async -> Bool {
        ArxivFields.setNotify(enabled)
        guard enabled else {
            schedule()
            return true
        }
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        schedule()
        Task.detached { _ = await check() }
        return granted
    }

    /// Kaynakları denetler; başarılıysa true.
    @discardableResult
    static func check() async -> Bool {
        guard ArxivFields.notify() else { return true }
        let wantedSources = ArxivFields.notifySources()
        let wantedTopics = ArxivFields.notifyTopics()
        let sources = ArxivFields.paperSources().map { source -> RssSource in
            guard source.categoryFromSource else { return source }
            return RssSource(name: source.name, url: ArxivFields.feedURL(maxResults: maxEntries), language: source.language,
                             type: source.type, defaultCategory: source.defaultCategory, categoryFromSource: true,
                             fallbackURL: source.fallbackURL)
        }.filter { wantedSources.isEmpty || wantedSources.contains($0.name) }
        guard !sources.isEmpty else { return true }

        let session = URLSession(configuration: .ephemeral)
        let results: [[FeedItem]?] = await withTaskGroup(of: [FeedItem]?.self) { group in
            for source in sources {
                group.addTask { try? await RssFeedRepository.fetch(source, session: session, maxEntries: maxEntries) }
            }
            var all: [[FeedItem]?] = []
            for await result in group { all.append(result) }
            return all
        }
        if results.allSatisfy({ $0 == nil }) { return false }
        let items = results.compactMap { $0 }.flatMap { $0 }
        // Görüldü listesi konu süzgecinden önce güncellenir; konu sonradan değişirse eski yayınlar bildirilmez.
        let fresh = newItems(items).filter { $0.notice == nil && (wantedTopics.isEmpty || wantedTopics.contains($0.category)) }
        if !fresh.isEmpty { await show(fresh) }
        return true
    }

    /// Daha önce görülmemiş yayınlar. İlk çağrıda (liste yokken) hepsini görüldü sayar ve boş döner.
    static func newItems(_ items: [FeedItem], defaults: UserDefaults = .standard) -> [FeedItem] {
        let seen = defaults.string(forKey: ArxivFields.seenKey)?.components(separatedBy: "\n").filter { !$0.isEmpty }
        let id: (FeedItem) -> String = { $0.paperInfo ?? $0.url.absoluteString }
        let fresh: [FeedItem]
        if let seen {
            let known = Set(seen)
            fresh = items.filter { !known.contains(id($0)) }
        } else {
            fresh = []
        }
        var unique = Set<String>()
        let updated = (items.map(id) + (seen ?? [])).filter { unique.insert($0).inserted }.prefix(maxSeen)
        defaults.set(updated.joined(separator: "\n"), forKey: ArxivFields.seenKey)
        return fresh
    }

    private static func show(_ items: [FeedItem]) async {
        // Kişisel akış modeli varsa en uygun yayın başa alınır ("Günün yayınları").
        let digest = PaperDigest.build(items, ranked: InterestModel.shared.rank(items))
        let content = UNMutableNotificationContent()
        content.title = digest.title
        content.body = digest.bigText
        if let open = digest.open { content.userInfo = [paperURLKey: open.url.absoluteString] }
        content.sound = .default
        content.threadIdentifier = "new-papers"
        let request = UNNotificationRequest(identifier: "new-papers-\(Int(Date().timeIntervalSince1970))", content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
}

/// Yeni yayın bildiriminin metni (Android'deki PaperDigest ile aynı). Tek yayında kaynak · etiket ve başlık;
/// birden çok yayında "Günün yayınları": kişisel akış modeline en uygun olan başta ve neden seçildiği, ardından diğerleri.
enum PaperDigest {

    struct Digest {
        let title: String
        /// Kapalı bildirimde görünen satır
        let text: String
        /// Açık bildirimdeki tam metin
        let bigText: String
        /// Dokununca açılacak yayın (yoksa uygulama açılır)
        let open: FeedItem?
    }

    private static let maxLines = 6

    static func build(_ fresh: [FeedItem], ranked: [FeedItem]) -> Digest {
        if fresh.count == 1, let single = fresh.first {
            let title = [single.sourceName, single.tags?.first ?? single.categoryLabel].compactMap { $0 }.joined(separator: " · ")
            return Digest(title: title, text: single.title, bigText: single.title, open: single)
        }
        let best = ranked.first
        let title = "Günün yayınları · \(fresh.count) yeni"
        let others = fresh.filter { $0.url != best?.url }
            .prefix(best != nil ? maxLines - 1 : maxLines)
            .map { "• \($0.sourceName ?? ""): \($0.title)" }
            .joined(separator: "\n")
        if let best {
            let why = best.reason.map { "İlgine en uygun olanı; eşleşen: \($0)" } ?? "İlgine en uygun olanı"
            return Digest(title: title, text: best.title,
                          bigText: [best.title, why, others].filter { !$0.isEmpty }.joined(separator: "\n"), open: best)
        }
        return Digest(title: title, text: fresh.first?.title ?? "", bigText: others, open: nil)
    }
}

//
//  AutoBackup.swift
//  GelecekBilimdeApp
//
//  Otomatik yedek (Android 3.4.0 ile aynı): kullanıcının seçtiği bir klasöre (Dosyalar > iCloud Drive,
//  iPhone'umda, Nextcloud…) günde bir kez yedek dosyası yazılır. Dosya uygulamanın dışında olduğu için uygulama
//  silinse de kalır; Ayarlar > Geri yükle ile geri alınır. Sunucu yok.
//
//  iOS arka planda ne zaman çalışılacağına kendisi karar verdiği için yedek hem arka plan yenilemede hem de
//  uygulama her açıldığında, son yedekten bu yana bir gün geçtiyse yazılır.
//

import Foundation

enum AutoBackup {

    static let fileName = "gelecek-bilimde-otomatik-yedek.json"
    static let bookmarkKey = "autoBackup.bookmark"
    static let folderNameKey = "autoBackup.folderName"
    static let lastKey = "autoBackup.last"
    static let failedKey = "autoBackup.failed"
    static let interval: TimeInterval = 24 * 60 * 60

    static func isEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.data(forKey: bookmarkKey) != nil
    }

    static func folderName(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: folderNameKey)
    }

    static func lastBackup(defaults: UserDefaults = .standard) -> Date? {
        let value = defaults.double(forKey: lastKey)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    static func lastFailed(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: failedKey)
    }

    /// Klasör seçilince: erişim izni (security-scoped bookmark) saklanır ve hemen ilk yedek yazılır.
    @MainActor
    static func enable(folder: URL, defaults: UserDefaults = .standard) -> Bool {
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        guard let bookmark = try? folder.bookmarkData() else { return false }
        defaults.set(bookmark, forKey: bookmarkKey)
        defaults.set(folder.lastPathComponent, forKey: folderNameKey)
        defaults.removeObject(forKey: lastKey)
        defaults.removeObject(forKey: failedKey)
        NewPapers.schedule()
        return runNow(defaults: defaults)
    }

    static func disable(defaults: UserDefaults = .standard) {
        for key in [bookmarkKey, folderNameKey, lastKey, failedKey] { defaults.removeObject(forKey: key) }
        NewPapers.schedule()
    }

    /// Açıksa ve son yedekten bu yana bir gün geçtiyse yedekler.
    @MainActor
    @discardableResult
    static func runIfDue(now: Date = Date(), defaults: UserDefaults = .standard) -> Bool {
        guard isEnabled(defaults: defaults), isDue(last: lastBackup(defaults: defaults), now: now) else { return true }
        return runNow(defaults: defaults)
    }

    static func isDue(last: Date?, now: Date = Date()) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= interval || now < last
    }

    /// Yedeği klasördeki dosyanın üstüne yazar (yoksa oluşturur). Başarılıysa true.
    @MainActor
    @discardableResult
    static func runNow(defaults: UserDefaults = .standard) -> Bool {
        guard let bookmark = defaults.data(forKey: bookmarkKey) else { return false }
        let ok: Bool
        do {
            let data = try BackupManager.export(defaults: defaults)
            try write(data, bookmark: bookmark, defaults: defaults)
            ok = true
        } catch {
            ok = false
        }
        defaults.set(!ok, forKey: failedKey)
        if ok { defaults.set(Date().timeIntervalSince1970, forKey: lastKey) }
        return ok
    }

    private static func write(_ data: Data, bookmark: Data, defaults: UserDefaults) throws {
        var stale = false
        let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        if stale, let fresh = try? folder.bookmarkData() { defaults.set(fresh, forKey: bookmarkKey) }

        let target = folder.appendingPathComponent(fileName)
        var coordinatorError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: .forReplacing, error: &coordinatorError) { url in
            do { try data.write(to: url, options: .atomic) } catch { writeError = error }
        }
        if let error = coordinatorError ?? writeError { throw error }
    }

    /// Ayarlar'daki açıklama satırı (Android'deki AutoBackup.status ile aynı metin).
    static func status(folderName: String?, last: Date?, failed: Bool, now: Date = Date()) -> String {
        let place = folderName.map { "Klasör: \($0)" } ?? "Klasör seçildi"
        let when: String
        if failed {
            when = "son yedek yazılamadı; klasörü yeniden seç"
        } else if let last {
            if now.timeIntervalSince(last) < 60 {
                when = "son yedek: az önce"
            } else {
                let f = DateFormatter()
                f.locale = Locale(identifier: "tr_TR")
                f.dateFormat = "d MMMM HH:mm"
                when = "son yedek: " + f.string(from: last)
            }
        } else {
            when = "ilk yedek hazırlanıyor"
        }
        return "\(place) · \(when). Her gün yazılır."
    }
}

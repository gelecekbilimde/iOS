//
//  NotificationPreferences.swift
//  GelecekBilimdeApp
//

import Foundation
import UIKit
import UserNotifications
import FirebaseMessaging

/// Bildirim tercihleri (YouTube yeni videolar, Kick ve YouTube canlı yayınlar). Seçimler cihazda saklanır ve FCM konu
/// aboneliklerine yansıtılır. Backend bu konulara bildirim gönderir.
final class NotificationPreferences: ObservableObject {

    static let shared = NotificationPreferences()

    enum Topic {
        static let newVideo = "youtube-yeni-video"
        static let liveStream = "youtube-canli-yayin"
        static let kickLiveStream = "kick-canli-yayin"
        static let newArticle = "yeni-makale"
    }

    /// Bildirime tıklanınca açılmasına izin verilen adresler.
    private static let allowedURLPrefixes = [
        "https://www.youtube.com/",
        "https://kick.com/",
        "https://gelecekbilimde.net/",
        "https://www.gelecekbilimde.net/"
    ]

    /// Bildirimdeki adres YouTube videosu ya da Kick yayınıysa açılacak URL'yi döner.
    static func openableURL(from value: Any?) -> URL? {
        guard let string = value as? String,
              allowedURLPrefixes.contains(where: { string.hasPrefix($0) }) else { return nil }
        return URL(string: string)
    }

    private enum Key {
        static let hasChosen = "notifications.hasChosen"
        static let newVideos = "notifications.newVideos"
        static let liveStreams = "notifications.liveStreams"
        static let newArticles = "notifications.newArticles"
    }

    private let defaults: UserDefaults
    private let logger = AppLogger(category: "NotificationPreferences")

    /// Kullanıcı ilk açılıştaki tercih ekranını tamamladı mı?
    @Published private(set) var hasChosen: Bool

    @Published var newVideos: Bool {
        didSet { preferenceChanged(newVideos, key: Key.newVideos) }
    }

    @Published var liveStreams: Bool {
        didSet { preferenceChanged(liveStreams, key: Key.liveStreams) }
    }

    /// Sitemizde yeni yazı yayımlanınca. Sonradan eklendi: daha önce bildirim açmış olanlarda varsayılan açık.
    @Published var newArticles: Bool {
        didSet { preferenceChanged(newArticles, key: Key.newArticles) }
    }

    var wantsAnyNotification: Bool { hasChosen && (newVideos || liveStreams || newArticles) }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.hasChosen = defaults.bool(forKey: Key.hasChosen)
        self.newVideos = defaults.object(forKey: Key.newVideos) as? Bool ?? true
        self.liveStreams = defaults.object(forKey: Key.liveStreams) as? Bool ?? true
        let hadAny = (defaults.object(forKey: Key.newVideos) as? Bool ?? true) || (defaults.object(forKey: Key.liveStreams) as? Bool ?? true)
        self.newArticles = defaults.object(forKey: Key.newArticles) as? Bool ?? (!defaults.bool(forKey: Key.hasChosen) || hadAny)
    }

    /// Yedekten geri yüklenen değerleri yeniden okur ve abonelikleri uygular.
    @MainActor
    func reloadFromDefaults() {
        let chosen = defaults.bool(forKey: Key.hasChosen)
        hasChosen = false // didSet abonelik tetiklemesin
        newVideos = defaults.object(forKey: Key.newVideos) as? Bool ?? true
        liveStreams = defaults.object(forKey: Key.liveStreams) as? Bool ?? true
        newArticles = defaults.object(forKey: Key.newArticles) as? Bool ?? true
        hasChosen = chosen
        syncTopics()
    }

    /// İlk açılış ekranındaki seçimi kaydeder. En az bir seçenek açıksa
    /// bildirim izni bu noktada (bağlamıyla birlikte) istenir.
    @MainActor
    func completeOnboarding(newVideos: Bool, liveStreams: Bool, newArticles: Bool = true) async {
        // Önce değerler (hasChosen false iken didSet abonelik/izin tetiklemez), sonra seçim kaydı.
        self.newVideos = newVideos
        self.liveStreams = liveStreams
        self.newArticles = newArticles
        hasChosen = true
        defaults.set(true, forKey: Key.hasChosen)
        if newVideos || liveStreams || newArticles {
            await requestAuthorizationAndRegister()
        }
        syncTopics()
    }

    /// Kayıtlı tercihleri FCM konu aboneliklerine uygular.
    /// FCM token yenilendiğinde de çağrılır.
    func syncTopics() {
        guard hasChosen else { return }
        setSubscription(Topic.newVideo, enabled: newVideos)
        // "Canlı yayınlar" tercihi hem Kick hem YouTube yayınlarını kapsar; böylece
        // daha önce seçim yapmış kullanıcılar da Kick bildirimlerini otomatik alır.
        setSubscription(Topic.liveStream, enabled: liveStreams)
        setSubscription(Topic.kickLiveStream, enabled: liveStreams)
        setSubscription(Topic.newArticle, enabled: newArticles)
    }

    @MainActor
    func requestAuthorizationAndRegister() async {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])
            if granted {
                UIApplication.shared.registerForRemoteNotifications()
            }
        } catch {
            logger.error(error)
        }
    }

    private func preferenceChanged(_ enabled: Bool, key: String) {
        defaults.set(enabled, forKey: key)
        guard hasChosen else { return }
        syncTopics()
        if enabled {
            // Ayarlardan sonradan açılırsa izin henüz istenmemiş olabilir.
            Task { @MainActor in await self.requestAuthorizationAndRegister() }
        }
    }

    private func setSubscription(_ topic: String, enabled: Bool) {
        let completion: (Error?) -> Void = { [logger] error in
            if let error {
                logger.error("Topic \(topic) update failed: \(error.localizedDescription)")
            }
        }
        if enabled {
            Messaging.messaging().subscribe(toTopic: topic, completion: completion)
        } else {
            Messaging.messaging().unsubscribe(fromTopic: topic, completion: completion)
        }
    }
}

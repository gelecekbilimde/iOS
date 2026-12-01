//
//  GelecekBilimdeAppApp.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI
import Firebase
import UserNotifications
import FirebaseMessaging


@main
struct GelecekBilimdeAppApp: SwiftUI.App {
    // AppDelegate'i uygulamanın içine dahil ediyoruz
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var notificationPreferences = NotificationPreferences.shared

    @AppStorage(AppTheme.storageKey) private var theme: AppTheme = .system
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UITestSupport.prepare()
    }

    var body: some Scene {
        WindowGroup {
            // Apple'ın kendi bileşenleri: iOS 26'da sekme ve araç çubukları otomatik olarak Liquid Glass olur.
            TabView {
                TabRoot { HomeView() }
                    .tabItem { Label("Makaleler", systemImage: "newspaper") }
                    .accessibilityIdentifier("tab_articles")

                TabRoot { FeedView() }
                    .tabItem { Label("Akış", systemImage: "sparkles.rectangle.stack") }

                TabRoot { VideoListView() }
                    .tabItem { Label("Videolar", systemImage: "play.rectangle") }

                TabRoot { PodcastView() }
                    .tabItem { Label("Podcast", systemImage: "headphones") }

                TabRoot { BookmarkView() }
                    .tabItem { Label("Kaydedilenler", systemImage: "bookmark") }
            }
            .preferredColorScheme(theme.colorScheme)
            // Otomatik yedek: arka plan yenileme çalışmasa da uygulama açıldığında günde bir kez yazılır.
            .onChange(of: scenePhase) { phase in
                if phase == .active { AutoBackup.runIfDue() }
            }
            .sheet(isPresented: .constant(!notificationPreferences.hasChosen)) {
                NotificationOnboardingView(preferences: notificationPreferences)
                    .interactiveDismissDisabled()
            }
        }
    }
}

/// Arayüz testleri (GelecekBilimdeAppUITests) için açılış argümanları. Yalnızca DEBUG derlemesinde çalışır.
/// `-ui-testing`: her test temiz cihaz durumuyla başlar. `-skip-onboarding`: ilk açılış ekranı bildirimler kapalı
/// seçilmiş sayılır (izin penceresi çıkmaz).
enum UITestSupport {
    static func prepare() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-ui-testing"), let domain = Bundle.main.bundleIdentifier else { return }
        let defaults = UserDefaults.standard
        defaults.removePersistentDomain(forName: domain)
        InterestModel.shared.reset()
        CrashLog.shared.clear()
        if args.contains("-skip-onboarding") {
            defaults.set(false, forKey: "notifications.newVideos")
            defaults.set(false, forKey: "notifications.liveStreams")
            defaults.set(false, forKey: "notifications.newArticles")
            defaults.set(true, forKey: "notifications.hasChosen")
        }
        #endif
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    let gcmMessageIDKey = "gcm.message_id"
    private let logger = AppLogger(category: "AppDelegate")

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Firebase'i yapılandır
        FirebaseApp.configure()
        FirebaseConfiguration.shared.setLoggerLevel(.min)

        Messaging.messaging().delegate = self
        UNUserNotificationCenter.current().delegate = self

        // Bildirim izni artık açılışta değil, kullanıcı ilk açılış ekranında
        // Bildirimleri seçtiğinde isteniyor (NotificationPreferences).
        if NotificationPreferences.shared.wantsAnyNotification {
            application.registerForRemoteNotifications()
        }
        // Yeni bilimsel yayın denetimi (arka plan yenileme); açılıştan önce kaydedilmeli.
        NewPapers.register()
        // Çökme tanılamaları (MetricKit) yalnızca cihazda saklanır: Ayarlar > Hata günlüğü.
        CrashLog.shared.start()
        NewPapers.schedule()
        return true
    }

    // Info.plist'te FirebaseAppDelegateProxyEnabled = NO olduğu için APNs token'ı
    // Firebase'e elle verilmeli; aksi halde FCM bildirimleri cihaza ulaşmaz.
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        logger.error(error)
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        // Proxy kapalı olduğu için mesajı Firebase'e bildir (analitik için gerekli).
        Messaging.messaging().appDidReceiveMessage(userInfo)
        if let messageID = userInfo[gcmMessageIDKey] {
            logger.debug("Message ID: \(messageID)")
        }
        completionHandler(.newData)
    }
}

extension AppDelegate: MessagingDelegate {
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        // Token yalnızca debug build'lerde loglanır (bildirim testi için).
        logger.debug("FCM Token: \(fcmToken ?? "")")
        // Token yenilenince konu aboneliklerini tekrar uygula.
        if fcmToken != nil {
            NotificationPreferences.shared.syncTopics()
        }
    }
}

@available(iOS 10, *)
extension AppDelegate: UNUserNotificationCenterDelegate {
    // iOS 10 cihazlar için görüntülenen bildirimleri alma
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let userInfo = notification.request.content.userInfo
        Messaging.messaging().appDidReceiveMessage(userInfo)

        if let messageID = userInfo[gcmMessageIDKey] {
            logger.debug("Message ID: \(messageID)")
        }

        completionHandler([.banner, .badge, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        Messaging.messaging().appDidReceiveMessage(userInfo)

        if let messageID = userInfo[gcmMessageIDKey] {
            logger.debug("Message ID: \(messageID)")
        }

        // YouTube/Kick bildirimine tıklanınca videoyu ya da canlı yayını aç
        // (ilgili uygulama yüklüyse orada açılır).
        // Yeni bilimsel yayın bildirimi (cihazda üretilir): yayını aç.
        if let string = userInfo[NewPapers.paperURLKey] as? String, string.hasPrefix("https://"), let url = URL(string: string) {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
        } else if let url = NotificationPreferences.openableURL(from: userInfo["url"]) {
            DispatchQueue.main.async {
                UIApplication.shared.open(url)
            }
        }

        completionHandler()
    }
}


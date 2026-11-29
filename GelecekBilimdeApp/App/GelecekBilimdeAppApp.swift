//
//  GelecekBilimdeAppApp.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 09/12/2023.
//

import SwiftUI
import RealmSwift
import Firebase
import UserNotifications
import FirebaseAnalytics
import FirebaseInAppMessaging
import FirebaseMessaging


@main
struct GelecekBilimdeAppApp: SwiftUI.App {
    // AppDelegate'i uygulamanın içine dahil ediyoruz
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem { Label("Ana Sayfa", systemImage: "house") }

                VideoListView()
                    .tabItem {
                        Label {
                            Text("Videolar")
                        } icon: {
                            Image("icons8-play-button").renderingMode(.template)
                        }
                    }

                BookmarkView()
                    .tabItem { Label("Kaydedilenler", systemImage: "bookmark") }

                AboutTabView()
                    .tabItem { Label("Hakkında", systemImage: "person") }
            }
        }
        .environment(\.realmConfiguration, .defaultConfiguration)
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    let gcmMessageIDKey = "gcm.message_id"
    private let logger = AppLogger(category: "AppDelegate")

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Firebase'i yapılandır
        FirebaseApp.configure()
        FirebaseConfiguration.shared.setLoggerLevel(.min)
        Analytics.setAnalyticsCollectionEnabled(true)

        Messaging.messaging().delegate = self
        
        // Uzaktan bildirimleri yapılandır
        UNUserNotificationCenter.current().delegate = self
        requestNotificationAuthorization()
        
        application.registerForRemoteNotifications()
        return true
    }

    func requestNotificationAuthorization() {
        let authOptions: UNAuthorizationOptions = [.alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(options: authOptions) { granted, error in
            if let error {
                self.logger.error(error)
            } else {
                self.logger.info("Notification permission granted: \(granted)")
            }
        }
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

        completionHandler()
    }
}


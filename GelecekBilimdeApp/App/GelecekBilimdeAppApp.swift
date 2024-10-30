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


@main
struct GelecekBilimdeAppApp: SwiftUI.App {
    // AppDelegate'i uygulamanın içine dahil ediyoruz
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem { Image(systemName: "house") }
                
                VideoListView()
                    .tabItem { Image("icons8-play-button").renderingMode(.template) }
                
                BookmarkView()
                    .tabItem { Image(systemName: "bookmark") }
                
                AboutTabView()
                    .tabItem { Image(systemName: "person") }
            }
        }
        .environment(\.realmConfiguration, .defaultConfiguration)
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    let gcmMessageIDKey = "gcm.message_id"

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // Firebase'i yapılandır
        FirebaseApp.configure()
        print("Firebase configured") // Firebase yapılandırıldı mesajı
        FirebaseConfiguration.shared.setLoggerLevel(.min)
        Analytics.setAnalyticsCollectionEnabled(true)
        
        let inAppMessaging = InAppMessaging.inAppMessaging()

        // Mesajları tetiklemek için bir olay kullanın
        inAppMessaging.triggerEvent("your_event_name")


        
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
            if granted {
                print("Notification permission granted")
            } else {
                print("Notification permission denied: \(String(describing: error))")
            }
        }
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any], fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        if let messageID = userInfo[gcmMessageIDKey] {
            print("Message ID: \(messageID)")
        }
        print("Remote notification received: \(userInfo)")
        completionHandler(.newData)
    }
}

extension AppDelegate: MessagingDelegate {
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        let deviceToken = fcmToken ?? ""
        print("FCM Token: \(deviceToken)") // Bu token, FCM üzerinden bildirim testi için kullanılabilir
    }
}

@available(iOS 10, *)
extension AppDelegate: UNUserNotificationCenterDelegate {
    // iOS 10 cihazlar için görüntülenen bildirimleri alma
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let userInfo = notification.request.content.userInfo
        
        if let messageID = userInfo[gcmMessageIDKey] {
            print("Message ID: \(messageID)")
        }
        
        print("Notification received while app is in foreground: \(userInfo)")
        // Bildirimlerin sunum seçeneklerini belirleyin
        completionHandler([.banner, .badge, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        
        if let messageID = userInfo[gcmMessageIDKey] {
            print("Message ID from userNotificationCenter didReceive: \(messageID)")
        }
        
        print("Notification response received: \(userInfo)")
        completionHandler()
    }
}


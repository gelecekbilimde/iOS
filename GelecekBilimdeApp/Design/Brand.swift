//
//  Brand.swift
//  GelecekBilimdeApp
//
//  Gelecek Bilimde marka renkleri ve uygulama genelindeki ortak bağlantılar.
//

import SwiftUI

// Renkler Assets.xcassets içinde (GBGreen #00B73B, GBBlue #096882, GBHero #08262E);
// Xcode bunlardan Color.gbGreen / .gbBlue / .gbHero sembollerini kendisi üretiyor.
// Ana renk (AccentColor) GB yeşili: açıkta #006E20, koyuda #00B73B. İkincil renk GB mavisi.

extension Color {
    /// İkincil renk: GB mavisi (koyu temada okunaklı açık tonu). Etiketler ve "eşleşen" satırı.
    static let gbSecondary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x88 / 255, green: 0xD0 / 255, blue: 0xEE / 255, alpha: 1)
            : UIColor(red: 0x09 / 255, green: 0x68 / 255, blue: 0x82 / 255, alpha: 1)
    })
}

enum Links {
    static let website = URL(string: "https://gelecekbilimde.net")!
    static let volunteerPlatform = URL(string: "https://birlikte.gelecekbilimde.net")!
    static let volunteerApply = URL(string: "https://gelecekbilimde.net/basvur/")!
    static let patreon = URL(string: "https://www.patreon.com/cw/gelecekbilimde")!
    static let kreosus = URL(string: "https://kreosus.com/gelecek_bilimde/about")!
    static let sourceCode = URL(string: "https://github.com/gelecekbilimde/iOS")!
    static let issues = URL(string: "https://github.com/gelecekbilimde/iOS/issues")!
    static let license = URL(string: "https://github.com/gelecekbilimde/iOS/blob/main/LICENSE")!
    static let podcastFeed = URL(string: "https://anchor.fm/s/7138470/podcast/rss")!

    struct Social: Identifiable {
        let name: String
        let icon: String
        let url: URL
        var id: String { name }
    }

    /// Ekibin belirlediği sıra.
    static let socials: [Social] = [
        Social(name: "YouTube", icon: "social-youtube", url: URL(string: "https://youtube.com/gelecekbilimde")!),
        Social(name: "Kick", icon: "social-kick", url: URL(string: "https://kick.com/gelecekbilimde")!),
        Social(name: "Odysee", icon: "social-odysee", url: URL(string: "https://odysee.com/@GelecekBilimde:4")!),
        Social(name: "Instagram", icon: "social-instagram", url: URL(string: "https://www.instagram.com/gelecekbilimde")!),
        Social(name: "Facebook", icon: "social-facebook", url: URL(string: "https://www.facebook.com/gelecekbilimde")!),
        Social(name: "TikTok", icon: "social-tiktok", url: URL(string: "https://www.tiktok.com/@gelecekbilimde")!),
        Social(name: "LinkedIn", icon: "social-linkedin", url: URL(string: "https://www.linkedin.com/company/gelecekbilimde")!),
        Social(name: "X", icon: "social-x", url: URL(string: "https://x.com/gelecekbilimde")!),
        Social(name: "Bluesky", icon: "social-bluesky", url: URL(string: "https://bsky.app/profile/gelecekbilimde.net")!),
        Social(name: "Mastodon", icon: "social-mastodon", url: URL(string: "https://scicomm.xyz/@gelecekbilimde")!),
        Social(name: "Reddit", icon: "social-reddit", url: URL(string: "https://www.reddit.com/r/GelecekBilimde/")!),
        Social(name: "Discord", icon: "social-discord", url: URL(string: "https://discord.gg/bgtYXkdA2T")!),
        Social(name: "WhatsApp Kanalı", icon: "social-whatsapp", url: URL(string: "https://www.whatsapp.com/channel/0029Va5wLMH29756em2qeW2i")!),
        Social(name: "Telegram", icon: "social-telegram", url: URL(string: "https://t.me/bilimveteknoloji")!),
        Social(name: "Spotify", icon: "social-spotify", url: URL(string: "https://open.spotify.com/show/7sOZipKq6PbX2REe9zqLml")!),
        Social(name: "Goodreads", icon: "social-goodreads", url: URL(string: "https://www.goodreads.com/user/show/96414702-gelecek-bilimde")!),
    ]
}

/// Sekmelerin sağ üstündeki Ayarlar (dişli) ve Hakkında (i) düğmeleri; ikisi de sayfa (sheet) olarak açılır.
struct AboutToolbarButton: ToolbarContent {
    @Binding var isPresented: Bool
    @Binding var settingsPresented: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                settingsPresented = true
            } label: {
                Image(systemName: "gearshape")
            }
            .accessibilityLabel("Ayarlar")
            .accessibilityIdentifier("settings_button")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                isPresented = true
            } label: {
                Image(systemName: "info.circle")
            }
            .accessibilityLabel("Hakkında")
            .accessibilityIdentifier("about_button")
        }
    }
}

/// Bir sekmenin kökü: Hakkında düğmesi + sayfası ve alttaki mini oynatıcı.
struct TabRoot<Content: View>: View {
    @State private var showAbout = false
    @State private var showSettings = false
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        NavigationStack {
            content()
                .toolbar { AboutToolbarButton(isPresented: $showAbout, settingsPresented: $showSettings) }
        }
        .sheet(isPresented: $showAbout) { AboutView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayerBar() }
    }
}

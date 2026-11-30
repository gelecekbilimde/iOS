//
//  AboutView.swift
//  GelecekBilimdeApp
//
//  Hakkında: sekmelerin sağ üstündeki (i) düğmesinden sayfa olarak açılır.
//

import SwiftUI
import StoreKit

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @ObservedObject private var notifications = NotificationPreferences.shared
    @AppStorage(AppTheme.storageKey) private var theme: AppTheme = .system

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HeroCard()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section("Biz kimiz?") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Gelecek Bilimde Nedir?").font(.headline)
                        Text("Gelecek Bilimde, toplum ile bilim arasındaki köprü olmayı amaçlar. 40’ı aşkın genç gönüllüsü ile birlikte bilimi daha çok insana ulaştırabilmek ve bilimsel düşünce farkındalığı yaratmak için tutku ve heyecanla çalışır.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    Toggle(isOn: $notifications.newArticles) { Label("Yeni yazılar", systemImage: "doc.text") }
                    Toggle(isOn: $notifications.newVideos) { Label("Yeni YouTube videoları", systemImage: "play.rectangle") }
                    Toggle(isOn: $notifications.liveStreams) { Label("Canlı yayınlar (Kick ve YouTube)", systemImage: "dot.radiowaves.left.and.right") }
                } header: {
                    Text("Bildirimler")
                } footer: {
                    Text("Bildirim gelmiyorsa iPhone Ayarlar > Gelecek Bilimde > Bildirimler bölümünden izin verildiğini kontrol edin.")
                }
                .disabled(!notifications.hasChosen)

                Section("Görünüm") {
                    Picker(selection: $theme) {
                        ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
                    } label: {
                        Label("Tema", systemImage: "circle.lefthalf.filled")
                    }
                }

                Section("Bizi takip et") {
                    ForEach(Links.socials) { social in
                        LinkRow(title: social.name, url: social.url) {
                            Image(social.icon).renderingMode(.template).resizable().scaledToFit()
                                .frame(width: 20, height: 20)
                        }
                    }
                }

                Section("Uygulama") {
                    Button {
                        requestReview()
                    } label: {
                        Label("Uygulamayı değerlendir", systemImage: "star")
                    }
                    NavigationLink {
                        AppInfoView()
                    } label: {
                        Label("Uygulama hakkında", systemImage: "info.circle")
                    }
                    .accessibilityIdentifier("app_info_row")
                }

                Section {
                    MadeWithLove()
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Hakkında")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Bitti") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .accessibilityIdentifier("about_screen")
    }
}

/// Logo, ad, internet sitesi ve Bizi destekle / Gönüllü ol. Koyu GB mavisi zemin, GB yeşili yazı.
private struct HeroCard: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(.gelecekBilimdeLogo)
                .resizable().scaledToFit()
                .frame(width: 96, height: 96)
                .clipShape(Circle())
                .accessibilityHidden(true)
            VStack(spacing: 2) {
                Text("Gelecek Bilimde").font(.title.bold()).foregroundStyle(Color.gbGreen)
                Text("Bilim İletişim Platformu").font(.headline).foregroundStyle(Color.gbGreen)
            }
            Link(destination: Links.website) {
                Label("gelecekbilimde.net", systemImage: "globe")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
            }
            HStack(spacing: 12) {
                Menu {
                    Link(destination: Links.patreon) { Label("Patreon", image: "social-patreon") }
                    Link(destination: Links.kreosus) { Label("Kreosus", systemImage: "heart") }
                } label: {
                    Label("Bizi destekle", systemImage: "heart.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(Color.gbHero)
                        .background(Color.gbGreen, in: Capsule())
                }
                .accessibilityIdentifier("donate_button")
                Menu {
                    Link(destination: Links.volunteerPlatform) {
                        Label("YouTube ekibi: metin yazımı, kurgu ve diğer ekipler", systemImage: "person.3")
                    }
                    Link(destination: Links.volunteerApply) {
                        Label("Sitemizde akademik metin yazarlığı", systemImage: "pencil.line")
                    }
                } label: {
                    Label("Gönüllü ol", systemImage: "person.2.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .overlay(Capsule().strokeBorder(.white.opacity(0.9), lineWidth: 1.5))
                }
                .accessibilityIdentifier("volunteer_button")
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.gbHero, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Dışarı açılan bağlantı satırı: simge, başlık ve "dışarı" işareti.
struct LinkRow<Icon: View>: View {
    let title: String
    let url: URL
    @ViewBuilder let icon: () -> Icon

    var body: some View {
        Link(destination: url) {
            HStack {
                Label { Text(title).foregroundStyle(.primary) } icon: { icon().foregroundStyle(.tint) }
                Spacer()
                Image(systemName: "arrow.up.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
        }
        .accessibilityHint("Bağlantıyı açar")
    }
}

struct MadeWithLove: View {
    var body: some View {
        HStack(spacing: 6) {
            Text("Gelecek Bilimde Ekibi tarafından sevgiyle")
            Image(systemName: "heart.fill").foregroundStyle(Color.gbGreen)
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Gelecek Bilimde Ekibi tarafından sevgiyle yapıldı")
        .accessibilityIdentifier("made_with_love")
    }
}

struct AppInfoView: View {
    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Image(.gelecekBilimdeLogo).resizable().scaledToFit().frame(width: 88, height: 88)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    Text("Gelecek Bilimde").font(.title2.bold())
                    Text("Sürüm \(version)").font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section("Proje") {
                LinkRow(title: "Kaynak kodu", url: Links.sourceCode) { Image(systemName: "chevron.left.forwardslash.chevron.right") }
                LinkRow(title: "Lisans · GNU GPL-3.0", url: Links.license) { Image(systemName: "doc.text") }
                LinkRow(title: "Sorun bildir, öneride bulun", url: Links.issues) { Image(systemName: "ladybug") }
            }
            Section("Geliştiriciler") {
                LinkRow(title: "Can Yoldaş", url: URL(string: "https://github.com/canyoldas0")!) { Image(systemName: "person") }
                LinkRow(title: "Melih Atalay", url: URL(string: "https://github.com/MelihAtalay")!) { Image(systemName: "person") }
            }
            Section {
                MadeWithLove().frame(maxWidth: .infinity).listRowBackground(Color.clear)
            }
        }
        .navigationTitle("Uygulama hakkında")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("app_info_screen")
    }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark
    static let storageKey = "appTheme"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "Sistem ayarı"
        case .light: "Açık"
        case .dark: "Koyu"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

//
//  FeedSettings.swift
//  GelecekBilimdeApp
//
//  Akış ayarları: DergiPark dergileri, arXiv alanları ve yeni yayın bildirimleri. Android'deki
//  DergiPark / ArxivFields ile aynı listeler ve kurallar. Seçimler UserDefaults'ta saklanır.
//

import Foundation

/// Akış ayarları değişince (kaynaklar, dergiler, alanlar, kişisel model) açık ekranlar yenilensin diye.
enum FeedSettings {
    static let changedNotification = Notification.Name("FeedSettingsChanged")

    static func changed() {
        NotificationCenter.default.post(name: changedNotification, object: nil)
    }
}

/// DergiPark (TÜBİTAK ULAKBİM) dergileri. DergiPark'ın tek bir akışı yok; her derginin kendi
/// "Güncel Sayı" RSS'i var. Seçilen dergiler Akış'a bilimsel yayın kaynağı olarak eklenir.
enum DergiPark {

    struct Journal: Hashable, Identifiable {
        let slug: String
        let name: String
        var category: String = RssCategory.general.rawValue
        var id: String { slug }
    }

    /// Akış'ta varsayılan olarak açık dergiler (adreslerin hepsi denendi).
    static let curated: [Journal] = [
        Journal(slug: "tjaa", name: "Turkish Journal of Astronomy and Astrophysics", category: "SPACE"),
        Journal(slug: "par", name: "Physics and Astronomy Reports", category: "PHYSICS"),
        Journal(slug: "csj", name: "Cumhuriyet Science Journal", category: "GENERAL"),
        Journal(slug: "commagene", name: "Kommagene Biyoloji Dergisi", category: "BIOLOGY"),
        Journal(slug: "jotcsa", name: "Journal of the Turkish Chemical Society A", category: "CHEMISTRY"),
        Journal(slug: "turkjac", name: "Turkish Journal of Analytical Chemistry", category: "CHEMISTRY"),
        Journal(slug: "cams", name: "Communications in Advanced Mathematical Sciences", category: "MATHEMATICS"),
        Journal(slug: "tjb", name: "Türkiye Jeoloji Bülteni", category: "EARTH"),
        Journal(slug: "turkpsikoloji", name: "Türk Psikoloji Dergisi", category: "BRAIN"),
        Journal(slug: "jista", name: "Zeki Sistemler Teori ve Uygulamaları Dergisi", category: "TECHNOLOGY"),
        Journal(slug: "bitad", name: "Bilim Tarihi ve Felsefesi Araştırmaları Dergisi", category: "GENERAL")
    ]

    static let sourcePrefix = "DergiPark · "
    static let disabledKey = "dergipark.disabled"
    static let customKey = "dergipark.custom"

    private static var defaults: UserDefaults { .standard }

    static func feedURL(_ slug: String) -> String { "https://dergipark.org.tr/tr/pub/\(slug)/rss/lastissue/tr" }

    /// Kullanıcının bağlantısıyla eklediği dergiler ("slug|ad|konu").
    static func custom() -> [Journal] {
        (defaults.stringArray(forKey: customKey) ?? []).compactMap { value in
            let parts = value.components(separatedBy: "|")
            guard parts.count >= 2 else { return nil }
            return Journal(slug: parts[0], name: parts[1], category: parts.count > 2 ? parts[2] : "GENERAL")
        }.sorted { $0.name < $1.name }
    }

    static func journals() -> [Journal] {
        curated + custom().filter { c in !curated.contains { $0.slug == c.slug } }
    }

    static func disabled() -> Set<String> { Set(defaults.stringArray(forKey: disabledKey) ?? []) }

    static func enabled() -> [Journal] {
        let off = disabled()
        return journals().filter { !off.contains($0.slug) }
    }

    static func setEnabled(_ slugs: Set<String>) {
        let off = journals().map(\.slug).filter { !slugs.contains($0) }
        defaults.set(off, forKey: disabledKey)
        FeedSettings.changed()
    }

    static func addCustom(_ journal: Journal) {
        var current = (defaults.stringArray(forKey: customKey) ?? []).filter { $0.components(separatedBy: "|").first != journal.slug }
        current.append("\(journal.slug)|\(journal.name.replacingOccurrences(of: "|", with: " "))|\(journal.category)")
        defaults.set(current, forKey: customKey)
        defaults.set(Array(disabled().subtracting([journal.slug])), forKey: disabledKey)
        FeedSettings.changed()
    }

    static func removeCustom(_ slug: String) {
        let current = (defaults.stringArray(forKey: customKey) ?? []).filter { $0.components(separatedBy: "|").first != slug }
        defaults.set(current, forKey: customKey)
        FeedSettings.changed()
    }

    /// Akış kaynakları: seçili dergiler. Dil, yayının başlığına göre belirlenir (DergiPark'ta ikisi de var).
    static func sources() -> [RssSource] {
        enabled().map {
            RssSource(name: sourcePrefix + $0.name, url: feedURL($0.slug), language: RssSources.languageAuto, type: .paper,
                      defaultCategory: RssCategory(rawValue: $0.category) ?? .general)
        }
    }

    private static let slugInURL = try! NSRegularExpression(pattern: "dergipark\\.org\\.tr/(?:tr|en)/pub/([A-Za-z0-9_-]+)", options: [.caseInsensitive])
    private static let plainSlug = try! NSRegularExpression(pattern: "^[A-Za-z0-9_-]{2,40}$")

    /// "https://dergipark.org.tr/tr/pub/tjaa/issue/…" ya da yalnızca "tjaa" → "tjaa"
    static func slug(from input: String) -> String? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let range = NSRange(text.startIndex..., in: text)
        if let match = slugInURL.firstMatch(in: text, range: range), let r = Range(match.range(at: 1), in: text) {
            return text[r].lowercased()
        }
        return plainSlug.firstMatch(in: text, range: range) != nil ? text.lowercased() : nil
    }

    private static let channelTitle = try! NSRegularExpression(pattern: "<channel>\\s*<title>([^<]+)</title>", options: [.caseInsensitive])
    private static let volumeSuffix = try! NSRegularExpression(pattern: "\\s*,\\s*(Cilt|Volume|Sayı|Issue)\\b.*$", options: [.caseInsensitive])

    /// Derginin akışını dener; varsa adıyla döner, yoksa nil.
    static func lookup(_ slug: String) async -> Journal? {
        guard let url = URL(string: feedURL(slug)) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue(RssFeedRepository.userAgent, forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true,
              let text = String(data: data, encoding: .utf8), text.contains("<rss") else { return nil }
        var title: String?
        if let match = channelTitle.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let r = Range(match.range(at: 1), in: text) {
            // "Turkish Journal of Astronomy and Astrophysics , Cilt 7" → derginin adı
            var t = String(text[r]).trimmingCharacters(in: .whitespacesAndNewlines)
            t = volumeSuffix.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "")
            title = t.replacingOccurrences(of: "&amp;", with: "&").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return Journal(slug: slug, name: (title?.isEmpty == false ? title! : slug))
    }
}

/// Takip edilebilen arXiv alanları ve kullanıcının seçimi. Seçim hem Akış'taki arXiv içeriğini hem bildirimleri belirler.
enum ArxivFields {

    struct Field: Hashable, Identifiable {
        let code: String
        let label: String
        var id: String { code }
    }

    static let all: [Field] = [
        Field(code: "astro-ph.GA", label: "Gök adaları"),
        Field(code: "astro-ph.CO", label: "Kozmoloji"),
        Field(code: "astro-ph.EP", label: "Gezegenler ve ötegezegenler"),
        Field(code: "astro-ph.SR", label: "Güneş ve yıldızlar"),
        Field(code: "astro-ph.HE", label: "Yüksek enerji astrofiziği"),
        Field(code: "astro-ph.IM", label: "Astronomi araç ve yöntemleri"),
        Field(code: "gr-qc", label: "Genel görelilik ve kütleçekim"),
        Field(code: "quant-ph", label: "Kuantum fiziği"),
        Field(code: "hep-ph", label: "Parçacık fiziği (fenomenoloji)"),
        Field(code: "hep-th", label: "Parçacık fiziği (kuram)"),
        Field(code: "hep-ex", label: "Parçacık fiziği (deney)"),
        Field(code: "nucl-th", label: "Çekirdek fiziği"),
        Field(code: "cond-mat.supr-con", label: "Süperiletkenlik"),
        Field(code: "cond-mat.mtrl-sci", label: "Malzeme bilimi"),
        Field(code: "physics.pop-ph", label: "Popüler fizik"),
        Field(code: "physics.ao-ph", label: "Atmosfer ve okyanus fiziği"),
        Field(code: "physics.geo-ph", label: "Yer fiziği"),
        Field(code: "physics.bio-ph", label: "Biyofizik"),
        Field(code: "physics.chem-ph", label: "Kimyasal fizik"),
        Field(code: "q-bio.NC", label: "Nörobilim"),
        Field(code: "q-bio.PE", label: "Evrim ve popülasyonlar"),
        Field(code: "q-bio.GN", label: "Genomik"),
        Field(code: "q-bio.BM", label: "Biyomoleküller"),
        Field(code: "cs.AI", label: "Yapay zekâ"),
        Field(code: "cs.LG", label: "Makine öğrenmesi"),
        Field(code: "cs.CL", label: "Dil işleme"),
        Field(code: "cs.CV", label: "Bilgisayarlı görü"),
        Field(code: "cs.RO", label: "Robotik"),
        Field(code: "cs.CR", label: "Güvenlik ve kriptografi"),
        Field(code: "math.HO", label: "Matematik tarihi ve genel"),
        Field(code: "math.NT", label: "Sayılar teorisi"),
        Field(code: "math.PR", label: "Olasılık"),
        Field(code: "stat.ML", label: "İstatistiksel öğrenme"),
        Field(code: "econ.GN", label: "Ekonomi")
    ]

    static let fieldsKey = "arxiv.fields"
    static let notifyKey = "arxiv.notify"
    /// Cihaza özgü iç durum: yedeklenmez.
    static let seenKey = "arxiv.seen"
    static let notifySourcesKey = "arxiv.notify_sources"
    static let notifyTopicsKey = "arxiv.notify_topics"

    private static var defaults: UserDefaults { .standard }

    /// Seçilen alan kodları; boşsa Akış varsayılan alanları gösterir.
    static func selected() -> Set<String> { Set(defaults.stringArray(forKey: fieldsKey) ?? []) }

    static func setSelected(_ codes: Set<String>) {
        // Alanlar değişince eski "görüldü" listesi anlamsızlaşır; ilk denetim bildirim göndermeden yeniden doldurur.
        defaults.set(Array(codes), forKey: fieldsKey)
        defaults.removeObject(forKey: seenKey)
        FeedSettings.changed()
    }

    // MARK: Yeni yayın bildirimleri: tüm bilimsel yayın kaynakları (arXiv, Nature, bioRxiv, medRxiv, DergiPark…)

    /// Bildirim gönderilebilen kaynaklar: türü "Bilimsel Yayın" olanlar.
    static func paperSources() -> [RssSource] { RssSources.current().filter { $0.type == .paper } }

    static func notify() -> Bool { defaults.bool(forKey: notifyKey) }

    static func setNotify(_ enabled: Bool) {
        // Açılınca ilk denetim mevcut yayınları görüldü saysın, eskiler için bildirim gelmesin.
        defaults.set(enabled, forKey: notifyKey)
        defaults.removeObject(forKey: seenKey)
    }

    /// Bildirim istenen kaynak adları; boşsa tüm yayın kaynakları.
    static func notifySources() -> Set<String> { Set(defaults.stringArray(forKey: notifySourcesKey) ?? []) }

    static func setNotifySources(_ names: Set<String>) {
        defaults.set(Array(names), forKey: notifySourcesKey)
        defaults.removeObject(forKey: seenKey)
    }

    /// Bildirim istenen konular (RssCategory adları); boşsa tüm konular.
    static func notifyTopics() -> Set<String> { Set(defaults.stringArray(forKey: notifyTopicsKey) ?? []) }

    static func setNotifyTopics(_ topics: Set<String>) { defaults.set(Array(topics), forKey: notifyTopicsKey) }

    /// Seçilen alanlardaki son yayınlar için arXiv API adresi; seçim yoksa varsayılan alanlar.
    static func feedURL(maxResults: Int = 40) -> String { feedURL(selected(), maxResults: maxResults) }

    static func feedURL(_ codes: Set<String>, maxResults: Int = 40) -> String {
        let known = all.map(\.code).filter { codes.contains($0) }
        guard !known.isEmpty else {
            return RssSources.arxivURL.replacingOccurrences(of: "max_results=40", with: "max_results=\(maxResults)")
        }
        return "https://export.arxiv.org/api/query?search_query=" + known.map { "cat:\($0)" }.joined(separator: "+OR+")
            + "&sortBy=submittedDate&sortOrder=descending&max_results=\(maxResults)"
    }

    /// Seçilen alanlardaki günlük yayınlar için arXiv RSS adresi (API 403/zaman aşımı verdiğinde yedek).
    static func rssURL() -> String { rssURL(selected()) }

    static func rssURL(_ codes: Set<String>) -> String {
        let known = all.map(\.code).filter { codes.contains($0) }
        guard !known.isEmpty else { return RssSources.arxivRssURL }
        return "https://rss.arxiv.org/rss/" + known.joined(separator: "+")
    }
}

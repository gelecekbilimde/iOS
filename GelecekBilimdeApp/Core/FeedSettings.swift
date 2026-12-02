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

    /// `topic`: aramada eşleşen alt başlık, ör. Fizik içindeki "Astronomi".
    struct Field: Hashable, Identifiable {
        let code: String
        let label: String
        var group: String = ""
        var topic: String = ""
        var id: String { code }
        /// Listede ve özette: "Gök adaları · astro-ph.GA"
        var display: String { "\(label) · \(code)" }
    }

    struct Group: Identifiable {
        let name: String
        let fields: [Field]
        var id: String { name }

        /// Grup başlığının sağı: seçim yoksa alan sayısı, varsa "N seçili".
        func summary(_ selected: Set<String>) -> String {
            let count = fields.filter { selected.contains($0.code) }.count
            return count == 0 ? "\(fields.count) alan" : "\(count) seçili"
        }
    }

    private static let physics = "Fizik", bio = "Biyoloji", cs = "Bilgisayar bilimi", math = "Matematik",
                       stat = "İstatistik", eng = "Mühendislik", econ = "Ekonomi ve finans"

    /// Android'deki ArxivFields.ALL ile aynı liste ve sıra.
    static let all: [Field] = [
        Field(code: "astro-ph.GA", label: "Gök adaları", group: physics, topic: "Astronomi"),
        Field(code: "astro-ph.CO", label: "Kozmoloji", group: physics, topic: "Astronomi"),
        Field(code: "astro-ph.EP", label: "Gezegenler ve ötegezegenler", group: physics, topic: "Astronomi"),
        Field(code: "astro-ph.SR", label: "Güneş ve yıldızlar", group: physics, topic: "Astronomi"),
        Field(code: "astro-ph.HE", label: "Yüksek enerji astrofiziği", group: physics, topic: "Astronomi"),
        Field(code: "astro-ph.IM", label: "Astronomi araç ve yöntemleri", group: physics, topic: "Astronomi"),
        Field(code: "gr-qc", label: "Genel görelilik ve kütleçekim", group: physics),
        Field(code: "quant-ph", label: "Kuantum fiziği", group: physics),
        Field(code: "hep-ph", label: "Parçacık fiziği (fenomenoloji)", group: physics),
        Field(code: "hep-th", label: "Parçacık fiziği (kuram)", group: physics),
        Field(code: "hep-ex", label: "Parçacık fiziği (deney)", group: physics),
        Field(code: "hep-lat", label: "Örgü alan kuramı", group: physics),
        Field(code: "nucl-th", label: "Çekirdek fiziği (kuram)", group: physics),
        Field(code: "nucl-ex", label: "Çekirdek fiziği (deney)", group: physics),
        Field(code: "cond-mat.supr-con", label: "Süperiletkenlik", group: physics),
        Field(code: "cond-mat.mtrl-sci", label: "Malzeme bilimi", group: physics),
        Field(code: "cond-mat.soft", label: "Yumuşak madde", group: physics),
        Field(code: "cond-mat.stat-mech", label: "İstatistik mekanik", group: physics),
        Field(code: "physics.optics", label: "Optik ve fotonik", group: physics),
        Field(code: "physics.plasm-ph", label: "Plazma ve füzyon", group: physics),
        Field(code: "physics.atom-ph", label: "Atom ve molekül fiziği", group: physics),
        Field(code: "physics.flu-dyn", label: "Akışkanlar dinamiği", group: physics),
        Field(code: "physics.pop-ph", label: "Popüler fizik", group: physics),
        Field(code: "physics.ao-ph", label: "Atmosfer ve okyanus fiziği", group: physics),
        Field(code: "physics.geo-ph", label: "Yer fiziği", group: physics),
        Field(code: "physics.bio-ph", label: "Biyofizik", group: physics),
        Field(code: "physics.chem-ph", label: "Kimyasal fizik", group: physics),
        Field(code: "physics.med-ph", label: "Tıp fiziği", group: physics),
        Field(code: "physics.hist-ph", label: "Fizik tarihi ve felsefesi", group: physics),
        Field(code: "math-ph", label: "Matematiksel fizik", group: physics),
        Field(code: "q-bio.NC", label: "Nörobilim", group: bio),
        Field(code: "q-bio.PE", label: "Evrim ve popülasyonlar", group: bio),
        Field(code: "q-bio.GN", label: "Genomik", group: bio),
        Field(code: "q-bio.BM", label: "Biyomoleküller", group: bio),
        Field(code: "q-bio.CB", label: "Hücre biyolojisi", group: bio),
        Field(code: "q-bio.QM", label: "Biyolojide nicel yöntemler", group: bio),
        Field(code: "cs.AI", label: "Yapay zekâ", group: cs),
        Field(code: "cs.LG", label: "Makine öğrenmesi", group: cs),
        Field(code: "cs.CL", label: "Dil işleme", group: cs),
        Field(code: "cs.CV", label: "Bilgisayarlı görü", group: cs),
        Field(code: "cs.RO", label: "Robotik", group: cs),
        Field(code: "cs.CR", label: "Güvenlik ve kriptografi", group: cs),
        Field(code: "cs.HC", label: "İnsan-bilgisayar etkileşimi", group: cs),
        Field(code: "cs.NE", label: "Sinir ağları ve evrimsel hesaplama", group: cs),
        Field(code: "cs.CY", label: "Bilgisayar ve toplum", group: cs),
        Field(code: "math.HO", label: "Matematik tarihi ve genel", group: math),
        Field(code: "math.NT", label: "Sayılar teorisi", group: math),
        Field(code: "math.PR", label: "Olasılık", group: math),
        Field(code: "math.CO", label: "Kombinatorik", group: math),
        Field(code: "math.AG", label: "Cebirsel geometri", group: math),
        Field(code: "math.DS", label: "Dinamik sistemler", group: math),
        Field(code: "math.NA", label: "Sayısal analiz", group: math),
        Field(code: "stat.ML", label: "İstatistiksel öğrenme", group: stat),
        Field(code: "stat.AP", label: "Uygulamalı istatistik", group: stat),
        Field(code: "stat.ME", label: "İstatistik yöntemleri", group: stat),
        Field(code: "eess.SP", label: "Sinyal işleme", group: eng),
        Field(code: "eess.SY", label: "Sistemler ve kontrol", group: eng),
        Field(code: "eess.IV", label: "Görüntü ve video işleme", group: eng),
        Field(code: "eess.AS", label: "Ses ve konuşma işleme", group: eng),
        Field(code: "econ.GN", label: "Ekonomi", group: econ),
        Field(code: "econ.EM", label: "Ekonometri", group: econ),
        Field(code: "q-fin.GN", label: "Finans", group: econ)
    ]

    /// Ayarlar > arXiv alanları ekranındaki gruplar (listedeki sırayla).
    static func groups() -> [Group] {
        var order: [String] = []
        var byName: [String: [Field]] = [:]
        for field in all {
            if byName[field.group] == nil { order.append(field.group) }
            byName[field.group, default: []].append(field)
        }
        return order.map { Group(name: $0, fields: byName[$0] ?? []) }
    }

    private static let turkish = Locale(identifier: "tr_TR")

    /// Ad, kod ya da grup adında arar; boş sorguda tüm gruplar. Eşleşmeyen gruplar çıkar.
    static func search(_ query: String) -> [Group] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: turkish)
        guard !q.isEmpty else { return groups() }
        return groups().compactMap { group in
            let fields = group.name.lowercased(with: turkish).contains(q) ? group.fields : group.fields.filter {
                $0.label.lowercased(with: turkish).contains(q) || $0.code.lowercased(with: turkish).contains(q)
                    || $0.topic.lowercased(with: turkish).contains(q)
            }
            return fields.isEmpty ? nil : Group(name: group.name, fields: fields)
        }
    }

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

    /// Seçilen alanların arXiv günlük duyuru akışı (RSS); seçim yoksa varsayılan alanlar.
    static func feedURL() -> String { feedURL(selected()) }

    static func feedURL(_ codes: Set<String>) -> String {
        let known = all.map(\.code).filter { codes.contains($0) }.sorted()
        guard !known.isEmpty else { return RssSources.arxivURL }
        return "https://rss.arxiv.org/rss/" + known.joined(separator: "+")
    }

    /// arXiv API (Atom): RSS boşsa (hafta sonu) ve cihazda son liste de yoksa son yedek.
    static func apiURL(maxResults: Int = 40) -> String { apiURL(selected(), maxResults: maxResults) }

    static func apiURL(_ codes: Set<String>, maxResults: Int = 40) -> String {
        let known = all.map(\.code).filter { codes.contains($0) }.sorted()
        let query = known.isEmpty ? "cat:astro-ph*+OR+cat:quant-ph+OR+cat:q-bio*+OR+cat:cs.AI+OR+cat:math.HO"
            : known.map { "cat:\($0)" }.joined(separator: "+OR+")
        return "https://export.arxiv.org/api/query?search_query=\(query)&sortBy=submittedDate&sortOrder=descending&max_results=\(maxResults)"
    }

    /// RSS bir günde yüzlerce kayıt verebilir: bu kadarı okunur, sonra `pick` ile seçilir.
    static let maxParse = 400

    /// Akışa/bildirime alınacak kayıtlar: güncellenen eski yayınlar ("replace", "replace-cross") atlanır;
    /// kalanlar ana alanlarına göre sırayla karıştırılır (yoğun bir alan, ör. astro-ph, diğerlerini bastırmasın).
    static func pick(_ entries: [RssEntry], max: Int) -> [RssEntry] {
        let fresh = entries.filter { !($0.announceType?.hasPrefix("replace") ?? false) }
        var order: [String] = []
        var groups: [String: [RssEntry]] = [:]
        for entry in fresh {
            let key = entry.categories.first ?? ""
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(entry)
        }
        var result: [RssEntry] = []
        var index = 0
        while result.count < max, order.contains(where: { index < groups[$0]!.count }) {
            for key in order where index < groups[key]!.count && result.count < max {
                result.append(groups[key]![index])
            }
            index += 1
        }
        return result
    }
}

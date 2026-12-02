//
//  RssFeed.swift
//  GelecekBilimdeApp
//
//  Backend adresi (FEED_API_BASE_URL) yokken bilim akışını kaynakların RSS/Atom akışlarından
//  doğrudan, cihazda oluşturur. Android'deki RssSources / RssFeedRepository ile aynı kaynaklar,
//  konular ve kurallar. Yeni kaynak eklemek için `RssSources.all` listesine satır eklemek yeterli.
//

import Foundation

struct RssSource {
    let name: String
    let url: String
    let language: String
    let type: FeedItemType
    let defaultCategory: RssCategory
    /// arXiv gibi kendi konu sınıflandırması güvenilir kaynaklar: konu anahtar kelimelerden değil, kaynaktan gelir.
    var categoryFromSource = false
    /// Birincil adres boş dönerse ya da erişilemezse denenecek yedek akış adresi (arXiv: API).
    var fallbackURL: String? = nil
}

enum RssSources {

    static let youtubeFeedURL = "https://www.youtube.com/feeds/videos.xml?channel_id=UC03cpKIZShIWoSBhfVE5bog"

    /// arXiv günlük duyuru akışı (RSS; Android ile aynı): uzay, kuantum fiziği, biyoloji, yapay zekâ ve
    /// genel matematik. API sık sık 403/zaman aşımı veriyordu; RSS boşsa son liste, o da yoksa API denenir.
    static let arxivURL = "https://rss.arxiv.org/rss/astro-ph+quant-ph+q-bio+cs.AI+math.HO"

    /// Dili yayının metninden belirlenen kaynaklar (DergiPark'ta Türkçe ve İngilizce yayın var).
    static let languageAuto = "auto"

    /// Akış kaynakları: yerleşik liste (arXiv adresi seçilen alanlara göre) ve seçili DergiPark dergileri.
    static func current() -> [RssSource] {
        let arxiv = ArxivFields.feedURL()
        let arxivFallback = ArxivFields.apiURL()
        return all.map { source in
            guard source.categoryFromSource else { return source }
            return RssSource(name: source.name, url: arxiv, language: source.language, type: source.type,
                             defaultCategory: source.defaultCategory, categoryFromSource: true,
                             fallbackURL: arxivFallback)
        } + DergiPark.sources()
    }

    static let all: [RssSource] = [
        // Türkçe
        .init(name: "Gelecek Bilimde", url: "https://www.gelecekbilimde.net/feed/", language: "tr", type: .article, defaultCategory: .general),
        .init(name: "Gelecek Bilimde YouTube", url: youtubeFeedURL, language: "tr", type: .video, defaultCategory: .general),
        .init(name: "Evrim Ağacı", url: "https://evrimagaci.org/rss.xml", language: "tr", type: .article, defaultCategory: .general),
        .init(name: "Bilim ve Teknik", url: "https://bilimteknik.tubitak.gov.tr/feed/", language: "tr", type: .article, defaultCategory: .general),
        .init(name: "Bilim Genç", url: "https://bilimgenc.tubitak.gov.tr/rss.xml", language: "tr", type: .article, defaultCategory: .general),
        .init(name: "Herkese Bilim Teknoloji", url: "https://www.herkesebilimteknoloji.com/feed", language: "tr", type: .news, defaultCategory: .general),
        .init(name: "Popular Science Türkiye", url: "https://popsci.com.tr/feed/", language: "tr", type: .article, defaultCategory: .general),
        // Haber
        .init(name: "ScienceDaily", url: "https://www.sciencedaily.com/rss/all.xml", language: "en", type: .news, defaultCategory: .general),
        .init(name: "Phys.org", url: "https://phys.org/rss-feed/", language: "en", type: .news, defaultCategory: .general),
        .init(name: "Science News", url: "https://www.sciencenews.org/feed", language: "en", type: .news, defaultCategory: .general),
        .init(name: "Science", url: "https://www.science.org/rss/news_current.xml", language: "en", type: .news, defaultCategory: .general),
        .init(name: "New Scientist", url: "https://www.newscientist.com/feed/home/", language: "en", type: .news, defaultCategory: .general),
        .init(name: "Live Science", url: "https://www.livescience.com/feeds.xml", language: "en", type: .news, defaultCategory: .general),
        .init(name: "ScienceAlert", url: "https://www.sciencealert.com/feed", language: "en", type: .news, defaultCategory: .general),
        .init(name: "Ars Technica", url: "https://feeds.arstechnica.com/arstechnica/science", language: "en", type: .news, defaultCategory: .general),
        .init(name: "MIT Technology Review", url: "https://www.technologyreview.com/feed/", language: "en", type: .news, defaultCategory: .technology),
        // Uzay ve fizik
        .init(name: "NASA", url: "https://www.nasa.gov/news-release/feed/", language: "en", type: .news, defaultCategory: .space),
        .init(name: "ESA", url: "https://www.esa.int/rssfeed/TopNews", language: "en", type: .news, defaultCategory: .space),
        .init(name: "Space.com", url: "https://www.space.com/feeds.xml", language: "en", type: .news, defaultCategory: .space),
        .init(name: "Universe Today", url: "https://www.universetoday.com/rss.xml", language: "en", type: .news, defaultCategory: .space),
        .init(name: "Sky & Telescope", url: "https://skyandtelescope.org/feed/", language: "en", type: .news, defaultCategory: .space),
        .init(name: "Astrobites", url: "https://astrobites.org/feed/", language: "en", type: .article, defaultCategory: .space),
        .init(name: "Physics World", url: "https://physicsworld.com/feed/", language: "en", type: .news, defaultCategory: .physics),
        // Dergi ve uzun yazı
        .init(name: "Quanta Magazine", url: "https://api.quantamagazine.org/feed/", language: "en", type: .article, defaultCategory: .general),
        .init(name: "Scientific American", url: "https://www.scientificamerican.com/platform/syndication/rss/", language: "en", type: .article, defaultCategory: .general),
        .init(name: "The Conversation", url: "https://theconversation.com/us/technology/articles.atom", language: "en", type: .article, defaultCategory: .general),
        .init(name: "Smithsonian", url: "https://www.smithsonianmag.com/rss/science-nature/", language: "en", type: .article, defaultCategory: .general),
        .init(name: "Knowable Magazine", url: "https://knowablemagazine.org/rss", language: "en", type: .article, defaultCategory: .general),
        .init(name: "Nautilus", url: "https://nautil.us/feed/", language: "en", type: .article, defaultCategory: .general),
        // Bilimsel yayın
        .init(name: "Nature", url: "https://www.nature.com/nature.rss", language: "en", type: .paper, defaultCategory: .general),
        .init(name: "arXiv", url: arxivURL, language: "en", type: .paper, defaultCategory: .general,
              categoryFromSource: true, fallbackURL: ArxivFields.apiURL([])),
        .init(name: "bioRxiv", url: "https://connect.biorxiv.org/biorxiv_xml.php?subject=all", language: "en", type: .paper, defaultCategory: .biology),
        .init(name: "medRxiv", url: "https://connect.medrxiv.org/medrxiv_xml.php?subject=all", language: "en", type: .paper, defaultCategory: .health)
    ]

    static let languageLabels: [(String, String)] = [("tr", "Türkçe"), ("en", "İngilizce")]

    private static let turkishLetters = try! NSRegularExpression(pattern: "[çğıöşüÇĞİÖŞÜ]")

    /// Türkçe harf varsa "tr", yoksa "en".
    static func detectLanguage(_ text: String) -> String {
        turkishLetters.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil ? "tr" : "en"
    }

    /// Göreli ("/sites/x.jpg"), protokolsüz ("//cdn…") ve düz HTTP görsel adreslerini https'e çevirir.
    static func absoluteURL(_ url: String?, base: String) -> String? {
        guard let text = url?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let absolute: String?
        if text.hasPrefix("http://") || text.hasPrefix("https://") {
            absolute = text
        } else if text.hasPrefix("//") {
            absolute = "https:" + text
        } else {
            let escaped = text.replacingOccurrences(of: " ", with: "%20")
            absolute = URL(string: base.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { URL(string: escaped, relativeTo: $0)?.absoluteURL.absoluteString }
        }
        guard let absolute else { return nil }
        // Kaynaklar görselleri https ile de sunuyor; düz HTTP (ATS) yüklenmez.
        if absolute.hasPrefix("https://") { return absolute }
        if absolute.hasPrefix("http://") { return "https://" + absolute.dropFirst("http://".count) }
        return nil
    }

    /// arXiv alan kodu (ör. "astro-ph.GA", "q-bio.NC") → akış konusu.
    static func arxivCategory(_ term: String?) -> RssCategory? {
        guard let t = term?.lowercased() else { return nil }
        if t.hasPrefix("astro-ph") || t.hasPrefix("gr-qc") { return .space }
        if t.hasPrefix("q-bio.nc") { return .brain }
        if t.hasPrefix("q-bio") { return .biology }
        if t.hasPrefix("cs.") || t.hasPrefix("eess") { return .technology }
        if t.hasPrefix("math") { return .mathematics }
        if ["quant-ph", "physics", "hep", "cond-mat", "nucl"].contains(where: { t.hasPrefix($0) }) { return .physics }
        return nil
    }

    /// "https://arxiv.org/abs/2611.35552v1" → "2611.35552"
    static func arxivId(_ url: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "arxiv\\.org/abs/([^?#]+?)(v\\d+)?$", options: [.caseInsensitive]),
              let match = regex.firstMatch(in: url, range: NSRange(url.startIndex..., in: url)),
              let range = Range(match.range(at: 1), in: url) else { return nil }
        return String(url[range])
    }

    /// Dergilerin düzeltme ve geri çekme duyuruları; akışta etiketle gösterilir.
    private static let retraction = try! NSRegularExpression(
        pattern: "^(retraction note|retraction:|retracted article|expression of concern|editorial expression of concern)",
        options: [.caseInsensitive])
    private static let correction = try! NSRegularExpression(
        pattern: "^(author correction|publisher correction|correction to|correction:|erratum|addendum)",
        options: [.caseInsensitive])

    /// "Geri çekme", "Düzeltme" ya da duyuru değilse nil.
    static func noticeLabel(_ title: String) -> String? {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let range = NSRange(t.startIndex..., in: t)
        if retraction.firstMatch(in: t, range: range) != nil { return "Geri çekme" }
        if correction.firstMatch(in: t, range: range) != nil { return "Düzeltme" }
        return nil
    }

    /// Özetin başındaki yayın künyesi ("Nature, Published online: …; doi:…") ve arXiv önekleri.
    private static let summaryPrefixes: [NSRegularExpression] = [
        "^[^,;]{1,80}, Published online: [^;]{1,40}; doi:\\S+\\s*",
        "^arXiv:\\S+\\s+Announce Type:\\s*\\S+\\s*(Abstract:)?\\s*",
        "^Abstract:?\\s*"
    ].map { try! NSRegularExpression(pattern: $0, options: [.caseInsensitive]) }

    static func cleanSummary(_ summary: String?) -> String? {
        guard var text = summary?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        for prefix in summaryPrefixes {
            text = prefix.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

/// Akış konuları; backend'deki FeedCategory ve Android'deki RssCategory ile aynı.
enum RssCategory: String, CaseIterable {
    case space = "SPACE", physics = "PHYSICS", biology = "BIOLOGY", health = "HEALTH", brain = "BRAIN"
    case earth = "EARTH", chemistry = "CHEMISTRY", technology = "TECHNOLOGY", mathematics = "MATHEMATICS"
    case general = "GENERAL"

    var label: String {
        switch self {
        case .space: "Uzay ve Astronomi"
        case .physics: "Fizik"
        case .biology: "Biyoloji ve Evrim"
        case .health: "Sağlık ve Tıp"
        case .brain: "Psikoloji ve Nörobilim"
        case .earth: "Yer Bilimleri ve İklim"
        case .chemistry: "Kimya"
        case .technology: "Teknoloji ve Yapay Zekâ"
        case .mathematics: "Matematik"
        case .general: "Genel Bilim"
        }
    }

    var keywords: [String] {
        switch self {
        case .space: [
            "uzay", "astronom", "gezegen", "galaksi", "gök ada", "gökada", "yıldız", "kara delik", "karadelik", "mars", "güneş sistemi",
            "teleskop", "nasa", "roket", "uydu", "kozmik", "evren", "astronot", "ay yüzeyi", "kuyruklu yıldız",
            "space", "planet", "galax", "black hole", "telescope", "rocket", "satellite", "cosmic", "cosmolog",
            "universe", "asteroid", "comet", "exoplanet", "moon", "lunar", "orbit", "stellar", "supernova",
            "nebula", "astronaut", "spacecraft", "jwst", "webb", "esa"]
        case .physics: [
            "fizik", "kuantum", "parçacık", "atom", "görelilik",
            "physics", "physicist", "quantum", "particle", "photon", "relativity", "laser", "superconduct", "neutrino",
            "electron", "magnet", "plasma", "fusion", "dark matter", "gravit", "higgs", "collider", "cern"]
        case .biology: [
            "biyoloji", "evrim", "genetik", "dna", "hücre", "hayvan", "bitki", "fosil", "ekoloji",
            "biolog", "evolution", "evolv", "genetic", "genom", "gene", "cell", "species", "animal", "plant",
            "fossil", "ecolog", "bacteri", "microb", "dinosaur", "protein", "enzyme", "embryo", "organoid",
            "stem cell", "insect", "bird", "fish", "mammal", "primate", "fungi", "fungus", "tree", "forest"]
        case .health: [
            "sağlık", "tıp", "hastalık", "kanser", "aşı", "virüs", "ilaç", "tedavi", "beslenme",
            "health", "medic", "disease", "cancer", "vaccine", "virus", "drug", "therapy", "patient", "clinical",
            "alzheimer", "diabetes", "infection", "obesity", "heart", "immun", "antibiot", "pandemic", "covid",
            "hospital", "surgery", "mortality", "tumor", "tumour"]
        case .brain: [
            "psikoloji", "beyin", "nöro", "zihin", "davranış", "bilinç",
            "psycholog", "brain", "neuro", "mind", "behavio", "conscious", "memory", "sleep", "cognit",
            "forebrain", "cortex", "mental", "emotion", "autism", "depression"]
        case .earth: [
            "iklim", "deprem", "volkan", "okyanus", "atmosfer", "jeoloji", "küresel ısınma", "çevre",
            "climate", "earthquake", "volcan", "ocean", "atmospher", "geolog", "warming", "environment", "glacier",
            "carbon", "weather", "fisher", "sustainab", "pollution", "drought", "flood", "wildfire", "sea level",
            "biodiversity", "emission"]
        case .chemistry: [
            "kimya", "molekül", "element", "reaksiyon",
            "chemistry", "chemist", "chemical", "molecul", "catalys", "reaction", "polymer", "compound", "crystal"]
        case .technology: [
            "teknoloji", "yapay zeka", "yapay zekâ", "robot", "bilgisayar", "yazılım", "algoritma",
            "technology", "artificial intelligence", "computer", "software", "algorithm",
            "machine learning", "battery", "semiconductor", "chip", "ai", "robot", "neural network",
            "language model", "llm", "quantum comput", "engineer", "drone", "solar panel"]
        case .mathematics: [
            "matematik", "teorem", "geometri",
            "mathemat", "theorem", "geometry", "equation", "topolog", "prime number", "proof", "conjecture",
            "statistic"]
        case .general: []
        }
    }

    private static let turkish = Locale(identifier: "tr_TR")
    private static var patternCache: [String: NSRegularExpression] = [:]
    private static let cacheLock = NSLock()

    /// Kelime başında eşleşir ("astronom" → "astronomy"); 3 harf ve kısası tam kelime olmalı ("ai" "air"de eşleşmez).
    private static func pattern(_ keyword: String) -> NSRegularExpression {
        cacheLock.lock(); defer { cacheLock.unlock() }
        if let cached = patternCache[keyword] { return cached }
        let end = keyword.count <= 3 ? "(?![\\p{L}\\p{N}])" : ""
        let regex = try! NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: keyword) + end)
        patternCache[keyword] = regex
        return regex
    }

    /// En çok anahtar kelimesi eşleşen konu; hiçbiri yoksa kaynağın varsayılanı.
    static func categorize(_ text: String, default fallback: RssCategory) -> RssCategory {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return fallback }
        let normalized = text.lowercased(with: turkish) + " \n " + text.lowercased()
        let range = NSRange(normalized.startIndex..., in: normalized)
        var best: RssCategory?
        var bestScore = 0
        for category in allCases {
            let score = Set(category.keywords).filter { pattern($0).firstMatch(in: normalized, range: range) != nil }.count
            if score > bestScore {
                best = category
                bestScore = score
            }
        }
        return best ?? fallback
    }
}

/// RSS 2.0 / RSS 1.0 (RDF) / Atom kaydı.
struct RssEntry {
    var title = ""
    var link = ""
    var summary: String?
    var imageURL: String?
    var published: Date?
    var videoId: String?
    var categories: [String] = []
    var authors: [String] = []
    /// content:encoded / Atom content (okuma sayfası için tam metin olabilir)
    var content: String?
    /// arXiv <arxiv:comment>: "Accepted for publication in …. 18 pages, 7 figures"
    var comment: String?
    /// arXiv RSS <arxiv:announce_type>: new, cross, replace, replace-cross
    var announceType: String?
}

/// Bağımlılıksız, hataya dayanıklı RSS/Atom ayrıştırıcı.
final class RssParser: NSObject, XMLParserDelegate {

    private var entries: [RssEntry] = []
    private var current: RssEntry?
    private var stack: [String] = []
    private var texts: [String] = []
    private var dateText: String?
    private var isAtom = false
    private var limit: Int?

    static func parse(_ data: Data, limit: Int? = nil) -> [RssEntry] {
        let delegate = RssParser()
        delegate.limit = limit
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.entries
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        let tag = name.lowercased()
        stack.append(tag)
        texts.append("")
        if tag == "feed" { isAtom = true }
        if tag == "item" || tag == "entry" {
            current = RssEntry()
            dateText = nil
            return
        }
        guard current != nil else { return }
        switch tag {
        case "link":
            // Atom: <link rel="alternate" href="…"/>
            if let href = attributes["href"] {
                let rel = attributes["rel"]
                if current!.link.isEmpty || rel == nil || rel == "alternate" { current!.link = href }
            }
        case "category":
            if let term = attributes["term"], !term.isEmpty { current!.categories.append(term) }
        case "media:thumbnail", "media:content", "enclosure":
            if let url = attributes["url"], current!.imageURL == nil {
                let type = attributes["type"]
                if type == nil || type!.hasPrefix("image") { current!.imageURL = url }
            }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if !texts.isEmpty { texts[texts.count - 1] += string }
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if !texts.isEmpty, let string = String(data: CDATABlock, encoding: .utf8) { texts[texts.count - 1] += string }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let tag = name.lowercased()
        let text = texts.popLast() ?? ""
        stack.removeLast()
        // İç içe etiketlerin metni üst etikete de eklenir (XHTML içerik gibi).
        if !texts.isEmpty { texts[texts.count - 1] += text }
        guard var entry = current else { return }
        let parent = stack.last
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)

        switch tag {
        case "item", "entry":
            current = nil
            entry.title = RssText.clean(entry.title)
            entry.link = entry.link.trimmingCharacters(in: .whitespacesAndNewlines)
            entry.published = RssDate.parse(dateText)
            if !entry.title.isEmpty, !entry.link.isEmpty {
                entries.append(entry)
                if let limit, entries.count >= limit { parser.abortParsing() }
            }
            return
        case "title" where parent == "item" || parent == "entry":
            if entry.title.isEmpty { entry.title = value }
        case "link" where parent == "item" || parent == "entry":
            if !value.isEmpty, entry.link.isEmpty { entry.link = value }
        case "description", "summary", "media:description":
            if entry.summary?.isEmpty ?? true { entry.summary = value }
            if entry.imageURL == nil { entry.imageURL = RssText.firstImage(value) }
        case "content:encoded", "content":
            if entry.content?.isEmpty ?? true { entry.content = value }
            if entry.imageURL == nil { entry.imageURL = RssText.firstImage(value) }
        case "pubdate", "published", "dc:date":
            dateText = value
        case "updated":
            if dateText == nil { dateText = value }
        case "yt:videoid":
            entry.videoId = value
        case "arxiv:comment":
            let comment = RssText.clean(value)
            if !comment.isEmpty { entry.comment = comment }
        case "arxiv:announce_type":
            if !value.isEmpty { entry.announceType = value.lowercased() }
        case "category":
            if !value.isEmpty { entry.categories.append(value) }
        case "author" where !isAtom:
            // RSS <author>: DergiPark'ta "A, B, C"; bazı kaynaklarda "e-posta (Ad Soyad)".
            entry.authors.append(contentsOf: RssParser.rssAuthors(value))
        case "name":
            let author = RssText.clean(value)
            if !author.isEmpty, author.count < 120 { entry.authors.append(author) }
        case "dc:creator":
            // arXiv RSS'te tüm yazarlar tek <dc:creator> içinde virgülle ayrılır.
            entry.authors.append(contentsOf: RssParser.rssAuthors(RssText.clean(value)))
        default:
            break
        }
        current = entry
    }
}

extension RssParser {
    static func rssAuthors(_ raw: String) -> [String] {
        let text = raw.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        if let regex = try? NSRegularExpression(pattern: "^\\S+@\\S+\\s*\\((.+)\\)$"),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let r = Range(match.range(at: 1), in: text) {
            return [text[r].trimmingCharacters(in: .whitespaces)]
        }
        return text.components(separatedBy: CharacterSet(charactersIn: ",;"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.contains("@") && $0.count < 120 }
    }
}

enum RssText {
    private static let tags = try! NSRegularExpression(pattern: "<[^>]+>")
    private static let img = try! NSRegularExpression(pattern: "<img[^>]+src=[\"']([^\"']+)[\"']", options: [.caseInsensitive])
    private static let numericEntity = try! NSRegularExpression(pattern: "&#(x?)([0-9a-fA-F]+);")
    private static let entities = [
        "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&apos;": "'", "&#39;": "'",
        "&nbsp;": " ", "&hellip;": "…", "&ndash;": "–", "&mdash;": "—", "&rsquo;": "’", "&lsquo;": "‘",
        "&rdquo;": "”", "&ldquo;": "“"
    ]

    /// HTML etiketlerini ve varlıklarını temizler, boşlukları sadeleştirir.
    static func clean(_ html: String) -> String {
        var text = tags.stringByReplacingMatches(in: html, range: NSRange(html.startIndex..., in: html), withTemplate: " ")
        for (entity, char) in entities { text = text.replacingOccurrences(of: entity, with: char) }
        let matches = numericEntity.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed()
        for match in matches {
            guard let whole = Range(match.range, in: text), let hexRange = Range(match.range(at: 1), in: text),
                  let numRange = Range(match.range(at: 2), in: text) else { continue }
            let radix = text[hexRange].isEmpty ? 10 : 16
            if let code = UInt32(text[numRange], radix: radix), let scalar = Unicode.Scalar(code) {
                text.replaceSubrange(whole, with: String(Character(scalar)))
            }
        }
        return text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static let blockEnds = try! NSRegularExpression(
        pattern: "(</p>|<br\\s*/?>|</h[1-6]>|</li>|</blockquote>|</div>)", options: [.caseInsensitive])

    /// HTML'i paragrafları koruyarak düz metne çevirir (okuma sayfası için).
    static func paragraphs(_ html: String) -> String {
        let marked = blockEnds.stringByReplacingMatches(in: html, range: NSRange(html.startIndex..., in: html), withTemplate: "\u{2029}")
        // Ham satır sonları (ör. arXiv özetlerindeki) paragraf değildir; yalnız blok etiketleri bölünür.
        return marked.components(separatedBy: "\u{2029}")
            .map { clean($0) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    static func firstImage(_ html: String) -> String? {
        guard let match = img.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              let range = Range(match.range(at: 1), in: html) else { return nil }
        return String(html[range])
    }

    static func truncate(_ text: String, max: Int = 300) -> String {
        guard text.count > max else { return text }
        let cut = String(text.prefix(max))
        let trimmed = cut.range(of: " ", options: .backwards).map { String(cut[..<$0.lowerBound]) } ?? cut
        return trimmed + "…"
    }
}

enum RssDate {
    private static let formats = [
        "EEE, dd MMM yyyy HH:mm:ss Z", "EEE, dd MMM yyyy HH:mm:ss zzz", "dd MMM yyyy HH:mm:ss Z",
        "EEE, d MMM yyyy HH:mm:ss Z", "yyyy-MM-dd"
    ]
    private static let formatters: [DateFormatter] = formats.map { format in
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = format
        return f
    }

    static func parse(_ value: String?) -> Date? {
        guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }
        for formatter in formatters { if let date = formatter.date(from: text) { return date } }
        return nil
    }
}

/// Kaynakları paralel indirir, 10 dakika önbellekte tutar; filtreleme ve sayfalama cihazda yapılır.
actor RssFeedRepository {

    static let shared = RssFeedRepository()

    private static let maxItemsPerSource = 20
    private static let cacheDuration: TimeInterval = 10 * 60
    static let userAgent = "Mozilla/5.0 (iPhone) GelecekBilimde-iOS (+https://www.gelecekbilimde.net)"

    private var cache: [FeedItem] = []
    private var cachedAt: Date?
    /// Kaynak listesi değişince (dergi, arXiv alanı) önbellek geçersizleşir.
    private var cacheKey = ""

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        // arXiv API yanıtı sık sık 15 saniyeyi aşıyor; tek istek için üst sınır.
        config.timeoutIntervalForResource = 40
        return URLSession(configuration: config)
    }()

    func items(forceRefresh: Bool = false) async throws -> [FeedItem] {
        let sources = RssSources.current()
        let key = sources.map(\.url).joined(separator: "\n")
        if !forceRefresh, key == cacheKey, let cachedAt, !cache.isEmpty, Date().timeIntervalSince(cachedAt) < Self.cacheDuration {
            return cache
        }
        let session = self.session
        let results: [[FeedItem]?] = await withTaskGroup(of: [FeedItem]?.self) { group in
            // Aynı anda en fazla 6 istek: zayıf bağlantıda hepsi birden zaman aşımına düşmesin.
            var iterator = sources.makeIterator()
            for _ in 0..<6 {
                guard let source = iterator.next() else { break }
                group.addTask { try? await Self.fetch(source, session: session) }
            }
            var all: [[FeedItem]?] = []
            for await result in group {
                all.append(result)
                if let source = iterator.next() {
                    group.addTask { try? await Self.fetch(source, session: session) }
                }
            }
            return all
        }
        guard results.contains(where: { $0 != nil }) else { throw URLError(.cannotConnectToHost) }
        var seen = Set<URL>()
        cache = results.compactMap { $0 }.flatMap { $0 }
            .filter { seen.insert($0.url).inserted }
            .sorted { $0.publishedAt > $1.publishedAt }
        cachedAt = Date()
        cacheKey = key
        return cache
    }

    func search(_ query: FeedQuery, page: Int, size: Int, forceRefresh: Bool) async throws -> FeedPage {
        let search = query.search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "tr_TR"))
        let filtered = try await items(forceRefresh: forceRefresh).filter { item in
            (query.forYou || query.type == nil || item.type == query.type)
                && (query.category == nil || item.category == query.category)
                && (query.language == nil || item.language == query.language)
                && !query.excludedSources.contains(item.sourceName ?? "")
                && (search.isEmpty
                    || item.title.lowercased(with: Locale(identifier: "tr_TR")).contains(search)
                    || (item.summary ?? "").lowercased(with: Locale(identifier: "tr_TR")).contains(search))
        }
        // Sana göre: ilgi modeline göre sıralanır (tür süzgeci yok sayılır).
        let list = query.forYou ? InterestModel.shared.rank(filtered) : filtered
        let totalPages = max(1, (list.count + size - 1) / size)
        let content = Array(list.dropFirst((page - 1) * size).prefix(size))
        return FeedPage(content: content, pageNumber: page, totalPageCount: totalPages)
    }

    static func filters() -> FeedFilters {
        FeedFilters(
            categories: RssCategory.allCases.map { .init(value: $0.rawValue, label: $0.label) },
            languages: RssSources.languageLabels.map { .init(value: $0.0, label: $0.1) },
            sources: RssSources.current().map { .init(id: $0.name, name: $0.name, language: $0.language, type: $0.type.rawValue) },
            eventCities: []
        )
    }

    static func fetch(_ source: RssSource, session: URLSession, maxEntries: Int = maxItemsPerSource) async throws -> [FeedItem] {
        if source.categoryFromSource {
            return try await fetchArxiv(source, session: session, limit: maxEntries == maxItemsPerSource ? maxArxivItems : maxEntries)
        }
        let primaryTimeout: TimeInterval = source.fallbackURL != nil ? 20 : 15
        do {
            let items = try await fetchURL(source.url, source: source, session: session, timeout: primaryTimeout, maxEntries: maxEntries)
            if !items.isEmpty || source.fallbackURL == nil { return items }
        } catch {
            guard source.fallbackURL != nil, !Task.isCancelled else { throw error }
        }
        guard let fallback = source.fallbackURL else { return [] }
        return try await fetchURL(fallback, source: source, session: session, timeout: 15, maxEntries: maxEntries)
    }

    private static let maxArxivItems = 40

    /// arXiv günlük akışı (Android 3.4.1 ile aynı): dolu yanıt cihaza kaydedilir; akış boşsa (hafta sonu) ya da
    /// istek düşerse aynı alan seçimine ait son liste gösterilir. O da yoksa arXiv API'si denenir.
    private static func fetchArxiv(_ source: RssSource, session: URLSession, limit: Int) async throws -> [FeedItem] {
        func items(_ data: Data) -> [FeedItem] {
            ArxivFields.pick(RssParser.parse(data, limit: ArxivFields.maxParse), max: limit).compactMap { toItem(source, $0) }
        }
        var failure: Error?
        do {
            let data = try await download(source.url, session: session, timeout: 30)
            let fresh = items(data)
            if !fresh.isEmpty {
                ArxivCache.save(url: source.url, data: data)
                return fresh
            }
        } catch {
            failure = error
        }
        if let data = ArxivCache.load(url: source.url) {
            let cached = items(data)
            if !cached.isEmpty { return cached }
        }
        if let api = source.fallbackURL, !Task.isCancelled {
            return try await fetchURL(api, source: source, session: session, timeout: 20, maxEntries: limit)
        }
        if let failure { throw failure }
        return []
    }

    private static func download(_ urlString: String, session: URLSession, timeout: TimeInterval) async throws -> Data {
        guard let url = URL(string: urlString) else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/rss+xml, application/atom+xml, application/xml, text/xml;q=0.9, */*;q=0.8",
                         forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private static func fetchURL(_ urlString: String, source: RssSource, session: URLSession,
                                 timeout: TimeInterval, maxEntries: Int) async throws -> [FeedItem] {
        let data = try await download(urlString, session: session, timeout: timeout)
        return RssParser.parse(data, limit: maxEntries)
            .compactMap { toItem(source, $0) }
    }

    private static func toItem(_ source: RssSource, _ entry: RssEntry) -> FeedItem? {
        guard let url = URL(string: entry.link) else { return nil }
        let summary = RssSources.cleanSummary((entry.summary ?? entry.content).map { RssText.truncate(RssText.clean($0)) })
        let body = RssSources.cleanSummary(((entry.content?.isEmpty == false ? entry.content : nil) ?? entry.summary)
            .map { RssText.truncate(RssText.paragraphs($0), max: 20_000) })
        let category = (source.categoryFromSource ? RssSources.arxivCategory(entry.categories.first) : nil)
            ?? RssCategory.categorize([entry.title, summary ?? "", entry.categories.joined(separator: " ")].joined(separator: " "),
                                      default: source.defaultCategory)
        let image = RssSources.absoluteURL(entry.imageURL, base: entry.link)
            ?? entry.videoId.map { "https://i.ytimg.com/vi/\($0)/hqdefault.jpg" }
        let language = source.language == RssSources.languageAuto
            ? RssSources.detectLanguage(entry.title + " " + (summary ?? "")) : source.language
        var seenTags = Set<String>()
        let tags = entry.categories.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0.count <= 40 && seenTags.insert($0).inserted }
            .prefix(source.categoryFromSource ? 5 : 3)
        return FeedItem(
            id: entry.link,
            type: source.type,
            title: entry.title,
            summary: summary,
            url: url,
            imageUrl: image.flatMap(URL.init(string:)),
            language: language,
            category: category.rawValue,
            categoryLabel: category.label,
            sourceName: source.name,
            publishedAt: entry.published ?? .distantPast,
            eventStartAt: nil,
            eventEndAt: nil,
            eventCity: nil,
            online: nil,
            author: authorLine(entry.authors),
            notice: RssSources.noticeLabel(entry.title),
            authors: entry.authors.isEmpty ? nil : Array(NSOrderedSet(array: entry.authors)).compactMap { $0 as? String }.joined(separator: ", "),
            content: body,
            paperInfo: source.categoryFromSource
                ? [RssSources.arxivId(entry.link), entry.categories.first].compactMap { $0 }.joined(separator: " · ")
                : nil,
            comment: entry.comment,
            tags: tags.isEmpty ? nil : Array(tags)
        )
    }

    /// "Ayşe Yılmaz", "A ve B", çok yazarlıysa "Mattolini vd."
    private static func authorLine(_ authors: [String]) -> String? {
        var seen = Set<String>()
        let names = authors.filter { seen.insert($0).inserted }
        switch names.count {
        case 0: return nil
        case 1: return names[0]
        case 2: return "\(names[0]) ve \(names[1])"
        default: return (names[0].split(separator: " ").last.map(String.init) ?? names[0]) + " vd."
        }
    }
}

/// Son başarılı arXiv RSS yanıtı. Günlük akış yalnızca duyuru günlerinde dolar (hafta sonları boş gelir);
/// akış boşsa ya da istek düşerse aynı alan seçimine ait son liste gösterilir. Önbellek klasöründe: yedeğe girmez.
enum ArxivCache {
    private static var directory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("arxiv", isDirectory: true)
    }
    private static var body: URL { directory.appendingPathComponent("arxiv-son.xml") }
    private static var key: URL { directory.appendingPathComponent("arxiv-son.url") }

    static func save(url: String, data: Data) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: body, options: .atomic)
        try? Data(url.utf8).write(to: key, options: .atomic)
    }

    /// Yalnızca aynı adres (aynı alan seçimi) için kaydedilmiş yanıt; yoksa nil.
    static func load(url: String) -> Data? {
        guard let saved = try? String(contentsOf: key, encoding: .utf8), saved == url else { return nil }
        return try? Data(contentsOf: body)
    }
}

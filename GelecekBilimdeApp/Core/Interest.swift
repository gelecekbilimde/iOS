//
//  Interest.swift
//  GelecekBilimdeApp
//
//  Kişisel akışın ilgi modeli ("Sana göre"), Zotero BibTeX/RIS içe aktarma ve RIS dışa aktarma.
//  Android'deki InterestEngine / InterestModel / BibParser / RisWriter ile aynı kurallar ve aynı JSON biçimi.
//  Tamamen cihazda çalışır; hesap ve sunucu yok.
//

import Foundation

/// Kelime, yazar ve konu ağırlıkları.
struct InterestEngine: Codable {
    var weights: [String: Float] = [:]
    /// Öğrenilen içerik sayısı ve bunlardan tepki verilenler
    var learned = 0
    var reacted = 0
    /// url → verilen tepki (+1 / -1); açılan içerikler (aynı içerik iki kez sayılmaz)
    var reactions: [String: Int] = [:]
    var seen: Set<String> = []

    static let reactionWeight: Float = 3
    static let openWeight: Float = 0.5
    static let downloadWeight: Float = 1.5
    static let libraryWeight: Float = 2
    private static let maxWeight: Float = 30
    private static let minReasonWeight: Float = 1

    var isEmpty: Bool { weights.isEmpty }

    enum CodingKeys: String, CodingKey { case weights, learned, reacted, reactions, seen }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weights = try c.decodeIfPresent([String: Float].self, forKey: .weights) ?? [:]
        learned = try c.decodeIfPresent(Int.self, forKey: .learned) ?? 0
        reacted = try c.decodeIfPresent(Int.self, forKey: .reacted) ?? 0
        reactions = try c.decodeIfPresent([String: Int].self, forKey: .reactions) ?? [:]
        seen = Set(try c.decodeIfPresent([String].self, forKey: .seen) ?? [])
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(weights, forKey: .weights)
        try c.encode(learned, forKey: .learned)
        try c.encode(reacted, forKey: .reacted)
        try c.encode(reactions, forKey: .reactions)
        try c.encode(Array(seen), forKey: .seen)
    }

    /// Bir içeriği `weight` kadar öğrenir (eksi değer "daha az böyle").
    mutating func learn(_ text: String, authors: [String] = [], category: String? = nil, weight: Float) {
        for term in Self.terms(text, authors: authors, category: category) {
            let updated = (weights[term] ?? 0) + weight
            weights[term] = updated == 0 ? nil : min(max(updated, -Self.maxWeight), Self.maxWeight)
        }
    }

    /// İçeriğin ilgi puanı: eşleşen terim ağırlıklarının toplamı, metin uzunluğuna göre dengelenir.
    func score(_ text: String, authors: [String] = [], category: String? = nil) -> Float {
        let terms = Self.terms(text, authors: authors, category: category)
        guard !terms.isEmpty, !weights.isEmpty else { return 0 }
        let sum = terms.reduce(Float(0)) { $0 + (weights[$1] ?? 0) }
        return sum / Float(terms.count).squareRoot()
    }

    /// Puanı en çok yükselten kelimeler (kartta "eşleşen: …" olarak gösterilir).
    func reasons(_ text: String, limit: Int = 2) -> [String] {
        var seenTokens = Set<String>()
        return Self.tokenize(text).filter { seenTokens.insert($0).inserted }
            .compactMap { token -> (String, Float)? in
                guard let weight = weights[token], weight >= Self.minReasonWeight else { return nil }
                return (token, weight)
            }
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map(\.0)
    }

    /// "Daha fazla / daha az böyle": önceki tepki geri alınır, yenisi uygulanır. `reaction` 0 ise tepki kaldırılır.
    mutating func react(id: String, reaction: Int, text: String, authors: [String], category: String?) {
        let previous = reactions[id] ?? 0
        guard previous != reaction else { return }
        if previous != 0 { learn(text, authors: authors, category: category, weight: -Float(previous) * Self.reactionWeight) }
        if reaction != 0 { learn(text, authors: authors, category: category, weight: Float(reaction) * Self.reactionWeight) }
        if previous == 0 && reaction != 0 {
            reacted += 1
            if seen.insert(id).inserted { learned += 1 }
        } else if previous != 0 && reaction == 0 {
            reacted = max(reacted - 1, 0)
        }
        reactions[id] = reaction == 0 ? nil : reaction
    }

    /// Açılan / indirilen içerik: zayıf olumlu işaret; aynı içerik bir kez sayılır.
    mutating func noteRead(id: String, text: String, authors: [String], category: String?, weight: Float = openWeight) {
        guard seen.insert(id).inserted else { return }
        learned += 1
        learn(text, authors: authors, category: category, weight: weight)
    }

    /// İçe aktarılan kitaplık (Zotero): okumayı seçtiğin yayınlar en güçlü işarettir.
    mutating func importLibrary(_ entries: [BibEntry]) -> Int {
        var count = 0
        for entry in entries {
            let id = "bib:" + entry.title.lowercased().trimmingCharacters(in: .whitespaces)
            guard !entry.title.trimmingCharacters(in: .whitespaces).isEmpty, seen.insert(id).inserted else { continue }
            learn([entry.title, entry.abstract, entry.keywords.joined(separator: " ")].joined(separator: " "),
                  authors: entry.authors, category: nil, weight: Self.libraryWeight)
            learned += 1
            count += 1
        }
        return count
    }

    // MARK: Terimler

    /// Anlam taşımayan sık kelimeler (İngilizce + Türkçe).
    private static let stopwords: Set<String> = [
        "the", "and", "for", "with", "from", "that", "this", "are", "was", "were", "has", "have", "had", "but", "not",
        "can", "may", "its", "their", "our", "into", "than", "then", "also", "these", "those", "which", "while",
        "using", "used", "use", "based", "between", "over", "under", "about", "such", "how", "why", "what", "when",
        "where", "who", "will", "new", "study", "studies", "paper", "results", "result", "show", "shows", "shown",
        "present", "find", "found", "via", "more", "most", "less", "one", "two", "three", "first", "all", "any",
        "both", "each", "been", "being", "does", "here", "there", "they", "them", "you", "your", "his", "her",
        "bir", "bu", "ve", "ile", "için", "icin", "gibi", "daha", "çok", "cok", "olan", "olarak", "ama", "veya",
        "her", "ise", "kadar", "sonra", "önce", "nasıl", "neden", "nedir", "hangi", "yeni", "göre", "üzerine",
        "üzerinde", "değil", "var", "yok", "mi", "mı", "mu", "mü", "de", "da", "ki", "ne", "en"
    ]

    /// Android ile aynı: Locale.ROOT küçük harf, harf/rakam dışında bölünür.
    static func tokenize(_ text: String) -> [String] {
        text.lowercased(with: Locale(identifier: "en_US_POSIX"))
            .split(whereSeparator: { !($0.isLetter || $0.isNumber) })
            .map(String.init)
            .filter { $0.count >= 3 && !stopwords.contains($0) && !$0.allSatisfy(\.isNumber) }
    }

    /// Kelimeler + "a:soyad" yazar terimleri + "c:KONU" terimi.
    static func terms(_ text: String, authors: [String], category: String?) -> [String] {
        var seenTerms = Set<String>()
        var terms = tokenize(text).filter { seenTerms.insert($0).inserted }
        for author in authors {
            if let s = surname(author), seenTerms.insert("a:" + s).inserted { terms.append("a:" + s) }
        }
        if let category, !category.isEmpty, category != "GENERAL", seenTerms.insert("c:" + category).inserted {
            terms.append("c:" + category)
        }
        return terms
    }

    /// "Aalia, I. U." ve "I. U. Aalia" → "aalia"
    static func surname(_ author: String) -> String? {
        let name = author.trimmingCharacters(in: .whitespaces)
        let surname = name.contains(",") ? String(name.prefix { $0 != "," })
            : String(name.split(separator: " ").last ?? Substring(name))
        let result = surname.trimmingCharacters(in: .whitespaces).lowercased(with: Locale(identifier: "en_US_POSIX"))
        return result.count >= 2 ? result : nil
    }
}

/// Zotero'dan dışa aktarılan bir kaynakça kaydı.
struct BibEntry: Equatable {
    var title: String
    var abstract = ""
    var keywords: [String] = []
    var authors: [String] = []
}

/// Zotero'nun BibTeX (.bib) ve RIS (.ris) dışa aktarımlarını okur.
enum BibParser {

    static func parse(_ text: String) -> [BibEntry] {
        let trimmed = String(text.drop { "\u{FEFF} \n\r\t".contains($0) })
        let head = String(trimmed.prefix(2000))
        let isRis = head.range(of: "(?m)^TY\\s{1,2}-\\s", options: .regularExpression) != nil
        return isRis && !trimmed.hasPrefix("@") ? parseRis(trimmed) : parseBibTex(trimmed)
    }

    private static let risLine = try! NSRegularExpression(pattern: "^([A-Z][A-Z0-9])\\s{1,2}-\\s?(.*)$")

    static func parseRis(_ text: String) -> [BibEntry] {
        var entries: [BibEntry] = []
        var current = BibEntry(title: "")
        func flush() {
            if !current.title.trimmingCharacters(in: .whitespaces).isEmpty {
                current.title = current.title.trimmingCharacters(in: .whitespaces)
                current.abstract = current.abstract.trimmingCharacters(in: .whitespaces)
                entries.append(current)
            }
            current = BibEntry(title: "")
        }
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
            guard let m = risLine.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
                  let tagR = Range(m.range(at: 1), in: line), let valR = Range(m.range(at: 2), in: line) else { continue }
            let value = line[valR].trimmingCharacters(in: .whitespaces)
            switch line[tagR] {
            case "TY": flush()
            case "TI", "T1": if current.title.isEmpty { current.title = value }
            case "AB", "N2": if current.abstract.isEmpty { current.abstract = value }
            case "KW": if !value.isEmpty { current.keywords.append(value) }
            case "AU", "A1": if !value.isEmpty { current.authors.append(value) }
            case "ER": flush()
            default: break
            }
        }
        flush()
        return entries
    }

    static func parseBibTex(_ text: String) -> [BibEntry] {
        let chars = Array(text)
        var entries: [BibEntry] = []
        guard let regex = try? NSRegularExpression(pattern: "@(\\w+)\\s*\\{") else { return [] }
        let ns = text as NSString
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let kind = ns.substring(with: match.range(at: 1)).lowercased()
            if ["comment", "string", "preamble"].contains(kind) { continue }
            // NSRange (UTF-16) → karakter konumu
            let prefix = ns.substring(to: match.range.location + match.range.length)
            let open = prefix.count - 1
            guard let close = matchingBrace(chars, open) else { continue }
            let body = String(chars[(open + 1)..<close])
            let title = clean(field(body, "title"))
            guard !title.isEmpty else { continue }
            entries.append(BibEntry(
                title: title,
                abstract: clean(field(body, "abstract")),
                keywords: clean(field(body, "keywords")).components(separatedBy: CharacterSet(charactersIn: ",;"))
                    .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty },
                authors: clean(field(body, "author")).components(separatedBy: " and ")
                    .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            ))
        }
        return entries
    }

    /// `open` konumundaki "{" ile eşleşen "}" konumu.
    private static func matchingBrace(_ chars: [Character], _ open: Int) -> Int? {
        var depth = 0
        var index = open
        while index < chars.count {
            switch chars[index] {
            case "\\": index += 1
            case "{": depth += 1
            case "}":
                depth -= 1
                if depth == 0 { return index }
            default: break
            }
            index += 1
        }
        return nil
    }

    /// `name = {…}`, `name = "…"` ya da `name = değer,` alanının ham değeri.
    private static func field(_ body: String, _ name: String) -> String {
        guard let range = body.range(of: "(?i)(?:^|[,\\s])" + name + "\\s*=\\s*", options: .regularExpression) else { return "" }
        let chars = Array(body)
        var index = body.distance(from: body.startIndex, to: range.upperBound)
        guard index < chars.count else { return "" }
        switch chars[index] {
        case "{":
            return matchingBrace(chars, index).map { String(chars[(index + 1)..<$0]) } ?? ""
        case "\"":
            index += 1
            let start = index
            while index < chars.count && !(chars[index] == "\"" && chars[index - 1] != "\\") { index += 1 }
            return String(chars[start..<min(index, chars.count)])
        default:
            let rest = String(chars[index...])
            return String(rest.prefix { $0 != "," && $0 != "\n" })
        }
    }

    /// LaTeX süslerini atar: {Galaxy} → Galaxy, \textit{x} → x, \& → &
    private static func clean(_ value: String) -> String {
        value.replacingOccurrences(of: "\\\\[a-zA-Z]+\\s*", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\\\(.)", with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "{", with: "").replacingOccurrences(of: "}", with: "")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}

/// `InterestEngine`'i cihazda saklar ve akış öğelerine uygular.
final class InterestModel {

    static let shared = InterestModel()

    private let fileURL: URL
    private let lock = NSLock()
    private var engine: InterestEngine

    init(fileURL: URL? = nil) {
        let directory = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                     appropriateFor: nil, create: true)) ?? FileManager.default.temporaryDirectory
        self.fileURL = fileURL ?? directory.appendingPathComponent("interest_model.json")
        engine = (try? Data(contentsOf: self.fileURL)).flatMap { try? JSONDecoder().decode(InterestEngine.self, from: $0) }
            ?? InterestEngine()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(engine) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock(); defer { lock.unlock() }
        return body()
    }

    var isEmpty: Bool { locked { engine.isEmpty } }
    var learned: Int { locked { engine.learned } }
    var reacted: Int { locked { engine.reacted } }

    private func text(_ item: FeedItem) -> String { [item.title, item.summary].compactMap { $0 }.joined(separator: " ") }
    private func authors(_ item: FeedItem) -> [String] { item.authors?.components(separatedBy: ", ") ?? [] }
    private func key(_ item: FeedItem) -> String { item.url.absoluteString }

    func reaction(for item: FeedItem) -> Int { locked { engine.reactions[key(item)] ?? 0 } }

    func react(_ item: FeedItem, reaction: Int) {
        locked {
            engine.react(id: key(item), reaction: reaction, text: text(item), authors: authors(item), category: item.category)
            save()
        }
    }

    func noteOpened(_ item: FeedItem) {
        locked {
            engine.noteRead(id: key(item), text: text(item), authors: authors(item), category: item.category)
            save()
        }
    }

    /// Açılırken sayılmış olabilir; indirme ek, daha güçlü bir işarettir.
    func noteDownloaded(_ item: FeedItem) {
        locked {
            engine.learn(text(item), authors: authors(item), category: item.category, weight: InterestEngine.downloadWeight)
            save()
        }
    }

    /// "Sonra oku"ya kaydetmek, indirmek kadar güçlü bir işaret (Android ile aynı ağırlık).
    func noteSaved(_ item: FeedItem) {
        locked {
            engine.learn(text(item), authors: authors(item), category: item.category, weight: InterestEngine.downloadWeight)
            save()
        }
    }

    func importLibrary(_ text: String) -> Int {
        locked {
            let count = engine.importLibrary(BibParser.parse(text))
            if count > 0 { save() }
            return count
        }
    }

    /// Yedek için modelin JSON'u (model boşsa nil). Android'deki yedekle aynı biçim.
    func exportJSON() -> Any? {
        locked {
            guard !(engine.isEmpty && engine.learned == 0), let data = try? JSONEncoder().encode(engine) else { return nil }
            return try? JSONSerialization.jsonObject(with: data)
        }
    }

    @discardableResult
    func importJSON(_ object: Any) -> Bool {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object),
              let restored = try? JSONDecoder().decode(InterestEngine.self, from: data) else { return false }
        locked {
            engine = restored
            save()
        }
        return true
    }

    func reset() {
        locked {
            engine = InterestEngine()
            save()
        }
    }

    /// Sana göre sıralama: ilgi puanı yüksek ve yeni olanlar önce. "Daha az böyle" denenlere benzeyenler
    /// (eksi puan) ve olumsuz tepki verilmiş içerikler listeye girmez. Her öğeye "eşleşen: …" gerekçesi eklenir.
    func rank(_ items: [FeedItem], now: Date = Date()) -> [FeedItem] {
        let engine = locked { self.engine }
        return items.compactMap { item -> (FeedItem, Float)? in
            if (engine.reactions[key(item)] ?? 0) < 0 { return nil }
            let score = engine.score(text(item), authors: authors(item), category: item.category)
            guard score > 0 else { return nil }
            let ageDays = item.publishedAt == .distantPast ? 7 : max(now.timeIntervalSince(item.publishedAt) / 86_400, 0)
            // Bir haftada yarıya inen tazelik çarpanı.
            let ranked = score * Float(pow(0.5, ageDays / 7))
            var copy = item
            let reasons = engine.reasons(text(item))
            copy.reason = reasons.isEmpty ? nil : reasons.joined(separator: ", ")
            return (copy, ranked)
        }
        .sorted { $0.1 > $1.1 }
        .map(\.0)
    }
}

/// Akış öğelerini Zotero'nun içe aktardığı RIS biçiminde yazar.
enum RisWriter {

    static func write(_ items: [FeedItem]) -> String { items.map(entry).joined(separator: "\n") }

    private static func entry(_ item: FeedItem) -> String {
        var lines: [String] = []
        func add(_ tag: String, _ value: String?) {
            guard let text = value?.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces), !text.isEmpty else { return }
            lines.append("\(tag)  - \(text)")
        }
        let type: String
        switch item.type {
        case .paper: type = item.paperInfo != nil ? "UNPB" : "JOUR"
        case .news: type = "NEWS"
        case .video: type = "VIDEO"
        default: type = "ELEC"
        }
        add("TY", type)
        add("TI", item.title)
        (item.authors ?? item.author)?.components(separatedBy: ", ").forEach { add("AU", $0) }
        add("AB", item.content ?? item.summary)
        add("T2", item.sourceName)
        if item.publishedAt != .distantPast {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(identifier: "UTC")
            f.dateFormat = "yyyy/MM/dd"
            add("DA", f.string(from: item.publishedAt))
            f.dateFormat = "yyyy"
            add("PY", f.string(from: item.publishedAt))
        }
        item.tags?.forEach { add("KW", $0) }
        if let info = item.paperInfo { add("M1", "arXiv:" + info) }
        add("N1", item.comment)
        add("UR", item.url.absoluteString)
        lines.append("ER  - ")
        return lines.joined(separator: "\n") + "\n"
    }

    /// Paylaşılabilir geçici .ris dosyası (Zotero'ya "Paylaş" ile gönderilir).
    static func file(_ items: [FeedItem], name: String = "gelecekbilimde") -> URL? {
        let safe = name.replacingOccurrences(of: "[^A-Za-z0-9_-]+", with: "-", options: .regularExpression).prefix(60)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe).ris")
        do {
            try write(items).data(using: .utf8)?.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

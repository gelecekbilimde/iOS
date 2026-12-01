//
//  PodcastFeed.swift
//  GelecekBilimdeApp
//
//  Gelecek Bilimde podcast akışı (Spotify for Creators / anchor.fm RSS).
//

import Foundation

struct PodcastEpisode: Identifiable, Hashable {
    let id: String
    let title: String
    let audioURL: URL
    let publishedAt: Date?
    let durationSeconds: Int?
    let imageURL: URL?
    /// Bölüm notları (HTML).
    let notesHTML: String
    let episodeNumber: Int?
    /// Akış sunucusunun istediği başlıklar (AltStore'daki YouTube ses kipi); podcast'te boş.
    var httpHeaders: [String: String]? = nil
}

struct PodcastFeed {
    let title: String
    let author: String?
    let description: String
    let imageURL: URL?
    let episodes: [PodcastEpisode]
}

enum PodcastRepository {
    private static var cache: PodcastFeed?

    static func feed(forceRefresh: Bool = false) async throws -> PodcastFeed {
        if !forceRefresh, let cache { return cache }
        var request = URLRequest(url: Links.podcastFeed)
        request.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        let feed = PodcastFeedParser(data: data).parse()
        cache = feed
        return feed
    }
}

/// RSS ayrıştırıcı: kanal bilgisi ve bölümler (itunes: alanlarıyla).
final class PodcastFeedParser: NSObject, XMLParserDelegate {
    private let parser: XMLParser
    private var stack: [String] = []
    private var text = ""

    private var channelTitle = ""
    private var channelAuthor: String?
    private var channelDescription = ""
    private var channelImage: URL?

    private var inItem = false
    private var title = "", guid = "", notes = ""
    private var audio: URL?
    private var date: Date?
    private var duration: Int?
    private var image: URL?
    private var number: Int?
    private var episodes: [PodcastEpisode] = []

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
        return f
    }()

    init(data: Data) {
        parser = XMLParser(data: data)
        super.init()
        parser.delegate = self
    }

    func parse() -> PodcastFeed {
        parser.parse()
        let fallbackImage = channelImage
        return PodcastFeed(
            title: channelTitle,
            author: channelAuthor,
            description: channelDescription,
            imageURL: channelImage,
            episodes: episodes.map { ep in
                ep.imageURL == nil ? PodcastEpisode(id: ep.id, title: ep.title, audioURL: ep.audioURL,
                                                    publishedAt: ep.publishedAt, durationSeconds: ep.durationSeconds,
                                                    imageURL: fallbackImage, notesHTML: ep.notesHTML,
                                                    episodeNumber: ep.episodeNumber) : ep
            }
        )
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String] = [:]) {
        stack.append(name)
        text = ""
        switch name {
        case "item":
            inItem = true
            title = ""; guid = ""; notes = ""; audio = nil; date = nil; duration = nil; image = nil; number = nil
        case "enclosure" where inItem:
            audio = attributes["url"].flatMap(URL.init(string:))
        case "itunes:image":
            let url = attributes["href"].flatMap(URL.init(string:))
            if inItem { image = url } else if channelImage == nil { channelImage = url }
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(data: CDATABlock, encoding: .utf8) ?? ""
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName qName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // rss > channel > alan: derinlik 3
        let channelLevel = stack.count == 3
        if inItem {
            switch name {
            case "title": title = value
            case "guid": guid = value
            case "pubDate": date = Self.dateFormatter.date(from: value)
            case "itunes:duration": duration = Self.parseDuration(value)
            case "itunes:episode": number = Int(value)
            case "content:encoded": if !value.isEmpty { notes = value }
            case "description": if notes.isEmpty { notes = value }
            case "item":
                inItem = false
                if let audio, !title.isEmpty {
                    episodes.append(PodcastEpisode(id: guid.isEmpty ? audio.absoluteString : guid, title: title,
                                                   audioURL: audio, publishedAt: date, durationSeconds: duration,
                                                   imageURL: image, notesHTML: notes, episodeNumber: number))
                }
            default: break
            }
        } else if channelLevel {
            switch name {
            case "title" where channelTitle.isEmpty: channelTitle = value
            case "description" where channelDescription.isEmpty: channelDescription = value
            case "itunes:author" where channelAuthor == nil: channelAuthor = value
            default: break
            }
        }
        if name == "url", channelImage == nil, !inItem { channelImage = URL(string: value) }
        stack.removeLast()
        text = ""
    }

    /// "05:27:05", "27:05" ya da saniye.
    static func parseDuration(_ text: String) -> Int? {
        let parts = text.split(separator: ":").map { Int($0) }
        guard !parts.isEmpty, !parts.contains(where: { $0 == nil }) else { return nil }
        return parts.compactMap { $0 }.reduce(0) { $0 * 60 + $1 }
    }
}

enum PodcastFormat {
    static func duration(_ seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60
        return h > 0 ? "\(h) sa \(m) dk" : "\(max(m, 1)) dk"
    }

    static func clock(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds), h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    static let date: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMMM yyyy"
        return f
    }()

    static func meta(_ episode: PodcastEpisode) -> String {
        [episode.episodeNumber.map { "#\($0)" },
         episode.publishedAt.map { date.string(from: $0) },
         episode.durationSeconds.map(duration)].compactMap { $0 }.joined(separator: " · ")
    }

    /// HTML'i düz metne çevirir (liste özetleri ve sesli okuma için).
    static func plainText(_ html: String) -> String {
        var s = html.replacingOccurrences(of: "<br\\s*/?>|</p>|</li>|</h[1-6]>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities = ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&#039;": "'",
                        "&nbsp;": " ", "&#8217;": "’", "&#8216;": "‘", "&#8220;": "“", "&#8221;": "”", "&#8230;": "…"]
        for (k, v) in entities { s = s.replacingOccurrences(of: k, with: v) }
        return s.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\n\\s*\\n+", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

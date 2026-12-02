//
//  PaperStore.swift
//  GelecekBilimdeApp
//
//  Açık erişimli bilimsel yayınların (arXiv, bioRxiv, medRxiv) PDF'lerini cihaza indirir.
//  Bir kez indirilen yayın çevrim dışı da açılır; Akış'taki "İndirilenler" bunları listeler.
//

import Foundation
import CryptoKit
import PDFKit
import SwiftUI

enum PaperStore {

    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("papers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func key(_ url: URL) -> String {
        SHA256.hash(data: Data(url.absoluteString.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    static func pdfFile(for item: FeedItem) -> URL { directory.appendingPathComponent(key(item.url) + ".pdf") }
    private static func metaFile(for item: FeedItem) -> URL { directory.appendingPathComponent(key(item.url) + ".json") }

    static func isDownloaded(_ item: FeedItem) -> Bool {
        FileManager.default.fileExists(atPath: pdfFile(for: item).path)
    }

    /// Yayının açık erişimli PDF adresi; indirilemeyen kaynaklarda nil.
    static func pdfURL(for url: URL) -> URL? {
        let text = url.absoluteString
        if let match = firstMatch("^https?://(?:export\\.|www\\.)?arxiv\\.org/abs/([^?#]+)", in: text) {
            return URL(string: "https://arxiv.org/pdf/\(match[1])")
        }
        if let match = firstMatch("^https?://(?:www\\.|connect\\.)?(biorxiv|medrxiv)\\.org/(content/[^?#]+)", in: text) {
            var path = match[2]
            for suffix in ["/", ".full", ".abstract"] where path.hasSuffix(suffix) { path.removeLast(suffix.count) }
            return URL(string: "https://www.\(match[1].lowercased()).org/\(path).full.pdf")
        }
        return nil
    }

    private static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
    }

    /// PDF'i indirir (zaten varsa yeniden indirmez) ve dosyayı döner.
    static func download(_ item: FeedItem) async throws -> URL {
        let target = pdfFile(for: item)
        if isDownloaded(item) { return target }
        guard let url = pdfURL(for: item.url) else { throw URLError(.unsupportedURL) }
        var request = URLRequest(url: url, timeoutInterval: 90)
        request.setValue("application/pdf", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              data.prefix(5) == Data("%PDF-".utf8) else { throw URLError(.cannotDecodeContentData) }
        try data.write(to: target, options: .atomic)
        if let meta = try? JSONEncoder().encode(StoredFeedItem(item: item)) { try? meta.write(to: metaFile(for: item)) }
        return target
    }

    static func delete(_ item: FeedItem) {
        try? FileManager.default.removeItem(at: pdfFile(for: item))
        try? FileManager.default.removeItem(at: metaFile(for: item))
    }

    /// İndirilen yayınlar, en son indirilen önce.
    static func list() -> [FeedItem] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.filter { $0.pathExtension == "json" }
            .sorted { modified($0) > modified($1) }
            .compactMap { try? JSONDecoder().decode(StoredFeedItem.self, from: Data(contentsOf: $0)).item }
            .filter { isDownloaded($0) }
    }

    private static func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }
}

/// İndirilen PDF'i uygulamanın içinde gösterir (PDFKit).
struct PaperPDFView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}

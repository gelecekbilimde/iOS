//
//  ArticleReader.swift
//  GelecekBilimdeApp
//
//  Yazı okuyucusu: okuma ayarları, içindekiler, kaynakça ve sesli dinleme.
//

import AVFoundation
import SwiftUI
import WebKit

// MARK: - Okuma ayarları

struct ReaderSettings: Codable, Equatable {
    enum Font: String, Codable, CaseIterable, Identifiable {
        case system, serif, rounded
        var id: String { rawValue }
        var title: String {
            switch self {
            case .system: "Sistem"
            case .serif: "New York"
            case .rounded: "Yuvarlak"
            }
        }
        var css: String {
            switch self {
            case .system: "-apple-system, system-ui, sans-serif"
            case .serif: "ui-serif, 'New York', Georgia, serif"
            case .rounded: "ui-rounded, -apple-system, sans-serif"
            }
        }
    }

    enum Theme: String, Codable, CaseIterable, Identifiable {
        case auto, light, sepia, dark, black
        var id: String { rawValue }
        var title: String {
            switch self {
            case .auto: "Otomatik"
            case .light: "Açık"
            case .sepia: "Sepya"
            case .dark: "Koyu"
            case .black: "Siyah"
            }
        }
        /// (zemin, yazı, bağlantı)
        func colors(dark systemDark: Bool) -> (String, String, String) {
            switch self {
            case .auto: systemDark ? ("#000000", "#E5E5EA", "#7CCFEA") : ("#FFFFFF", "#1C1C1E", "#096882")
            case .light: ("#FFFFFF", "#1C1C1E", "#096882")
            case .sepia: ("#F4ECD8", "#5B4636", "#8A4B08")
            case .dark: ("#1C1C1E", "#E5E5EA", "#7CCFEA")
            case .black: ("#000000", "#D8D8D8", "#7CCFEA")
            }
        }
        var swatch: Color {
            switch self {
            case .auto: Color(.systemBackground)
            case .light: .white
            case .sepia: Color(red: 0.957, green: 0.925, blue: 0.847)
            case .dark: Color(red: 0.11, green: 0.11, blue: 0.118)
            case .black: .black
            }
        }
    }

    var textScale: Double = 100
    var font: Font = .system
    var lineHeight: Double = 1.6
    var theme: Theme = .auto
    var justify = false

    static let storageKey = "readerSettings"

    static func load() -> ReaderSettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let value = try? JSONDecoder().decode(ReaderSettings.self, from: data) else { return ReaderSettings() }
        return value
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
    }

    func css(systemDark: Bool) -> String {
        let (bg, text, link) = theme.colors(dark: systemDark)
        let px = 18 * textScale / 100
        return """
        :root{color-scheme:\(theme == .auto ? "light dark" : (theme == .light || theme == .sepia ? "light" : "dark"))}
        html,body{background:\(bg) !important;color:\(text) !important;}
        body,p,li,span,td,th,blockquote,figcaption,div,dd,dt{font-family:\(font.css) !important;font-size:\(px)px !important;line-height:\(lineHeight) !important;color:\(text) !important;}
        p,li{text-align:\(justify ? "justify" : "start") !important;hyphens:auto;-webkit-hyphens:auto;}
        h1,h2,h3,h4,h5,h6{font-family:\(font.css) !important;color:\(text) !important;line-height:1.25 !important;}
        h1{font-size:\(px * 1.6)px !important}h2{font-size:\(px * 1.35)px !important}h3{font-size:\(px * 1.18)px !important}
        a{color:\(link) !important;}
        .gb-meta{color:\(text) !important;opacity:.65;font-size:\(px * 0.82)px !important}
        """
    }
}

// MARK: - Sayfa denetleyicisi

struct TocEntry: Identifiable, Hashable {
    let id: String
    let level: Int
    let text: String
}

final class ArticleWebController: NSObject, ObservableObject, WKScriptMessageHandler, WKNavigationDelegate {
    @Published var toc: [TocEntry] = []
    @Published var loaded = false
    weak var webView: WKWebView?
    private var pendingSources: String?
    var openURL: ((URL) -> Void)?

    func scrollTo(_ id: String) {
        webView?.evaluateJavaScript("gbScrollTo(\(Self.quote(id)))")
    }

    func apply(_ settings: ReaderSettings, systemDark: Bool) {
        webView?.evaluateJavaScript("gbSetReaderCss(\(Self.quote(settings.css(systemDark: systemDark))))")
    }

    func appendSources(_ html: String) {
        if loaded { webView?.evaluateJavaScript("gbAppendSources(\(Self.quote(html)))") } else { pendingSources = html }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], body["type"] as? String == "toc",
              let items = body["items"] as? [[String: Any]] else { return }
        let entries = items.compactMap { item -> TocEntry? in
            guard let id = item["id"] as? String, let text = item["text"] as? String else { return nil }
            return TocEntry(id: id, level: item["level"] as? Int ?? 2, text: text)
        }
        DispatchQueue.main.async { self.toc = entries }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.async {
            self.loaded = true
            if let html = self.pendingSources {
                self.pendingSources = nil
                self.appendSources(html)
            }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = navigationAction.request.url
        if navigationAction.navigationType == .linkActivated, let url {
            // Sayfa içi (#) bağlantıları betik işler; dış bağlantılar Safari'de açılır.
            if url.fragment != nil, url.host == "gelecekbilimde.net", url.path.isEmpty || url.path == "/" {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.cancel)
            DispatchQueue.main.async { self.openURL?(url) }
            return
        }
        decisionHandler(.allow)
    }

    static func quote(_ s: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: [s])
        let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\"]"
        return String(json.dropFirst().dropLast())
    }
}

struct ArticleWebView: UIViewRepresentable {
    let html: String
    @ObservedObject var controller: ArticleWebController

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(controller, name: "gb")
        config.userContentController.addUserScript(
            WKUserScript(source: ArticleReaderScript.source, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        config.allowsInlineMediaPlayback = true
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = controller
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.contentInsetAdjustmentBehavior = .automatic
        controller.webView = web
        // Gerçek site adresiyle: görseller, göreli adresler ve sayfa içi bağlantılar çalışır.
        web.loadHTMLString(html, baseURL: URL(string: "https://gelecekbilimde.net/"))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: ()) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "gb")
    }
}

enum ArticleReaderScript {
    static let source = """
    (function(){
      function fixImages(){
        document.querySelectorAll('img').forEach(function(img){
          var lazy = img.getAttribute('data-src') || img.getAttribute('data-lazy-src');
          if (lazy && (!img.getAttribute('src') || img.getAttribute('src').indexOf('data:') === 0)) img.setAttribute('src', lazy);
          var set = img.getAttribute('data-srcset') || img.getAttribute('data-lazy-srcset');
          if (set) img.setAttribute('srcset', set);
          img.removeAttribute('loading');
        });
      }
      function hideSiteToc(){
        document.querySelectorAll('.wp-block-stackable-table-of-contents,.stk-block-table-of-contents,#ez-toc-container,.ez-toc-container,#toc_container')
          .forEach(function(b){ b.style.display = 'none'; });
      }
      function report(){
        var out = [];
        document.querySelectorAll('h2,h3,h4').forEach(function(h, i){
          if (h.offsetParent === null || h.closest('.gb-header')) return;
          var t = (h.textContent || '').replace(/\\s+/g, ' ').trim();
          if (!t) return;
          if (!h.id) h.id = 'gb-h-' + i;
          out.push({id: h.id, level: parseInt(h.tagName.substring(1), 10), text: t});
        });
        window.webkit.messageHandlers.gb.postMessage({type: 'toc', items: out});
      }
      window.gbScrollTo = function(id){
        var el = document.getElementById(id);
        if (el) el.scrollIntoView({behavior: 'smooth', block: 'start'});
      };
      window.gbSetReaderCss = function(css){
        var s = document.getElementById('gb-reader');
        if (s) s.textContent = css;
      };
      window.gbAppendSources = function(html){
        if (document.getElementById('gb-kaynakca')) return;
        var sec = document.createElement('section');
        sec.id = 'gb-kaynakca';
        sec.innerHTML = html;
        document.body.appendChild(sec);
        report();
      };
      document.addEventListener('click', function(e){
        var a = e.target.closest ? e.target.closest('a[href^="#"]') : null;
        if (!a) return;
        e.preventDefault();
        var id = decodeURIComponent(a.getAttribute('href').substring(1));
        if (id && id !== 'undefined') window.gbScrollTo(id);
      }, true);
      document.addEventListener('error', function(e){
        var t = e.target;
        if (t && t.tagName === 'IMG') {
          var fig = t.closest ? t.closest('figure') : null;
          if (fig && fig.querySelectorAll('img').length === 1) fig.style.display = 'none'; else t.style.display = 'none';
        }
      }, true);
      fixImages(); hideSiteToc(); report();
    })();
    """
}

// MARK: - Kaynakça

/// Sitenin teması (Jannah) kaynakları yazı gövdesinin dışında, #post-bottom-source alanında gösteriyor;
/// bu alan WordPress REST yanıtında yok, bu yüzden sitedeki sayfadan okunur.
enum ArticleSources {
    struct Source { let text: String; let url: URL? }

    static func load(postId: Int) async -> [Source] {
        guard let url = URL(string: "https://gelecekbilimde.net/?p=\(postId)"),
              let (data, _) = try? await URLSession.shared.data(from: url),
              let html = String(data: data, encoding: .utf8) else { return [] }
        return parse(html)
    }

    static func parse(_ html: String) -> [Source] {
        guard let start = html.range(of: "id=\"post-bottom-source\"") else { return [] }
        var block = String(html[start.upperBound...].prefix(30000))
        if let end = block.range(of: "</span>", range: (block.range(of: "tagcloud")?.upperBound ?? block.startIndex)..<block.endIndex) {
            block = String(block[..<end.lowerBound])
        }
        let regex = try? NSRegularExpression(pattern: "<a[^>]*href=\"([^\"]+)\"[^>]*>(.*?)</a>", options: [.dotMatchesLineSeparators])
        let ns = block as NSString
        return (regex?.matches(in: block, range: NSRange(location: 0, length: ns.length)) ?? []).compactMap { m in
            let href = ns.substring(with: m.range(at: 1))
            let text = PodcastFormat.plainText(ns.substring(with: m.range(at: 2)))
            return text.isEmpty ? nil : Source(text: text, url: URL(string: href))
        }
    }

    static func html(_ sources: [Source]) -> String {
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        let items = sources.map { s in
            if let url = s.url { return "<li><a href=\"\(esc(url.absoluteString))\">\(esc(s.text))</a></li>" }
            return "<li>\(esc(s.text))</li>"
        }.joined()
        return "<h2>Kaynakça</h2><ul style=\"list-style:none;padding-left:0\">\(items)</ul>"
    }
}

// MARK: - Sesli dinleme

/// Yazıyı cihazın Türkçe sesiyle okur (Apple'ın yerleşik sesleri; ek lisans gerekmez).
@MainActor
final class ArticleSpeaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = ArticleSpeaker()

    enum State { case idle, speaking, paused }
    @Published private(set) var state: State = .idle
    @Published private(set) var articleId: Int?

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func toggle(articleId: Int, title: String, html: String) {
        if self.articleId == articleId {
            switch state {
            case .speaking: synthesizer.pauseSpeaking(at: .word); state = .paused; return
            case .paused: synthesizer.continueSpeaking(); state = .speaking; return
            case .idle: break
            }
        }
        synthesizer.stopSpeaking(at: .immediate)
        AudioPlayer.shared.pause()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        self.articleId = articleId
        let voice = AVSpeechSynthesisVoice(language: "tr-TR")
        let text = title + ".\n\n" + PodcastFormat.plainText(html)
        for paragraph in text.components(separatedBy: "\n").map({ $0.trimmingCharacters(in: .whitespaces) }) where !paragraph.isEmpty {
            let utterance = AVSpeechUtterance(string: paragraph)
            utterance.voice = voice
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            utterance.postUtteranceDelay = 0.25
            synthesizer.speak(utterance)
        }
        state = .speaking
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        state = .idle
        articleId = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if !self.synthesizer.isSpeaking { self.state = .idle; self.articleId = nil }
        }
    }
}

// MARK: - Okuma ayarları sayfası

struct ReaderSettingsSheet: View {
    @Binding var settings: ReaderSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Yazı boyutu") {
                    HStack {
                        Image(systemName: "textformat.size.smaller")
                        Slider(value: $settings.textScale, in: 80...160, step: 10)
                        Image(systemName: "textformat.size.larger")
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Yazı boyutu")
                }
                Section("Yazı tipi") {
                    Picker("Yazı tipi", selection: $settings.font) {
                        ForEach(ReaderSettings.Font.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Satır aralığı") {
                    Slider(value: $settings.lineHeight, in: 1.3...2.1, step: 0.1)
                }
                Section("Tema") {
                    HStack(spacing: 14) {
                        ForEach(ReaderSettings.Theme.allCases) { theme in
                            Button {
                                settings.theme = theme
                            } label: {
                                VStack(spacing: 6) {
                                    Circle().fill(theme.swatch)
                                        .overlay(Circle().strokeBorder(settings.theme == theme ? Color.accentColor : .secondary.opacity(0.4),
                                                                       lineWidth: settings.theme == theme ? 3 : 1))
                                        .frame(width: 40, height: 40)
                                    Text(theme.title).font(.caption2)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(theme.title)
                            .accessibilityAddTraits(settings.theme == theme ? .isSelected : [])
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                Section {
                    Toggle("İki yana yasla", isOn: $settings.justify)
                    Button("Varsayılana dön") { settings = ReaderSettings() }
                }
            }
            .navigationTitle("Okuma ayarları")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Bitti") { dismiss() }.fontWeight(.semibold) } }
        }
        .presentationDetents([.medium, .large])
    }
}

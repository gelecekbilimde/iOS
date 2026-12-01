//
//  VideoDetailView.swift
//  GelecekBilimdeApp
//
//  Video sayfası: YouTube oynatıcısı (Resim İçinde Resim destekli) ve altında başlık ile
//  YouTube açıklaması ("Devamı" ile tamamı açılan kart).
//

import SwiftUI
import WebKit

struct VideoDetailView: View {
    let videoId: String
    let snippet: VideoListResponse.Snippet

    @State private var expanded = false
    @Environment(\.openURL) private var openURL
    #if ALTSTORE
    @State private var audioLoading = false
    @State private var audioError: String?
    #endif

    private var watchURL: URL { URL(string: "https://www.youtube.com/watch?v=\(videoId)")! }

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            if landscape {
                YouTubePlayerView(videoId: videoId)
                    .ignoresSafeArea()
                    .background(Color.black)
            } else {
                VStack(spacing: 0) {
                    YouTubePlayerView(videoId: videoId)
                        .frame(height: geo.size.width * 0.66)
                        .background(Color.black)
                    ScrollView { details }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        #if ALTSTORE
        .alert(audioError ?? "", isPresented: Binding(get: { audioError != nil }, set: { if !$0 { audioError = nil } })) {
            Button("Tamam", role: .cancel) {}
        }
        #endif
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                #if ALTSTORE
                // Ses kipi (yalnız AltStore derlemesi): video ekran kapalıyken de podcast oynatıcısında dinlenir.
                Button {
                    playAudio()
                } label: {
                    if audioLoading { ProgressView() } else { Image(systemName: "headphones") }
                }
                .disabled(audioLoading)
                .accessibilityLabel("Sesli dinle")
                .accessibilityIdentifier("video_audio_mode")
                #endif
                ShareLink(item: watchURL) { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("Paylaş")
                Button { openURL(watchURL) } label: { Image(systemName: "arrow.up.forward.app") }
                    .accessibilityLabel("YouTube'da aç")
            }
        }
    }

    #if ALTSTORE
    private func playAudio() {
        audioLoading = true
        Task {
            do {
                NotificationCenter.default.post(name: YouTubePlayerView.pauseNotification, object: nil)
                try await YouTubeAudio.play(videoId: videoId, title: snippet.title ?? "",
                                            channel: snippet.channelTitle ?? snippet.videoOwnerChannelTitle)
            } catch {
                audioError = error.localizedDescription
            }
            audioLoading = false
        }
    }
    #endif

    private var details: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(snippet.title ?? "")
                .font(.title2.bold())
                .textSelection(.enabled)
                .accessibilityIdentifier("video_title")

            let description = (snippet.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Açıklama").font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
                    let meta = [snippet.channelTitle ?? snippet.videoOwnerChannelTitle,
                                VideoDate.parse(snippet.publishedAt).map { PodcastFormat.date.string(from: $0) }]
                        .compactMap { $0 }.joined(separator: " · ")
                    if !meta.isEmpty {
                        Text(meta).font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                    }
                }
                if !description.isEmpty {
                    Text(Self.linkified(description))
                        .font(.subheadline)
                        .lineLimit(expanded ? nil : 4)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("video_description")
                    if description.count > 180 || description.filter({ $0 == "\n" }).count > 3 {
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { expanded.toggle() }
                        } label: {
                            Label(expanded ? "Daha az" : "Devamı", systemImage: expanded ? "chevron.up" : "chevron.down")
                                .labelStyle(TrailingIconLabelStyle())
                                .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("description_toggle")
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { expanded.toggle() } }
        }
        .padding(16)
    }

    /// Açıklamadaki adresleri tıklanabilir yapar.
    static func linkified(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return result }
        let ns = text as NSString
        for match in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            guard let url = match.url, let range = Range(match.range, in: text),
                  let lower = AttributedString.Index(range.lowerBound, within: result),
                  let upper = AttributedString.Index(range.upperBound, within: result) else { continue }
            result[lower..<upper].link = url
        }
        return result
    }
}

struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon
        }
    }
}

/// YouTube'un resmî gömülü oynatıcısı. Satır içinde oynar; Resim İçinde Resim desteklenir.
/// Uygulama arka plana geçince video duraklatılır (YouTube koşulları arka planda oynatmaya izin vermez);
/// Resim İçinde Resim açıksa video orada oynamaya devam eder (Android'deki gibi).
struct YouTubePlayerView: UIViewRepresentable {
    let videoId: String

    /// Oynatıcı çerçevesinin (youtube-nocookie) içinde çalışır: "gb-pause" mesajı gelince, video Resim İçinde
    /// Resim'de değilse duraklatır. Sayfa gizlenince (arka plan) de aynısını yapar.
    private static let pauseScript = """
    (function () {
      if (!/youtube(-nocookie)?\\.com$/.test(location.hostname)) return;
      function pauseUnlessPiP() {
        var v = document.querySelector('video');
        if (!v) return;
        var pip = document.pictureInPictureElement === v || v.webkitPresentationMode === 'picture-in-picture';
        if (!pip) v.pause();
      }
      window.addEventListener('message', function (e) { if (e.data === 'gb-pause') pauseUnlessPiP(); });
      document.addEventListener('visibilitychange', function () { if (document.hidden) pauseUnlessPiP(); });
    })();
    """

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.addUserScript(
            WKUserScript(source: Self.pauseScript, injectionTime: .atDocumentEnd, forMainFrameOnly: false))
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        let html = """
        <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>html,body{margin:0;height:100%;background:#000}iframe{position:absolute;inset:0;width:100%;height:100%;border:0}</style>
        </head><body>
        <iframe id="player" src="https://www.youtube-nocookie.com/embed/\(videoId)?playsinline=1&rel=0&modestbranding=1"
          allow="autoplay; encrypted-media; picture-in-picture; fullscreen" allowfullscreen></iframe>
        </body></html>
        """
        // YouTube gömülü oynatıcı bir kaynak (referer) istiyor; uygulamanın kimliğiyle yüklenir.
        web.loadHTMLString(html, baseURL: URL(string: "https://com.gelecekbilimde.ios"))
        context.coordinator.attach(web)
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class Coordinator {
        private weak var web: WKWebView?
        private var observers: [NSObjectProtocol] = []

        func attach(_ web: WKWebView) {
            self.web = web
            let center = NotificationCenter.default
            for name in [UIApplication.didEnterBackgroundNotification, YouTubePlayerView.pauseNotification] {
                observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    self?.pause()
                })
            }
        }

        func detach() {
            observers.forEach { NotificationCenter.default.removeObserver($0) }
            observers = []
        }

        func pause() {
            web?.evaluateJavaScript("var f=document.getElementById('player'); if (f) f.contentWindow.postMessage('gb-pause', '*');")
        }
    }

    /// Oynatıcıyı duraklatmak için (ör. AltStore'daki ses kipine geçerken).
    static let pauseNotification = Notification.Name("YouTubePlayerPause")
}

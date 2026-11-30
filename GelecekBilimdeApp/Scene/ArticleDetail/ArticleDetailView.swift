//
//  ArticleDetailView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import SwiftUI

@MainActor
final class ArticleDetailService: ObservableObject {

    let id: Int

    init(id: Int) {
        self.id = id
    }

    @Published var article: ArticleResult? = nil
    @Published var error: Error? = nil

    func retrieveContent() async {
        let request = ArticleDetailRequest(id: id)
        do {
            let data: ArticleResult? = try await BaseAPI.shared.execute(request: request.urlRequest())
            self.article = data
        } catch {
            self.error = error
        }
    }

    /// Yazının tamamı (kapak, başlık, yazar/tarih ve içerik) tek bir sayfada; okuma ayarları CSS olarak eklenir.
    func html(for article: ArticleResult, settings: ReaderSettings, systemDark: Bool) -> String {
        func esc(_ s: String) -> String {
            s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        let title = PodcastFormat.plainText(article.title ?? "")
        let meta = [article.authorInfo?.name, article.date.map { PodcastFormat.date.string(from: $0) }]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        let cover = article.coverUrl.map { "<img class=\"gb-cover\" src=\"\(esc($0.absoluteString))\" alt=\"\">" } ?? ""
        return """
        <!doctype html><html lang="tr"><head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
          body{margin:0;padding:0 20px 48px;-webkit-text-size-adjust:100%;word-wrap:break-word}
          img,figure,video,iframe{max-width:100% !important;height:auto !important;border-radius:14px}
          figure{margin:20px 0}
          figcaption{font-size:.85em !important;opacity:.7;text-align:center;margin-top:6px}
          .gb-cover{width:calc(100% + 40px);max-width:none !important;margin:0 -20px 16px;border-radius:0}
          .gb-header h1{margin:8px 0 6px}
          blockquote{border-left:4px solid currentColor;margin-left:0;padding-left:16px;opacity:.9}
          table{display:block;overflow-x:auto}
          #gb-kaynakca li{margin-bottom:.6em;word-break:break-word}
        </style>
        <style id="gb-reader">\(settings.css(systemDark: systemDark))</style>
        </head><body>
        <header class="gb-header">\(cover)<h1>\(esc(title))</h1><div class="gb-meta">\(esc(meta))</div></header>
        <article>\(article.content?.rendered ?? "")</article>
        </body></html>
        """
    }
}

struct ArticleDetailView: View {

    @StateObject var service: ArticleDetailService
    @StateObject private var web = ArticleWebController()
    @ObservedObject private var speaker = ArticleSpeaker.shared
    @State private var settings = ReaderSettings.load()
    @State private var showSettings = false
    @State private var html: String?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    init(id: Int) {
        self._service = .init(wrappedValue: .init(id: id))
    }

    var body: some View {
        Group {
            if let html {
                ArticleWebView(html: html, controller: web)
                    .ignoresSafeArea(edges: .bottom)
                    .accessibilityIdentifier("article_webview")
            } else if service.error != nil {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Yazı yüklenemedi.").foregroundStyle(.secondary)
                    Button("Yeniden dene") { Task { await service.retrieveContent() } }.buttonStyle(.borderedProminent)
                }
            } else {
                ProgressView()
            }
        }
        .background(Color(.systemBackground))
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(isPresented: $showSettings) { ReaderSettingsSheet(settings: $settings) }
        .onChange(of: settings) { value in
            value.save()
            web.apply(value, systemDark: colorScheme == .dark)
        }
        .onChange(of: colorScheme) { scheme in web.apply(settings, systemDark: scheme == .dark) }
        .task {
            web.openURL = { url in openURL(url) }
            if service.article == nil { await service.retrieveContent() }
            guard let article = service.article else { return }
            html = service.html(for: article, settings: settings, systemDark: colorScheme == .dark)
            let sources = await ArticleSources.load(postId: article.id)
            if !sources.isEmpty { web.appendSources(ArticleSources.html(sources)) }
        }
        .accessibilityIdentifier("article_detail_screen")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if !web.toc.isEmpty {
                Menu {
                    let minLevel = web.toc.map(\.level).min() ?? 2
                    ForEach(web.toc) { entry in
                        Button {
                            web.scrollTo(entry.id)
                        } label: {
                            Text(String(repeating: "   ", count: max(0, entry.level - minLevel)) + entry.text)
                        }
                    }
                } label: {
                    Image(systemName: "list.bullet.indent")
                }
                .accessibilityLabel("İçindekiler")
                .accessibilityIdentifier("toc_button")
            }
            if let article = service.article {
                Button {
                    speaker.toggle(articleId: article.id, title: PodcastFormat.plainText(article.title ?? ""),
                                   html: article.content?.rendered ?? "")
                } label: {
                    Image(systemName: speaker.articleId == article.id && speaker.state == .speaking ? "pause.circle" : "headphones")
                }
                .accessibilityLabel(speaker.articleId == article.id && speaker.state == .speaking ? "Duraklat" : "Sesli dinle")
            }
            Button { showSettings = true } label: { Image(systemName: "textformat.size") }
                .accessibilityLabel("Okuma ayarları")
            if let article = service.article, let link = URL(string: "https://gelecekbilimde.net/?p=\(article.id)") {
                ShareLink(item: link) { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("Paylaş")
            }
        }
    }
}

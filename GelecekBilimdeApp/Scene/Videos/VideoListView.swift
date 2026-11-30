//
//  VideoListView.swift
//  GelecekBilimdeApp
//
//  Created by Can Yoldas on 10/12/2023.
//

import SwiftUI

final class VideoListService: ObservableObject {

    @Published var items: [VideoListResponse.Item] = []
    @Published var failed = false

    @MainActor
    func fetchData() async {
        // API anahtarı varsa YouTube Data API (oynatma listesinin tamamı); yoksa ya da hata verirse
        // kanalın herkese açık akışı (anahtar gerekmez, son 15 video). Android de anahtarsız çalışıyor.
        if !Secrets.youtubeApi.isEmpty {
            do {
                let data: VideoListResponse = try await BaseAPI.shared.execute(request: try VideoListRequest().urlRequest())
                if let items = data.items, !items.isEmpty {
                    self.items = items
                    failed = false
                    return
                }
            } catch {}
        }
        do {
            self.items = try await YouTubeChannelFeed.fetch(channelId: Secrets.channelID)
            failed = items.isEmpty
        } catch {
            failed = items.isEmpty
        }
    }
}

/// YouTube kanalının herkese açık Atom akışı: https://www.youtube.com/feeds/videos.xml?channel_id=…
enum YouTubeChannelFeed {
    static func fetch(channelId: String) async throws -> [VideoListResponse.Item] {
        var components = URLComponents(string: "https://www.youtube.com/feeds/videos.xml")!
        components.queryItems = [URLQueryItem(name: "channel_id", value: channelId)]
        let (data, response) = try await URLSession.shared.data(from: components.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return Parser(data: data).parse()
    }

    private final class Parser: NSObject, XMLParserDelegate {
        private let data: Data
        private var items: [VideoListResponse.Item] = []
        private var inEntry = false
        private var text = ""
        private var videoId = "", title = "", published = "", description = "", author = "", thumbnail = ""

        init(data: Data) { self.data = data }

        func parse() -> [VideoListResponse.Item] {
            let parser = XMLParser(data: data)
            parser.delegate = self
            parser.parse()
            return items
        }

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String] = [:]) {
            text = ""
            if name == "entry" {
                inEntry = true
                videoId = ""; title = ""; published = ""; description = ""; author = ""; thumbnail = ""
            } else if inEntry && name == "media:thumbnail" {
                thumbnail = attributes["url"] ?? ""
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            guard inEntry else { return }
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            switch name {
            case "yt:videoId": videoId = value
            case "title": if title.isEmpty { title = value }
            case "published": published = value
            case "media:description": description = value
            case "name": author = value
            case "entry":
                inEntry = false
                guard !videoId.isEmpty else { return }
                let thumb = VideoListResponse.Default(
                    url: thumbnail.isEmpty ? "https://i.ytimg.com/vi/\(videoId)/hqdefault.jpg" : thumbnail,
                    width: 480, height: 360)
                let snippet = VideoListResponse.Snippet(
                    publishedAt: published, channelID: nil, title: title, description: description,
                    thumbnails: .init(thumbnailsDefault: thumb, medium: nil, high: thumb, standard: nil, maxres: nil),
                    channelTitle: author.isEmpty ? nil : author,
                    resourceID: .init(kind: "youtube#video", videoID: videoId),
                    videoOwnerChannelTitle: nil)
                items.append(.init(kind: nil, etag: nil, id: videoId, snippet: snippet))
            default: break
            }
            text = ""
        }
    }
}

struct VideoListView: View {

    @StateObject var service = VideoListService()

    var body: some View {
        StyledList {
            ForEach(service.items, id: \.id) { item in
                if let snippet = item.snippet, let videoId = snippet.resourceID?.videoID {
                    NavigationLink {
                        VideoDetailView(videoId: videoId, snippet: snippet)
                    } label: {
                        VideoCard(snippet: snippet)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("video_row")
                }
            }
            if service.failed {
                VStack(spacing: 12) {
                    Image(systemName: "play.slash").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Videolar yüklenemedi.").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 48)
            }
        }
        .navigationTitle("Videolar")
        .refreshable { await service.fetchData() }
        .task { if service.items.isEmpty { await service.fetchData() } }
    }
}

private struct VideoCard: View {
    let snippet: VideoListResponse.Snippet

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RemoteImage(url: (snippet.thumbnails?.maxres ?? snippet.thumbnails?.high)?.url.flatMap(URL.init(string:))) {
                    $0.scaledToFill()
                } placeholder: {
                    Color.secondary.opacity(0.15)
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                Image(systemName: "play.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .padding(18)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityHidden(true)

            Text(snippet.title ?? "")
                .font(.headline)
                .lineLimit(2)
            if let date = VideoDate.parse(snippet.publishedAt) {
                Text(PodcastFormat.date.string(from: date)).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

enum VideoDate {
    static func parse(_ value: String?) -> Date? {
        guard let value else { return nil }
        return ISO8601DateFormatter().date(from: value)
    }
}

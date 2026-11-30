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
        let request = VideoListRequest()
        do {
            let data: VideoListResponse = try await BaseAPI.shared.execute(request: try request.urlRequest())
            self.items = data.items ?? []
            failed = false
        } catch {
            failed = items.isEmpty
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
        .accessibilityIdentifier("videos_screen")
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

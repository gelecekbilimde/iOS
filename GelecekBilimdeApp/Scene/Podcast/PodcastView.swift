//
//  PodcastView.swift
//  GelecekBilimdeApp
//
//  Podcast sekmesi: podcast bilgisi (kapak, ad, yapımcı, açıklama) ve bölümler.
//

import SwiftUI

@MainActor
final class PodcastService: ObservableObject {
    @Published var feed: PodcastFeed?
    @Published var failed = false

    func load(force: Bool = false) async {
        do {
            feed = try await PodcastRepository.feed(forceRefresh: force)
            failed = false
        } catch {
            failed = feed == nil
        }
    }
}

struct PodcastView: View {
    @StateObject private var service = PodcastService()
    @ObservedObject private var player = AudioPlayer.shared
    @State private var showPlayer = false
    @State private var expanded = false

    var body: some View {
        Group {
            if let feed = service.feed {
                List {
                    Section {
                        header(feed)
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 16, trailing: 16))
                            .listRowSeparator(.hidden)
                    }
                    Section("Bölümler") {
                        ForEach(feed.episodes) { episode in
                            EpisodeRow(episode: episode,
                                       isCurrent: player.episode?.id == episode.id,
                                       isPlaying: player.episode?.id == episode.id && player.isPlaying) {
                                player.play(episode, podcastTitle: feed.title)
                            } onOpen: {
                                if player.episode?.id != episode.id { player.play(episode, podcastTitle: feed.title) }
                                showPlayer = true
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .refreshable { await service.load(force: true) }
            } else if service.failed {
                VStack(spacing: 16) {
                    Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Podcast bölümleri yüklenemedi.").foregroundStyle(.secondary)
                    Button("Yeniden dene") { Task { await service.load(force: true) } }
                        .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle("Podcast")
        .task { await service.load() }
        .sheet(isPresented: $showPlayer) { NowPlayingView() }
        .accessibilityIdentifier("podcast_screen")
    }

    @ViewBuilder
    private func header(_ feed: PodcastFeed) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 16) {
                RemoteImage(url: feed.imageURL) { $0.scaledToFill() } placeholder: {
                    Image(.gelecekBilimdeLogo).resizable().scaledToFit()
                }
                .frame(width: 104, height: 104)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(feed.title.isEmpty ? "Gelecek Bilimde" : feed.title)
                        .font(.title2.bold())
                        .accessibilityIdentifier("podcast_title")
                    Text(feed.author ?? "Gelecek Bilimde").font(.subheadline).foregroundStyle(.tint)
                    Text("\(feed.episodes.count) bölüm").font(.footnote).foregroundStyle(.secondary)
                }
            }
            let description = PodcastFormat.plainText(feed.description)
            if !description.isEmpty {
                Text(description)
                    .font(.subheadline)
                    .lineLimit(expanded ? nil : 3)
                if description.count > 140 {
                    Button(expanded ? "Daha az göster" : "Devamını göster") {
                        withAnimation { expanded.toggle() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderless)
                }
            }
        }
    }
}

private struct EpisodeRow: View {
    let episode: PodcastEpisode
    let isCurrent: Bool
    let isPlaying: Bool
    let onPlay: () -> Void
    let onOpen: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RemoteImage(url: episode.imageURL) { $0.scaledToFill() } placeholder: { Color.secondary.opacity(0.2) }
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(episode.title)
                    .font(.headline)
                    .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .lineLimit(2)
                Text(PodcastFormat.meta(episode)).font(.caption).foregroundStyle(.secondary)
                let summary = PodcastFormat.plainText(episode.notesHTML)
                if !summary.isEmpty {
                    Text(summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            Button(action: onPlay) {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 34))
                    .symbolRenderingMode(.hierarchical)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(isPlaying ? "Duraklat" : "Oynat")
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("episode_row")
        .accessibilityAddTraits(.isButton)
    }
}

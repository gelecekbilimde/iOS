//
//  NowPlayingView.swift
//  GelecekBilimdeApp
//
//  Tam oynatıcı: kapak, podcast adı, bölüm bilgileri, konum, kontroller, hız, uyku zamanlayıcısı
//  ve bölüm notları.
//

import SwiftUI

struct NowPlayingView: View {
    @ObservedObject private var player = AudioPlayer.shared
    @Environment(\.dismiss) private var dismiss
    @State private var scrubbing: Double?
    @State private var notes: AttributedString?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let episode = player.episode {
                    VStack(spacing: 20) {
                        RemoteImage(url: episode.imageURL) { $0.scaledToFill() } placeholder: {
                            Image(.gelecekBilimdeLogo).resizable().scaledToFit()
                        }
                        .frame(width: 260, height: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: .black.opacity(0.2), radius: 16, y: 8)
                        .scaleEffect(player.isPlaying ? 1 : 0.92)
                        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: player.isPlaying)
                        .accessibilityHidden(true)

                        VStack(spacing: 6) {
                            Text(player.podcastTitle).font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
                            Text(episode.title).font(.title3.bold()).multilineTextAlignment(.center)
                                .accessibilityIdentifier("player_title")
                            Text(PodcastFormat.meta(episode)).font(.footnote).foregroundStyle(.secondary)
                        }

                        progress
                        controls
                        options

                        notesSection(episode)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
                    .task(id: episode.id) { notes = Self.attributed(episode.notesHTML) }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onChange(of: player.episode == nil) { closed in if closed { dismiss() } }
    }

    private var progress: some View {
        let total = max(player.duration, 1)
        let current = scrubbing ?? player.position
        return VStack(spacing: 4) {
            Slider(value: Binding(get: { min(current, total) }, set: { scrubbing = $0 }),
                   in: 0...total) { editing in
                if !editing, let value = scrubbing {
                    player.seek(to: value)
                    scrubbing = nil
                }
            }
            HStack {
                Text(PodcastFormat.clock(current))
                Spacer()
                Text("-" + PodcastFormat.clock(max(0, player.duration - current)))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var controls: some View {
        HStack(spacing: 44) {
            Button { player.skip(-15) } label: {
                Image(systemName: "gobackward.15").font(.title)
            }
            .accessibilityLabel("15 saniye geri")
            Button { player.togglePlayPause() } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 72))
                    .symbolRenderingMode(.hierarchical)
            }
            .accessibilityLabel(player.isPlaying ? "Duraklat" : "Oynat")
            .accessibilityIdentifier("player_play_pause")
            Button { player.skip(30) } label: {
                Image(systemName: "goforward.30").font(.title)
            }
            .accessibilityLabel("30 saniye ileri")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }

    private var options: some View {
        HStack(spacing: 12) {
            Menu {
                Picker("Hız", selection: $player.rate) {
                    ForEach(AudioPlayer.rates, id: \.self) { rate in
                        Text(Self.rateLabel(rate)).tag(rate)
                    }
                }
            } label: {
                Label(Self.rateLabel(player.rate), systemImage: "gauge.with.dots.needle.67percent")
            }
            .accessibilityLabel("Oynatma hızı")

            Menu {
                if player.sleepAt != nil {
                    Button("Kapat", role: .destructive) { player.cancelSleepTimer() }
                }
                ForEach(AudioPlayer.sleepOptions, id: \.self) { minutes in
                    Button("\(minutes) dakika") { player.startSleepTimer(minutes: minutes) }
                }
            } label: {
                if let end = player.sleepAt {
                    Label { Text(end, style: .timer) } icon: { Image(systemName: "moon.zzz.fill") }
                } else {
                    Label("Uyku zamanlayıcısı", systemImage: "moon.zzz")
                }
            }
            .accessibilityIdentifier("sleep_timer")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    @ViewBuilder
    private func notesSection(_ episode: PodcastEpisode) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            Text("Bölüm notları").font(.headline)
                .accessibilityIdentifier("show_notes_title")
            if let notes, !notes.characters.isEmpty {
                Text(notes).font(.subheadline).textSelection(.enabled)
            } else {
                Text("Bu bölüm için not yok.").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func rateLabel(_ rate: Float) -> String {
        let s = rate == rate.rounded() ? String(Int(rate)) : String(format: "%.2f", rate)
            .replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
        return s.replacingOccurrences(of: ".", with: ",") + "×"
    }

    /// Bölüm notlarını (HTML) bağlantıları tıklanabilir metne çevirir.
    static func attributed(_ html: String) -> AttributedString? {
        guard !html.isEmpty else { return nil }
        let styled = "<span style=\"font-family:-apple-system;font-size:15px\">\(html)</span>"
        guard let data = styled.data(using: .utf8),
              let ns = try? NSMutableAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue],
                documentAttributes: nil) else {
            return AttributedString(PodcastFormat.plainText(html))
        }
        // Yazı rengini sisteme bırak (koyu temada okunur kalsın); bağlantılar korunur.
        ns.removeAttribute(.foregroundColor, range: NSRange(location: 0, length: ns.length))
        ns.removeAttribute(.font, range: NSRange(location: 0, length: ns.length))
        var result = (try? AttributedString(ns, including: \.uiKit)) ?? AttributedString(ns.string)
        while result.characters.last?.isNewline == true { result.characters.removeLast() }
        return result
    }
}

/// Sekmelerin altında, çalan bölümü gösteren küçük oynatıcı.
struct MiniPlayerBar: View {
    @ObservedObject private var player = AudioPlayer.shared
    @State private var showPlayer = false

    var body: some View {
        if let episode = player.episode {
            HStack(spacing: 12) {
                RemoteImage(url: episode.imageURL) { $0.scaledToFill() } placeholder: { Color.secondary.opacity(0.2) }
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
                Text(episode.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                Spacer(minLength: 0)
                Button { player.togglePlayPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.title3)
                }
                .accessibilityLabel(player.isPlaying ? "Duraklat" : "Oynat")
                Button { player.stop() } label: {
                    Image(systemName: "xmark").font(.body.weight(.semibold))
                }
                .accessibilityLabel("Kapat")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
            .contentShape(Rectangle())
            .onTapGesture { showPlayer = true }
            .sheet(isPresented: $showPlayer) { NowPlayingView() }
            .accessibilityIdentifier("mini_player")
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

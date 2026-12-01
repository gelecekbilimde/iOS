//
//  AudioPlayer.swift
//  GelecekBilimdeApp
//
//  Podcast oynatıcısı: arka planda çalar, kilit ekranından ve Denetim Merkezi'nden kontrol edilir.
//

import AVFoundation
import MediaPlayer
import SwiftUI

@MainActor
final class AudioPlayer: ObservableObject {
    static let shared = AudioPlayer()

    @Published private(set) var episode: PodcastEpisode?
    @Published private(set) var podcastTitle: String = "Gelecek Bilimde"
    @Published private(set) var isPlaying = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published var rate: Float = 1 {
        didSet { if isPlaying { player.rate = rate }; updateNowPlaying() }
    }
    /// Uyku zamanlayıcısının biteceği an (kapalıysa nil).
    @Published private(set) var sleepAt: Date?

    static let rates: [Float] = [0.75, 1, 1.25, 1.5, 1.75, 2]
    static let sleepOptions: [Int] = [5, 15, 30, 45, 60, 90]

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var sleepTask: Task<Void, Never>?
    private var artwork: MPMediaItemArtwork?

    private init() {
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
                                                      queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.position = time.seconds
                if let d = self.player.currentItem?.duration.seconds, d.isFinite, d > 0 { self.duration = d }
                self.isPlaying = self.player.timeControlStatus != .paused
            }
        }
        setupRemoteCommands()
    }

    func play(_ episode: PodcastEpisode, podcastTitle: String) {
        if self.episode?.id == episode.id {
            togglePlayPause()
            return
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        self.episode = episode
        self.podcastTitle = podcastTitle
        position = 0
        duration = Double(episode.durationSeconds ?? 0)
        let item: AVPlayerItem
        if let headers = episode.httpHeaders, !headers.isEmpty {
            item = AVPlayerItem(asset: AVURLAsset(url: episode.audioURL, options: ["AVURLAssetHTTPHeaderFieldsKey": headers]))
        } else {
            item = AVPlayerItem(url: episode.audioURL)
        }
        player.replaceCurrentItem(with: item)
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item,
                                                             queue: .main) { [weak self] _ in
            Task { @MainActor in self?.isPlaying = false }
        }
        player.playImmediately(atRate: rate)
        isPlaying = true
        artwork = nil
        updateNowPlaying()
        loadArtwork(episode.imageURL)
    }

    func togglePlayPause() {
        if player.timeControlStatus == .paused {
            player.playImmediately(atRate: rate)
            isPlaying = true
        } else {
            player.pause()
            isPlaying = false
        }
        updateNowPlaying()
    }

    func pause() {
        player.pause()
        isPlaying = false
        updateNowPlaying()
    }

    func seek(to seconds: Double) {
        player.seek(to: CMTime(seconds: max(0, seconds), preferredTimescale: 600))
        position = seconds
        updateNowPlaying()
    }

    func skip(_ delta: Double) { seek(to: position + delta) }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        episode = nil
        isPlaying = false
        cancelSleepTimer()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    // MARK: Uyku zamanlayıcısı

    func startSleepTimer(minutes: Int) {
        sleepTask?.cancel()
        let end = Date().addingTimeInterval(TimeInterval(minutes * 60))
        sleepAt = end
        sleepTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(minutes) * 60 * 1_000_000_000)
            guard !Task.isCancelled else { return }
            self?.pause()
            self?.sleepAt = nil
        }
    }

    func cancelSleepTimer() {
        sleepTask?.cancel()
        sleepTask = nil
        sleepAt = nil
    }

    // MARK: Kilit ekranı / Denetim Merkezi

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == false { self?.togglePlayPause() } }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip(-15) }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [30]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip(30) }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: event.positionTime) }
            return .success
        }
    }

    private func updateNowPlaying() {
        guard let episode else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: episode.title,
            MPMediaItemPropertyArtist: podcastTitle,
            MPMediaItemPropertyAlbumTitle: podcastTitle,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        if let artwork { info[MPMediaItemPropertyArtwork] = artwork }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func loadArtwork(_ url: URL?) {
        guard let url else { return }
        Task { [weak self] in
            guard let (data, _) = try? await URLSession.shared.data(from: url), let image = UIImage(data: data) else { return }
            self?.artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            self?.updateNowPlaying()
        }
    }
}

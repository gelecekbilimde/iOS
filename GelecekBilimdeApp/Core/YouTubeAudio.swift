//
//  YouTubeAudio.swift
//  GelecekBilimdeApp
//
//  YouTube ses kipi: videonun ses akışını bulup podcast oynatıcısında (ekran kapalıyken de) çalar.
//  App Store kuralları ve YouTube API koşulları arka planda oynatmaya izin vermediği için bu dosya yalnız
//  AltStore derlemesinde (ALTSTORE derleme koşulu) derlenir; App Store ikilisinde bu kod hiç yoktur.
//

#if ALTSTORE
import Foundation

enum YouTubeAudio {

    struct Stream {
        let url: URL
        let headers: [String: String]
        let durationSeconds: Int?
    }

    enum Failure: LocalizedError {
        case unavailable
        var errorDescription: String? { "Bu videonun sesi şu an açılamadı. Videoyu oynatıcıda izleyebilirsin." }
    }

    /// YouTube'un kendi uygulamalarının kullandığı istemciler; biri çalışmazsa sıradaki denenir.
    private struct Client {
        let name: String
        let id: String
        let version: String
        let userAgent: String
        let extra: [String: Any]
    }

    private static let clients: [Client] = [
        Client(name: "ANDROID_VR", id: "28", version: "1.62.27",
               userAgent: "com.google.android.apps.youtube.vr.oculus/1.62.27 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip",
               extra: ["deviceMake": "Oculus", "deviceModel": "Quest 3", "androidSdkVersion": 32, "osName": "Android", "osVersion": "12L"]),
        Client(name: "IOS", id: "5", version: "20.10.4",
               userAgent: "com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)",
               extra: ["deviceMake": "Apple", "deviceModel": "iPhone16,2", "osName": "iPhone", "osVersion": "18.3.2.22D82"])
    ]

    static func stream(videoId: String) async throws -> Stream {
        for client in clients {
            if let stream = try? await request(videoId: videoId, client: client) { return stream }
        }
        throw Failure.unavailable
    }

    private static func request(videoId: String, client: Client) async throws -> Stream? {
        var context: [String: Any] = ["clientName": client.name, "clientVersion": client.version, "hl": "tr", "gl": "TR"]
        context.merge(client.extra) { $1 }
        let body: [String: Any] = [
            "context": ["client": context],
            "videoId": videoId,
            "contentCheckOk": true,
            "racyCheckOk": true
        ]
        var request = URLRequest(url: URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false")!, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(client.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(client.id, forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(client.version, forHTTPHeaderField: "X-YouTube-Client-Version")

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              (json["playabilityStatus"] as? [String: Any])?["status"] as? String == "OK",
              let streaming = json["streamingData"] as? [String: Any] else { return nil }
        let duration = ((json["videoDetails"] as? [String: Any])?["lengthSeconds"] as? String).flatMap(Int.init)
        let headers = ["User-Agent": client.userAgent]

        // AVPlayer AAC (audio/mp4) çalar; Opus/WebM çalmaz. En yüksek bit hızlı AAC seçilir.
        let adaptive = streaming["adaptiveFormats"] as? [[String: Any]] ?? []
        let audio = adaptive
            .filter { ($0["mimeType"] as? String)?.hasPrefix("audio/mp4") == true && $0["url"] is String }
            .max { ($0["bitrate"] as? Int ?? 0) < ($1["bitrate"] as? Int ?? 0) }
        if let string = audio?["url"] as? String, let url = URL(string: string) {
            return Stream(url: url, headers: headers, durationSeconds: duration)
        }
        // iOS istemcisi HLS verir; AVPlayer doğrudan çalar.
        if let hls = streaming["hlsManifestUrl"] as? String, let url = URL(string: hls) {
            return Stream(url: url, headers: headers, durationSeconds: duration)
        }
        // Son çare: sesli ve görüntülü tek dosya (mp4); oynatıcı yalnızca sesini çalar.
        let muxed = (streaming["formats"] as? [[String: Any]] ?? [])
            .first { ($0["mimeType"] as? String)?.hasPrefix("video/mp4") == true && $0["url"] is String }
        if let string = muxed?["url"] as? String, let url = URL(string: string) {
            return Stream(url: url, headers: headers, durationSeconds: duration)
        }
        return nil
    }

    /// Videonun sesini podcast oynatıcısında (kilit ekranı ve arka planda da) çalar.
    @MainActor
    static func play(videoId: String, title: String, channel: String?) async throws {
        let stream = try await stream(videoId: videoId)
        let episode = PodcastEpisode(
            id: "youtube:" + videoId,
            title: title,
            audioURL: stream.url,
            publishedAt: nil,
            durationSeconds: stream.durationSeconds,
            imageURL: URL(string: "https://i.ytimg.com/vi/\(videoId)/hqdefault.jpg"),
            notesHTML: "",
            episodeNumber: nil,
            httpHeaders: stream.headers
        )
        AudioPlayer.shared.play(episode, podcastTitle: channel ?? "Gelecek Bilimde YouTube")
    }
}
#endif

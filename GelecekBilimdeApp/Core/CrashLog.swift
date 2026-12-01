//
//  CrashLog.swift
//  GelecekBilimdeApp
//
//  Gizlilik dostu hata günlüğü (Android'deki Ayarlar > Hata günlüğü). iOS'un kendi MetricKit'i çökme
//  tanılamasını bir sonraki açılışta uygulamaya verir; bunlar yalnızca cihazda saklanır, en fazla 5 kayıt.
//  Hiçbir şey kendiliğinden gönderilmez; kullanıcı görür ve isterse paylaşır. Kayıtta hata türü, sinyal,
//  uygulama / iOS sürümü, cihaz türü ve kod adresleri (çağrı yığını) bulunur; kişisel bilgi yoktur.
//

import Foundation
import MetricKit

final class CrashLog: NSObject, MXMetricManagerSubscriber {

    static let shared = CrashLog()

    static let separator = "\n\n----------\n\n"
    static let maxEntries = 5
    private static let maxStackCharacters = 6000

    private let fileURL: URL
    private let lock = NSLock()

    init(fileURL: URL? = nil) {
        let directory = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                     appropriateFor: nil, create: true)) ?? FileManager.default.temporaryDirectory
        self.fileURL = fileURL ?? directory.appendingPathComponent("hata-gunlugu.txt")
    }

    /// Uygulama açılırken bir kez çağrılır.
    func start() {
        MXMetricManager.shared.add(self)
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            for crash in payload.crashDiagnostics ?? [] {
                record(Self.entry(crash, time: payload.timeStampEnd))
            }
        }
    }

    // MARK: Kayıtlar

    func record(_ entry: String) {
        lock.lock(); defer { lock.unlock() }
        let existing = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
        try? Self.append(existing, entry).write(to: fileURL, atomically: true, encoding: .utf8)
    }

    func entries() -> [String] {
        lock.lock(); defer { lock.unlock() }
        return Self.entries((try? String(contentsOf: fileURL, encoding: .utf8)) ?? "")
    }

    func clear() {
        lock.lock(); defer { lock.unlock() }
        try? FileManager.default.removeItem(at: fileURL)
    }

    /// Yeni kaydı başa ekler, en fazla `max` kayıt tutar.
    static func append(_ existing: String, _ entry: String, max: Int = maxEntries) -> String {
        ([entry] + entries(existing)).prefix(max).joined(separator: separator)
    }

    static func entries(_ log: String) -> [String] {
        log.components(separatedBy: separator)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func entry(_ crash: MXCrashDiagnostic, time: Date) -> String {
        let meta = crash.metaData
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        var lines = [
            "Zaman: \(f.string(from: time))",
            "Uygulama: \(crash.applicationVersion) (\(meta.applicationBuildVersion))",
            "iOS: \(meta.osVersion)",
            "Cihaz: \(meta.deviceType)"
        ]
        if let type = crash.exceptionType { lines.append("İstisna türü: \(type)") }
        if let code = crash.exceptionCode { lines.append("İstisna kodu: \(code)") }
        if let signal = crash.signal { lines.append("Sinyal: \(signal)") }
        if let reason = crash.terminationReason { lines.append("Sonlanma nedeni: \(reason)") }
        let stack = String(decoding: crash.callStackTree.jsonRepresentation(), as: UTF8.self)
        lines.append("")
        lines.append(stack.count > maxStackCharacters ? String(stack.prefix(maxStackCharacters)) + "…" : stack)
        return lines.joined(separator: "\n")
    }
}

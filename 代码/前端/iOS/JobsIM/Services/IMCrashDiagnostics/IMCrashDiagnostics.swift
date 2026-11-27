//
//  IMCrashDiagnostics.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

#if DEBUG
import CryptoKit
import Foundation
import MetricKit

struct IMCrashReport: Codable, Identifiable {
    let id: String
    let date: Date
    let exactTime: Bool
    let reason: String
    let diagnosis: Data
}

@MainActor
final class IMCrashDiagnostics: NSObject, MXMetricManagerSubscriber {
    static let shared = IMCrashDiagnostics()
    static let reportsDidChange = Notification.Name("JobsIM.crashReportsDidChange")
    private let deletedKey = "JobsIM.discardedCrashDiagnosticIDs"
    private var started = false

    private var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DebugCrashDiagnostics", isDirectory: true)
    }

    func start() {
        guard !started else {
            return
        }
        started = true
        let manager = MXMetricManager.shared
        manager.add(self)
        didReceive(manager.pastDiagnosticPayloads)
    }

    nonisolated func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let reports = payloads.flatMap { payload in
            (payload.crashDiagnostics ?? []).enumerated().map { index, crash in
                let bytes = crash.jsonRepresentation()
                let diagnostic = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any]
                let canonicalBytes = diagnostic.flatMap {
                    try? JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys])
                } ?? bytes
                var identity = Data("\(payload.timeStampBegin.timeIntervalSince1970)/\(payload.timeStampEnd.timeIntervalSince1970)/\(index)/".utf8)
                identity.append(canonicalBytes)
                let id = SHA256.hash(data: identity).map { String(format: "%02x", $0) }.joined()
                let eventDate = Self.eventDate(diagnostic)
                return IMCrashReport(id: id, date: eventDate ?? payload.timeStampEnd, exactTime: eventDate != nil,
                                     reason: crash.terminationReason ?? crash.signal?.stringValue ?? "", diagnosis: bytes)
            }
        }
        Task { @MainActor [weak self] in
            self?.save(reports)
        }
    }

    nonisolated private static func eventDate(_ diagnostic: [String: Any]?) -> Date? {
        guard let diagnostic else {
            return nil
        }
        for key in ["timestamp", "timeStamp", "captureTime"] {
            if let stamp = diagnostic[key] as? String {
                let formatter = ISO8601DateFormatter()
                formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                if let time = formatter.date(from: stamp) {
                    return time
                }
                return ISO8601DateFormatter().date(from: stamp)
            }
        }
        return nil
    }

    func reports() -> [IMCrashReport] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { file in
            guard file.pathExtension == "json", let data = try? Data(contentsOf: file) else {
                return nil
            }
            return try? JSONDecoder.make().decode(IMCrashReport.self, from: data)
        }.sorted { $0.date > $1.date }
    }

    func delete(_ ids: Set<String>) throws {
        var deleted = Set(UserDefaults.standard.stringArray(forKey: deletedKey) ?? [])
        for report in reports() where ids.contains(report.id) {
            try FileManager.default.removeItem(at: file(report.id))
            deleted.insert(report.id)
            UserDefaults.standard.set(Array(deleted), forKey: deletedKey)
        }
        NotificationCenter.default.post(name: Self.reportsDidChange, object: nil)
    }

    private func file(_ id: String) -> URL {
        return folder.appendingPathComponent(id).appendingPathExtension("json")
    }

    private func save(_ reports: [IMCrashReport]) {
        guard !reports.isEmpty else {
            return
        }
        let directory = FileManager.default
        do {
            try directory.createDirectory(at: folder, withIntermediateDirectories: true)
            var url = folder
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
            let deleted = Set(UserDefaults.standard.stringArray(forKey: deletedKey) ?? [])
            for report in reports where !deleted.contains(report.id) {
                let destination = file(report.id)
                if !directory.fileExists(atPath: destination.path) {
                    try JSONEncoder.make().encode(report).write(to: destination, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                }
            }
            NotificationCenter.default.post(name: Self.reportsDidChange, object: nil)
        } catch {
            return
        }
    }
}
#endif

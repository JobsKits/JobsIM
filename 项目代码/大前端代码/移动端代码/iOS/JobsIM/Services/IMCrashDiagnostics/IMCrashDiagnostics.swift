//
//  IMCrashDiagnostics.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月27日，星期五.
//

#if DEBUG
import Darwin
import CryptoKit
import MetricKit
import Foundation
import JobsByUIKit  // UIKit 控件与配置封装

struct IMCrashReport: Codable,
                      Identifiable {

    let id: String
    let date: Date
    let exactTime: Bool
    let reason: String
    let diagnosis: Data
    var sampleIndex: Int? = nil
}

@MainActor
final class IMCrashDiagnostics: NSObject,
                                MXMetricManagerSubscriber {

    static let shared = IMCrashDiagnostics()
    static let reportsDidChange = Notification.Name("JobsIM.crashReportsDidChange")
    private let deletedKey = "JobsIM.discardedCrashDiagnosticIDs"
    private var started = false
    private let testStore: UUID? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let option = arguments.firstIndex(of: "--ui-test-crash-store"),
              arguments.indices.contains(option + 1) else {
            return nil
        }
        return UUID(uuidString: arguments[option + 1])
    }()

    private var folder: URL {
        if let testStore {
            return FileManager.default.temporaryDirectory
                .appendingPathComponent("CrashDiagnosticsUITests",
                                        isDirectory: true)
                .appendingPathComponent(testStore.uuidString,
                                        isDirectory: true)
        }
        return FileManager.default.urls(for: .applicationSupportDirectory,
                                        in: .userDomainMask)[0]
            .appendingPathComponent("DebugCrashDiagnostics",
                                    isDirectory: true)
    }

    func start() {
        guard !started else {
            return
        }
        started = true
        if prepareFolder() {
            let capture = folder.appendingPathComponent(UUID().uuidString + ".fatal-v1")
            capture.path.withCString {
                IMInstallFatalCrashCapture($0)
            }
            importFatalSignals()
        }
        seedDebugSamples()
        guard testStore == nil else {
            return
        }
        #if compiler(>=6.4)
            if #available(iOS 27.0, *) {
                startModernDiagnostics()
                return
            }
        #endif
        let manager = MXMetricManager.shared
        manager.add(self)
    }

    #if compiler(>=6.4)
        @available(iOS 27.0, *)
    private func startModernDiagnostics() {
            let manager = MetricManager()
            Task { [weak self] in
                for await report in manager.diagnosticReports {
                    guard case .crash(let crash) = report.result,
                          crash.terminationCategory != .watchdog else {
                        continue
                    }
                    let reason = crash.terminationReason?.rawValue ?? crash.signal.map(String.init) ?? ""
                    guard Self.includesSystemCrash(signal: crash.signal,
                                                   reason: reason) else {
                        continue
                    }
                    let encoder = JSONEncoder.make()
                    encoder.outputFormatting = .sortedKeys
                    guard let data = try? encoder.encode(report) else {
                        continue
                    }
                    let date = report.timeRange.end
                    self?.save([IMCrashReport(id: Self.digest(data),
                                              date: date,
                                              exactTime: report.timeRange.duration == 0,
                                              reason: reason,
                                              diagnosis: data)])
                }
            }
        }
    #endif

    nonisolated func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let reports = payloads.flatMap { payload in
            (payload.crashDiagnostics ?? []).enumerated().compactMap { index, crash -> IMCrashReport? in
                let reason = crash.terminationReason ?? crash.signal?.stringValue ?? ""
                guard Self.includesSystemCrash(signal: crash.signal?.intValue,
                                               reason: reason) else {
                    return nil
                }
                let bytes = crash.jsonRepresentation()
                let diagnostic = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any]
                let canonicalBytes = diagnostic.flatMap {
                    try? JSONSerialization.data(withJSONObject: $0,
                                                options: [.sortedKeys])
                } ?? bytes
                var identity = Data("\(payload.timeStampBegin.timeIntervalSince1970)/\(payload.timeStampEnd.timeIntervalSince1970)/\(index)/".utf8)
                identity.append(canonicalBytes)
                let eventDate = Self.eventDate(diagnostic)
                return IMCrashReport(id: Self.digest(identity),
                                     date: eventDate ?? payload.timeStampEnd,
                                     exactTime: eventDate != nil,
                                     reason: reason,
                                     diagnosis: bytes)
            }
        }
        Task { @MainActor [weak self] in
            self?.save(reports)
        }
    }

    nonisolated private static func digest(_ data: Data) -> String {
        return SHA256.hash(data: data).map {
            String(format: "%02x",
                   $0)
        }.joined()
    }

    nonisolated private static func includesSystemCrash(
        signal: Int?,
        reason: String
    ) -> Bool {
        let text = reason.lowercased()
        return signal != Int(SIGKILL) && signal != Int(SIGTERM) && !text.contains("jetsam")
            && !text.contains("watchdog") && !text.contains("8badf00d")
    }

    private func importFatalSignals() {
        let manager = FileManager.default
        let records = (try? manager.contentsOfDirectory(at: folder,
                                                        includingPropertiesForKeys: nil)) ?? []
        for record in records where record.pathExtension == "fatal-v1" {
            let key = record.deletingPathExtension().lastPathComponent
            guard UUID(uuidString: key) != nil,
                  let bytes = try? Data(contentsOf: record),
                  bytes.count == MemoryLayout<IMFatalCrashEvent>.size else {
                continue
            }
            let event = bytes.withUnsafeBytes {
                $0.loadUnaligned(as: IMFatalCrashEvent.self)
            }
            let name: String
            switch event.signalNumber {
            /// 记录进程主动中止信号。
            case SIGABRT:
                name = "SIGABRT"
            /// 记录总线访问错误。
            case SIGBUS:
                name = "SIGBUS"
            /// 记录算术运算异常。
            case SIGFPE:
                name = "SIGFPE"
            /// 记录非法指令。
            case SIGILL:
                name = "SIGILL"
            /// 记录非法内存访问。
            case SIGSEGV:
                name = "SIGSEGV"
            /// 记录断点或陷阱信号。
            case SIGTRAP:
                name = "SIGTRAP"
            /// 跳过未纳入诊断的信号。
            default:
                continue
            }
            let local: [String: Any] = ["source": "JobsIM fatal signal", "signal": name,
                                        "signalNumber": event.signalNumber, "signalCode": event.signalCode]
            guard let diagnosis = try? JSONSerialization.data(withJSONObject: local,
                                                              options: .sortedKeys) else {
                continue
            }
            let exactTime = event.unixSeconds > 0
            let date = exactTime ? Date(timeIntervalSince1970: Double(event.unixSeconds))
                : (try? record.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
            let report = IMCrashReport(id: "local-" + key,
                                       date: date,
                                       exactTime: exactTime,
                                       reason: name,
                                       diagnosis: diagnosis)
            if save([report]).contains(report.id) {
                try? manager.removeItem(at: record)
            }
        }
    }

    nonisolated private static func eventDate(_ diagnostic: [String: Any]?) -> Date? {
        guard let diagnostic else {
            return nil
        }
        for key in ["timestamp",
                    "timeStamp",
                    "captureTime"] {
            if let stamp = diagnostic[key] as? String {
                let formatter = ISO8601DateFormatter()
                formatter.formatOptions = [.withInternetDateTime,
                                           .withFractionalSeconds]
                if let time = formatter.date(from: stamp) {
                    return time
                }
                return ISO8601DateFormatter().date(from: stamp)
            }
        }
        return nil
    }

    func reports() -> [IMCrashReport] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder,
                                                                  includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { file in
            guard file.pathExtension == "json",
                  let data = try? Data(contentsOf: file) else {
                return nil
            }
            return try? JSONDecoder.make()
                .decode(IMCrashReport.self,
                        from: data)
        }.sorted {
            $0.date > $1.date
        }
    }

    func delete(_ ids: Set<String>) throws {
        var deleted = Set(UserDefaults.standard.stringArray(forKey: deletedKey) ?? [])
        for report in reports() where ids.contains(report.id) {
            try FileManager.default.removeItem(at: file(report.id))
            if report.sampleIndex == nil {
                deleted.insert(report.id)
                UserDefaults.standard.set(Array(deleted),
                                          forKey: deletedKey)
            }
        }
        NSObject.post(Self.reportsDidChange.rawValue)
    }

    private func file(_ id: String) -> URL {
        return folder.appendingPathComponent(id).appendingPathExtension("json")
    }

    private func seedDebugSamples() {
        let marker = folder.appendingPathComponent(".debug-samples-v1")
        guard !FileManager.default.fileExists(atPath: marker.path) else {
            return
        }
        let now = Date()
        let samples = (1...3).map { index in
            let diagnostic = Data("""
                {"source":"JobsIM Debug","type":"non-crash sample","entry":\(index)}
                """.utf8)
            return IMCrashReport(id: "debug-sample-\(index)",
                                 date: now.addingTimeInterval(-Double(index) * 60),
                                 exactTime: true,
                                 reason: "",
                                 diagnosis: diagnostic,
                                 sampleIndex: index)
        }
        save(samples)
        if samples.allSatisfy({
            FileManager.default.fileExists(atPath: file($0.id).path)
        }) {
            try? Data().write(to: marker,
                              options: .atomic)
        }
    }

    private func prepareFolder() -> Bool {
        do {
            try FileManager.default.createDirectory(at: folder,
                                                    withIntermediateDirectories: true,
                                                    attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        } catch {
            return false
        }
        var url = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return true
    }

    @discardableResult
    private func save(_ reports: [IMCrashReport]) -> Set<String> {
        guard !reports.isEmpty,
              prepareFolder() else {
            return []
        }
        let manager = FileManager.default
        let deleted = Set(UserDefaults.standard.stringArray(forKey: deletedKey) ?? [])
        var stored = Set<String>()
        var added = false
        for report in reports {
            do {
                let destination = file(report.id)
                if !deleted.contains(report.id),
                   !manager.fileExists(atPath: destination.path) {
                    try JSONEncoder.make()
                        .encode(report).write(to: destination,
                                              options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                    added = true
                }
                stored.insert(report.id)
            } catch {
                continue
            }
        }
        if added {
            NSObject.post(Self.reportsDidChange.rawValue)
        }
        return stored
    }
}
#endif

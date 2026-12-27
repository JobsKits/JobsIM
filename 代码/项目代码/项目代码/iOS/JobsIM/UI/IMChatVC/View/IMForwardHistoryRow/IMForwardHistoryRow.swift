//
//  IMForwardHistoryRow.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import Foundation
import JobsIMCore  // 即时通讯基础模型与协议

struct IMForwardHistoryRow: Equatable {

    let position: Int
    let entry: IMJSON

    var id: String {
        return "history." + String(position)
    }

    var hasAttachment: Bool {
        return !entry["attachmentURL"].text.isEmpty
    }

    var isVoice: Bool {
        return hasAttachment && entry["type"].text == "audio"
    }

    var voiceDuration: TimeInterval? {
        guard let milliseconds = Double(entry["durationMs"].text),
              milliseconds.isFinite,
              milliseconds > 0 else {
            return nil
        }
        return milliseconds / 1_000
    }

    var date: Date? {
        return IMSyncProtocol.date(entry["createdAt"].text)
    }

    var message: IMJSON {
        // The cell needs a local playback identity. The real file is fetched through the bundle's authorized URL.
        return entry.setting("id",
                             .string(id)).setting("attachmentId",
                                                  isVoice ? .string(id) : .null)
    }

    var senderName: String {
        return entry["senderName"].text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var senderID: IMJSON {
        return entry["senderId"]
    }

    func isFrom(_ sender: IMJSON) -> Bool {
        return !sender.text.isEmpty && senderID == sender
    }

    func sender(fallback: IMJSON) -> IMJSON {
        return .object([
            "id": senderID,
            "displayName": senderName.isEmpty ? fallback["displayName"] : .string(senderName),
            "username": fallback["username"],
            "avatarURL": entry["avatarURL"].text.isEmpty ? fallback["avatarURL"] : entry["avatarURL"],
            "avatarThumbnailURL": entry["avatarThumbnailURL"].text.isEmpty
                ? fallback["avatarThumbnailURL"] : entry["avatarThumbnailURL"],
        ])
    }

    func sameMedia(as row: Self) -> Bool {
        return id == row.id && hasAttachment
            && entry["attachmentURL"] == row.entry["attachmentURL"]
            && entry["type"] == row.entry["type"] && entry["text"] == row.entry["text"]
    }
}

//
//  MessageBubble.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import AppKit
import SwiftUI

extension IMConversation {

    var displayTitle: Text {
        return kind == "self" ? Text("mySaved") : Text(verbatim: title)
    }
}

extension IMMessage {

    var summary: Text {
        if recalled {
            return Text("recalledMessage")
        }
        if contentUnavailable {
            return Text("profileFieldUnavailable")
        }
        if text.isEmpty {
            return Text(LocalizedStringKey(attachmentID == nil ? "messages" : "file"))
        }
        return Text(verbatim: text)
    }
}

extension NSPasteboard {

    func copyMessage(_ text: String) {
        clearContents()
        setString(text,
                  forType: .string)
    }
}

struct MessageBubble: View {

    @AppStorage("fontScale") private var fontScale = 0
    let message: IMMessage
    let mine: Bool
    let sender: String
    let save: () -> Void

    var body: some View {
        HStack(alignment: .top,
               spacing: 10) {
            if mine {
                Spacer(minLength: 62)
            } else {
                PersonIcon(name: sender,
                           size: 34)
            }
            VStack(alignment: mine ? .trailing : .leading,
                   spacing: 5) {
                HStack(spacing: 6) {
                    if !mine {
                        Text(verbatim: sender)
                            .lineLimit(1)
                    }
                    Text(message.createdAt,
                         format: .dateTime.month().day().hour().minute())
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if message.recalled || message.contentUnavailable {
                    message.summary
                        .foregroundStyle(.secondary)
                } else {
                    bubble
                }
            }
            if !mine {
                Spacer(minLength: 62)
            }
        }
    }

    private var bubble: some View {
        Group {
            if message.attachmentID != nil || message.sealedFile != nil {
                Button(action: save) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down.doc.fill")
                            .font(.title2)
                        message.summary
                            .lineLimit(3)
                    }
                }
                .buttonStyle(.plain)
                .help("save")
            } else {
                message.summary
                    .textSelection(.enabled)
                    .lineSpacing(3)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .font(.system(size: 15 + CGFloat(fontScale)))
        .foregroundStyle(mine ? Color.white : Color.primary)
        .background(mine ? Color.sent : Color.primary.opacity(0.075),
                    in: .rect(cornerRadius: 15))
    }
}

//
//  DataSettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI
import UniformTypeIdentifiers

struct DataSettings: View {

    private struct Entry: Encodable {

        let conversationId: String
        let id: String
        let senderId: String
        let type: String
        let text: String
        let date: Date
    }

    let session: ChatSession
    let task: DesktopSettings.Run
    @State private var file: ReceivedFile?
    @State private var filename = ""
    @State private var saving = false
    @State private var failed = false
    @State private var type: UTType = .json

    var body: some View {
        PersonalExportSettings(session: session,
                               task: task) { data in
            save(data,
                 as: "jobsim-personal-data",
                 type: .zip)
        }
        Section {
            Button {
                task {
                    let data = try await session.client.exportAccount()
                    save(data,
                         as: "jobsim-account")
                }
            } label: {
                Label {
                    Text("accountArchive",
                         tableName: "Desktop")
                } icon: {
                    Image(systemName: "person.text.rectangle")
                }
            }
            Button {
                task {
                    let entries = session.rooms.flatMap { room in
                        return (session.messages[room.id] ?? []).compactMap { item -> Entry? in
                            guard !item.recalled, !item.contentUnavailable else {
                                return nil
                            }
                            return Entry(conversationId: room.id,
                                         id: item.id,
                                         senderId: item.senderID,
                                         type: item.type,
                                         text: item.text,
                                         date: item.createdAt)
                        }
                    }
                    let encoder = JSONEncoder.make()
                    encoder.dateEncodingStrategy = .iso8601
                    save(try encoder.encode(entries),
                         as: "jobsim-history")
                }
            } label: {
                Label("backup",
                      systemImage: "tray.and.arrow.down")
            }
            .disabled(session.messages.values.allSatisfy(\.isEmpty))
            if failed {
                Notice(key: "fileAccessFailed")
            }
        } footer: {
            Text("localArchive",
                 tableName: "Desktop")
        }
        .fileExporter(isPresented: $saving,
                      document: file,
                      contentType: type,
                      defaultFilename: filename) { result in
            file = nil
            if case let .failure(error) = result, (error as NSError).code != NSUserCancelledError {
                failed = true
            }
        }
    }

    private func save(
        _ data: Data,
        as name: String,
        type: UTType = .json
    ) {
        self.type = type
        filename = name
        file = ReceivedFile(data: data)
        failed = false
        saving = true
    }
}

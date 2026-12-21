//
//  PersonalExportSettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct PersonalExportSettings: View {

    let session: ChatSession
    let task: DesktopSettings.Run
    let save: (Data) -> Void
    @State private var scope = ""
    @State private var available = false
    @State private var originals: [IMClient.ExportRequest] = []
    @State private var results: [String: IMClient.ExportJob] = [:]
    @State private var cancellation: IMClient.ExportRequest?

    var body: some View {
        Section {
            Text("exportSummary")
            if available {
                Button("exportCreate") {
                    task {
                        let original = IMClient.ExportRequest(id: IMClient.nonce())
                        try remember(original)
                        try await refresh(original,
                                          create: true)
                    }
                }
                .disabled(originals.contains { $0.jobID == nil })
            } else {
                Text("exportRestricted").foregroundStyle(.secondary)
            }
            if originals.isEmpty {
                Text("exportEmpty").foregroundStyle(.secondary)
            }
            ForEach(originals) { original in
                row(original)
            }
        } header: {
            Text("dataExport")
        } footer: {
            Text("exportLocalOnly")
        }
        .onAppear {
            task {
                guard let instance = await session.client.instance else {
                    throw IMClientError("INVALID_RESPONSE")
                }
                scope = "exports.\(instance.deploymentID).\(instance.restoreEpoch).\(session.user.id)"
                available = instance.features["chat_export"] == true
                if let data = UserDefaults.standard.data(forKey: scope) {
                    originals = try JSONDecoder.make().decode([IMClient.ExportRequest].self,
                                                               from: data)
                }
                if let newest = originals.first {
                    try await refresh(newest)
                }
            }
        }
        .confirmationDialog("exportCancelConfirm",
                            isPresented: Binding(get: {
                                return cancellation != nil
                            }, set: { shown in
                                if !shown {
                                    cancellation = nil
                                }
                            }),
                            titleVisibility: .visible,
                            presenting: cancellation) { original in
            Button("exportCancel",
                   role: .destructive) {
                task {
                    var updated = original
                    updated.cancellationID = updated.cancellationID ?? IMClient.nonce()
                    try remember(updated)
                    try await refresh(updated,
                                      cancel: true)
                }
            }
        }
    }

    private func row(_ original: IMClient.ExportRequest) -> some View {
        let job = results[original.id]
        return VStack(alignment: .leading,
                      spacing: 8) {
            HStack {
                Text(LocalizedStringKey("export_" + (job?.state ?? "unknown"))).font(.headline)
                Spacer()
                if let job {
                    Text("exportDeadline")
                    Text(job.expiresAt,
                         format: .dateTime.year().month().day().hour().minute())
                }
            }
            Text(verbatim: original.jobID ?? original.id)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            if original.jobID == nil {
                Text("exportPendingHint").foregroundStyle(.secondary)
            } else if job?.downloadable == true {
                Text("exportDownloadHint").foregroundStyle(.secondary)
            }
            ViewThatFits {
                HStack {
                    actions(original,
                            job: job)
                }
                VStack(alignment: .leading) {
                    actions(original,
                            job: job)
                }
            }
        }
    }

    @ViewBuilder
    private func actions(
        _ original: IMClient.ExportRequest,
        job: IMClient.ExportJob?
    ) -> some View {
        Button("exportCheck") {
            task {
                try await refresh(original)
            }
        }
        if available && original.jobID == nil {
            Button("exportRetry") {
                task {
                    try await refresh(original,
                                      create: true)
                }
            }
        }
        if available && job?.downloadable == true && original.cancellationID == nil {
            Button("exportDownload") {
                task {
                    save(try await session.client.downloadExport(original))
                }
            }
        }
        if let job, ["requested", "building", "ready"].contains(job.state) {
            Button(LocalizedStringKey(original.cancellationID == nil ? "exportCancel" : "exportRetryCancel"),
                   role: .destructive) {
                cancellation = original
            }
        }
    }

    // 仅持久化原请求编号、任务号和取消编号。下载凭证与归档正文不落入偏好设置。
    private func remember(_ original: IMClient.ExportRequest) throws {
        if let index = originals.firstIndex(where: { $0.id == original.id }) {
            originals[index] = original
        } else {
            originals.insert(original,
                             at: 0)
        }
        UserDefaults.standard.set(try JSONEncoder.make().encode(originals),
                                  forKey: scope)
    }

    private func refresh(
        _ original: IMClient.ExportRequest,
        create: Bool = false,
        cancel: Bool = false
    ) async throws {
        let job = try await session.client.personalExport(original,
                                                          create: create,
                                                          cancel: cancel)
        var updated = original
        updated.jobID = job.id
        try remember(updated)
        results[original.id] = job
    }
}

//
//  ConnectionSettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

#if DEBUG
import SwiftUI

struct ConnectionSettings: View {

    let session: ChatSession
    let task: DesktopSettings.Run
    @State private var address = ""
    @State private var instance: IMBootstrap?

    var body: some View {
        Section("connection") {
            LabeledContent("settingsServerAddress",
                           value: address).textSelection(.enabled)
            if let instance {
                LabeledContent("JobsIM",
                               value: instance.name)
                LabeledContent("ID",
                               value: instance.deploymentID).textSelection(.enabled)
            }
            Button("reload") {
                task {
                    instance = try await session.client.bootstrap()
                }
            }
        }
        .onAppear {
            task {
                address = await session.client.serverAddress
                instance = await session.client.instance
            }
        }
        if let instance {
            ForEach(instance.features.keys.sorted(),
                    id: \.self) { key in
                LabeledContent {
                    Image(systemName: instance.features[key] == true ? "checkmark.circle.fill" : "minus.circle")
                        .foregroundStyle(instance.features[key] == true ? .green : .secondary)
                } label: {
                    Text(verbatim: key)
                }
            }
        }
    }
}
#endif

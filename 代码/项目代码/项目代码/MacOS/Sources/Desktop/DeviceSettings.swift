//
//  DeviceSettings.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct DeviceSettings: View {

    let session: ChatSession
    let task: DesktopSettings.Run
    @State private var devices: IMClient.Devices?
    @State private var revoking: IMClient.Devices.Item?

    var body: some View {
        Section {
            Button("reload") {
                load()
            }
        }
        .onAppear {
            load()
        }
        .confirmationDialog("revokeDevice",
                            isPresented: Binding(get: {
                                return revoking != nil
                            }, set: { shown in
                                if !shown {
                                    revoking = nil
                                }
                            }),
                            presenting: revoking) { device in
            Button("revokeDevice",
                   role: .destructive) {
                task {
                    try await session.client.revokeDevice(device.deviceId)
                    self.devices = nil
                    self.devices = try await session.client.devices()
                }
            }
        } message: { device in
            Text(verbatim: device.name + "\n" + device.deviceId)
            Text("deviceRevokeRequiresSignIn")
        }
        if let devices {
            ForEach(devices.items,
                    id: \.deviceId) { device in
                Section {
                    HStack {
                        Text(verbatim: device.name).font(.headline)
                        Spacer()
                        if device.deviceId == devices.currentDeviceId {
                            Label("currentDevice",
                                  systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else {
                            Button("revokeDevice",
                                   role: .destructive) {
                                revoking = device
                            }
                        }
                    }
                    LabeledContent("deviceIdentifier",
                                   value: device.deviceId).textSelection(.enabled)
                    LabeledContent("deviceLoginTime",
                                   value: device.createdAt.formatted())
                    LabeledContent("deviceExpiryTime",
                                   value: device.expiresAt.formatted())
                }
            }
        }
    }

    private func load() {
        task {
            devices = try await session.client.devices()
        }
    }
}

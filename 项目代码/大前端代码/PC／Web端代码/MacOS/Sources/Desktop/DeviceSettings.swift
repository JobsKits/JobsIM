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

    @State private var sealedList: IMSealedChat.Listing?
    @State private var selected: IMSealedDevice?

    private func deviceAction(_ device: IMSealedDevice) -> String {
        if sealedList?.changes.contains(device) == true {
            return "sealedVerify"
        }
        return device.status == "pending" ? "sealedApprove" : "revokeDevice"
    }

    var body: some View {
        if let sealedList {
            Section("sealedDevices") {
                ForEach(sealedList.items + sealedList.changes.filter {
                    !sealedList.items.contains($0)
                }, id: \.kid) { device in
                    VStack(alignment: .leading) {
                        if device.kid == sealedList.own.kid {
                            Text("currentDevice")
                        } else {
                            Text(verbatim: device.userId)
                        }
                        Text(verbatim: device.kid).font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                        Text(LocalizedStringKey("sealed_" + device.status))
                        if device.kid != sealedList.own.kid,
                           device.status != "revoked", sealedList.own.status == "active" {
                            Button(LocalizedStringKey(deviceAction(device))) {
                                selected = device
                            }
                        }
                    }
                }
            }
            .confirmationDialog("sealedCompare",
                                isPresented: Binding(get: {
                                    return selected != nil
                                }, set: { visible in
                                    if !visible {
                                        selected = nil
                                    }
                                }),
                                titleVisibility: .visible,
                                presenting: selected) { device in
                Button(LocalizedStringKey(deviceAction(device))) {
                    task {
                        guard let sealed = await session.client.sealed else {
                            throw IMSealFailure.noKey
                        }
                        if sealedList.changes.contains(device) {
                            try await sealed.verify(device)
                        } else {
                            try await sealed.authorize(device)
                        }
                        self.sealedList = try await sealed.devices()
                    }
                }
            } message: { device in
                Text(verbatim: device.userId + "\n" + device.kid)
            }
        }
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
            sealedList = try await session.client.sealed?.devices()
        }
    }
}

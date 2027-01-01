//
//  IdentityCodeRow.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import SwiftUI

struct IdentityCodeRow: View {
    let client: IMClient
    let kind: String
    let address: String
    let regionID: String
    @Binding var timer: Date
    let onResult: (IMClient.ContactBindings) async -> Void
    @State private var challenge: IMClient.ContactChallenge?
    @State private var code = ""
    @State private var revision = UUID()
    @State private var busy = false
    @State private var notice: String?
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var valid: Bool {
        let pattern = kind == "phone" ? #"^\+[1-9][0-9]{6,14}$"# : #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#
        return address.range(of: pattern, options: .regularExpression) != nil
    }

    private var codeValid: Bool {
        return challenge?.simulated == true ? !code.isEmpty && code.utf8.count <= 128 :
            code.range(of: "^[0-9]{6}$", options: .regularExpression) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                if let challenge {
                    TextField(challenge.simulated == true ? "bindTestCode" : "contactOTP", text: $code)
                        .textContentType(.oneTimeCode)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let seconds = Int(ceil(timer.timeIntervalSince(tick.date)))
                    Button {
                        submit(confirming: false)
                    } label: {
                        if seconds > 0 {
                            Text(verbatim: "\(seconds)s")
                        } else {
                            Text("contactSendCode")
                        }
                    }.disabled(!valid || seconds > 0)
                }
                if challenge != nil {
                    Button("contactVerify") {
                        submit(confirming: true)
                    }.disabled(!codeValid)
                }
            }
            .disabled(busy)
            if let notice {
                Text(LocalizedStringKey(notice))
                    .foregroundStyle(notice == "bindSimulation" ? Color.secondary : Color.red)
            }
        }
        .onChange(of: address) {
            reset()
        }
        .onChange(of: regionID) {
            reset()
        }
        .animation(reduced ? nil : .easeInOut(duration: 0.2), value: challenge?.challengeId)
    }

    private func reset() {
        revision = UUID()
        challenge = nil
        code = ""
        notice = nil
    }

    private func submit(confirming: Bool) {
        guard valid, !busy, confirming ? codeValid : timer <= .now else {
            return
        }
        let started = revision
        busy = true
        notice = nil
        Task {
            defer {
                busy = false
            }
            do {
                if confirming, let challenge {
                    let data = try await client.confirmContact(challenge: challenge.challengeId,
                                                               code: code)
                    guard revision == started else {
                        return
                    }
                    self.challenge = nil
                    code = ""
                    if data.simulated == true {
                        notice = "bindSimulation"
                    }
                    await onResult(data)
                } else {
                    let result = try await client.issueContact(kind: kind, value: address)
                    timer = Date().addingTimeInterval(60)
                    guard revision == started else {
                        return
                    }
                    challenge = result
                    code = ""
                }
            } catch {
                if !confirming, let failure = error as? IMClientError, failure.status == 429 {
                    timer = Date().addingTimeInterval(max(1, min(failure.retryAfter ?? 60, 60)))
                }
                if revision == started {
                    notice = DesktopError.key(error)
                }
            }
        }
    }
}

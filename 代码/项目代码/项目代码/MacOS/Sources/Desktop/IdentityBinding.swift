//
//  IdentityBinding.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import SwiftUI

struct IdentityBinding: View {
    let client: IMClient
    let channels: [String]
    @State private var help = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("bindAccount").font(.title2.bold())
                Spacer()
                Button {
                    help.toggle()
                } label: {
                    Image(systemName: "questionmark")
                        .foregroundStyle(.blue)
                        .frame(width: 30, height: 30)
                        .background(.blue.opacity(0.12), in: Circle())
                }
                .accessibilityLabel(Text("bindHelp"))
                .buttonStyle(.plain)
                .popover(isPresented: $help, arrowEdge: .bottom) {
                    Text("bindExplanation")
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding()
                        .frame(width: 270)
                }
            }
            ForEach(channels, id: \.self) { kind in
                IdentityBindingForm(client: client, kind: kind)
            }
            HStack {
                Spacer()
                Button("done") {
                    dismiss()
                }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(22)
        .frame(width: 440)
    }
}

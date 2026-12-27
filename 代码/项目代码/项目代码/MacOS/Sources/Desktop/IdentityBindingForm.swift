//
//  IdentityBindingForm.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import SwiftUI

struct IdentityBindingForm: View {
    let client: IMClient
    let kind: String
    @State private var first = ""
    @State private var domain = ""
    @State private var completed = false
    @State private var region = IMDialingRegion.initial()
    @State private var resendAt = Date.distantPast

    private var address: String {
        if kind == "phone" {
            return region.internationalNumber(first) ?? ""
        }
        return first + "@" + domain
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(kind == "phone" ? "bindPhone" : "bindEmail").font(.headline)
            HStack {
                if kind == "phone" {
                    IMDialingField(region: $region,
                                   value: $first)
                } else {
                    TextField("profileEmailLocalPart",
                              text: $first)
                    Text(verbatim: "@")
                    TextField("profileEmailDomain", text: $domain)
                }
            }
            .disabled(completed)
            if completed {
                Label("contactVerified", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            } else {
                IdentityCodeRow(client: client,
                                kind: kind,
                                address: address,
                                regionID: kind == "phone" ? region.id : "",
                                timer: $resendAt) { result in
                    completed = result.simulated != true
                }
            }
        }
    }
}

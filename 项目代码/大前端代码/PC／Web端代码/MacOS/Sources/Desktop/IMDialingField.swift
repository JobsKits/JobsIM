//
//  IMDialingField.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import SwiftUI

struct IMDialingField: View {
    @Binding var region: IMDialingRegion
    @Binding var value: String
    @State private var showRegions = false
    @State private var search = ""
    @Environment(\.locale) private var locale

    private var number: Binding<String> {
        return Binding(get: {
            return value
        }, set: { next in
            if let result = region.split(next) {
                region = result.region
                value = result.national
            } else {
                value = next
            }
        })
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                search = ""
                showRegions = true
            } label: {
                HStack(spacing: 6) {
                    Text(verbatim: region.caption)
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.bordered)
            .fixedSize()
            .accessibilityLabel(Text("profileCountryCode"))
            .accessibilityValue(Text(verbatim: region.name(in: locale) + " " + region.prefix))
            .accessibilityIdentifier("jobs.country.button")
            .popover(isPresented: $showRegions,
                     arrowEdge: .top) {
                options
            }
            TextField("profilePhoneNumber",
                      text: number)
                .textContentType(.telephoneNumber)
                .accessibilityIdentifier("jobs.country.phone")
        }
    }

    private var options: some View {
        let regions = IMDialingRegion.matching(search,
                                                locale: locale)
        return VStack(alignment: .leading,
                      spacing: 10) {
            Text("dialingTitle")
                .font(.headline)
            TextField("dialingSearch",
                      text: $search)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("jobs.country.search")
            if regions.isEmpty {
                Text("dialingEmpty")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity,
                           maxHeight: .infinity)
            } else {
                List(regions) { item in
                    Button {
                        region = item
                        showRegions = false
                    } label: {
                        HStack(spacing: 10) {
                            Text(verbatim: item.flag)
                            Text(verbatim: item.name(in: locale))
                                .lineLimit(2)
                            Spacer()
                            Text(verbatim: item.prefix)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                                .opacity(item == region ? 1 : 0)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("jobs.country." + item.id)
                }
                .listStyle(.plain)
                .accessibilityIdentifier("jobs.country.list")
            }
        }
        .padding(14)
        .frame(width: 350,
               height: 380)
    }
}

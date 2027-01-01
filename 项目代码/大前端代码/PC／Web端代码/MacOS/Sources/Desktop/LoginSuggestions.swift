//
//  LoginSuggestions.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct LoginSuggestions: View {

    let names: [String]
    let query: String
    let select: (String) -> Void
    @State private var hovered: String?

    var body: some View {
        let entries = names.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }
        if !entries.isEmpty {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(entries,
                            id: \.self) { name in
                        Button {
                            select(name)
                        } label: {
                            HStack {
                                Image(systemName: "person.crop.circle")
                                    .foregroundStyle(.secondary)
                                Text(highlight(name))
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 34)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .background(hovered == name ? Color.jobsBlue.opacity(0.12) : .clear)
                        .onHover { inside in
                            hovered = inside ? name : nil
                        }
                        .accessibilityIdentifier("history." + name)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: CGFloat(min(4, entries.count)) * 34)
            .background(Color.panel,
                        in: .rect(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.rule)
            }
            .shadow(color: .black.opacity(0.15),
                    radius: 8,
                    y: 3)
            .accessibilityLabel(Text("loginHistory",
                                     tableName: "Desktop"))
        }
    }

    private func highlight(_ name: String) -> AttributedString {
        var value = AttributedString(name)
        if !query.isEmpty, let range = value.range(of: query,
                                                    options: .caseInsensitive) {
            value[range].foregroundColor = .jobsBlue
            value[range].inlinePresentationIntent = .stronglyEmphasized
        }
        return value
    }
}

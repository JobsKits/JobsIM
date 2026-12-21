//
//  AccountSwitcher.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import SwiftUI

struct AccountSwitcher: View {

    let account: DesktopAccounts.Entry
    let accounts: DesktopAccounts
    let add: () -> Void
    let logout: () -> Void
    @State private var expanded = false
    @State private var removal: DesktopAccounts.Entry?
    @State private var hovered: UUID?

    var body: some View {
        Button {
            expanded.toggle()
        } label: {
            HStack(spacing: 8) {
                identity(account,
                         size: 36)
                if accounts.switching {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "chevron.down")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("switchAccount")
        .accessibilityLabel("switchAccount")
        .accessibilityValue(Text(verbatim: account.session.user.username))
        .accessibilityIdentifier("accountSwitch")
        .popover(isPresented: $expanded,
                 arrowEdge: .top) {
            choices
        }
        .alert("switchAccount",
               isPresented: Binding(get: {
                   removal != nil
               }, set: { presented in
                   if !presented {
                       removal = nil
                   }
               }),
               presenting: removal) { entry in
            Button("deleteAction",
                   role: .destructive) {
                accounts.hide(entry,
                              from: account)
            }
            Button("cancel",
                   role: .cancel) {}
        } message: { entry in
            Text(verbatim: "@" + entry.session.user.username + "\n") +
                Text("removeAccountHere",
                     tableName: "Desktop")
        }
    }

    private var choices: some View {
        VStack(alignment: .leading,
               spacing: 8) {
            Text("switchAccount")
                .font(.headline)
                .padding(.horizontal, 8)
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(accounts.choices) { entry in
                        row(entry)
                    }
                }
            }
            .frame(height: min(260, CGFloat(accounts.choices.count) * 54))
            .scrollBounceBehavior(.basedOnSize)
            Divider()
            Button {
                expanded = false
                add()
            } label: {
                Label {
                    Text("addOtherAccount",
                         tableName: "Desktop")
                } icon: {
                    Image(systemName: "person.badge.plus")
                }
                .frame(maxWidth: .infinity,
                       alignment: .leading)
                .padding(8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.jobsBlue)
            .accessibilityIdentifier("accountSwitch.add")
        }
        .padding(12)
        .frame(width: 304)
    }

    private func identity(
        _ entry: DesktopAccounts.Entry,
        size: CGFloat
    ) -> some View {
        HStack(spacing: 9) {
            PersonIcon(name: entry.session.user.name,
                       size: size)
            VStack(alignment: .leading,
                   spacing: 3) {
                Text(verbatim: entry.session.user.name)
                    .font(.headline)
                Text(verbatim: "@" + entry.session.user.username)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    private func row(_ entry: DesktopAccounts.Entry) -> some View {
        let current = entry.id == account.id
        return HStack(spacing: 8) {
            Button {
                expanded = false
                if !current {
                    activate(entry)
                }
            } label: {
                HStack {
                    identity(entry,
                             size: 32)
                    if current {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.jobsBlue)
                            .accessibilityLabel("contactsCurrentUser")
                    }
                }
                .frame(height: 50)
                .contentShape(Rectangle())
            }
            .accessibilityAddTraits(current ? .isSelected : [])
            .accessibilityIdentifier("accountSwitch." + entry.session.user.id)
            Button {
                expanded = false
                if current {
                    logout()
                } else {
                    removal = entry
                }
            } label: {
                Image(systemName: current ? "rectangle.portrait.and.arrow.right" : "xmark.circle")
                    .foregroundStyle(.secondary)
                    .frame(width: 28,
                           height: 32)
                    .contentShape(Rectangle())
            }
            .help(Text(LocalizedStringKey(current ? "logout" : "deleteAction")))
            .accessibilityLabel(Text(LocalizedStringKey(current ? "logout" : "deleteAction")))
            .accessibilityIdentifier("accountSwitch.remove." + entry.session.user.id)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .background(hovered == entry.id ? Color.jobsBlue.opacity(0.12) : .clear,
                    in: RoundedRectangle(cornerRadius: 8))
        .onHover { inside in
            hovered = inside ? entry.id : nil
        }
    }

    private func activate(_ target: DesktopAccounts.Entry) {
        Task {
            do {
                try await accounts.activate(target,
                                            from: account)
            } catch {
                guard accounts.current?.id == account.id, account.session.available else {
                    return
                }
                account.session.alert = DesktopError.key(error)
            }
        }
    }
}

//
//  Appearance.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import AppKit
import SwiftUI

extension Color {

    static let flightTrail = Color(red: 0.118,
                                   green: 0.565,
                                   blue: 1)
    static let flightFold = Color(red: 0.812,
                                  green: 0.96,
                                  blue: 1)
    static let flightSky = Gradient(stops: [
        .init(color: Color(red: 0.45, green: 0.914, blue: 1), location: 0),
        .init(color: Color(red: 0.16, green: 0.584, blue: 1), location: 0.55),
        .init(color: Color(red: 0.14, green: 0.384, blue: 0.937), location: 1)
    ])
    static let jobsBlue = Color(nsColor: .controlAccentColor)
    static let workspace = Color(nsColor: .windowBackgroundColor)
    static let panel = Color(nsColor: .controlBackgroundColor)
    static let rule = Color(nsColor: .separatorColor)
    static let sent = Color(red: 0.07,
                            green: 0.36,
                            blue: 0.77)
    static let brandSky = Color(red: 0.25,
                                green: 0.73,
                                blue: 1)
    static let identities: [Color] = [.sent, .indigo, .teal, .purple, .mint, .orange, .pink]
}

struct BrandMark: View {

    var body: some View {
        if let image = NSImage.make(named: "Brand.png") ?? NSApp.applicationIconImage {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)
        } else {
            Image(systemName: "paperplane.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.sent)
        }
    }
}

struct PersonIcon: View {

    let name: String
    var group = false
    var size: CGFloat = 40

    var body: some View {
        let tint = Color.identities[name.utf8.reduce(0) { ($0 + Int($1)) % Color.identities.count }]
        Circle()
            .fill(tint.opacity(0.15))
            .frame(width: size,
                   height: size)
            .overlay {
                if group {
                    Image(systemName: "person.2.fill")
                        .foregroundStyle(tint)
                } else {
                    Text(verbatim: String(name.prefix(1)).uppercased())
                        .font(.system(size: size * 0.42,
                                      weight: .semibold))
                        .foregroundStyle(.primary)
                }
            }
            .accessibilityHidden(true)
    }
}

struct Surface: ViewModifier {

    @AppStorage("appearance") private var appearance = "system"
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if appearance == "glass" && !opaque && contrast != .increased {
            if #available(macOS 26.0, *) {
                content.glassEffect(.regular,
                                    in: .rect(cornerRadius: 20))
            } else {
                content.background(.regularMaterial)
            }
        } else {
            content.background(Color.panel)
        }
    }
}

//
//  IMUI+ThemeColors.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月12日，星期六.
//

import UIKit
import JobsSwiftDSL  // 链式配置扩展

extension IMUI {

    // MARK: - 通用界面

    static let foreground = UIColor.make(light: 0x17201B,
                                         dark: 0xEDF4EF)
    static let green = UIColor.make(light: 0x287C66,
                                    dark: 0x65C8AB)
    static let background = UIColor.make(light: 0xFAF9F6,
                                         dark: 0x101512)
    static let conversationCanvas = UIColor.make(light: 0xFFFFFF,
                                                 dark: 0x101512)
    static let panel = UIColor.make(light: 0xFFFFFF,
                                    dark: 0x1B241F)
    static let secondary = UIColor.make(light: 0x66726C,
                                        dark: 0xABB7AE)
    static let separator = UIColor.make(light: 0xD7E0DA,
                                        dark: 0x34453A)
    static let selection = UIColor.make(light: 0xF2F6F3,
                                        dark: 0x28382F)
    // 承载白字的实心按钮需要在两种外观下都保有足够对比。
    static let greenFill = UIColor.make(hex: 0x287C66)
    static let searchEntryFill = UIColor.make(light: 0xE5EEE8,
                                              dark: 0x2A3C32)
    static let searchEntryForeground = UIColor.make(light: 0x384B41,
                                                    dark: 0xD2DFD7)
    static let emptyTitle = UIColor { [foreground] traits in
        if traits.userInterfaceStyle == .dark {
            return .white
        }
        return foreground.resolvedColor(with: traits)
    }
    static let refreshIndicatorFill = UIColor.make(light: 0x52675A,
                                                   dark: 0x101512)
    static let successCheckmark = UIColor.make(light: 0x166E61,
                                               dark: 0x72DBCA)
    static let expandedHeader = UIColor.make(light: 0x28745F,
                                             dark: 0x79D5B8)
    static let collapsedHeader = UIColor.make(light: 0x4E5B53,
                                              dark: 0x94A198)

    static let dialogBubbleFill = UIColor(gray: 0.15,
                                          alpha: 0.95)

    // MARK: - 联系人与消息

    static let newFriendsIcon = UIColor.make(light: 0x135AB2,
                                             dark: 0x82BEFF)
    static let groupChatsIcon = UIColor.make(light: 0x6D3CB0,
                                             dark: 0xC4A2FF)
    static let starredFriendsIcon = UIColor.make(light: 0x9A5F08,
                                                 dark: 0xF8BC59)
    static let offlineIndicator = UIColor.make(light: 0x58645F,
                                               dark: 0x929D96)
    static let profileFieldBorder = UIColor.make(light: 0x89998F,
                                                 dark: 0x6C7E72)
    static let incomingMessageFill = UIColor.make(light: 0xE9EFEB,
                                                  dark: 0x24332B)
    static let composerFill = UIColor.make(light: 0xF1F1F4,
                                           dark: 0x222826)
    static let composerOutline = UIColor.make(light: 0xA6A6AC,
                                              dark: 0x68716B)
    static let composerPlaceholder = UIColor.make(light: 0x5F6863,
                                                  dark: 0xABB7AE)
    static let sendFill = UIColor.make(light: 0x0757BF,
                                       dark: 0x185ABC)
    static let wallpaperBackground = UIColor.make(light: 0xF4F8F5,
                                                  dark: 0x121B17)
    static let wallpaperMotif = UIColor.make(light: 0xB9D4C4,
                                             dark: 0x355147)
    static let unreadBadgeFill = UIColor.make(hex: 0xBE233D)
    static let calendarHighlight = UIColor(red: 0.98,
                                           green: 0.84,
                                           blue: 0.34,
                                           alpha: 1)

    // MARK: - 危险操作

    static let destructiveText = UIColor.make(light: 0xA52C40,
                                              dark: 0xFF8995)
    static let destructiveFill = UIColor.make(light: 0xB42332,
                                              dark: 0xAD2939)
    static let recallAction = UIColor.make(light: 0xB42332,
                                           dark: 0xFF766E)
    static let diagnosticsDeleteText = UIColor.make(light: 0xA11D2D,
                                                    dark: 0xFF8C8C)
    static let reportDropFill = UIColor.make(light: 0xAA2939,
                                             dark: 0xAD3841)
    static let reportActiveDropFill = UIColor.make(light: 0x97182C,
                                                   dark: 0xD02D42)
    static let connectionDestructiveFill = UIColor.make(hex: 0xA52C40)
    static let conversationDeleteFill = UIColor.make(hex: 0xA62B40)
    static let leaveGroupText = UIColor.make(hex: 0xB42332)
    static let leaveGroupSelection = UIColor(white: 0.9,
                                             alpha: 1)
    static let signOutFill = UIColor(red: 0.67,
                                     green: 0.12,
                                     blue: 0.17,
                                     alpha: 1)
}

// 认证组件直接沿用已有属性名。
extension IMAuthAppearance {

    static let input = UIColor.make(light: 0xF2F6F3,
                                    dark: 0x14251C)
    static let outline = UIColor.make(light: 0xA9BEB1,
                                      dark: 0x658776)
    static let secondary = UIColor.make(light: 0x485B50,
                                        dark: 0xBACBC0)
    static let accent = UIColor.make(light: 0x1B5D47,
                                     dark: 0x8DDFC0)
    static let validationError = UIColor.make(light: 0xA3232D,
                                              dark: 0xFF8D94)
    static let inactiveButton = UIColor.make(light: 0xD5D9D6,
                                             dark: 0x3D4441)
    static let glassSecondary = UIColor.make(light: 0x17201B,
                                             dark: 0xBACBC0)
    static let backgroundShade = UIColor.make(light: 0x163B2E,
                                              dark: 0x08150F)
    static let glassTint = UIColor.make(light: 0xFFFFFF,
                                        dark: 0x14221B)
}

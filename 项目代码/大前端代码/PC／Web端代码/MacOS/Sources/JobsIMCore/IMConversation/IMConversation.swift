//
//  IMConversation.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

struct IMConversation: Decodable,
                       Identifiable,
                       Hashable,
                       Sendable {

    let id: String
    var title: String
    let kind: String
    let memberIDs: [String]
    let readOnly: Bool
    var updatedAt: Date?
    let sendAdmission: String
    let membershipGeneration: String
    var lastMessage = ""

    private enum CodingKeys: String,
                             CodingKey {

        case id, title, kind, readOnly, updatedAt, sendAdmission, membershipGeneration
        case memberIDs = "memberIds"
    }
}

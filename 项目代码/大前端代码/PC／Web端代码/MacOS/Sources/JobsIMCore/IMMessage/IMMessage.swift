//
//  IMMessage.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

struct IMMessage: Decodable,
                  Identifiable,
                  Hashable,
                  Sendable {

    let id: String
    let senderID: String
    let clientID: String
    let conversationID: String
    let type: String
    let createdAt: Date
    let updatedAt: Date
    let recalled: Bool
    let version: String
    let creationSequence: String
    let creationEpoch: String
    private(set) var body: String
    private(set) var sealedFile: Data?
    private let fileID: String?
    private let unavailable: Bool?

    var contentUnavailable: Bool {
        return unavailable == true
    }

    var text: String {
        return recalled || contentUnavailable ? "" : body
    }

    var attachmentID: String? {
        return recalled || contentUnavailable ? nil : fileID
    }

    mutating func display(_ content: IMSealedContent) {
        body = content.legacy ? NSLocalizedString("sealedLegacy", comment: "") + " " + content.text : content.text
        sealedFile = content.file?.bytes
    }

    private enum CodingKeys: String,
                             CodingKey {

        case id, type, createdAt, updatedAt, version, creationSequence, creationEpoch
        case senderID = "senderId"
        case clientID = "clientMsgId"
        case conversationID = "conversationId"
        case recalled = "deleted"
        case body = "text"
        case fileID = "attachmentId"
        case unavailable = "contentUnavailable"
    }
}

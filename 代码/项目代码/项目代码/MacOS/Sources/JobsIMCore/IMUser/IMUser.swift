//
//  IMUser.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

struct IMUser: Decodable,
               Identifiable,
               Hashable,
               Sendable {

    let id: String
    let username: String
    let displayName: String
    var admin: Bool?

    var name: String {
        return displayName.isEmpty ? username : displayName
    }
}

//
//  IMContactRequest.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

struct IMContactRequest: Identifiable,
                         Hashable,
                         Sendable {

    let id: String
    let user: IMUser
}

//
//  IMBootstrap.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

struct IMBootstrap: Decodable,
                    Sendable {

    let deploymentID: String
    let name: String
    let restoreEpoch: String
    let registrationPasswordMinimum: Int
    let features: [String: Bool]

    private enum CodingKeys: String,
                             CodingKey {

        case deploymentID = "deploymentId"
        case name, restoreEpoch, registrationPasswordMinimum, features
    }
}

//
//  URLCredential+Make.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Security
import Foundation

extension URLCredential {

    static func make(trust: SecTrust) -> URLCredential {
        return URLCredential(trust: trust)
    }
}

//
//  URLSession+Make.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

extension URLSession {

    static func make(transport: IMTransport) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral.byIsolatedStorage()
            .byRequestTimeout(20)
            .byResourceTimeout(90)
        return URLSession(configuration: configuration,
                          delegate: transport,
                          delegateQueue: nil)
    }
}

private extension URLSessionConfiguration {

    func byIsolatedStorage() -> Self {
        httpShouldSetCookies = false
        httpCookieStorage = nil
        urlCredentialStorage = nil
        urlCache = nil
        requestCachePolicy = .reloadIgnoringLocalCacheData
        return self
    }

    func byRequestTimeout(_ seconds: TimeInterval) -> Self {
        timeoutIntervalForRequest = seconds
        return self
    }

    func byResourceTimeout(_ seconds: TimeInterval) -> Self {
        timeoutIntervalForResource = seconds
        return self
    }
}

//
//  IMAPIError.swift
//  JobsIMTransport
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import Foundation

public struct IMAPIError: LocalizedError,
                          Sendable {

    public enum TransportFailure: String,
                                  Sendable {
        case certificate = "JOBS_IM_CERTIFICATE"
        case unreachable = "JOBS_IM_UNREACHABLE"
        case timeout = "JOBS_IM_TIMEOUT"
        case interrupted = "JOBS_IM_INTERRUPTED"
        case invalidResponse = "JOBS_IM_INVALID_RESPONSE"
    }

    public let status: Int
    public let code: String
    public let message: String
    public let transportFailure: TransportFailure?
    public let isServerResponse: Bool

    public init(
        status: Int,
        code: String,
        message: String,
        transportFailure: TransportFailure? = nil,
        isServerResponse: Bool = false
    ) {
        self.status = status
        self.code = code
        self.message = message
        self.transportFailure = transportFailure
        self.isServerResponse = isServerResponse
    }

    public var errorDescription: String? {
        message
    }
}

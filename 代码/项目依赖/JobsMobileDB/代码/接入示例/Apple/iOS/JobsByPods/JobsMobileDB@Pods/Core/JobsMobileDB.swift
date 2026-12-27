//
//  JobsMobileDB.swift
//  JobsMobileDB
//
//  Created by Jobs on 2026年12月15日，星期二.
//

import Foundation

/// Keep JSON integers in their decimal-string wrappers across Foundation.
@MainActor
public final class JobsMobileDB {

    public struct Failure: Error {

        public let code: String
    }

    private let connection: JMDBConnection
    public let capabilities: [String: Any]

    private init(
        connection: JMDBConnection,
        capabilities: [String: Any]
    ) {
        self.connection = connection
        self.capabilities = capabilities
    }

    public static func open(
        file: URL,
        configuration: [String: Any]
    ) async throws -> JobsMobileDB {
        let (connection, info) = await JMDBConnection.open(file,
                                                           configuration: configuration)
        guard let connection else {
            throw Failure(code: info["error"] as? String ?? "unknown")
        }
        return JobsMobileDB(connection: connection,
                            capabilities: info)
    }

    public func call(_ request: [String: Any]) async throws -> [String: Any] {
        let token = UUID().uuidString
        var command = request
        command["request"] = token
        try Task.checkCancellation()
        return try await withTaskCancellationHandler {
            let response = await connection.submit(command)
            if let code = response["error"] as? String {
                throw Failure(code: code)
            }
            return response
        } onCancel: {
            Task { @MainActor in
                _ = await self.connection.submit(["op": "cancel", "request": token])
            }
        }
    }

    public func close() async {
        await connection.close()
    }
}

//
//  JobsIMBootstrap.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月21日，星期一.
//

import Foundation

struct JobsIMBootstrap: Decodable {

    let deploymentId: String
    let protocolVersion: String
    let name: String

    static func load(
        from origin: URL,
        expectedID: String
    ) async throws -> JobsIMBootstrap {
        guard let host = origin.host,
              origin.user == nil,
              origin.scheme == "https" || (origin.scheme == "http" && host == "127.0.0.1"),
              let endpoint = URL(string: "/api/bootstrap",
                                 relativeTo: origin)?.absoluteURL else {
            throw URLError(.badURL)
        }
        let session = URLSession(configuration: .ephemeral)
        defer {
            session.finishTasksAndInvalidate()
        }
        let request = URLRequest(url: endpoint,
                                 cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 8)
        let (body, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              http.url == endpoint else {
            throw URLError(.badServerResponse)
        }
        let info = try JSONDecoder().decode(Self.self,
                                            from: body)
        guard !expectedID.isEmpty,
              info.protocolVersion == "1",
              info.deploymentId == expectedID,
              !info.name.isEmpty else {
            throw URLError(.cannotParseResponse)
        }
        return info
    }
}

//
//  ReceivedFile.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import SwiftUI
import UniformTypeIdentifiers

struct ReceivedFile: FileDocument {

    static let readableContentTypes = [UTType.data]
    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        data = bytes
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        return FileWrapper.make(data)
    }
}

private extension FileWrapper {

    static func make(_ bytes: Data) -> FileWrapper {
        return FileWrapper(regularFileWithContents: bytes)
    }
}

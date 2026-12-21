//
//  FileHandle+Make.swift
//  JobsIMCore
//
//  Created by Jobs on 2026年12月18日，星期五.
//

import Foundation

extension FileHandle {

    static func make(readingFrom file: URL) throws -> FileHandle {
        return try FileHandle(forReadingFrom: file)
    }
}

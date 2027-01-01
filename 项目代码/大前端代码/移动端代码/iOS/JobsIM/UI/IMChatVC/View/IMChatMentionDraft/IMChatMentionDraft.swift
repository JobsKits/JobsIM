//
//  IMChatMentionDraft.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月28日，星期六.
//

import Foundation

enum IMChatMentionDraft {

    struct Occurrence: Equatable {

        let userID: String
        let token: String
        var location: Int

        var range: NSRange {
            return NSRange(location: location,
                           length: token.utf16.count)
        }

        func isValid(in text: String) -> Bool {
            guard !userID.isEmpty,
                  token.hasPrefix("@"),
                  location >= 0,
                  location < text.utf16.count,
                  let match = Range(range,
                                    in: text),
                  text[match] == token
            else {
                return false
            }
            return IMChatMentionDraft.isTokenBoundary(match.upperBound,
                                                      in: text)
        }
    }

    static func query(
        in text: String,
        caret: Int
    ) -> (range: Range<String.Index>, keyword: String)? {
        guard let start = Range(NSRange(location: caret,
                                        length: 0),
                                in: text)?.lowerBound,
              let marker = text[..<start].lastIndex(where: {
                  $0 == "@" || $0 == "＠"
              })
        else {
            return nil
        }
        let keyword = text[text.index(after: marker)..<start]
        guard !keyword.contains(where: \.isWhitespace) else {
            return nil
        }
        return (marker..<start, String(keyword))
    }

    static func afterEdit(
        _ occurrences: [Occurrence],
        replacing edit: NSRange,
        with replacement: String
    ) -> [Occurrence] {
        let shift = replacement.utf16.count - edit.length
        return occurrences.compactMap { occurrence in
            if NSMaxRange(edit) <= occurrence.location {
                var moved = occurrence
                moved.location += shift
                return moved
            }
            return edit.location >= NSMaxRange(occurrence.range) ? occurrence : nil
        }
    }

    static func restoreLegacy(
        userID: String,
        token: String,
        in text: String
    ) -> Occurrence? {
        guard token.hasPrefix("@") else {
            return nil
        }
        var occurrence: Occurrence?
        var search = text.startIndex..<text.endIndex
        while let match = text.range(of: token,
                                     options: .literal,
                                     range: search) {
            if isTokenBoundary(match.upperBound,
                               in: text) {
                guard occurrence == nil else {
                    return nil
                }
                occurrence = Occurrence(userID: userID,
                                        token: token,
                                        location: NSRange(match,
                                                          in: text).location)
            }
            search = match.upperBound..<text.endIndex
        }
        return occurrence
    }

    private static func isTokenBoundary(
        _ end: String.Index,
        in text: String
    ) -> Bool {
        return end == text.endIndex || text[end].isWhitespace
            || (text[end].isPunctuation && text[end] != "_")
    }
}


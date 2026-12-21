//
//  NSImage+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月19日，星期六.
//

import AppKit

extension NSImage {

    static func make(named name: NSImage.Name) -> NSImage? {
        return NSImage(named: name)
    }
}

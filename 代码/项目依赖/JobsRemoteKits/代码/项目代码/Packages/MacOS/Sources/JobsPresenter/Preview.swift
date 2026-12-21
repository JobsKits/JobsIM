//
//  Preview.swift
//  JobsPresenter
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import AppKit
import ApplicationServices

// Bind to one visible PDF in Apple's Preview, including the exact focused AX window.
struct Preview: Equatable {
    let pid: pid_t
    let window: AXUIElement
    let document: String
    let title: String
    let number: CGWindowID
    let center: CGPoint

    static func == (
        lhs: Preview,
        rhs: Preview
    ) -> Bool {
        return lhs.pid == rhs.pid && CFEqual(lhs.window, rhs.window)
            && lhs.document == rhs.document && lhs.number == rhs.number
    }

    static func attribute(
        _ element: AXUIElement,
        _ name: String
    ) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    static func current(
        label: String,
        focused: Bool = true
    ) -> Preview? {
        let parts = label.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "window", parts[2] == "0",
              let number = CGWindowID(parts[1]), number != 0,
              AXIsProcessTrusted(), CGPreflightPostEventAccess(),
              let snapshots = CGWindowListCopyWindowInfo(.optionIncludingWindow, number) as? [[String: Any]],
              snapshots.count == 1, let snapshot = snapshots.first,
              snapshot[kCGWindowNumber as String] as? CGWindowID == number,
              snapshot[kCGWindowLayer as String] as? Int == 0,
              snapshot[kCGWindowIsOnscreen as String] as? Bool == true,
              let bounds = snapshot[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation: bounds),
              let owner = snapshot[kCGWindowOwnerPID as String] as? pid_t,
              let app = NSRunningApplication(processIdentifier: owner),
              !focused || NSWorkspace.shared.frontmostApplication?.processIdentifier == owner,
              app.bundleIdentifier == "com.apple.Preview",
              app.bundleURL?.standardizedFileURL.path == "/System/Applications/Preview.app" else {
            return nil
        }
        let pid = app.processIdentifier
        let process = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(process, 0.15)
        guard let windows = attribute(process, kAXWindowsAttribute) as? [AXUIElement] else {
            return nil
        }
        let matches = windows.filter { window in
            return windowFrame(window)?.integral == frame.integral
        }
        guard matches.count == 1, let window = matches.first,
              attribute(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
              let title = attribute(window, kAXTitleAttribute) as? String, !title.isEmpty,
              let document = attribute(window, kAXDocumentAttribute) as? String,
              let url = URL(string: document), url.isFileURL, url.pathExtension.lowercased() == "pdf" else {
            return nil
        }
        if focused {
            guard let active = attribute(process, kAXFocusedWindowAttribute), CFEqual(active, window) else {
                return nil
            }
        }
        return Preview(pid: pid,
                       window: window,
                       document: document,
                       title: title,
                       number: number,
                       center: CGPoint(x: frame.midX, y: frame.midY))
    }

    private static func windowFrame(_ window: AXUIElement) -> CGRect? {
        guard let rawPosition = attribute(window, kAXPositionAttribute),
              let rawSize = attribute(window, kAXSizeAttribute),
              CFGetTypeID(rawPosition) == AXValueGetTypeID(),
              CFGetTypeID(rawSize) == AXValueGetTypeID() else {
            return nil
        }
        var point = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(rawPosition as! AXValue, .cgPoint, &point),
              AXValueGetValue(rawSize as! AXValue, .cgSize, &size),
              size.width > 200, size.height > 200 else {
            return nil
        }
        return CGRect(origin: point, size: size)
    }

    static func events(_ operation: Navigation) -> [CGEvent] {
        switch operation {
        case .previous, .next:
            let key: CGKeyCode = operation == .previous ? 116 : 121
            guard let down = CGEvent(keyboardEventSource: nil,
                                     virtualKey: key,
                                     keyDown: true),
                  let up = CGEvent(keyboardEventSource: nil,
                                   virtualKey: key,
                                   keyDown: false) else {
                return []
            }
            return [down, up]
        case .up, .down:
            return []
        }
    }

    // Preview can ignore process-targeted wheel events. Move the document scrollbar
    // at the verified window center without moving the local user's mouse.
    private func scroll(_ operation: Navigation) {
        var node: AXUIElement?
        let app = AXUIElementCreateApplication(pid)
        guard AXUIElementCopyElementAtPosition(app, Float(center.x), Float(center.y), &node) == .success else {
            return
        }
        for _ in 0..<12 {
            guard let element = node, !CFEqual(element, window) else {
                return
            }
            if let raw = Self.attribute(element, kAXVerticalScrollBarAttribute),
               CFGetTypeID(raw) == AXUIElementGetTypeID() {
                let bar = raw as! AXUIElement
                guard let parent = Self.attribute(bar, kAXWindowAttribute), CFEqual(parent, window),
                      let current = Self.attribute(bar, kAXValueAttribute) as? Double,
                      Self.attribute(bar, kAXRoleAttribute) as? String == kAXScrollBarRole,
                      (0...1).contains(current), Self.current(label: label) == self else {
                    return
                }
                let change = operation == .up ? -0.015 : 0.015
                let next = min(1, max(0, current + change))
                AXUIElementSetAttributeValue(bar, kAXValueAttribute as CFString, next as CFNumber)
                return
            }
            guard let parent = Self.attribute(element, kAXParentAttribute),
                  CFGetTypeID(parent) == AXUIElementGetTypeID() else {
                return
            }
            node = (parent as! AXUIElement)
        }
    }

    var label: String {
        return "window:" + String(number) + ":0"
    }

    func send(_ operation: Navigation) {
        guard let actual = Preview.current(label: label), actual == self else {
            return
        }
        if operation == .up || operation == .down {
            actual.scroll(operation)
            return
        }
        for event in Self.events(operation) {
            event.flags = []
            event.location = actual.center
            event.postToPid(pid)
        }
    }
}

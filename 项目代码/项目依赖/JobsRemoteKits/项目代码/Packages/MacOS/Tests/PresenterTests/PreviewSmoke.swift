//
//  PreviewSmoke.swift
//  JobsPresenter
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import AppKit
import ApplicationServices
import XCTest
@testable import JobsPresenter

// Manual opt-in only. Dispatch is limited to a fresh Preview PID and this generated fixture.
final class PreviewSmoke: XCTestCase {
    private func waitUntil(_ predicate: () -> Bool) -> Bool {
        let until = Date().addingTimeInterval(5)
        repeat {
            RunLoop.current.run(until: Date().addingTimeInterval(0.10))
            if predicate() {
                return true
            }
        } while Date() < until

        return false
    }

    private func progress(
        _ item: AXUIElement,
        depth: Int = 0
    ) -> [Double] {
        guard depth < 10 else {
            return []
        }
        if Preview.attribute(item, kAXRoleAttribute) as? String == kAXScrollBarRole,
           Preview.attribute(item, kAXOrientationAttribute) as? String == kAXVerticalOrientationValue,
           let value = Preview.attribute(item, kAXValueAttribute) as? Double {
            return [value]
        }
        let children = Preview.attribute(item, kAXChildrenAttribute) as? [AXUIElement] ?? []
        return children.flatMap { child in
            return progress(child,
                            depth: depth + 1)
        }
    }

    func testGeneratedPDF() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["JR_PREVIEW_FIXTURE"] == "1")
        try XCTSkipUnless(AXIsProcessTrusted() && CGPreflightPostEventAccess())
        let existing = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Preview")
        let name = "JR-" + UUID().uuidString
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(name + ".pdf")
        var rect = CGRect(x: 0, y: 0, width: 550, height: 1200)
        let context = try XCTUnwrap(CGContext(file as CFURL, mediaBox: &rect, nil))
        for index in 1...8 {
            context.beginPDFPage(nil)
            context.setFillColor(CGColor(red: CGFloat(index) / 10, green: 0.55, blue: 0.55, alpha: 1))
            context.fill(rect.insetBy(dx: 32, dy: 32))
            context.endPDFPage()
        }
        context.closePDF()
        defer {
            try? FileManager.default.removeItem(at: file)
        }

        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        config.addsToRecentItems = false
        let url = URL(fileURLWithPath: "/System/Applications/Preview.app")
        var app: NSRunningApplication?
        NSWorkspace.shared.open([file],
                                withApplicationAt: url,
                                configuration: config) { application, _ in
            app = application
        }
        guard waitUntil({ app != nil }), let app else {
            return XCTFail("未能启动隔离文档")
        }
        try XCTSkipIf(existing.contains(app))
        app.activate(options: [])
        let process = AXUIElementCreateApplication(app.processIdentifier)
        func documentWindow() -> AXUIElement? {
            guard let windows = Preview.attribute(process, kAXWindowsAttribute) as? [AXUIElement],
                  windows.count == 1, let window = windows.first,
                  let title = Preview.attribute(window, kAXTitleAttribute) as? String, title.contains(name),
                  let document = Preview.attribute(window, kAXDocumentAttribute) as? String,
                  URL(string: document)?.resolvingSymlinksInPath().path == file.resolvingSymlinksInPath().path else {
                return nil
            }
            return window
        }
        defer {
            let windows = Preview.attribute(process, kAXWindowsAttribute) as? [AXUIElement]
            if documentWindow() != nil || windows?.isEmpty == true {
                app.terminate()
                _ = waitUntil({ app.isTerminated })
            }
        }
        guard waitUntil({ documentWindow() != nil }), let window = documentWindow(),
              let title = Preview.attribute(window, kAXTitleAttribute) as? String, title.contains(name) else {
            return XCTFail("无法核对测试窗口")
        }
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(process, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        guard waitUntil({ NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier }) else {
            return XCTFail("请保持生成的 PDF 位于前台")
        }
        XCTAssertNil(Preview.current(label: "other.pdf"))
        let info = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
        let matches = (info ?? []).compactMap { item -> JobsPresenter.Preview? in
            guard item[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier,
                  let number = item[kCGWindowNumber as String] as? CGWindowID else {
                return nil
            }
            let label = "window:" + String(number) + ":0"
            return Preview.current(label: label)
        }
        XCTAssertEqual(matches.count, 1)
        let target = try XCTUnwrap(matches.first)
        XCTAssertTrue(CFEqual(window, target.window))
        XCTAssertEqual(target.pid, app.processIdentifier)
        if ProcessInfo.processInfo.environment["JR_WINDOW_SMOKE"] == "1" {
            try runBrowserCheck(target: target,
                                title: title,
                                window: window,
                                app: app)
            return
        }
        let session = try XCTUnwrap(Presenter<JobsPresenter.Preview>())
        session.start(room: "fixture",
                      label: target.label)
        session.request()
        session.allow(target)
        defer {
            session.stop()
        }
        for (seq, action) in [Navigation.down, .next, .up, .previous].enumerated() {
            guard documentWindow() != nil, target == Preview.current(label: target.label) else {
                return XCTFail("目标窗口已改变")
            }
            let before = progress(window)
            let event = Message(type: "navigate",
                                room: "fixture",
                                label: nil,
                                operation: action,
                                grant: session.grant,
                                sequence: UInt32(seq + 1),
                                url: nil)
            session.refresh()
            session.perform(event,
                            selected: Preview.current(label: target.label)) { operation, preview in
                preview.send(operation)
            }
            let forward = action == .next || action == .down
            guard waitUntil({
                let after = self.progress(window)
                return before.count == after.count && zip(before, after).contains { old, new in
                    return forward ? new > old : new < old
                }
            }) else {
                return XCTFail("未确认滚动条改变 " + action.rawValue + "，可见滚动条数量 " + String(before.count))
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
            print("PASS Preview PDF", action.rawValue)
        }
    }

    private func runBrowserCheck(
        target: JobsPresenter.Preview,
        title: String,
        window: AXUIElement,
        app: NSRunningApplication
    ) throws {
        guard let script = ProcessInfo.processInfo.environment["JR_WINDOW_SCRIPT"],
              script.hasPrefix("/"),
              FileManager.default.isReadableFile(atPath: script) else {
            return XCTFail("请设置 JR_WINDOW_SCRIPT 为 JobsRemote 的.测试/浏览器/Window.mjs 绝对路径")
        }
        let test = Process()
        let pipe = Pipe()
        test.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        test.arguments = ["node", script, title, target.label]
        test.standardOutput = pipe
        let before = progress(window)
        try test.run()
        defer {
            if test.isRunning {
                test.terminate()
            }
        }
        let input = pipe.fileHandleForReading
        let first = String(decoding: input.availableData, as: UTF8.self)
        guard let pid = Int32(first.trimmingCharacters(in: .whitespacesAndNewlines)),
              waitUntil({ NSRunningApplication(processIdentifier: pid)?.executableURL?.lastPathComponent == "JobsPresenter" }) else {
            return XCTFail("测试助手未启动")
        }
        let helperAX = AXUIElementCreateApplication(pid)
        func press(_ name: String) -> Bool {
            guard let windows = Preview.attribute(helperAX, kAXWindowsAttribute) as? [AXUIElement],
                  windows.count == 1, let panel = windows.first,
                  let items = Preview.attribute(panel, kAXChildrenAttribute) as? [AXUIElement],
                  let button = items.first(where: {
                      Preview.attribute($0, kAXTitleAttribute) as? String == name
                          && Preview.attribute($0, kAXEnabledAttribute) as? Bool == true
                  }) else {
                return false
            }
            return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
        }
        guard waitUntil({ press("打开协作页面") }) else {
            return XCTFail("未就绪")
        }
        let result = String(decoding: input.availableData, as: UTF8.self)
        guard result.hasPrefix("paired") else {
            return XCTFail("浏览器没有完成配对")
        }
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        let process = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetAttributeValue(process, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        guard waitUntil({ Preview.current(label: target.label) == target && press("允许 30 秒") }) else {
            return XCTFail("未能核对生成的 PDF 与助手")
        }
        XCTAssertTrue(waitUntil({ self.progress(window) != before }))
        XCTAssertTrue(press("收回"))
        test.waitUntilExit()
        XCTAssertEqual(test.terminationStatus, 0)
    }
}

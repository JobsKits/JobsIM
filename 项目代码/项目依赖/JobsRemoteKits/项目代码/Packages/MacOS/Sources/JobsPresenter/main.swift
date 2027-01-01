//
//  main.swift
//  JobsPresenter
//
//  Created by Jobs on 2026年12月20日，星期日.
//

import AppKit
import ApplicationServices

final class Panel: NSObject, NSWindowDelegate {
    private let session = Presenter<Preview>()!
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 476, height: 196),
                                styleMask: [.titled, .closable, .nonactivatingPanel],
                                backing: .buffered,
                                defer: false)
    private let hint = NSTextField(wrappingLabelWithString: "")
    private let action = NSButton()
    private let deny = NSButton()
    private let stopButton = NSButton()
    private var lastPhase: UInt32?
    private var pending = false
    private var binding: Preview?

    func run() {
        panel.title = "JobsRemote · 预览 PDF 协助"
        panel.delegate = self
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        let title = NSTextField(labelWithString: "仅允许翻页和滚动")
        title.font = .boldSystemFont(ofSize: 18)
        title.frame = NSRect(x: 20, y: 145, width: 430, height: 28)
        hint.font = .systemFont(ofSize: 14)
        hint.frame = NSRect(x: 20, y: 60, width: 436, height: 80)
        panel.contentView?.addSubview(title)
        panel.contentView?.addSubview(hint)
        for (button, x, width, selector) in [(action, 14, 185, #selector(primary)),
                                             (deny, 207, 105, #selector(refuse)),
                                             (stopButton, 320, 142, #selector(stop))] {
            button.frame = NSRect(x: x, y: 12, width: width, height: 38)
            button.bezelStyle = .rounded
            button.target = self
            button.action = selector
            panel.contentView?.addSubview(button)
        }
        stopButton.title = "停止协助"
        for name in [NSWorkspace.willSleepNotification,
                     NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self,
                                                              selector: #selector(stop),
                                                              name: name,
                                                              object: nil)
        }
        Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            self?.update()
        }
        update()
        panel.center()
        panel.orderFrontRegardless()
    }

    private func emit(_ values: [String: Any]) {
        guard var data = try? JSONSerialization.data(withJSONObject: values) else {
            return
        }
        data.append(10)
        FileHandle.standardOutput.write(data)
    }

    @objc private func primary() {
        guard session.room != nil else {
            pending = true
            emit(["type": "ready"])
            return
        }
        guard session.phase == .requested else {
            return
        }
        guard let binding, let selected = Preview.current(label: session.label), selected == binding else {
            update()
            return
        }
        session.allow(selected)
        update()
    }

    @objc private func refuse() {
        session.revoke()
        update()
    }

    @objc private func stop() {
        if let room = session.room {
            emit(["type": "stop", "room": room])
        }
        pending = false
        lastPhase = nil
        binding = nil
        session.stop()
        update()
    }

    func windowWillClose(_ notification: Notification) {
        stop()
        NSApp.terminate(nil)
    }

    func receive(_ message: Message) {
        if message.type == "open", pending,
           let address = message.url, let url = URL(string: address),
           url.scheme == "https" || (url.scheme == "http" && url.host == "127.0.0.1") {
            NSWorkspace.shared.open(url)
            return
        }
        guard let room = message.room else {
            return
        }
        if message.type == "start", pending, let label = message.label {
            pending = false
            guard let selected = Preview.current(label: label,
                                                 focused: false) else {
                emit(["type": "stop", "room": room])
                return
            }
            binding = selected
            session.start(room: room,
                          label: label)
        }
        guard room == session.room else {
            return
        }
        switch message.type {
        case "request":
            session.request()
        case "navigate":
            session.perform(message,
                            selected: Preview.current(label: session.label)) { action, preview in
                preview.send(action)
            }
        case "heartbeat":
            session.refresh()
            lastPhase = nil
        case "stop":
            stop()
            return
        default:
            break
        }
        if session.room == nil {
            emit(["type": "stop", "room": room])
            binding = nil
            lastPhase = nil
        }
        update()
    }

    private func update() {
        var current: Preview?
        if session.room != nil {
            guard let binding,
                  Preview.current(label: session.label,
                                  focused: false) == binding else {
                stop()
                return
            }
            if session.phase == .requested || session.phase == .control {
                current = Preview.current(label: session.label)
            }
        }
        let room = session.room
        session.check(current)
        let phase = session.phase
        if let room, session.room == nil {
            binding = nil
            emit(["type": "stop", "room": room])
            lastPhase = nil
        }
        let waiting = phase == .requested
        let allowed = phase == .control
        action.isHidden = phase != .idle && !waiting
        action.isEnabled = phase == .idle || current != nil
        action.title = waiting ? "允许 30 秒" : "打开协作页面"
        deny.isHidden = !waiting && !allowed
        deny.title = waiting ? "拒绝" : "收回"
        stopButton.isHidden = phase == .idle
        switch phase {
        case .idle:
            hint.stringValue = "在系统“预览”中打开一份 PDF。点下方按钮，在浏览器中只选择该窗口。切换窗口会收回控制。"
        case .viewing:
            hint.stringValue = "未授权操作。观看者申请后，请切回共享的 PDF，在此确认。结束观看也可直接在浏览器停止共享。"
        case .requested:
            if let current {
                hint.stringValue = "有人请求操作《" + current.title + "》。请核对共享窗口，允许后对方可翻页和滚动。"
            } else if !AXIsProcessTrusted() || !CGPreflightPostEventAccess() {
                hint.stringValue = "系统未允许辅助功能或事件发送。只能观看，可拒绝本次请求。"
            } else {
                hint.stringValue = "请将所选的“预览”PDF 窗口移到最前。标题不匹配或窗口不可识别时无法授权。"
            }
        case .control:
            hint.stringValue = "已允许翻页和滚动，剩余 " + String(session.seconds) + " 秒。切换文档或失去焦点即收回。"
        }
        if let room = session.room, lastPhase != phase.rawValue {
            emit(["type": "state", "room": room, "phase": phase.rawValue, "grant": session.grant])
            lastPhase = phase.rawValue
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let panel = Panel()
panel.run()
DispatchQueue.global(qos: .userInitiated).async {
    while let line = readLine() {
        guard line.utf8.count < 4096,
              let message = try? JSONDecoder().decode(Message.self,
                                                      from: Data(line.utf8)) else {
            continue
        }
        DispatchQueue.main.async {
            panel.receive(message)
        }
    }
    DispatchQueue.main.async {
        NSApp.terminate(nil)
    }
}
app.run()

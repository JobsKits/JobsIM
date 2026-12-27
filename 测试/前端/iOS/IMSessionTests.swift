//
//  IMSessionTests.swift
//  JobsIMTests
//
//  Created by Jobs on 2026年11月15日，星期日.
//

import UIKit
import XCTest
import ImageIO
import UniformTypeIdentifiers
@testable import JobsIM   // JobsIM 应用测试入口
import JobsIMCore         // 即时通讯基础模型与协议
import JobsByUIKit        // UIKit 控件与配置封装
import JobsIMTransport    // 即时通讯请求与实例信任
import JobsAvatarHistory  // 头像历史组件

@MainActor
final class IMSessionTests: XCTestCase {

    func testExpandedAvatarCapsVerticalPullAtTheSafeArea() {
        let header = JobsAvatarHistoryHeader()
        let table = UITableView(frame: CGRect(x: 0,
                                              y: 0,
                                              width: 320,
                                              height: 640),
                                style: .plain)
        table.contentInset.top = 24
        header.attach(to: table)
        header.setContent(currentID: "current",
                          historyIDs: ["older"])
        let top = -table.adjustedContentInset.top
        table.contentOffset.y = top - 140
        header.updateScroll(table)
        header.endPull(in: table)
        XCTAssertTrue(header.isExpanded)
        XCTAssertEqual(table.contentOffset.y,
                       top,
                       accuracy: 0.01)

        table.contentOffset.y = top - 170
        header.updateScroll(table)
        XCTAssertEqual(table.contentOffset.y,
                       top,
                       accuracy: 0.01)

        table.contentOffset.y = top + 40
        header.updateScroll(table)
        XCTAssertEqual(table.contentOffset.y,
                       top + 40,
                       accuracy: 0.01)
        header.resetExpansion()
    }

    func testRetiredDemoConnectionRestoresPreviousServerWithoutSigningIn() throws {
        let suite = "retired-demo-test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
        }
        let demoDeployment = UUID().uuidString
        let originalDeployment = UUID().uuidString
        let previous = IMJSON.object([
            "address": .string("https://formal.example.test"),
            "profile": .string("previous-profile"),
            "deployment": .string(originalDeployment),
            "fingerprint": .string("system"),
            "restoreEpoch": .string("3"),
        ])
        let previousBytes = try JSONEncoder().encode(previous)
        let oldDemo = "https://retired-demo.example.test"
        defaults.set(oldDemo,
                     forKey: "demoEnvironmentURL")
        defaults.set("old-demo",
                     forKey: "demoEnvironmentProfile")
        defaults.set(demoDeployment,
                     forKey: "demoEnvironmentDeployment")
        defaults.set(previousBytes,
                     forKey: "demoPreviousConnection")
        defaults.set(oldDemo,
                     forKey: "instanceURL")
        defaults.set("old-demo",
                     forKey: "instanceProfile")
        defaults.set(demoDeployment,
                     forKey: "instanceDeployment")

        IMSession.migrateLegacyDemoConnection(defaults: defaults)

        XCTAssertEqual(defaults.string(forKey: "instanceURL"),
                       "https://formal.example.test")
        XCTAssertEqual(defaults.string(forKey: "instanceProfile"),
                       "previous-profile")
        XCTAssertEqual(defaults.string(forKey: "instanceDeployment"),
                       originalDeployment)
        XCTAssertEqual(defaults.string(forKey: "epoch:previous-profile"),
                       "3")
        XCTAssertTrue(defaults.bool(forKey: "accountSelectionRequired:previous-profile"))
        XCTAssertNil(defaults.object(forKey: "demoEnvironmentProfile"))
        XCTAssertNil(defaults.object(forKey: "demoPreviousConnection"))

        defaults.set(oldDemo,
                     forKey: "demoEnvironmentURL")
        defaults.set("old-demo",
                     forKey: "demoEnvironmentProfile")
        defaults.set(demoDeployment,
                     forKey: "demoEnvironmentDeployment")
        defaults.set(previousBytes,
                     forKey: "demoPreviousConnection")
        defaults.set("https://new.example.test",
                     forKey: "instanceURL")
        IMSession.migrateLegacyDemoConnection(defaults: defaults)
        XCTAssertEqual(defaults.string(forKey: "instanceURL"),
                       "https://new.example.test")
        XCTAssertNil(defaults.object(forKey: "demoPreviousConnection"))
    }

    func testIncomingRequestMediaPreservesPresentationOrderAndLegacyAttachment() {
        let movieID = UUID().uuidString.lowercased()
        let gifID = UUID().uuidString.lowercased()
        let attachment: IMJSON = .object(["id": .string(movieID), "name": .string("movie.mov")])
        let mixed: IMJSON = .object(["verificationAttachments": .array([attachment,
                                                                        .object(["id": .string(gifID), "contentType": .string("image/gif")]),
                                                                        attachment,
                                                                        .object(["id": .string("invalid")]),])])
        let ordered = IMIncomingContactRequestMedia.attachments(in: mixed)
        XCTAssertEqual(ordered.map(\.id),
                       [movieID,
                        gifID])
        XCTAssertEqual(ordered.map(\.isVideo),
                       [true,
                        false])
        XCTAssertEqual(ordered.map(\.isGIF),
                       [false,
                        true])
        let legacy: IMJSON = .object([
            "verificationAttachmentId": .string(gifID),
            "verificationAttachmentName": .string("animated.gif"),
            "verificationAttachmentType": .string("application/octet-stream"),
        ])
        XCTAssertEqual(IMIncomingContactRequestMedia.attachments(in: legacy).map(\.isGIF),
                       [true])
    }

    func testGroupLeaveConfirmationPlacesDestructiveActionOnLeft() throws {
        let dialog = IMGroupExitConfirmationVC(title: "Leave group",
                                               prompt: "A group",
                                               confirmTitle: "Leave") {}
        dialog.loadViewIfNeeded()
        dialog.view.frame = CGRect(x: 0,
                                   y: 0,
                                   width: 390,
                                   height: 844)
        dialog.view.layoutIfNeeded()
        func descendants(in view: UIView) -> [UIView] {
            return [view] + view.subviews.flatMap(descendants)
        }
        let buttons = descendants(in: dialog.view).compactMap {
            $0 as? UIButton
        }
        let leave = try XCTUnwrap(buttons.first {
            $0.accessibilityIdentifier == "group.exit.confirm"
        })
        let cancel = try XCTUnwrap(buttons.first {
            $0.accessibilityIdentifier == "group.exit.cancel"
        })
        let leaveFrame = leave.convert(leave.bounds,
                                       to: dialog.view)
        let cancelFrame = cancel.convert(cancel.bounds,
                                         to: dialog.view)
        XCTAssertGreaterThanOrEqual(leaveFrame.height,
                                    44)
        XCTAssertLessThan(leaveFrame.maxX,
                          cancelFrame.minX)
        XCTAssertEqual(leave.configuration?.baseForegroundColor,
                       UIColor.white)
    }

    func testChatPhotoPickerPreservesOriginalAnimatedGIF() throws {
        let gif = try XCTUnwrap(Data(base64Encoded:
            "R0lGODlhAQABAIAAAAAAAP///yH5BAAKAAAALAAAAAABAAEAAAICRAEAIfkEAAoAAAAsAAAAAAEAAQAAAgJMAQA7"))
        let source = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try gif.write(to: source)
        defer {
            try? FileManager.default.removeItem(at: source)
        }
        let selected = try XCTUnwrap(IMChatPhotoSelection.preferredType([UTType.data.identifier,
                                                                         UTType.jpeg.identifier,
                                                                         UTType.gif.identifier,]))
        XCTAssertEqual(selected,
                       .gif)
        let staged = try IMChatPhotoSelection.stage(source,
                                                    type: selected,
                                                    suggestedName: "animation")
        defer {
            try? FileManager.default.removeItem(at: staged.directory)
        }
        XCTAssertEqual(staged.messageType,
                       "image")
        XCTAssertEqual(staged.file.lastPathComponent,
                       "animation.gif")
        XCTAssertEqual(try Data(contentsOf: staged.file),
                       gif)
        let frames = try XCTUnwrap(CGImageSourceCreateWithURL(staged.file as CFURL,
                                                              nil))
        XCTAssertEqual(CGImageSourceGetCount(frames),
                       2)
        XCTAssertEqual(IMChatPhotoSelection.preferredType([UTType.quickTimeMovie.identifier]),
                       .quickTimeMovie)
    }

    func testChatVideoSelectionStagesFilesAboveTheLegacyLimit() throws {
        let source = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathExtension("mov")
        defer {
            try? FileManager.default.removeItem(at: source)
        }
        let size: UInt64 = 72 * 1024 * 1024
        try Data().write(to: source)
        let file = try FileHandle(forWritingTo: source)
        try file.truncate(atOffset: size)
        try file.close()
        let result = try IMChatPhotoSelection.stage(source,
                                                    type: .quickTimeMovie,
                                                    suggestedName: "album")
        defer {
            try? FileManager.default.removeItem(at: result.directory)
        }
        XCTAssertEqual(result.messageType,
                       "video")
        XCTAssertEqual(result.file.lastPathComponent,
                       "album.mov")
        XCTAssertEqual(try result.file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                       Int(size))
    }

    func testPendingVideoShowsOnlyItsProgressOrInterruptedBadge() throws {
        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        func descendant(
            _ identifier: String,
            parent: UIView
        ) -> UIView? {
            if parent.accessibilityIdentifier == identifier {
                return parent
            }
            return parent.subviews.lazy.compactMap {
                descendant(identifier,
                           parent: $0)
            }.first
        }
        let control = try XCTUnwrap(descendant("message.video.upload",
                                               parent: cell) as? UIButton)
        let badge = try XCTUnwrap(descendant("message.video.interrupted",
                                             parent: cell))
        let play = try XCTUnwrap(descendant("message.video.play",
                                            parent: cell))
        cell.showVideoUpload(.uploading(0.37))
        XCTAssertFalse(control.isHidden)
        XCTAssertTrue(badge.isHidden)
        XCTAssertTrue(play.isHidden)
        XCTAssertEqual(control.currentTitle,
                       "37%")
        let pauseLabel = control.accessibilityLabel
        cell.showVideoUpload(.paused(0.37))
        XCTAssertNotEqual(control.accessibilityLabel,
                          pauseLabel)
        XCTAssertEqual(control.accessibilityValue,
                       "37%")
        cell.showVideoUpload(.interrupted)
        XCTAssertTrue(control.isHidden)
        XCTAssertFalse(badge.isHidden)
        XCTAssertTrue(play.isHidden)
        cell.prepareForReuse()
        XCTAssertTrue(badge.isHidden)
    }

    func testCallBubblesPreserveDirectionOutcomeAndReuse() throws {
        let id = "jobsim-call:" + UUID().uuidString.lowercased()
        let item = IMJSON.object(["type": .string("text"),
                                  "clientMsgId": .string(id),
                                  "text": .string("[视频通话] 通话时长 01:03")])
        let voice = item.setting("text",
                                 .string("[语音通话] 已拒绝"))
        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        func labels(_ view: UIView) -> [UILabel] {
            return view.subviews.compactMap {
                $0 as? UILabel
            } + view.subviews.flatMap(labels)
        }
        func bubble(_ key: String) throws -> NSAttributedString {
            let value = IMStrings.text(key)
            return try XCTUnwrap(labels(cell).compactMap {
                $0.attributedText
            }.first {
                $0.string.contains(value)
            })
        }
        let message = try XCTUnwrap(IMCallMessage(item))
        XCTAssertTrue(message.video)
        XCTAssertTrue(message.preview.contains(IMStrings.text("composerVideoCall")))
        XCTAssertTrue(message.preview.hasSuffix("01:03"))
        cell.configure(item,
                       own: true)
        let outgoing = try bubble("callDuration")
        XCTAssertTrue(outgoing.string.hasSuffix("\u{FFFC}"))
        cell.prepareForReuse()
        cell.configure(voice,
                       own: false)
        let incoming = try bubble("callDeclined")
        XCTAssertTrue(incoming.string.hasPrefix("\u{FFFC}"))
        XCTAssertFalse(try XCTUnwrap(IMCallMessage(voice)).video)
        let plain = item.setting("clientMsgId",
                                 .string(UUID().uuidString))
        XCTAssertNil(IMCallMessage(plain))
        XCTAssertNil(IMCallMessage(item.setting("deleted",
                                                .bool(true))))
        XCTAssertNil(IMCallMessage(item.setting("contentUnavailable",
                                                .bool(true))))
        cell.configure(plain,
                       own: false)
        XCTAssertTrue(labels(cell).contains {
            $0.attributedText?.string == plain["text"].text
        })
    }

    func testChatMediaBubbleKeepsControlsAndPlainFileName() {
        func views(_ view: UIView) -> [UIView] {
            return view.isHidden ? [] : [view] + view.subviews.flatMap(views)
        }
        let fileName = "report-attachment.pdf"
        let attachment = IMJSON.object([
            "id": .string("message"), "attachmentId": .string("media"),
            "type": .string("video"), "text": .string("photo-library-video.mov"),
            "createdAt": .string("2026-11-29T12:00:00Z"),
        ])
        let cell = IMMessageCell(style: .default,
                                 reuseIdentifier: nil)
        cell.configure(attachment,
                       own: true)
        let videoViews = views(cell.observableMessageView)
        XCTAssertTrue(videoViews.contains {
            $0.accessibilityIdentifier == "message.video.play"
        })
        XCTAssertTrue(videoViews.contains {
            $0.accessibilityIdentifier == "message.metadata"
        })
        XCTAssertFalse(videoViews.compactMap {
            ($0 as? UILabel)?.text
        }.contains {
            $0.contains(attachment["text"].text)
        })
        cell.configure(attachment.setting("type",
                                          .string("file")).setting("text",
                                                                   .string(fileName)),
                       own: true)
        let fileViews = views(cell.observableMessageView)
        XCTAssertFalse(fileViews.contains {
            $0.accessibilityIdentifier == "message.video.play"
        })
        XCTAssertTrue(fileViews.compactMap {
            ($0 as? UILabel)?.text
        }.contains {
            $0.contains(fileName)
        })
        let legacy = attachment.setting("type",
                                        .null).setting("attachmentContentType",
                                                       .string("image/gif"))
        XCTAssertEqual(IMMessageCell.inlineMediaKind(legacy),
                       .image)
        XCTAssertNil(IMMessageCell.inlineMediaKind(legacy.setting("deleted",
                                                                  .bool(true))))
    }

    func testUploadedAvatarPosterReadsBothBundleVersionsWithoutVideoBytes() throws {
        let source = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: source)
        }
        let poster = Data([0xff,
                           0xd8,
                           0xff,
                           0xe0])
        for version in ["JIMV1",
                        "JIMV2"] {
            var bundle = Data(version.utf8) + Data([0,
                                                    0,
                                                    0,
                                                    UInt8(poster.count)])
            if version == "JIMV2" {
                bundle.append(contentsOf: [0,
                                           0,
                                           0,
                                           2])
            }
            bundle.append(poster)
            bundle.append(contentsOf: [1,
                                       2,
                                       3,
                                       4])
            try bundle.write(to: source)
            XCTAssertEqual(try IMAvatarLoader.uploadedVideoPoster(at: source),
                           poster)
        }
        try (Data("JIMV1".utf8) + Data([0,
                                        0,
                                        0,
                                        16]) + poster).write(to: source)
        XCTAssertNil(try IMAvatarLoader.uploadedVideoPoster(at: source))
    }

    func testUnreservedAvatarUploadRebasesOnlyUnrelatedProfileChanges() {
        let operation = IMJSON.object([
            "id": .string("same-request"), "expectedVersion": .string("7"),
            "expectedAvatarURL": .string("/api/avatars/original"),
        ])
        let concurrentEdit = IMJSON.object([
            "profileVersion": .string("8"), "displayName": .string("new nickname"),
            "avatarURL": .string("/api/avatars/original"),
        ])
        let retry = IMAvatarService.rebaseUnreservedUpload(operation,
                                                           onto: concurrentEdit)
        XCTAssertEqual(retry?["id"],
                       operation["id"])
        XCTAssertEqual(retry?["expectedVersion"],
                       .string("8"))
        XCTAssertNil(IMAvatarService.rebaseUnreservedUpload(operation,
                                                            onto: concurrentEdit.setting("avatarURL",
                                                                                         .string("/api/avatars/new"))))
        XCTAssertNil(IMAvatarService.rebaseUnreservedUpload(operation,
                                                            onto: concurrentEdit.setting("profileVersion",
                                                                                         .string("7"))))
        XCTAssertNil(IMAvatarService.rebaseUnreservedUpload(operation.setting("expectedAvatarURL",
                                                                              .null),
                                                            onto: concurrentEdit))
    }

    func testAvatarCancellationStopsOnlyItsOwnTransferAndDiscardsStagingOnce() {
        let transfer = IMAvatarService.Transfer()
        let other = IMAvatarService.Transfer()
        let file = Progress(totalUnitCount: 100)
        transfer.fileLoad = file
        transfer.encoding = Task {}
        transfer.upload = Task {}
        var discarded = 0
        transfer.discardStaged = {
            discarded += 1
        }
        transfer.cancel()
        transfer.cancel()
        XCTAssertTrue(transfer.cancelled)
        XCTAssertTrue(file.isCancelled)
        XCTAssertEqual(transfer.encoding?.isCancelled,
                       true)
        XCTAssertEqual(transfer.upload?.isCancelled,
                       true)
        XCTAssertEqual(discarded,
                       1)
        XCTAssertFalse(other.cancelled)
    }

    func testVideoUploadIndicatorShowsProgressAndResetsAtCompletion() {
        let indicator = IMAvatarUploadIndicator()
        XCTAssertTrue(indicator.isHidden)
        indicator.show(nil)
        XCTAssertFalse(indicator.isHidden)
        XCTAssertNil(indicator.accessibilityValue)
        indicator.show(0.45)
        let first = indicator.accessibilityValue
        XCTAssertNotNil(first)
        indicator.show(0.2)
        XCTAssertEqual(indicator.accessibilityValue,
                       first)
        indicator.hide()
        XCTAssertTrue(indicator.isHidden)
        indicator.show(nil)
        XCTAssertNil(indicator.accessibilityValue)
    }

    func testLogoEmptyButtonStartsTheInstalledPullRefresh() async throws {
        let table = UITableView.make()
        let refreshed = expectation(description: "The installed pull-down handler runs")
        IMUI.installPullRefresh(on: table) { [weak table] in
            refreshed.fulfill()
            table?.pullDownStop()
        }
        let empty = IMUI.emptyButton {
            table.pullDownStart()
        }
        let brand = try XCTUnwrap(UIImage.make(named: "Logo"))
        let image = try XCTUnwrap(empty.configuration?.image ?? empty.image(for: .normal))
        XCTAssertEqual(image.size,
                       brand.size)
        XCTAssertEqual(image.renderingMode,
                       .alwaysOriginal)
        XCTAssertEqual(empty.accessibilityIdentifier,
                       "empty.state")
        empty.performTap()
        await fulfillment(of: [refreshed],
                          timeout: 3)
    }

    func testDirectChatTitleUsesAuthorizedPeerEvenWhenConversationHasNoTitle() {
        let current = "11111111-1111-4111-8111-111111111111"
        let peer = "22222222-2222-4222-8222-222222222222"
        let person: IMJSON = .object([
            "id": .string(peer), "displayName": .string("小林"), "username": .string("lin"),
        ])
        let conversation: IMJSON = .object([
            "id": .string("33333333-3333-4333-8333-333333333333"),
            "kind": .string("direct"), "peer": person,
        ])
        XCTAssertEqual(IMChatVC.displayTitle(conversation: conversation,
                                             members: [],
                                             currentUserID: current),
                       "小林")
        let own: IMJSON = .object(["id": .string(current), "displayName": .string("本人")])
        let updated = person.setting("displayName",
                                     .string("小林的新昵称"))
        XCTAssertEqual(IMChatVC.displayTitle(conversation: conversation,
                                             members: [own,
                                                       updated],
                                             currentUserID: current),
                       "小林的新昵称")
        let unrelated: IMJSON = .object(["id": .string("other"), "displayName": .string("其他成员")])
        XCTAssertEqual(IMChatVC.displayTitle(conversation: conversation,
                                             members: [own,
                                                       unrelated],
                                             currentUserID: current),
                       "小林")
    }

    func testChatTitleKeepsGroupNameAndResolvesDirectMemberWithoutLeakingOwnName() {
        let current = "11111111-1111-4111-8111-111111111111"
        let own: IMJSON = .object(["id": .string(current), "displayName": .string("本人")])
        let peer: IMJSON = .object([
            "id": .string("22222222-2222-4222-8222-222222222222"), "username": .string("lin"),
        ])
        let group: IMJSON = .object([
            "id": .string("group-id"), "kind": .string("group"), "title": .string("项目群"), "peer": peer,
        ])
        XCTAssertEqual(IMChatVC.displayTitle(conversation: group,
                                             members: [own,
                                                       peer],
                                             currentUserID: current),
                       "项目群")
        let direct = group.setting("kind",
                                   .string("direct")).setting("peer",
                                                              .null).setting("title",
                                                                             .null)
        XCTAssertEqual(IMChatVC.displayTitle(conversation: direct,
                                             members: [own,
                                                       peer],
                                             currentUserID: current),
                       "lin")
        XCTAssertEqual(IMChatVC.displayTitle(conversation: direct,
                                             members: [own],
                                             currentUserID: current),
                       "group-id")
        let personal = direct.setting("kind",
                                      .string("self"))
        XCTAssertEqual(IMChatVC.displayTitle(conversation: personal,
                                             members: [peer,
                                                       own],
                                             currentUserID: current),
                       "本人")
    }

    func testContactsSyncNotificationDoesNotCancelItsRefreshOrRequestAgain() async throws {
        let contact: IMJSON = .object([
            "id": .string("11111111-1111-4111-8111-111111111111"),
            "displayName": .string("小林"),
        ])
        var refresh: IMContactsRefresh!
        var requests: [Bool] = []
        var displayed: [[IMJSON]] = []
        refresh = IMContactsRefresh(isCurrent: {
            true
        },
                                    load: { synchronize in
                                        requests.append(synchronize)
                                        // 模拟权威同步完成时同步发出的观察者通知，包括同轮通知风暴。
                                        for _ in 0..<20 {
                                            XCTAssertNil(refresh.projectionChanged())
                                        }
                                        XCTAssertFalse(Task.isCancelled)
                                        return [contact]
                                    },
                                    apply: {
                                        displayed.append($0)
                                    })
        let first = try XCTUnwrap(refresh.reload())
        await first.value
        XCTAssertEqual(requests,
                       [true])
        XCTAssertEqual(displayed,
                       [[contact]])

        // 后续外部投影通知只重新读取/补齐资料，不再触发一轮同步通知。
        let external = try XCTUnwrap(refresh.projectionChanged())
        await external.value
        XCTAssertEqual(requests,
                       [true,
                        false])
        XCTAssertEqual(displayed,
                       [[contact],
                        [contact]])
    }

    func testExplicitContactsRefreshSupersedesOldResultWithoutDroppingCurrentTask() async throws {
        var entered: AsyncStream<Int>.Continuation!
        let starts = AsyncStream<Int> {
            entered = $0
        }
        var iterator = starts.makeAsyncIterator()
        var pending: [CheckedContinuation<[IMJSON], Never>] = []
        var displayed: [[IMJSON]] = []
        var finished = 0
        let refresh = IMContactsRefresh(isCurrent: {
            true
        },
                                        load: { _ in
                                            return await withCheckedContinuation { continuation in
                                                pending.append(continuation)
                                                entered.yield(pending.count)
                                            }
                                        },
                                        apply: {
                                            displayed.append($0)
                                        },
                                        didFinish: {
                                            finished += 1
                                        })
        let first = try XCTUnwrap(refresh.reload())
        let firstStarted = await iterator.next()
        XCTAssertEqual(firstStarted,
                       1)
        let second = try XCTUnwrap(refresh.reload())
        let secondStarted = await iterator.next()
        XCTAssertEqual(secondStarted,
                       2)
        pending[0].resume(returning: [.object(["id": .string("old")])])
        await first.value
        XCTAssertTrue(displayed.isEmpty)
        XCTAssertEqual(finished,
                       0)
        XCTAssertNil(refresh.projectionChanged())
        let current: IMJSON = .object(["id": .string("current")])
        pending[1].resume(returning: [current])
        await second.value
        XCTAssertEqual(displayed,
                       [[current]])
        XCTAssertEqual(finished,
                       1)
        entered.finish()
    }

    func testContactsRefreshCannotPublishAfterNamespaceChangesOrScreenCancellation() async throws {
        var entered: AsyncStream<Void>.Continuation!
        let starts = AsyncStream<Void> {
            entered = $0
        }
        var iterator = starts.makeAsyncIterator()
        var pending: CheckedContinuation<[IMJSON], Never>?
        var current = true
        var displayed: [[IMJSON]] = []
        let refresh = IMContactsRefresh(isCurrent: {
            current
        },
                                        load: { _ in
                                            return await withCheckedContinuation { continuation in
                                                pending = continuation
                                                entered.yield(())
                                            }
                                        },
                                        apply: {
                                            displayed.append($0)
                                        })
        let first = try XCTUnwrap(refresh.reload())
        _ = await iterator.next()
        current = false
        pending?.resume(returning: [.object(["id": .string("previous-account")])])
        await first.value
        XCTAssertTrue(displayed.isEmpty)
        XCTAssertNil(refresh.reload())

        current = true
        let second = try XCTUnwrap(refresh.reload())
        _ = await iterator.next()
        refresh.cancel()
        pending?.resume(returning: [.object(["id": .string("hidden-screen")])])
        await second.value
        XCTAssertTrue(displayed.isEmpty)
        entered.finish()
    }

    func testReadableThemeColorsKeepAccentAndWhitePrimaryTextDistinct() throws {
        func luminance(
            _ color: UIColor,
            traits: UITraitCollection
        ) throws -> Double {
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            var alpha: CGFloat = 0
            let resolved = color.resolvedColor(with: traits)
            XCTAssertTrue(resolved.getRed(&red,
                                          green: &green,
                                          blue: &blue,
                                          alpha: &alpha))
            XCTAssertEqual(alpha,
                           1)
            let linear = [red,
                          green,
                          blue].map { channel -> Double in
                              let value = Double(channel)
                              return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055,
                                                                            2.4)
                          }
            return linear[0] * 0.2126 + linear[1] * 0.7152 + linear[2] * 0.0722
        }
        func contrast(
            _ foreground: UIColor,
            _ background: UIColor,
            traits: UITraitCollection
        ) throws -> Double {
            let first = try luminance(foreground,
                                      traits: traits)
            let second = try luminance(background,
                                       traits: traits)
            return (max(first,
                        second) + 0.05) / (min(first,
                                               second) + 0.05)
        }
        for style in [UIUserInterfaceStyle.light,
                      .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            for background in [IMUI.background,
                               IMUI.panel] {
                for foreground in [IMUI.foreground,
                                   IMUI.secondary,
                                   IMUI.green] {
                    XCTAssertGreaterThanOrEqual(try contrast(foreground,
                                                             background,
                                                             traits: traits),
                                                4.5)
                }
            }
            XCTAssertGreaterThanOrEqual(try contrast(.white,
                                                     IMUI.greenFill,
                                                     traits: traits),
                                        4.5)
        }
    }

    func testReadOnlyDoesNotQueueOrConsumeDraft() async throws {
        let session = IMSession.shared
        let ns = session.namespace
        let id = UUID().uuidString
        let draft = IMJSON.object(["id": .string(id), "text": .string("Keep my draft")])
        try session.store.save([.object(["id": .string(id), "readOnly": .bool(true)])],
                               collection: "conversations",
                               namespace: ns)
        try session.store.save([draft],
                               collection: "drafts",
                               namespace: ns)
        let pending = try session.store.pending(namespace: ns)
        defer {
            try? session.store.remove(id,
                                      collection: "conversations",
                                      namespace: ns)
            try? session.store.remove(id,
                                      collection: "drafts",
                                      namespace: ns)
        }
        do {
            try await session.send("Keep my draft",
                                   conversation: id,
                                   didEnqueue: {
                                       XCTFail("Read-only intent committed")
                                   })
            XCTFail("Read-only send accepted")
        } catch let error as IMAPIError {
            XCTAssertEqual(error.code,
                           "CONVERSATION_READ_ONLY")
        }
        XCTAssertEqual(try session.store.pending(namespace: ns),
                       pending)
        XCTAssertTrue(try session.store.list("drafts",
                                             namespace: ns).contains(draft))
    }
    func testInputMayClearOnlyAfterOutboxCommit() async throws {
        let session = IMSession.shared
        let originalDemo = session.demo
        session.demo = true
        let ns = session.namespace
        let id = UUID().uuidString
        var committed = false
        defer {
            try? session.store.remove(id,
                                      collection: "messages:" + id,
                                      namespace: ns)
            session.demo = originalDemo
        }
        try await session.send("Commit before clearing",
                               conversation: id,
                               clientID: id,
                               didEnqueue: {
                                   committed =
                    (try? session.store.pending(namespace: ns))?.contains {
                        $0["clientMsgId"].text == id
                    }
                    == true
                               })
        XCTAssertTrue(committed)
        XCTAssertFalse(try session.store.pending(namespace: ns).contains {
            $0["clientMsgId"].text == id
        })
        XCTAssertTrue(
            try session.store.list("messages:" + id,
                                   namespace: ns).contains {
                                       $0["clientMsgId"].text == id
                                   })
    }
}

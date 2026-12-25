import XCTest
import UIKit
@testable import IPhoneAgent

/// 246: WeChat's own caret in its field — the keyboard up as a WeChat chat opens is that field's.
/// - echo246-field-*.jpg: the iPad's screen (960×1280) painted chat-grey but for WeChat's input bar (x 0–455, y 889–960)
///   as it was at 12-11 02:58 台北 with 小藍's keyboard up: its caret on (caret), blinked off (caret-off), and after
///   WeCom's field was clicked (wecom-focused). The input bar only, no chat in them.
@MainActor final class Build246Tests: XCTestCase {
    private func pixels(_ name: String) throws -> WatchOCR.Pixels {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: url)))
    }
    private let weChat = CGRect(x: 0, y: 0, width: 0.474, height: 1)

    func testWeChatsCaretInItsFieldIsSeen() throws {
        let at = try XCTUnwrap(Vision.wechatCaret(try pixels("echo246-field-caret"), in: weChat))
        XCTAssertEqual(Double(at.x), 0.072, accuracy: 0.004)
        XCTAssertEqual(Double(at.y), 0.718, accuracy: 0.006)
    }

    func testNoCaretWhenItBlinkedOffOrTheKeyboardIsWeComs() throws {
        XCTAssertNil(Vision.wechatCaret(try pixels("echo246-field-caret-off"), in: weChat))
        XCTAssertNil(Vision.wechatCaret(try pixels("echo246-field-wecom-focused"), in: weChat))
        // the other window's half of the same screen: nothing there
        XCTAssertNil(Vision.wechatCaret(try pixels("echo246-field-caret"), in: CGRect(x: 0.526, y: 0, width: 0.474, height: 1)))
    }

    /// 246: on a send right after my line to the same chat the field is not emptied; a WeCom group's quote still is.
    func testTheFieldIsNotEmptiedRightAfterMyLastLineThere() {
        XCTAssertTrue(XiaoLanPanes.clearsField(quoted: false, followOn: false, wework: true, atInField: false, weComGroup: true))
        XCTAssertFalse(XiaoLanPanes.clearsField(quoted: false, followOn: true, wework: true, atInField: false, weComGroup: true))
        XCTAssertFalse(XiaoLanPanes.clearsField(quoted: false, followOn: true, wework: false, atInField: false, weComGroup: false))
        XCTAssertTrue(XiaoLanPanes.clearsField(quoted: true, followOn: true, wework: true, atInField: false, weComGroup: true))
        XCTAssertFalse(XiaoLanPanes.clearsField(quoted: true, followOn: false, wework: false, atInField: false, weComGroup: false))
        XCTAssertFalse(XiaoLanPanes.clearsField(quoted: true, followOn: false, wework: true, atInField: false, weComGroup: false))
    }

    /// 246: a call taken on another device is a call's record, no message; a person's sentence with the words still is.
    func testACallTakenOnAnotherDeviceIsNoMessage() {
        XCTAssertTrue(WatchOCR.callRecord("コ已在其他裝置接聽"))
        XCTAssertTrue(WatchOCR.callRecord("已在其他设备接听"))
        XCTAssertTrue(WatchOCR.callRecord("し 已在其他設備接聽"))
        XCTAssertEqual(WatchOCR.withoutUIWords("コ已在其他裝置接聽"), "")
        XCTAssertFalse(WatchOCR.callRecord("我已在其他设备接听了你再打一次试试"))
    }

    /// 246: the owner's settings for this iPad, sent by the server as order 391, written on the spot and answered.
    func testTheOwnersSettingsForThisIPadAreWrittenAndAnswered() throws {
        let d = try XCTUnwrap(UserDefaults(suiteName: "build246-settings"))
        d.removePersistentDomain(forName: "build246-settings")
        d.set(true, forKey: WatchSettings.weworkOnKey)
        var r = XiaoLanDeviceSettings.apply(["wechat_watch": false, "hand_pause_s": 50, "my_names": ["主人", " 小蓝 "]], to: d)
        XCTAssertEqual(r.refused, [])
        XCTAssertEqual(r.changed.count, 3)
        XCTAssertTrue(d.bool(forKey: WatchSettings.wechatOffKey))
        XCTAssertEqual(d.integer(forKey: WatchSettings.handPauseKey), 60)  // the page's nearest choice
        XCTAssertEqual(d.string(forKey: WatchSettings.myNamesKey), "主人\n小蓝")
        // both apps left unwatched: nothing written, the owner told why
        r = XiaoLanDeviceSettings.apply(["wework_watch": false], to: d)
        XCTAssertEqual(r.changed, [])
        XCTAssertTrue(d.bool(forKey: WatchSettings.weworkOnKey))
        // a number is no on/off, an empty name list is refused, an unknown key is named
        r = XiaoLanDeviceSettings.apply(["wechat_watch": 1, "my_names": [], "owner": "x"], to: d)
        XCTAssertEqual(r.changed, [])
        XCTAssertEqual(r.refused.count, 3)
        XCTAssertTrue(d.bool(forKey: WatchSettings.wechatOffKey))
    }

    /// 246: order 391 is taken as settings and answered with what changed.
    func testOrder391IsTheOwnersSettings() {
        let packet = #"{"socketType":2,"messageId":"m391","list":[{"type":391,"settings":{"hand_pause_s":15}}]}"#
        let got = ChatToolLink.incoming(packet, app: .wechat)
        XCTAssertEqual(got.orders.count, 1)
        guard case .settings(let raw) = got.orders.first else { return XCTFail("not settings: \(got.orders)") }
        XCTAssertTrue(raw.contains("hand_pause_s"))
    }

    /// 12-11 00:26Z, WeChat's search for 测试群 as the iPad read it: the group under 最常使用 with its head count is the
    /// result; 搜索网络结果's rows are never one, even read without the magnifier's Q.
    func testASearchedGroupWithItsHeadCountIsFoundAndWebRowsAreNot() {
        func p(_ text: String, x: CGFloat = 0.1, y: CGFloat) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: text, box: CGRect(x: x, y: y, width: 0.25, height: 0.022))
        }
        let bar = p("小藍 已填入：测试群", x: 0.3, y: 0.86)
        let page = [[p("Q测试群", y: 0.05)], [p("最常使用", x: 0.02, y: 0.11)], [p("测试群（5）", y: 0.16)], [p("群聊", y: 0.19)],
                    [p("群聊", x: 0.02, y: 0.245)], [p("企微测试群（6）Q", y: 0.30)], [p("六搜索网络结果", x: 0.02, y: 0.37)],
                    [p("测试群", y: 0.42)], [p("测试群组", y: 0.49)], [bar]]
        XCTAssertEqual(Double(XiaoLanPanes.searchResult("测试群", page)?.y ?? 0), 0.171, accuracy: 0.001)
        XCTAssertEqual(Double(XiaoLanPanes.searchResult("企微测试群", page)?.y ?? 0), 0.311, accuracy: 0.001)
        let webOnly = [[p("Q测试群", y: 0.05)], [p("搜索网络结果", x: 0.02, y: 0.2)], [p("测试群", y: 0.25)], [bar]]
        XCTAssertNil(XiaoLanPanes.searchResult("测试群", webOnly), "a web search row is no chat")
        let records = [[p("聊天记录", x: 0.02, y: 0.2)], [p("测试群", y: 0.25)], [bar]]
        XCTAssertNil(XiaoLanPanes.searchResult("测试群", records), "a chat-record row opens the records, not the chat")
    }

    /// 247 (owner 12-11): blacklist synced on heartbeat (exact + shortened keyword), mixed-script call records & bare call previews ignored, backfill only on groups.
    func test247BlacklistCallPreviewAndGroupOnlyBackfillHelpers() throws {
        // 1. Mixed-script call record & bare call preview
        XCTAssertTrue(WatchOCR.callRecord("コ已在其他装置接听"))
        XCTAssertTrue(WatchOCR.isCallPreview("视频通话］"))
        XCTAssertTrue(WatchOCR.isCallPreview("[语音通话]"))
        XCTAssertFalse(WatchOCR.isCallPreview("今晚聚餐已取消，改明天吧"))
        // 2. Private chat has group == false (paneBackfill only runs when group == true)
        XCTAssertFalse(WatchOCR.titled("爸爸").group)
        XCTAssertTrue(WatchOCR.titled("示例课堂高级课程售后群（92）").group)
        // 3. Blacklist exact & shortened keyword matching
        XCTAssertTrue(WatchSettings.isNeverReply("爸爸", in: ["爸爸", "妈妈"]))
        XCTAssertTrue(WatchSettings.isNeverReply("示例课堂高级课程售后群", in: ["售后群"]))
        XCTAssertFalse(WatchSettings.isNeverReply("测试群", in: ["爸爸", "妈妈"]))
        // 4. CloudSync.heard saves never_reply from heartbeat reply
        let d = try XCTUnwrap(UserDefaults(suiteName: "build247-blacklist"))
        d.removePersistentDomain(forName: "build247-blacklist")
        let tmp = FileManager.default.temporaryDirectory
        let sync = CloudSyncRunner(support: tmp, documents: tmp, frames: tmp, logFile: tmp.appendingPathComponent("t.log"), build: "247", defaults: d)
        sync.heard(["never_reply": ["爸爸", "妈妈"]])
        XCTAssertEqual(d.stringArray(forKey: WatchSettings.neverReplyKey), ["爸爸", "妈妈"])
    }

    /// 248 (12-11, Echo 247): coral badge on a darker-red avatar (CONTACT_EXAMPLE) detaches cleanly even alongside another
    /// badged chat, dark-red firework avatar (爸爸) is rejected, ignored blacklisted rows never block 244's fallback,
    /// and a muted personal group's bell (「A」) is never misclassified as a WeCom group.
    func test248RedAvatarCoralBadgeBlacklistFallbackAndMutedPersonalGroup() throws {
        // 1. Muted personal WeChat group (grey mute bell OCR'd as A) vs WeCom group (Q/0/9/QA/◎)
        XCTAssertFalse(XiaoLanPanes.weComGroupTitle("CHIME_GROUP_EXAMPLE（92）A"))
        XCTAssertFalse(XiaoLanPanes.weComGroupTitle("测试群(6)"))
        XCTAssertTrue(XiaoLanPanes.weComGroupTitle("企微测试群（7）Q"))
        XCTAssertTrue(XiaoLanPanes.weComGroupTitle("企微测试群（7）0"))
        XCTAssertTrue(XiaoLanPanes.weComGroupTitle("企微测试群（7）9"))
        XCTAssertTrue(XiaoLanPanes.weComGroupTitle("示例Abc社群-1群（498）QA"))
        XCTAssertTrue(XiaoLanPanes.weComGroupTitle("Echo201测试群企微（3）◎…"))
        let listRows = [[CandidatePicker.Piece(text: "CHIME_GROUP_EXAMPLEA", box: CGRect(x: 0.22, y: 0.2, width: 0.3, height: 0.02))],
                        [CandidatePicker.Piece(text: "企微测试群Q", box: CGRect(x: 0.22, y: 0.3, width: 0.2, height: 0.02))]]
        XCTAssertFalse(XiaoLanPanes.weComGroupRow(listRows, name: "CHIME_GROUP_EXAMPLE"))
        XCTAssertTrue(XiaoLanPanes.weComGroupRow(listRows, name: "企微测试群"))

        // 2. Coral badge (#FA5151) on darker-red avatar (CONTACT_EXAMPLE) vs dark-red firework avatar (爸爸) vs same-coral avatar
        let W: CGFloat = 454, H: CGFloat = 1155
        let tops: [CGFloat] = [0.22, 0.36, 0.50, 0.64]
        let names = ["DEMO_COMMUNITY", "CONTACT_EXAMPLE", "爸爸", "纯珊瑚红头像未读"]
        let badgeCoral: (CGFloat, CGFloat, CGFloat) = (240, 84, 84)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let jpeg = UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: format).jpegData(withCompressionQuality: 0.9) { ctx in
            let c = ctx.cgContext
            func fill(_ r: CGRect, _ rgb: (CGFloat, CGFloat, CGFloat), round: CGFloat = 0) {
                c.setFillColor(red: rgb.0 / 255, green: rgb.1 / 255, blue: rgb.2 / 255, alpha: 1)
                c.addPath(UIBezierPath(roundedRect: r, cornerRadius: round).cgPath)
                c.fillPath()
            }
            fill(CGRect(x: 0, y: 0, width: W, height: H), (255, 255, 255))
            for (k, t) in tops.enumerated() {
                let avatar = CGRect(x: 19, y: (t - 0.03) * H, width: 67, height: 65)
                let corner = CGPoint(x: avatar.maxX, y: avatar.minY)
                switch k {
                case 0: // normal grey avatar + coral badge
                    fill(avatar, (160, 160, 160), round: 6)
                    fill(CGRect(x: corner.x - 11, y: corner.y - 11, width: 22, height: 22), badgeCoral, round: 11)
                    fill(CGRect(x: corner.x - 2, y: corner.y - 5, width: 4, height: 10), (255, 255, 255))
                case 1: // CONTACT_EXAMPLE: darker crimson avatar (221, 75, 50) + coral badge (240, 84, 84)
                    fill(avatar, (221, 75, 50), round: 6)
                    fill(CGRect(x: corner.x - 11, y: corner.y - 11, width: 22, height: 22), badgeCoral, round: 11)
                    fill(CGRect(x: corner.x - 2, y: corner.y - 5, width: 4, height: 10), (255, 255, 255))
                case 2: // 爸爸: dark orange-red firework spark (209, 70, 54) in top-right, NO badge
                    fill(avatar, (30, 30, 30), round: 6)
                    fill(CGRect(x: corner.x - 18, y: corner.y + 4, width: 16, height: 12), (209, 70, 54), round: 4)
                case 3: // hardest case: avatar is exact badge coral (240, 84, 84) + badge merged into it
                    fill(avatar, badgeCoral, round: 6)
                    fill(CGRect(x: corner.x - 11, y: corner.y - 11, width: 22, height: 22), badgeCoral, round: 11)
                default: break
                }
            }
        }
        let image = try XCTUnwrap(Vision.image(jpeg))
        typealias P = CandidatePicker.Piece
        var rows: [[P]] = []
        for (k, t) in tops.enumerated() {
            rows.append([P(text: names[k], box: CGRect(x: 0.22, y: t - 0.01, width: 0.3, height: 0.02))])
            rows.append([P(text: "你好呀", box: CGRect(x: 0.22, y: t + 0.015, width: 0.2, height: 0.02))])
        }
        let red: (CGRect) -> Double = { Vision.redShare(image, in: $0) }
        let shape: (CGRect) -> Double = { Vision.markRedShare(image, in: $0) }

        // CONTACT_EXAMPLE's coral badge is caught directly alongside DEMO_COMMUNITY; 爸爸's firework is rejected!
        XCTAssertEqual(XiaoLanPanes.marked(rows, red: red, shape: shape).map(\.name), ["DEMO_COMMUNITY", "CONTACT_EXAMPLE"])

        // An ignored chat with a real badge already accounts for the unread count.
        let title = [P(text: "微信（1）", box: CGRect(x: 0.42, y: 0.043, width: 0.16, height: 0.02))]
        let onlySameCoralAndBlacklisted = rows.filter { r in
            r.contains { ["DEMO_COMMUNITY", "纯珊瑚红头像未读"].contains($0.text) }
            || r.contains { $0.text == "你好呀" && (abs(Double($0.box.minY) - (tops[0] + 0.015)) < 0.001 || abs(Double($0.box.minY) - (tops[3] + 0.015)) < 0.001) }
        } + [title]
        XCTAssertEqual(XiaoLanPanes.marked(onlySameCoralAndBlacklisted, red: red, shape: shape,
                                           ignore: { $0 == "DEMO_COMMUNITY" }).map(\.name),
                       [])
    }

    /// 249 (owner 12-11): ordinary non-chime-in groups without @owner never auto-open links/media, heartbeat syncs
    /// chime_in_groups + chime_in_enabled, and link/document reading is capped at 6 screens.
    func test249GroupMediaGateChimeInHeartbeatSyncAndScrollCap() throws {
        // 1. Private chats always allow auto-opening media
        XCTAssertTrue(WatchSettings.shouldAutoOpenMedia(group: false, chat: "任意好友", atMe: false, chimeIn: [], enabled: false))
        // 2. Ordinary ad group without @owner is blocked from auto-opening spam links/cards/media
        XCTAssertFalse(WatchSettings.shouldAutoOpenMedia(group: true, chat: "示例百科招聘求职便民信息群", atMe: false,
                                                         chimeIn: ["测试群", "售后群"], enabled: true))
        // 3. @owner in any group still opens media
        XCTAssertTrue(WatchSettings.shouldAutoOpenMedia(group: true, chat: "示例百科招聘求职便民信息群", atMe: true,
                                                        chimeIn: ["测试群"], enabled: true))
        // 4. Chime-in group (including shortened keyword) opens media when chime_in_enabled is true
        XCTAssertTrue(WatchSettings.shouldAutoOpenMedia(group: true, chat: "示例课堂高级课程售后群", atMe: false,
                                                        chimeIn: ["售后群"], enabled: true))
        XCTAssertFalse(WatchSettings.shouldAutoOpenMedia(group: true, chat: "示例课堂高级课程售后群", atMe: false,
                                                         chimeIn: ["售后群"], enabled: false))
        // 5. Heartbeat sync stores chime_in_groups and chime_in_enabled
        let d = try XCTUnwrap(UserDefaults(suiteName: "build249-chimein"))
        d.removePersistentDomain(forName: "build249-chimein")
        let tmp = FileManager.default.temporaryDirectory
        let sync = CloudSyncRunner(support: tmp, documents: tmp, frames: tmp, logFile: tmp.appendingPathComponent("t.log"), build: "249", defaults: d)
        sync.heard(["chime_in_groups": ["测试群", "售后群"], "chime_in_enabled": true])
        XCTAssertEqual(d.stringArray(forKey: WatchSettings.chimeInGroupsKey), ["测试群", "售后群"])
        XCTAssertTrue(d.bool(forKey: WatchSettings.chimeInEnabledKey))
        // 6. Link/article scroll cap is 6 screens
        XCTAssertEqual(XiaoLanMediaFind.scrollMost, 6)
    }

    /// 250 (owner 12-11): only WeCom groups present on the right-side WeCom pane defer to WeCom; WeChat-only external
    /// WeCom groups (absent from WeCom's pane) are handled and reported normally by WeChat.
    func test250SharedWeComGroupDefersToWeComWhileWeChatOnlyExternalGroupRunsOnWeChat() {
        let rightPane: Set<String> = ["企微测试群", "示例联盟【流量获客】"]
        let history = ["wework|示例联盟【流量交易所】026", "wechat|STUDY_GROUP_EXAMPLE"]
        XCTAssertTrue(XiaoLanPanes.isSharedWeComGroup("企微测试群", weworkSeen: rightPane, historyKeys: history))
        XCTAssertTrue(XiaoLanPanes.isSharedWeComGroup("示例联盟【流量获客】", weworkSeen: rightPane, historyKeys: history))
        XCTAssertTrue(XiaoLanPanes.isSharedWeComGroup("示例联盟【流量交易所】026", weworkSeen: rightPane, historyKeys: history))
        XCTAssertFalse(XiaoLanPanes.isSharedWeComGroup("STUDY_GROUP_EXAMPLE", weworkSeen: rightPane, historyKeys: history))
        XCTAssertFalse(XiaoLanPanes.isSharedWeComGroup("示例Abc社群-1群", weworkSeen: rightPane, historyKeys: history))
    }
}

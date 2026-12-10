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
        var r = XiaoLanDeviceSettings.apply(["wechat_watch": false, "hand_pause_s": 50, "my_names": ["蓝海乐", " 小蓝 "]], to: d)
        XCTAssertEqual(r.refused, [])
        XCTAssertEqual(r.changed.count, 3)
        XCTAssertTrue(d.bool(forKey: WatchSettings.wechatOffKey))
        XCTAssertEqual(d.integer(forKey: WatchSettings.handPauseKey), 60)  // the page's nearest choice
        XCTAssertEqual(d.string(forKey: WatchSettings.myNamesKey), "蓝海乐\n小蓝")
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
}

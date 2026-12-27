import XCTest
@testable import IPhoneAgent

/// 264: a private chat's reply is not typed when the owner has answered the line it is for by hand meanwhile
/// (XiaoLanSelf.ownerAnsweredAfter; 阿纯's chat, 12-18 06:47Z — the names here are made up).
@MainActor final class Build264Tests: XCTestCase {
    private let friend = "老乙"
    private let now = 1_000_000.0

    private func theirs(_ text: String) -> WatchReport.Line { WatchReport.Line(sender: friend, text: text, mine: false) }
    private func mine(_ text: String) -> WatchReport.Line { WatchReport.Line(sender: "", text: text, mine: true) }
    private func typed(_ text: String, ago: Double = 20) -> XiaoLanSelf.Sent {
        XiaoLanSelf.Sent(app: .wechat, chat: friend, text: text, at: now - ago)
    }
    private func under(_ asked: String, _ lines: [WatchReport.Line], typed: [XiaoLanSelf.Sent] = [],
                       other: [XiaoLanSelf.Sent] = []) -> [String] {
        XiaoLanSelf.ownerAnsweredAfter(asked: asked, lines: lines, chat: friend, app: .wechat, typed: typed, otherOrders: other, now: now)
    }

    func testTheOwnersWordsByHandUnderTheLineLeaveTheReplyUnsent() {
        let lines = [theirs("在外面呢"), theirs("你下午过来我这边呗"), mine("我一会儿给你打电话说")]
        XCTAssertEqual(under("你下午过来我这边呗", lines), ["我一会儿给你打电话说"])
    }

    func testTheOwnersVoiceNoteCountsItIsNeverXiaoLans() {
        let lines = [theirs("你下午过来我这边呗"), mine("[语音] 6\""), theirs("[语音] 17\"")]
        XCTAssertEqual(under("你下午过来我这边呗", lines), ["[语音] 6\""], "a line of theirs after his does not change that he answered")
    }

    func testXiaoLansOwnReplyUnderTheLineIsNotTheOwners() {
        // two lines asked one after the other; the answer to the first was typed after the second came in
        let lines = [theirs("在吗"), theirs("你下午过来我这边呗"), mine("在，啥事")]
        XCTAssertEqual(under("你下午过来我这边呗", lines, typed: [typed("在，啥事")]), [])
        XCTAssertEqual(under("你下午过来我这边呗", lines, typed: [typed("在，啥事?")]), [], "read a little differently")
    }

    func testWhatTheOwnerSaidBeforeTheLineIsNoAnswerToIt() {
        let lines = [mine("晚上打给你"), theirs("好"), theirs("你下午过来我这边呗")]
        XCTAssertEqual(under("你下午过来我这边呗", lines), [])
    }

    func testTheLineNotOnTheWindowTheReplyGoesAsBefore() {
        let lines = [theirs("别的话"), mine("我一会儿给你打电话说")]
        XCTAssertEqual(under("你下午过来我这边呗", lines), [])
        XCTAssertEqual(under("", lines), [], "no line kept with the reply (a group's, an order)")
    }

    func testAVoiceNoteReportedWithItsWordsIsFoundByItsOwnText() {
        let asked = "[语音] 14\" （小蓝没能打开看：语音菜单里没有「转文字」（可能已经转过））"
        let lines = [theirs("[语音] 17\""), mine("[语音] 6\""), theirs("[语音] 14\""), mine("[语音] 8\"")]
        XCTAssertEqual(under(asked, lines), ["[语音] 8\""])
        // 「[语音] 1"」 is not the 14-second note
        XCTAssertEqual(under(asked, [theirs("[语音] 1\""), mine("[语音] 8\"")]), [])
    }

    func testTheLastLineThatIsItIsTheOneMeant() {
        // the same word twice: what is under the later one counts
        let lines = [theirs("在吗"), mine("刚在开会"), theirs("在吗")]
        XCTAssertEqual(under("在吗", lines), [])
    }

    func testALineReadALittleDifferentlyIsStillIt() {
        let lines = [theirs("你下午过来我这边坝"), mine("行我看下时间")]
        XCTAssertEqual(under("你下午过来我这边呗", lines), ["行我看下时间"])
    }

    func testAForwardOfXiaoLansIsNotByHand() {
        // 小藍 did something other than type in this chat within three minutes (an order to forward): a line of mine
        // it did not type is not taken for the owner's
        let lines = [theirs("把那个文件发我"), mine("这是你要的说明")]
        let other = [XiaoLanSelf.Sent(app: .wechat, chat: friend, text: "", at: now - 30)]
        XCTAssertEqual(under("把那个文件发我", lines, other: other), [])
    }

    func testOnlyAPrivateChatsAnswerKeepsItsLine() {
        let dm = ReadMessage(chat: friend, group: false, sender: friend, text: "你下午过来我这边呗", atMe: false, replied: "")
        XCTAssertEqual(ChatToolLink.askedFor(dm), "你下午过来我这边呗")
        let group = ReadMessage(chat: "测试群", group: true, sender: "路人丙", text: "@蓝海乐 在吗", atMe: true, replied: "")
        XCTAssertEqual(ChatToolLink.askedFor(group), "")
        XCTAssertEqual(ChatToolLink.Command(chat: friend, text: "在").asked, "", "an order has none")
    }
}

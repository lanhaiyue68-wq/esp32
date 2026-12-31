import XCTest
@testable import IPhoneAgent

/// 286: a group only read is opened at every mark while 小藍 is the only one reading, after three minutes with the desktop.
@MainActor final class Build286Tests: XCTestCase {
    private func putOff(_ ago: Double, desktop: Bool, group: Bool = true, preview: String = "hello") -> Bool {
        XiaoLanPanes.shouldThrottleQuietGroup(isGroup: group, isChimeIn: false, preview: preview, lastReadAt: 1000, now: 1000 + ago,
                                              cooldown: XiaoLanPanes.quietCooldown(desktopReads: desktop))
    }

    func testHowLongAGroupsMarkWaits() {
        XCTAssertFalse(putOff(1, desktop: false))
        XCTAssertFalse(putOff(20, desktop: false))
        XCTAssertTrue(putOff(20, desktop: true))
        XCTAssertFalse(putOff(181, desktop: true))
        XCTAssertFalse(putOff(5, desktop: false, group: false), "a private chat is opened at once")
        XCTAssertFalse(putOff(5, desktop: false, preview: "[有人@我] hello"), "so is a mention")
    }

    func testAThumbnailUnderAVideosPreviewIsTheVideo() {
        XCTAssertEqual(XiaoLanMediaFind.previewsVideo(.video, newest: .image, jobs: [.image], marked: 1, read: 1), 0)
        XCTAssertEqual(XiaoLanMediaFind.previewsVideo(.video, newest: .image, jobs: [.link, .image], marked: nil, read: 2), 1)
        XCTAssertNil(XiaoLanMediaFind.previewsVideo(.video, newest: .image, jobs: [.image], marked: 2, read: 1), "a picture, and a video not read")
        XCTAssertNil(XiaoLanMediaFind.previewsVideo(.image, newest: .image, jobs: [.image], marked: 1, read: 1))
        XCTAssertNil(XiaoLanMediaFind.previewsVideo(.video, newest: nil, jobs: [.image], marked: 1, read: 1), "words under the picture")
    }

    func testWhatBreaksOffALongVideo() {
        func order(_ chat: String, _ id: String) -> ChatToolLink.Command { ChatToolLink.Command(chat: chat, text: "hi", messageId: id) }
        XCTAssertTrue(ChatToolLink.breaksOff(order("another chat", "local#1"), watching: "owner"))
        XCTAssertTrue(ChatToolLink.breaksOff(order("another chat", "from-the-server"), watching: "owner"))
        XCTAssertFalse(ChatToolLink.breaksOff(order("another chat", ChatToolLink.qaPrefix + "1"), watching: "owner"), "an answer waits")
        XCTAssertFalse(ChatToolLink.breaksOff(order("owner", "from-the-server"), watching: "owner"), "so does what is for this chat")
    }
}

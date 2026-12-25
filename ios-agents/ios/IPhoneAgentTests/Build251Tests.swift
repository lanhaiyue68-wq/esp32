import XCTest
@testable import IPhoneAgent

#if XIAOLAN
@MainActor final class Build251Tests: XCTestCase {
    func testQuietGroupLearningThrottle() {
        // Non-chime-in group read 45s ago without @me -> throttled (batch learning)
        XCTAssertTrue(XiaoLanPanes.shouldThrottleQuietGroup(
            isGroup: true,
            isChimeIn: false,
            preview: "张小甲：大家下午好",
            lastReadAt: 1000,
            now: 1045
        ))
        // After 180s cooldown -> opens calmly to batch-learn
        XCTAssertFalse(XiaoLanPanes.shouldThrottleQuietGroup(
            isGroup: true,
            isChimeIn: false,
            preview: "张小甲：大家下午好",
            lastReadAt: 1000,
            now: 1180
        ))
        // Never read yet in this session -> opens immediately
        XCTAssertFalse(XiaoLanPanes.shouldThrottleQuietGroup(
            isGroup: true,
            isChimeIn: false,
            preview: "张小甲：大家下午好",
            lastReadAt: nil,
            now: 1045
        ))
        // Private 1-on-1 chat -> NEVER throttled
        XCTAssertFalse(XiaoLanPanes.shouldThrottleQuietGroup(
            isGroup: false,
            isChimeIn: false,
            preview: "在吗",
            lastReadAt: 1000,
            now: 1005
        ))
        // Chime-in group -> NEVER throttled
        XCTAssertFalse(XiaoLanPanes.shouldThrottleQuietGroup(
            isGroup: true,
            isChimeIn: true,
            preview: "李小乙：这个怎么弄",
            lastReadAt: 1000,
            now: 1005
        ))
        // Non-chime-in group WITH [有人@我] -> bypasses throttle immediately
        XCTAssertTrue(XiaoLanPanes.previewMentionsMe("[有人@我] 阿寒：主人看下"))
        XCTAssertTrue(XiaoLanPanes.previewMentionsMe("[有人＠我] 测试"))
        XCTAssertFalse(XiaoLanPanes.shouldThrottleQuietGroup(
            isGroup: true,
            isChimeIn: false,
            preview: "[有人@我] 阿寒：主人看下",
            lastReadAt: 1000,
            now: 1005
        ))
    }

    func testLongPressUnseenGuardUsesClicksUnseen() {
        XCTAssertFalse(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: true, unseenUnits: 600))
        XCTAssertTrue(Pointer.clicksUnseen(.onTarget, seenOnly: true, pad: true, unseenUnits: 600))
    }

    func testLeadingEmojiPreviewRowStillRecognized() {
        // Live iPad 251 screenshot (16:24): 小风's preview starts with 🌟📕 so OCR minX shifts right by +0.120
        let rows: [[CandidatePicker.Piece]] = [
            [CandidatePicker.Piece(text: "小风", box: CGRect(x: 0.219, y: 0.151, width: 0.101, height: 0.020))],
            [CandidatePicker.Piece(text: "很长很长的名字一二三四五…", box: CGRect(x: 0.339, y: 0.179, width: 0.580, height: 0.016))],
            [CandidatePicker.Piece(text: "STUDY_GROUP_EXAMPLEQ", box: CGRect(x: 0.219, y: 0.230, width: 0.515, height: 0.019))],
            [CandidatePicker.Piece(text: "王小丙：是", box: CGRect(x: 0.219, y: 0.258, width: 0.234, height: 0.017))]
        ]
        let names = XiaoLanPanes.entries(rows).map(\.name)
        XCTAssertEqual(names, ["小风", "STUDY_GROUP_EXAMPLE"])
        XCTAssertEqual(XiaoLanPanes.previewText(rows, of: "小风"), "很长很长的名字一二三四五…")
    }

    func testStudyGroupOpensMediaWithoutChimeIn() {
        let chime = ["CHIME_GROUP_EXAMPLE"]
        let study = ["STUDY_GROUP_EXAMPLE"]
        // Study group opens images/links even when NOT in chime_in_groups (and even if chime_in is off)
        XCTAssertTrue(WatchSettings.shouldAutoOpenMedia(
            group: true, chat: "STUDY_GROUP_EXAMPLE", atMe: false,
            chimeIn: chime, enabled: false, study: study
        ))
        // Chime-in group opens everything
        XCTAssertTrue(WatchSettings.shouldAutoOpenMedia(
            group: true, chat: "CHIME_GROUP_EXAMPLE", atMe: false,
            chimeIn: chime, enabled: true, study: study
        ))
        // Unlisted ordinary group skips images/links unless @me
        XCTAssertFalse(WatchSettings.shouldAutoOpenMedia(
            group: true, chat: "示例百科（365）", atMe: false,
            chimeIn: chime, enabled: true, study: study
        ))
        XCTAssertTrue(WatchSettings.shouldAutoOpenMedia(
            group: true, chat: "示例百科（365）", atMe: true,
            chimeIn: chime, enabled: true, study: study
        ))
    }

    func testThrottledGroupBadgeDoesNotFallbackToRedAvatar() {
        // Title says 微信(2) because DEMO_COMMUNITY has a real shaped badge (throttled/ignored); CONTACT_EXAMPLE only has red avatar (shape=0)
        let rows: [[CandidatePicker.Piece]] = [
            [CandidatePicker.Piece(text: "微信 (2)", box: CGRect(x: 0.40, y: 0.04, width: 0.20, height: 0.02))],
            [CandidatePicker.Piece(text: "STUDY_GROUP_EXAMPLE", box: CGRect(x: 0.22, y: 0.15, width: 0.40, height: 0.02))],
            [CandidatePicker.Piece(text: "王小丙：好的", box: CGRect(x: 0.22, y: 0.178, width: 0.30, height: 0.016))],
            [CandidatePicker.Piece(text: "CONTACT_BLACKLIST_EXAMPLE_2", box: CGRect(x: 0.22, y: 0.23, width: 0.40, height: 0.02))],
            [CandidatePicker.Piece(text: "[语音] 4\"", box: CGRect(x: 0.22, y: 0.258, width: 0.20, height: 0.016))]
        ]
        // Both rows have raw red >= 0.05 (DEMO_COMMUNITY from badge, CONTACT_EXAMPLE from red avatar), ONLY DEMO_COMMUNITY has shaped badge >= 0.04
        let marks = XiaoLanPanes.marked(
            rows,
            red: { _ in 0.15 },
            shape: { area in area.midY < 0.20 ? 0.18 : 0.0 },
            ignore: { $0 == "STUDY_GROUP_EXAMPLE" }
        )
        XCTAssertEqual(marks.map(\.name), [])
    }
}
#endif

@MainActor final class Build253SpeedTests: XCTestCase {
    func testSmartQuoteSkipsOnlyWhenBottomMostPlainText() {
        // Bottom-most plain text message -> skip long-press quote
        let bottomOnly: [[CandidatePicker.Piece]] = [
            [CandidatePicker.Piece(text: "小王", box: CGRect(x: 0.14, y: 0.55, width: 0.10, height: 0.018))],
            [CandidatePicker.Piece(text: "主人这个怎么配置啊", box: CGRect(x: 0.15, y: 0.58, width: 0.45, height: 0.022))],
            [CandidatePicker.Piece(text: "已读", box: CGRect(x: 0.15, y: 0.61, width: 0.08, height: 0.015))]
        ]
        XCTAssertTrue(XiaoLanMediaFind.isBottomMostMessage(bottomOnly, quote: "主人这个怎么配置啊"))

        // Someone else spoke BELOW the target message -> MUST quote
        let withNewerMessage: [[CandidatePicker.Piece]] = [
            [CandidatePicker.Piece(text: "主人这个怎么配置啊", box: CGRect(x: 0.15, y: 0.58, width: 0.45, height: 0.022))],
            [CandidatePicker.Piece(text: "明天几点直播", box: CGRect(x: 0.15, y: 0.68, width: 0.35, height: 0.022))]
        ]
        XCTAssertFalse(XiaoLanMediaFind.isBottomMostMessage(withNewerMessage, quote: "主人这个怎么配置啊"))

        // Media messages ([图片]/[语音]) ALWAYS quote even if bottom-most
        XCTAssertFalse(XiaoLanMediaFind.isBottomMostMessage(bottomOnly, quote: "[图片]"))
    }

    func testPilotFastAppAliasesAndSchemes() {
        XCTAssertEqual(AppNames.searchName("推特", language: "zh-Hans"), "X")
        XCTAssertEqual(AppNames.searchName("Twitter", language: "zh-Hant"), "X")
        XCTAssertEqual(AppNames.searchName("X", language: "zh-Hans"), "X")
        XCTAssertTrue(AppNames.variants("推特").contains("X"))
        XCTAssertEqual(AppURLSchemes.url(for: "推特")?.absoluteString, "twitter://")
        XCTAssertEqual(AppURLSchemes.url(for: "微信")?.absoluteString, "weixin://")
        XCTAssertEqual(AppURLSchemes.url(for: "抖音")?.absoluteString, "snssdk1128://")
        XCTAssertEqual(AppURLSchemes.url(for: "小红书")?.absoluteString, "xhsdiscover://")
        // 254: X searches "Twitter" first (never hijacked by Chinese Pinyin x -> 相机/小红书), then "X"
        XCTAssertEqual(AppNames.spotlightQueries("X"), ["Twitter", "X"])
        XCTAssertEqual(AppNames.spotlightQueries("推特"), ["Twitter", "X"])
        // 254: hardware keyboard hides soft keyboard -> Spotlight search bar sits at bottom (y ~0.91)
        let bottomBar: [[CandidatePicker.Piece]] = [
            [CandidatePicker.Piece(text: "X — 打开", box: CGRect(x: 0.12, y: 0.90, width: 0.40, height: 0.03))]
        ]
        XCTAssertTrue(AppPlaces.returnOpens(bottomBar))
        // 254: Top Hit card under 最佳搜索结果 detected even if 1-char "X" label is dropped by OCR
        let topHitRows: [[CandidatePicker.Piece]] = [
            [CandidatePicker.Piece(text: "最佳搜索结果", box: CGRect(x: 0.05, y: 0.12, width: 0.30, height: 0.02))],
            [CandidatePicker.Piece(text: "打开", box: CGRect(x: 0.78, y: 0.18, width: 0.12, height: 0.025))]
        ]
        XCTAssertNotNil(AppPlaces.topHitAppSpot(in: topHitRows))
        // App Store uninstalled row ("获取") must NOT be tapped as installed app
        let storeRows: [[CandidatePicker.Piece]] = [
            [CandidatePicker.Piece(text: "最佳搜索结果", box: CGRect(x: 0.05, y: 0.12, width: 0.30, height: 0.02))],
            [CandidatePicker.Piece(text: "获取", box: CGRect(x: 0.78, y: 0.18, width: 0.12, height: 0.025))]
        ]
        XCTAssertNil(AppPlaces.topHitAppSpot(in: storeRows))
        // Direct URL scheme detection from natural-language task
        XCTAssertEqual(AppURLSchemes.detectFromTask("打开X看一眼首页动态")?.url.absoluteString, "twitter://")
        XCTAssertEqual(AppURLSchemes.detectFromTask("去小红书搜AI教程")?.url.absoluteString, "xhsdiscover://")
    }
}

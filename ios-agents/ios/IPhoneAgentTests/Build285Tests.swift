import XCTest
@testable import IPhoneAgent

/// 285: all that is said in a video is kept, not only what came after the last pause.
@MainActor final class Build285Tests: XCTestCase {
    private func heard(_ said: [(String, Bool)]) -> String {
        var h = HeardWords()
        for (t, ended) in said { h.take(t, ended: ended) }
        return h.text
    }

    func testTextThatBeginsAnewAfterAPauseIsKept() {
        XCTAssertEqual(heard([("先把", false), ("先把每天重复的事", false), ("先把每天重复的事列出来。", false),
                              ("再", false), ("再一件一件", false), ("再一件一件交给工具去做。", false),
                              ("最后每周看一次", false)]),
                       "先把每天重复的事列出来。 再一件一件交给工具去做。 最后每周看一次")
    }

    func testTheRecognizerSaysAStretchIsOver() {
        XCTAssertEqual(heard([("好的", true), ("今天讲三件事", false), ("今天讲三件事。", true), ("", true)]), "好的 今天讲三件事。")
    }

    func testAStretchPutRightIsOneStretch() {
        XCTAssertEqual(heard([("下个星期一", false), ("下个星期一开始大家都换新的表", false), ("下个星期一开始，大家都换新的表格", false),
                              ("下个星期一开始，大家都换新的表格填写。", true)]), "下个星期一开始，大家都换新的表格填写。")
    }

    func testRecognitionThatGoesOnFromTheStartIsNotDoubled() {
        XCTAssertEqual(heard([("先把每天重复的事列出来。", true), ("先把每天重复的事列出来。再一件一件", false),
                              ("先把每天重复的事列出来。再一件一件交给工具。", true)]), "先把每天重复的事列出来。再一件一件交给工具。")
    }

    func testNothingSaidLeavesWhatWasThere() {
        XCTAssertEqual(heard([("说完了这一句。", false), ("", false)]), "说完了这一句。")
        XCTAssertEqual(heard([]), "")
    }

    func testThePointerIsNotSpokenOf() {
        XCTAssertEqual(XiaoLanMediaFind.withoutPointer("一张桌子，上面放着两本书和一盏灯，部分画面带有红色圆圈标记。"),
                       "一张桌子，上面放着两本书和一盏灯。")
        XCTAssertEqual(XiaoLanMediaFind.withoutPointer("一张表格，写着三个价格。"), "一张表格，写着三个价格。")
        XCTAssertEqual(XiaoLanMediaFind.withoutPointer("画面里只有一个红色圆圈"), "画面里只有一个红色圆圈")
    }
}

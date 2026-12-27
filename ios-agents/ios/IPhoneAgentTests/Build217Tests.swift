import XCTest
import UIKit
@testable import IPhoneAgent

/// 217: what 216 on the iPad showed the day it was installed (12-02): with WeCom writing to a group both accounts are
/// in, the back arrow's click in WeChat fell on the banner that had just come down, and another chat opened as a sheet.
@MainActor final class Build217Tests: XCTestCase {
    private func pixels(_ name: String) throws -> WatchOCR.Pixels {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: url)), name)
    }

    /// 14:36 and 14:37, WeChat's window as Echo kept it when the two orders were given up (only its top is left in the
    /// pictures): 企微测试群 open as a sheet over 测试群, the chat under it dimmed to 118 from edge to edge, the sheet's
    /// top a quarter down. The first real sheets kept: 216's stricter look still finds them, the ✕ where it is.
    func testARealSheetOverAChatIsFoundWithItsClose() throws {
        for name in ["echo216-sheet-wechat-1", "echo216-sheet-wechat-2"] {
            let close = try XCTUnwrap(XiaoLanPanes.sheetClose(try pixels(name)), name)
            XCTAssertEqual(Double(close.x), 0.077, accuracy: 0.001, name)
            XCTAssertEqual(Double(close.y), 0.283, accuracy: 0.012, name)
        }
    }
}

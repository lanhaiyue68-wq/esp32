import XCTest
import UIKit
@testable import IPhoneAgent

/// 216: what 215 on the iPad showed the day it was installed (12-02): two of WeCom's messages not sent for a sheet
/// that was not there.
@MainActor final class Build216Tests: XCTestCase {
    private func pixels(_ name: String) throws -> WatchOCR.Pixels {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: url)), name)
    }

    /// A window 480 x 1150, light grey, with bands of one grey each laid over it (as Build187Tests' window).
    private func window(_ bands: [(CGRect, CGFloat)]) throws -> WatchOCR.Pixels {
        let size = CGSize(width: 480, height: 1150)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { c in
            UIColor(white: 237.0 / 255, alpha: 1).setFill()
            c.fill(CGRect(origin: .zero, size: size))
            for (rect, grey) in bands {
                UIColor(white: grey / 255, alpha: 1).setFill()
                c.fill(rect)
            }
        }
        return try XCTUnwrap(WatchOCR.Pixels(try XCTUnwrap(image.jpegData(compressionQuality: 0.95))))
    }

    /// 12-02 12:40, the two windows a moment after a chat was opened from its list (frames kept from outside; only the
    /// windows' tops are left in the pictures): WeChat's row greyed from edge to edge with the pointer on it, WeCom's
    /// chat page sliding in over its list. 215 took both for a chat under a sheet; neither is.
    func testAChatJustOpenedFromItsListIsNoSheet() throws {
        XCTAssertNil(XiaoLanPanes.sheetClose(try pixels("echo215-open-wechat-row")))
        XCTAssertNil(XiaoLanPanes.sheetClose(try pixels("echo215-open-wework-push")))
    }

    /// A chat dimmed all the way up its window over a sheet a quarter down (187's measure: ~118 over it, the sheet's top
    /// at 0.253) is still found, its ✕ where it was; a list's row greyed (163, a tenth of the window tall) is not one.
    func testASheetIsStillFoundAndAGreyedRowIsNotOne() throws {
        let sheet = try window([(CGRect(x: 0, y: 0, width: 480, height: 290), 118)])
        let close = try XCTUnwrap(XiaoLanPanes.sheetClose(sheet))
        XCTAssertEqual(Double(close.x), 0.077, accuracy: 0.001)
        XCTAssertEqual(Double(close.y), 290.0 / 1150 + 0.032, accuracy: 0.008)
        XCTAssertNil(XiaoLanPanes.sheetClose(try window([(CGRect(x: 0, y: 170, width: 480, height: 100), 163)])), "a greyed row")
        XCTAssertNil(XiaoLanPanes.sheetClose(try window([(CGRect(x: 0, y: 170, width: 480, height: 100), 163), (CGRect(x: 222, y: 205, width: 36, height: 36), 128)])), "and the pointer's disk on it")
        XCTAssertNil(XiaoLanPanes.sheetClose(try window([])), "a plain window")
    }
}

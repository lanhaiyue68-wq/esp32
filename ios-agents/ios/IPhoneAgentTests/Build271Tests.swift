import XCTest
import UIKit
@testable import IPhoneAgent

/// 271 (大藍 270 on the iPhone, 12-28 14:24–14:30 Taipei+1).
@MainActor final class Build271Tests: XCTestCase {
    private func screen(_ draw: (CGContext) -> Void = { _ in }) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return try XCTUnwrap(UIGraphicsImageRenderer(size: CGSize(width: 592, height: 1280), format: format).jpegData(withCompressionQuality: 0.9) { r in
            let c = r.cgContext
            func fill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ v: CGFloat) {
                c.setFillColor(red: v, green: v, blue: v, alpha: 1)
                c.fill(CGRect(x: x, y: y, width: w, height: h))
            }
            fill(0, 0, 592, 1280, 0.07)
            fill(20, 200, 64, 64, 0.6)
            fill(100, 200, 380, 90, 0.18)
            draw(c)
        })
    }
    private func dot(_ c: CGContext, _ x: CGFloat, _ y: CGFloat) {
        c.setFillColor(red: 0.45, green: 0.45, blue: 0.45, alpha: 1)
        c.fillEllipse(in: CGRect(x: x - 16, y: y - 16, width: 32, height: 32))
    }

    func testThePointerComingAndGoingIsNoMessage() throws {
        let plain = try screen(), withPointer = try screen { self.dot($0, 268, 700) }, moved = try screen { self.dot($0, 276, 700) }
        XCTAssertTrue(Vision.changed(plain, withPointer), "why the chat was read every 26 seconds")
        XCTAssertTrue(Vision.onlyASpotChanged(plain, withPointer))
        XCTAssertTrue(Vision.onlyASpotChanged(withPointer, moved))
        XCTAssertTrue(Vision.onlyASpotChanged(plain, plain))
    }

    func testAMessageOfOneLetterIsMoreThanASpot() throws {
        let one = try screen { c in
            c.setFillColor(red: 0.6, green: 0.6, blue: 0.7, alpha: 1); c.fill(CGRect(x: 20, y: 700, width: 64, height: 64))
            c.setFillColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 1); c.fill(CGRect(x: 100, y: 700, width: 50, height: 60))
        }
        XCTAssertFalse(Vision.onlyASpotChanged(try screen(), one))
    }

    func testAReadOfAGroupWithWeChatsMarkIsThatGroups() {
        let rules = WatchSettings.Rules(targets: ["主人"])
        let read = WatchReport.Screen(title: "星河班陪跑学员元群", group: true, lines: [])
        XCTAssertTrue(WatchReport.confirms(read, chat: "星河班陪跑学员元群（138人）Q", rules: rules, readOnly: true))
        XCTAssertFalse(WatchReport.confirms(read, chat: "星河班学员二群（138人）Q", rules: rules, readOnly: true))
        XCTAssertFalse(WatchReport.confirms(read, chat: "星河班陪跑学员元群（138人）Q", rules: rules), "not listed: never answered")
    }
}

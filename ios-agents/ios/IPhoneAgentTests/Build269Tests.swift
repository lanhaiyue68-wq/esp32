import XCTest
@testable import IPhoneAgent

/// 269 (大藍 267 and 268, 12-28): the red ring its pointer had become was not seen, and was told by its top left when it was.
@MainActor final class Build269Tests: XCTestCase {
    func testTheRedRingIsSeenOnAPhoneAndToldByItsMiddle() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "dalan269-weather-search-ring", withExtension: "jpg"))
        let frame = try Data(contentsOf: url)
        let p = try XCTUnwrap(Vision.seenPointer(frame), "the ring under the search field")
        XCTAssertEqual(Double(p.x), 0.361, accuracy: 0.006)
        XCTAssertEqual(Double(p.y), 0.954, accuracy: 0.004)
        XCTAssertNotNil(Vision.seenPointer(frame, near: CGPoint(x: 0.34, y: 0.938), window: 0.08))
        XCTAssertNil(Vision.seenPointer(frame, near: CGPoint(x: 0.8, y: 0.3), window: 0.08))
    }

    func testAnIPadsRingKeepsItsScale() {
        XCTAssertEqual(Vision.ringScale(960, 1280), 1)
        XCTAssertEqual(Vision.ringScale(592, 1280), 592.0 / 510, accuracy: 0.001)
        XCTAssertTrue(Vision.phoneShaped(592, 1280) && !Vision.phoneShaped(960, 1280) && !Vision.phoneShaped(1280, 960))
    }
}

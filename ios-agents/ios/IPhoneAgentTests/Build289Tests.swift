import XCTest
@testable import IPhoneAgent

/// 289: a calibration that is good stays good over a launch, and the watch and a calibration do not move the pointer at once.
@MainActor final class Build289Tests: XCTestCase {
    private let pad = 810.0 / 1080
    private var file = FileManager.default.temporaryDirectory

    override func setUp() async throws {
        file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
    }

    /// Calibrated on an iPad, then the app opened again: the screen's shape asked before there is a window is an iPhone's.
    private func relaunched(_ phone: SimPhone) -> Pointer {
        let p = Pointer(device: phone, calibrationFile: file)
        p.finder = { _, _ in phone.seen() }
        return p
    }

    private func calibrated(_ phone: SimPhone) {
        let p = relaunched(phone)
        p.screenAspect = { self.pad }
        p.finishCalibration(x: 200 / 494, y: 200 / 1110)
        XCTAssertFalse(p.stale)
        XCTAssertFalse(p.worn)
    }

    func testALaunchDoesNotWearACalibrationOut() async throws {
        let phone = SimPhone(w: 494, h: 1110)
        calibrated(phone)
        let p = relaunched(phone)
        XCTAssertTrue(p.stale, "as before: a click nobody saw is not made on it")
        XCTAssertFalse(p.worn, "the button does not ask")
        try await p.tap(0.85, 0.59, aim: true)  // a good landing is kept with the calibration
        let again = relaunched(phone)
        XCTAssertFalse(again.worn, "what the launch took it for was not written down")
        again.screenAspect = { self.pad }
        XCTAssertFalse(again.stale)
    }

    func testATapFarOffStillWearsItOutAfterALaunch() async throws {
        calibrated(SimPhone(w: 494, h: 1110))
        let other = SimPhone(w: 445, h: 620)
        let p = relaunched(other)
        try await p.tap(0.85, 0.59, aim: true)
        XCTAssertTrue(p.worn)
        XCTAssertTrue(relaunched(other).worn, "and over the next launch")
    }

    func testOneBrokenOffSaysNothingOfTheOneKept() {
        let phone = SimPhone(w: 494, h: 1110)
        calibrated(phone)
        let p = relaunched(phone)
        p.discardProbe(worn: false)
        XCTAssertTrue(p.calibrated)
        XCTAssertFalse(p.worn)
        XCTAssertFalse(relaunched(phone).worn)
        p.discardProbe()
        XCTAssertTrue(p.worn, "its clicks landed off")
        p.discardProbe(worn: false)
        XCTAssertTrue(p.worn, "and the next one broken off does not clear that")
    }

    func testTheWatchWaitsForACalibration() {
        XCTAssertTrue(AutoCalibrator.holds(busy: true, boardOpen: true, since: .infinity))
        XCTAssertTrue(AutoCalibrator.holds(busy: false, boardOpen: true, since: 30), "what went wrong can be read, and tried again")
        XCTAssertFalse(AutoCalibrator.holds(busy: false, boardOpen: true, since: 120), "nobody by: not for good")
        XCTAssertFalse(AutoCalibrator.holds(busy: false, boardOpen: false, since: 1))
    }
}

import XCTest
@testable import IPhoneAgent

@MainActor
final class Build282Tests: XCTestCase {
    /// The pointer rests: said by the system for 0.08 s after the move's end and after the last picture, itself of the move.
    func testThePointerIsAtRestWhenTheSystemSaysSo() {
        XCTAssertTrue(Pointer.restsNow(stillAt: 10.60, captured: 10.45, began: 10.0, answered: 10.50))
        XCTAssertFalse(Pointer.restsNow(stillAt: 10.55, captured: 10.45, began: 10.0, answered: 10.50), "only just ended")
        XCTAssertFalse(Pointer.restsNow(stillAt: 10.60, captured: 10.55, began: 10.0, answered: 10.50), "a picture 0.05 s before")
        XCTAssertFalse(Pointer.restsNow(stillAt: 10.90, captured: 9.90, began: 10.0, answered: 10.50),
                       "no picture since the move began: the pointer may be drawn late (275)")
        XCTAssertFalse(Pointer.restsNow(stillAt: 0, captured: 10.45, began: 10.0, answered: 10.50), "never said: waited as before")
    }

    /// A pointer found at about half the fastest speed starts from the middle's own table; one learned is only made larger or smaller.
    func testATableNeverLearnedStartsFromTheSpeedItIsAt() {
        let was = PadPlan.learner
        defer { PadPlan.put(was) }
        PadPlan.put(PadPlan.Learner(table: PadPlan.fastest))
        PadPlan.startFrom(0.55)
        XCTAssertEqual(PadPlan.learner.table, PadPlan.middle)
        PadPlan.startFrom(0.5)
        XCTAssertEqual(PadPlan.learner.table[7], PadPlan.middle[7] / 2, accuracy: 1e-9)
        PadPlan.put(PadPlan.Learner(table: PadPlan.fastest))
        PadPlan.startFrom(2)
        XCTAssertEqual(PadPlan.learner.table[7], PadPlan.fastest[7] * 2, accuracy: 1e-9)
        XCTAssertEqual(PadPlan.middle, PadPlan.middle.sorted())
    }

    func testSettingsAnUpdateEmptiedArePutBack() throws {
        let name = "build282-tests", d = try XCTUnwrap(UserDefaults(suiteName: name))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("build282.plist")
        defer { d.removePersistentDomain(forName: name); try? FileManager.default.removeItem(at: url) }
        d.removePersistentDomain(forName: name)
        XCTAssertEqual(SettingsKeep.restoreIfEmptied(d, from: url), 0, "nothing kept yet")
        SettingsKeep.save(d, to: url)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path), "empty settings are never kept over good ones")
        d.set("https://server.example/duet", forKey: "cloud.server")
        d.set("a chat", forKey: WatchSettings.targetsKey)
        d.set(PadPlan.middle, forKey: PadPlan.tableKey)
        SettingsKeep.save(d, to: url)
        d.set("another", forKey: WatchSettings.targetsKey)
        XCTAssertEqual(SettingsKeep.restoreIfEmptied(d, from: url), 0, "settings in use are left alone")
        XCTAssertEqual(d.string(forKey: WatchSettings.targetsKey), "another")
        d.removePersistentDomain(forName: name)
        XCTAssertEqual(SettingsKeep.restoreIfEmptied(d, from: url), 3)
        XCTAssertEqual(d.string(forKey: "cloud.server"), "https://server.example/duet")
        XCTAssertEqual(d.array(forKey: PadPlan.tableKey) as? [Double], PadPlan.middle)
    }
}

import XCTest
@testable import IPhoneAgent

/// 278 (Echo 277, 12-30 09:35Z: 简体拼音 rose by itself as a group's chat opened, after the look for a keyboard; the
/// message was not sent, 「输入框没找准」).
@MainActor
final class Build278Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name))
    }

    /// The screen as it stood, all of the chats painted over: the keyboard is told on the whole screen.
    func testTheKeyboardThatRoseByItselfIsTold() throws {
        XCTAssertTrue(CandidatePicker.keyboardUp(in: try fixture("echo278-pinyin-keyboard")))
    }

    /// No white box of that keyboard is the input field at the window's bottom.
    func testItsKeysAreNoFieldAtTheBottom() throws {
        let frame = try fixture("echo278-pinyin-keyboard")
        let crop = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0, y: 0, width: 0.47, height: 0.902)))
        let field = XiaoLanPanes.inputField(try XCTUnwrap(WatchOCR.Pixels(crop)))
        XCTAssertTrue(field == nil || Double(field!.y) < 0.95, "\(String(describing: field))")
    }
}

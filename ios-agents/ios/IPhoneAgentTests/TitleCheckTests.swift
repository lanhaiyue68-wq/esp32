import XCTest
import CryptoKit
@testable import IPhoneAgent

/// logs(31): the report for 主人 was refused 15 times as "not the chat 主人" while the title bar read 主人.
/// The fixture is that frame's title bar (above the messages) on a blank screen of the same size.
@MainActor final class TitleCheckTests: XCTestCase {
    func testTheRealTitleBarFromLogs31IsRecognized() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "logs31-title", withExtension: "jpg"))
        let data = try Data(contentsOf: url)
        let rows = CandidatePicker.rows(in: data, top: 0.055, bottom: 0.135)
        let seen = rows.map { $0.map { String(format: "%@@%.3f,%.3f", $0.text, $0.box.midX, $0.box.midY) }.joined(separator: " ") }
        let title = try XCTUnwrap(rows.joined().first { FixtureText.directChat.matches($0.text) }?.text,
                                  "Expected the original title in the OCR rows")
        XCTAssertEqual(WatchReport.navigationChat(in: data, targets: [title]), title, "OCR rows: \(seen)")
    }
}

/// Fixed digests of the three-character labels in the reference images. This checks the
/// original text independently of the recognition result without repeating personal data.
enum FixtureText: String {
    case directChat = "673d5058e941efda965a118063578a17055728ecee26e1daebd4f5a961decc30"
    case bannerPrefix = "b81ba014f3c525f44ba108c396e4b0709b8ecee46e36116ff87478875bd8d239"

    func matches(_ text: String) -> Bool {
        guard text.count == 3 else { return false }
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined() == rawValue
    }

    func occurs(in text: String) -> Bool {
        let chars = Array(text)
        guard chars.count >= 3 else { return false }
        return (0...(chars.count - 3)).contains { i in matches(String(chars[i..<(i + 3)])) }
    }
}

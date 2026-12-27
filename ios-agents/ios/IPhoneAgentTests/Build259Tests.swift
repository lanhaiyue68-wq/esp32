import XCTest
@testable import IPhoneAgent

@MainActor final class Build259Tests: XCTestCase {
    func testPhotoBubbleAndExplicitOriginal() {
        XCTAssertEqual(XiaoLanOrders.mediaKind(fileType: "file", url: "https://example.invalid/pic.png"), .files)
        XCTAssertEqual(XiaoLanOrders.mediaKind(fileType: "original", url: "https://example.invalid/blob"), .photos)
        let item = XiaoLanTools.order(218, app: .wechat, values: ["fileUrl":"https://example.invalid/pic.png"], toggles: [:])
        XCTAssertEqual(item["fileType"] as? String, "image")
        let pdf = XiaoLanTools.order(218, app: .wechat, values: ["fileUrl":"https://example.invalid/notes.pdf"], toggles: [:])
        XCTAssertEqual(pdf["fileType"] as? String, "file")
    }

    func testPickerNormalizesCaseAndKeepsTheNumericCodeExact() {
        func piece(_ title: String) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: title, box: CGRect(x: 0.2, y: 0.36, width: 0.3, height: 0.03))
        }
        XCTAssertNotNil(XiaoLanGroups.pickerFile([[piece("tb 525279 DOC.PDF")]], "TB525279Doc"))
        XCTAssertNil(XiaoLanGroups.pickerFile([[piece("TB525278Doc.pdf")]], "TB525279Doc"))
        XCTAssertNil(XiaoLanGroups.pickerFile([[piece("TB525…")]], "TB525279Doc"))
        XCTAssertNil(XiaoLanGroups.pickerFile([[piece("TB525279Doc"),piece("TB525279Doc")]], "TB525279Doc"))
    }

    func testReceiptDeletesOnlyThisDownloadAndLeavesNeighbors() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let neighbor = folder.appendingPathComponent("keep.pdf")
        try Data("other".utf8).write(to: neighbor)
        XCTAssertThrowsError(try OrderDownload.destination("keep.pdf", in: folder))
        for name in ["", "..", ".", "../private", "/outside", "a\\b", ".hidden"] {
            XCTAssertThrowsError(try OrderDownload.destination(name, in: folder))
        }
        let item = try OrderDownload.destination("report.pdf", in: folder)
        try Data("new".utf8).write(to: item)
        let record = try OrderDownload.capture(item, in: folder)
        XCTAssertTrue(record.removeIfUnchanged(in: folder))
        XCTAssertFalse(FileManager.default.fileExists(atPath: item.path))
        XCTAssertEqual(try Data(contentsOf: neighbor), Data("other".utf8))
    }

    func testChangedOrReplacedCopyIsPreserved() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let item = try OrderDownload.destination("sample.png", in: folder)
        try Data("original".utf8).write(to: item)
        let note = try OrderDownload.capture(item, in: folder)
        try Data("replaced".utf8).write(to: item, options: .atomic)
        XCTAssertFalse(note.removeIfUnchanged(in: folder))
        XCTAssertEqual(try Data(contentsOf: item), Data("replaced".utf8))
    }

    func testBytesVerifiedBeforeWeChatAndUniquePickerTarget() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let item = try OrderDownload.destination("file.png", in: folder)
        try Data("abc".utf8).write(to: item)
        XCTAssertThrowsError(try OrderDownload.verify(item, expected: "wrong"))
        XCTAssertNoThrow(try OrderDownload.verify(item, expected: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"))
        XCTAssertThrowsError(try OrderDownload.destination("file.jpg", in: folder))
    }
}

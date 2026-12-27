import UIKit

/// 261: iOS's own sheet asking whether an app may delete a photo, as the owner's iPad showed it over Echo's two
/// windows (12-18 00:21–00:34Z, a 960 x 1280 frame): 「允许“Echo”删除这张照片？」 at (0.468, 0.334), 「不允许」 at
/// (0.409, 0.689) and a blue 「删除」 at (0.592, 0.689) — the pieces as the iPad itself read them (the test channel's
/// /ocr). With the pointer resting on 删除 the button is paler and its word is not read; the sheet lies in the screen's
/// middle, its two buttons each other's mirror.
@MainActor enum PhotoDeleteSheet {
    typealias Piece = CandidatePicker.Piece

    /// Where the sheet's 删除 is (screen fractions): its question read, 不允许 under it left of the screen's middle,
    /// and a blue button where 删除 is read on that row (not read: 不允许's mirror). nil: no such sheet on the screen.
    static func deleteButton(_ rows: [[Piece]], _ px: WatchOCR.Pixels) -> CGPoint? {
        let pieces = Array(rows.joined())
        func bare(_ p: Piece) -> String { p.text.filter { !$0.isWhitespace } }
        guard let title = pieces.first(where: { p in
            let t = bare(p)
            return (t.hasPrefix("允许") || t.hasPrefix("允許")) && (t.contains("删除") || t.contains("刪除"))
                && t.contains("照片") && t.count <= 24
        }) else { return nil }
        guard let no = pieces.first(where: { p in
            let t = bare(p)
            let under = Double(p.box.midY - title.box.midY)
            return (t == "不允许" || t == "不允許") && under > 0.15 && under < 0.55 && Double(p.box.midX) < 0.5
        }) else { return nil }
        let read = pieces.first(where: { p in
            let t = bare(p)
            return (t == "删除" || t == "刪除") && abs(Double(p.box.midY - no.box.midY)) < 0.015
                && Double(p.box.midX - no.box.midX) > 0.08
        })
        let at = read.map { CGPoint(x: $0.box.midX, y: $0.box.midY) } ?? CGPoint(x: 1 - no.box.midX, y: no.box.midY)
        guard Double(at.x) > 0.5, blue(px, Double(at.x) - 0.045, Double(at.y)), blue(px, Double(at.x) + 0.045, Double(at.y)) else {
            return nil
        }
        return at
    }

    /// The button's own blue: (0, 127, 244) as it stands, (130, 187, 230) with the pointer on it; 不允许 is grey.
    static func blue(_ px: WatchOCR.Pixels, _ x: Double, _ y: Double) -> Bool {
        let (r, g, b) = px.rgb(x, y)
        return b > 200 && b - r > 80 && b - g > 30
    }
}

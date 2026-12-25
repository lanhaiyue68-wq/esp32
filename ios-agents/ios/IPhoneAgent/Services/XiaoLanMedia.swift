import AVFoundation
import Foundation
import ImageIO
import Photos
import UIKit
import os

/// 小藍 iPad 版 (161): what an order needs from the app itself (XiaoLanOrders) — files fetched before the agent picks
/// them (images and videos into Photos, other files into Documents/orders, which Files shows under 小藍), the reads that
/// need no screen (509 files, 510 / 514 log, 513 device), and 跟圈's result post to its backend.
enum XiaoLanMedia {
    static var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("orders", isDirectory: true)
    }

    struct Failure: LocalizedError {
        var reason: String
        var errorDescription: String? { reason }
    }

    /// Downloads each http(s) URL into Documents/orders (named `names[i]` when given) and, for `.photos`, adds it to
    /// Photos as the newest item, in order, so the agent picks "the newest".
    @discardableResult
    static func fetch(_ urls: [String], kind: XiaoLanOrders.MediaKind, names: [String] = [],
                      expected: String = "", temporary: Bool = false) async throws -> [OrderDownload] {
        guard kind != .none else { return [] }
        if temporary { lastTemporaryPhotoID = nil }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        OrderDownload.sweep(in: folder)
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        var downloads: [OrderDownload] = []
        var complete = false
        defer { if !complete { for entry in downloads { entry.finish(in: folder) } } }
        for (i, s) in urls.enumerated() {
            guard let url = URL(string: s), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
                throw Failure(reason: "文件地址不是 http(s)")
            }
            var request = URLRequest(url: url)
            request.timeoutInterval = 60
            let (temp, response) = try await session.download(for: request)
            defer { try? FileManager.default.removeItem(at: temp) }
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else { throw Failure(reason: "下载返回 \(code)") }
            // 213 (Echo 212 11-30 15:05: a file of 0 bytes — WeChat sends none such; the picker was gone through for
            // 58 s and 「结果不明」 told): an empty download is told at once
            let size = ((try? FileManager.default.attributesOfItem(atPath: temp.path))?[.size] as? NSNumber)?.intValue ?? -1
            guard size > 0 else { throw Failure(reason: "下载下来的文件是空的（0 字节）") }
            let mime = response.mimeType ?? ""
            var name = i < names.count ? names[i] : url.lastPathComponent
            if name.isEmpty || name == "/" { name = "file\(i)" }
            if (name as NSString).pathExtension.isEmpty, let ext = extensionFor(mime) { name += "." + ext }
            try OrderDownload.verify(temp, expected: expected)
            let dest = try OrderDownload.destination(name, in: folder)
            try FileManager.default.moveItem(at: temp, to: dest)
            let entry = try OrderDownload.capture(dest, in: folder)
            entry.track()
            downloads.append(entry)
            if kind == .photos {
                let photoID = try await saveToPhotos(dest, mime: mime)
                if temporary { lastTemporaryPhotoID = photoID }
                lastPhoto = (dest, mime.hasPrefix("video") || ["mp4", "mov", "m4v"].contains(dest.pathExtension.lowercased()))  // 204
            }
            DebugLog.write("xiaolan: fetched \(name) (\(mime))")
        }
        complete = true
        return downloads
    }

    private final class PhotoID: @unchecked Sendable { var value: String? }
    private static var lastTemporaryPhotoID: String?
    /// 261: an album copy made for the order just carried out is still to be removed (none: its download failed).
    static var temporaryPhotoWaiting: Bool { lastTemporaryPhotoID != nil }

    // Never identify a photo by date, newest item or name. Only PhotoKit's creation receipt is eligible.
    static func cleanTemporaryPhoto() async -> Bool {
        guard let id = lastTemporaryPhotoID else { return false }
        lastTemporaryPhotoID = nil
        let access = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard access == .authorized || access == .limited else { return false }
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
        guard assets.count == 1, assets.firstObject?.localIdentifier == id else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges { PHAssetChangeRequest.deleteAssets(assets) }
            return true
        } catch { return false }
    }

    /// 204: the picture or video last saved to the album for a 218, found there by its look (sendNewestPhoto).
    static var lastPhoto: (url: URL, video: Bool)?

    /// 204 (Echo 203 11-29 12:50: WeCom's album shows the newest last, not first as WeChat's; its first cell, a photo of
    /// the owner's, was chosen for the one just saved — not sent only because 「发送 · 1」 was not read): the look of a saved
    /// picture (a video's first frame) as the album shows it — its middle square — in XiaoLanMediaFind.squareLook's cells.
    static func photoLook(_ file: URL, video: Bool) async -> [(Int, Int, Int)]? {
        var image: CGImage?
        if video {
            let gen = AVAssetImageGenerator(asset: AVURLAsset(url: file))
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 240, height: 240)
            image = try? await gen.image(at: .zero).image
        } else if let src = CGImageSourceCreateWithURL(file as CFURL, nil) {
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 240,
                                            kCGImageSourceCreateThumbnailWithTransform: true]
            image = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
        }
        guard let image else { return nil }
        let side = min(image.width, image.height)
        guard side > 10, let square = image.cropping(to: CGRect(x: (image.width - side) / 2, y: (image.height - side) / 2, width: side, height: side)),
              let data = UIImage(cgImage: square).pngData(), let px = WatchOCR.Pixels(data) else { return nil }
        return XiaoLanMediaFind.squareLook(px, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    static func extensionFor(_ mime: String) -> String? {
        ["image/jpeg": "jpg", "image/png": "png", "image/gif": "gif", "image/heic": "heic", "image/webp": "webp",
         "video/mp4": "mp4", "video/quicktime": "mov", "application/pdf": "pdf"][mime.lowercased()]
    }

    /// 214 (Echo 213 on the iPad, 12-01 00:05: installed over 212, iOS asked 「允许“Echo”将照片和视频添加到照片图库？」
    /// again at the first picture's order, no one by the iPad — the watch stood still under it for five minutes, both
    /// apps unread, the order timed out): iOS's leave to add to the photo library, asked for when never answered; true
    /// when a picture can be saved. The watch asks as it starts, when the one who started it is there.
    /// iOS has never asked (a first install, or one installed over another: 213 over 212 asked again).
    static var photosNeverAsked: Bool { PHPhotoLibrary.authorizationStatus(for: .addOnly) == .notDetermined }

    static func photosAllowed() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        return status == .authorized || status == .limited
    }

    static func saveToPhotos(_ file: URL, mime: String) async throws -> String? {
        guard await photosAllowed() else {
            throw Failure(reason: "小藍没有存入相册的权限（设置 › 小藍 › 照片 › 仅添加照片）")
        }
        let video = mime.hasPrefix("video") || ["mp4", "mov", "m4v"].contains(file.pathExtension.lowercased())
        // 198 (218 by fixed steps: the picker's first cell is the one sent): dated now, whatever date its own data
        // carries, so it is the newest in every album's order (an older photo of the owner's is never taken for it)
        let created = PhotoID()
        try await PHPhotoLibrary.shared().performChanges {
            let request = video ? PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: file)
                : PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: file)
            request?.creationDate = Date()
            created.value = request?.placeholderForCreatedAsset?.localIdentifier
        }
        guard created.value != nil else { throw Failure(reason: "没有取得本次照片的创建回执") }
        return created.value
    }

    /// 181 (Echo 180, 11-25: 514 for 2026-11-25 to 2026-11-25 returned nothing; the day's stamps sort after
    /// "2026-11-25"): 514's range as the debug log's own UTC stamps ("yyyy-MM-ddTHH:mm:ss"). The times given are on the
    /// device's clock, whatever zone it is set to (user: "按照設備上的實際時間…換個設備是首爾時間，來自動對到首爾"); the end
    /// is exclusive and a day or a minute alone means all of it. A bound not read is open ("").
    static func logBounds(_ from: String, _ to: String, zone: TimeZone = .current) -> (String, String) {
        func parse(_ s: String) -> (date: Date, span: TimeInterval)? {
            let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "T", with: " ")
            guard !t.isEmpty else { return nil }
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = zone
            let formats: [(String, TimeInterval)] = [("yyyy-MM-dd HH:mm:ss", 1), ("yyyy-MM-dd HH:mm", 60), ("yyyy-MM-dd", 86_400),
                                                     ("yyyy/MM/dd HH:mm:ss", 1), ("yyyy/MM/dd HH:mm", 60), ("yyyy/MM/dd", 86_400)]
            for (format, span) in formats {
                f.dateFormat = format
                if let d = f.date(from: t) { return (d, span) }
            }
            return nil
        }
        let utc = DateFormatter()
        utc.locale = Locale(identifier: "en_US_POSIX")
        utc.timeZone = TimeZone(identifier: "UTC")
        utc.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let a = parse(from).map { utc.string(from: $0.date) } ?? ""
        let b = parse(to).map { utc.string(from: $0.date.addingTimeInterval($0.span)) } ?? ""
        return (a, b)
    }

    /// 509 / 510 / 513 / 514: the order's data bean, made here.
    @MainActor static func local(_ what: XiaoLanOrders.Local, type: Int) -> [String: Any] {
        switch what {
        case .files:
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            return ["type": type, "nameList": names.sorted()]
        case .log:
            return ["type": type, "log": DebugLog.tail(400).joined(separator: "\n")]
        case .logRange(let from, let to):
            let (a, b) = logBounds(from, to)
            let lines = DebugLog.tail(5000).filter { line in
                let stamp = String(line.prefix(19))
                return (a.isEmpty || stamp >= a) && (b.isEmpty || stamp < b)
            }
            return ["type": type, "startDate": from, "endDate": to, "log": lines.suffix(800).joined(separator: "\n")]
        case .resources:
            var sys = utsname()
            uname(&sys)
            let model = withUnsafeBytes(of: &sys.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            let values = try? URL(fileURLWithPath: NSHomeDirectory())
                .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
            let total = Int64(ProcessInfo.processInfo.physicalMemory), appFree = Int64(os_proc_available_memory())
            UIDevice.current.isBatteryMonitoringEnabled = true
            let info: [String: Any] = [
                "deviceModel": model, "androidVersion": "iPadOS " + UIDevice.current.systemVersion, "sdkVersion": 0,
                "totalMemory": total, "appMaxMemory": appFree, "availableMemory": appFree, "usedMemory": max(0, total - appFree),
                "memoryUsagePercent": total > 0 ? Double(total - appFree) / Double(total) * 100 : 0,
                "totalInternalStorage": Int64(values?.volumeTotalCapacity ?? 0),
                "availableInternalStorage": values?.volumeAvailableCapacityForImportantUsage ?? 0,
                "battery": Double(UIDevice.current.batteryLevel),
            ]
            return ["type": type, "resourceInfo": info]
        }
    }

    /// A picture as WeChat's viewer shows it, without the black around it. The viewer's background is pure black: a row
    /// (then a column) is picture when over 3% of it is not near-black, and the picture is the longest unbroken run of
    /// such rows, so the status bar, the page dots and the pointer (short runs) are left out and a dark photo's own dark
    /// edge stays in (checked on simulated frames 11-25). JPEG; the whole frame when the cut looks wrong; nil when the
    /// frame cannot be read.
    static func trimmed(_ frame: Data) -> Data? {
        guard let image = UIImage(data: frame), let cg = image.cgImage else { return nil }
        let w = cg.width, h = cg.height
        guard w > 10, h > 10 else { return nil }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        func shown(_ x: Int, _ y: Int) -> Bool {
            let i = (y * w + x) * 4
            return Int(pixels[i]) + Int(pixels[i + 1]) + Int(pixels[i + 2]) >= 40
        }
        /// The longest unbroken run of true, as first...last (last < first when there is none).
        func longest(_ flags: [Bool]) -> (Int, Int) {
            var best = (0, -1), start: Int?
            for (i, f) in (flags + [false]).enumerated() {
                if f, start == nil { start = i }
                if !f, let s = start {
                    if i - 1 - s > best.1 - best.0 { best = (s, i - 1) }
                    start = nil
                }
            }
            return best
        }
        let rows = (0..<h).map { y -> Bool in
            var n = 0
            for x in stride(from: 0, to: w, by: 2) where shown(x, y) { n += 1 }
            return n * 2 * 100 > w * 3
        }
        let (top, bottom) = longest(rows)
        guard bottom > top else { return image.jpegData(compressionQuality: 0.9) }
        let columns = (0..<w).map { x -> Bool in
            var n = 0
            for y in stride(from: top, through: bottom, by: 2) where shown(x, y) { n += 1 }
            return n * 2 * 100 > (bottom - top + 1) * 3
        }
        let (left, right) = longest(columns)
        guard right - left > w / 5, bottom - top > h / 8,
              let cut = cg.cropping(to: CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)) else {
            return image.jpegData(compressionQuality: 0.9)
        }
        return UIImage(cgImage: cut).jpegData(compressionQuality: 0.9)
    }

    /// 跟圈: one kept picture to the run's upload address; the URL the backend gives it, or nil. Only to the host the
    /// order came from.
    static func upload(_ jpeg: Data, moments m: XiaoLanOrders.Moments, host: String?) async -> String? {
        guard let url = m.uploadURL, let to = url.host, let host, to.caseInsensitiveCompare(host) == .orderedSame else {
            DebugLog.write("xiaolan: 跟圈 picture not uploaded (no upload address on the order's server)")
            return nil
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("image/jpeg", forHTTPHeaderField: "Content-Type")
        request.httpBody = jpeg
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200, let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let u = o["url"] as? String else {
                DebugLog.write("xiaolan: 跟圈 picture upload answered \(code)")
                return nil
            }
            return u
        } catch {
            DebugLog.write("xiaolan: 跟圈 picture upload failed: \(error.localizedDescription)")
            return nil
        }
    }

    /// 跟圈: tells the backend how its run went (owner-gequan /gequan/result/<run>?robotId=…&token=…). Only to the host
    /// the order came from: a result URL elsewhere is not posted to.
    static func postMoments(_ m: XiaoLanOrders.Moments, ok: Bool, entries: [[String: Any]]?, reason: String, host: String?) async -> Bool {
        guard let url = m.resultURL, let to = url.host, let host, to.caseInsensitiveCompare(host) == .orderedSame else {
            DebugLog.write("xiaolan: 跟圈 result not posted (its address is not the order's server)")
            return false
        }
        var body: [String: Any] = ["runId": m.runId, "ok": ok]
        if let entries { body["entries"] = entries }
        if !reason.isEmpty { body["reason"] = reason }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            DebugLog.write("xiaolan: 跟圈 result posted (\(code))")
            return code == 200
        } catch {
            DebugLog.write("xiaolan: 跟圈 result failed: \(error.localizedDescription)")
            return false
        }
    }
}

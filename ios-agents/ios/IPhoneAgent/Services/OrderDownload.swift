import Foundation
import CryptoKit

/// Only track files we actually created. Never empty a user-visible Files folder.
struct OrderDownload: Codable {
    let name: String
    let inode: UInt64
    let digest: String
    let created: Date
    private static let key = "echo.orderDownloads.259"
    private static let lock = NSLock()

    private static func hash(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    static func verify(_ url: URL, expected: String) throws {
        guard !expected.isEmpty else { return }
        guard try hash(url) == expected.lowercased() else {
            throw XiaoLanMedia.Failure(reason: "下载内容校验不符，未发送")
        }
    }
    private static func checked(_ name: String, _ folder: URL) throws -> URL {
        guard !name.isEmpty, !name.hasPrefix("."), !name.contains("/"), !name.contains("\\"),
              name.rangeOfCharacter(from: .controlCharacters) == nil,
              try folder.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
            throw XiaoLanMedia.Failure(reason: "不安全的文件名或路径")
        }
        let url = folder.appendingPathComponent(name)
        guard url.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path else {
            throw XiaoLanMedia.Failure(reason: "文件路径超出临时目录")
        }
        return url
    }
    static func destination(_ name: String, in folder: URL) throws -> URL {
        let url = try checked(name, folder)
        let stem = url.deletingPathExtension().lastPathComponent.lowercased()
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        guard !names.contains(where: { ($0 as NSString).deletingPathExtension.lowercased() == stem }) else {
            throw XiaoLanMedia.Failure(reason: "临时目录有同名文件，未覆盖")
        }
        return url
    }
    static func capture(_ url: URL, in folder: URL) throws -> OrderDownload {
        let file = try checked(url.lastPathComponent, folder)
        let attrs = try FileManager.default.attributesOfItem(atPath: file.path)
        guard url.standardizedFileURL.path == file.standardizedFileURL.path,
              attrs[.type] as? FileAttributeType == .typeRegular,
              let id = attrs[.systemFileNumber] as? NSNumber else {
            throw XiaoLanMedia.Failure(reason: "无法核对下载文件")
        }
        return OrderDownload(name: url.lastPathComponent, inode: id.uint64Value, digest: try hash(file), created: Date())
    }
    func removeIfUnchanged(in folder: URL) -> Bool {
        do {
            let file = try Self.checked(name, folder)
            let current = try Self.capture(file, in: folder)
            guard current.inode == inode && current.digest == digest else { return false }
            try FileManager.default.removeItem(at: file)
            return true
        } catch { return false }
    }
    private static func records() -> [OrderDownload] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([OrderDownload].self, from: data)) ?? []
    }
    private static func save(_ items: [OrderDownload]) {
        if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: key) }
    }
    func track() {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        Self.save(Self.records().filter { $0.name != name } + [self])
    }
    func finish(in folder: URL) {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        if removeIfUnchanged(in: folder) {
            Self.save(Self.records().filter { $0.name != name || $0.inode != inode })
        }
    }
    static func sweep(in folder: URL) {
        lock.lock()
        defer { lock.unlock() }
        save(records().filter { r in
            if Date().timeIntervalSince(r.created) < 900 { return true }
            guard let url = try? checked(r.name, folder), FileManager.default.fileExists(atPath: url.path) else { return false }
            return !r.removeIfUnchanged(in: folder) && Date().timeIntervalSince(r.created) < 86400
        })
    }
}

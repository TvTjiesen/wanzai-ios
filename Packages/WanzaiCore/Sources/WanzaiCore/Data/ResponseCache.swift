import CryptoKit
import Foundation

public final class ResponseCache: @unchecked Sendable {
    public let directoryURL: URL
    private let lock=NSLock()
    public init(directoryURL: URL) { self.directoryURL=directoryURL; try? FileManager.default.createDirectory(at:directoryURL,withIntermediateDirectories:true) }
    public func bindEpoch(_ epoch: AccountEpoch?) { epoch?.registerReset { [weak self] in self?.clearAll() } }
    public func read(key: String) -> String? {
        let url=fileURL(for:key); lock.lock(); defer { lock.unlock() }
        return try? String(contentsOf:url,encoding:.utf8)
    }
    public func write(key: String, value: String) {
        lock.lock(); defer { lock.unlock() }
        try? FileManager.default.createDirectory(at:directoryURL,withIntermediateDirectories:true)
        try? Data(value.utf8).write(to:fileURL(for:key),options:.atomic)
    }
    public func remove(key: String) { lock.lock(); defer { lock.unlock() }; try? FileManager.default.removeItem(at:fileURL(for:key)) }
    public func totalBytes() -> Int64 {
        lock.lock(); defer { lock.unlock() }
        guard let files=try? FileManager.default.contentsOfDirectory(at:directoryURL,includingPropertiesForKeys:[.fileSizeKey],options:[.skipsHiddenFiles]) else { return 0 }
        return files.reduce(Int64(0)) { total,url in total + Int64((try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 0) }
    }
    public func clearAll() {
        lock.lock(); defer { lock.unlock() }
        guard let files=try? FileManager.default.contentsOfDirectory(at:directoryURL,includingPropertiesForKeys:nil,options:[.skipsHiddenFiles]) else { return }
        for file in files { try? FileManager.default.removeItem(at:file) }
    }
    private func fileURL(for key:String)->URL {
        let digest=SHA256.hash(data:Data(key.utf8)).map { String(format:"%02x",$0) }.joined()
        return directoryURL.appendingPathComponent(digest, isDirectory:false)
    }
}

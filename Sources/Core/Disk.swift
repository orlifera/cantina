import Foundation

/// What a name on disk is. A link is never followed, so a link to a folder is a link.
enum Node: Equatable { case folder, file, link }

/// The questions the rules ask of the disk, so that tests can answer them too.
struct Disk: Sendable {
    /// The names in a folder, spelled as they are on disk, each with what it is. Empty if the folder cannot be read.
    var look: @Sendable (String) -> [String: Node]
    var modified: @Sendable (String) -> Date?

    static let real = Disk(look: { dir in
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isRegularFileKey]; var out: [String: Node] = [:]
        for u in (try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: dir, isDirectory: true), includingPropertiesForKeys: keys, options: [])) ?? [] {
            guard let v = try? u.resourceValues(forKeys: Set(keys)) else { continue }
            if v.isSymbolicLink == true { out[u.lastPathComponent] = .link } else if v.isDirectory == true { out[u.lastPathComponent] = .folder } else if v.isRegularFile == true { out[u.lastPathComponent] = .file }
        }
        return out
    }, modified: { (try? FileManager.default.attributesOfItem(atPath: $0))?[.modificationDate] as? Date })

    /// The room a folder takes on disk, in bytes. Links inside it are counted as links, not as what they point to.
    static func size(_ path: String, stop: () -> Bool = { false }) -> Int64 {
        guard let all = FileManager.default.enumerator(at: URL(fileURLWithPath: path, isDirectory: true), includingPropertiesForKeys: [.totalFileAllocatedSizeKey], options: [], errorHandler: { _, _ in true }) else { return 0 }
        var sum: Int64 = 0
        for case let u as URL in all { if stop() { break }; sum += Int64((try? u.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0) }
        return sum
    }
}

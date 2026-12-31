import Foundation

/// The leftovers this app knows. Nothing else is ever listed or moved.
enum Kind: String, Equatable, Sendable {
    case modules = "node_modules", next = ".next", turbo = ".turbo", swift = ".build", build, pods = "Pods", derived = "DerivedData"
}

/// A folder that can be made again by building its project.
struct Leftover: Identifiable, Equatable, Sendable {
    var path: String
    var kind: Kind
    /// The project it belongs to: the folder it sits in. For DerivedData, the leftover itself.
    var folder: String
    var name: String
    /// The newest change among the project's own top-level files. nil if it has no others.
    var touched: Date?
    var id: String { path }
}

enum Cellar {
    /// How many folders below an added one a leftover may sit.
    static let depth = 6
    static let skipped: Set<String> = [".git", "Library", ".Trash"]
    static let names: Set<String> = ["node_modules", ".next", ".turbo", ".build", "build", "Pods"]
    /// What Xcode puts in a build folder. Without one of these, a folder called build may be anything.
    static let proof = ["Build", "ModuleCache.noindex", "Index.noindex", "info.plist"]

    /// The allow-list. A folder called `name` is a leftover only if what lies next to it proves that it can be rebuilt.
    /// Names are compared as spelled on disk: "Info.plist" is not "info.plist".
    static func rule(_ name: String, beside: [String: Node], inside: () -> [String: Node]) -> Kind? {
        guard beside[name] == .folder else { return nil }
        switch name {
        case "node_modules", ".next", ".turbo": return beside["package.json"] == .file ? Kind(rawValue: name) : nil
        case ".build": return beside["Package.swift"] == .file ? .swift : nil
        case "Pods": return beside["Podfile"] == .file ? .pods : nil
        case "build":
            guard beside["project.yml"] == .file || beside.contains(where: { $0.key.hasSuffix(".xcodeproj") && $0.key.count > 10 && $0.value == .folder }) else { return nil }
            let own = inside(); return proof.contains { own[$0] == .folder || own[$0] == .file } ? .build : nil
        default: return nil
        }
    }
    /// A path as this app writes it: from the root, with no "..", no "." and nothing empty in it. Anything else is refused, not tidied.
    static func clean(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        return parts.count > 1 && parts[0].isEmpty && parts.dropFirst().allSatisfy { !$0.isEmpty && $0 != "." && $0 != ".." }
    }
    private static func parent(_ p: String) -> String { (p as NSString).deletingLastPathComponent }
    private static func last(_ p: String) -> String { (p as NSString).lastPathComponent }
    /// A real folder, not a link to one.
    static func folder(_ path: String, _ disk: Disk) -> Bool { clean(path) && disk.look(parent(path))[last(path)] == .folder }
    /// Folders the search goes into. Never a hidden one, and never one named like a leftover, matched or not.
    static func walkable(_ name: String) -> Bool { !name.hasPrefix(".") && !skipped.contains(name) && !names.contains(name) }

    /// The leftover at this path, if the rule holds right now.
    static func match(_ path: String, _ disk: Disk) -> Kind? {
        guard clean(path) else { return nil }
        return rule(last(path), beside: disk.look(parent(path))) { disk.look(path) }
    }
    /// Strictly inside the root, no deeper than the search goes, and reached through real folders the search would enter.
    static func within(_ path: String, _ root: String, _ disk: Disk) -> Bool {
        guard clean(path), path.hasPrefix(root + "/"), folder(root, disk) else { return false }
        let parts = path.dropFirst(root.count + 1).split(separator: "/").map(String.init); guard parts.count <= depth else { return false }
        var at = root
        for p in parts.dropLast() { guard walkable(p), disk.look(at)[p] == .folder else { return false }; at += "/" + p }
        return true
    }
    /// The check before anything is moved: what this path is now, if the app may still touch it.
    /// `derived` is Xcode's DerivedData folder while that source is on. Only its direct children count.
    static func allowed(_ path: String, roots: [String], derived: String?, _ disk: Disk) -> Kind? {
        if let derived, clean(path), parent(path) == derived, folder(derived, disk), disk.look(derived)[last(path)] == .folder { return .derived }
        return roots.contains(where: { within(path, $0, disk) }) ? match(path, disk) : nil
    }

    /// Everything the allow-list finds under the roots. Never goes into a leftover and never through a link.
    static func scan(_ roots: [String], derived: String?, _ disk: Disk, seen: (Int) -> Void = { _ in }, stop: () -> Bool = { false }) -> [Leftover] {
        var out: [Leftover] = [], had: Set<String> = [], count = 0
        func add(_ l: Leftover) { if had.insert(l.path).inserted { out.append(l) } }
        func walk(_ dir: String, _ level: Int) {
            guard !stop() else { return }; count += 1; seen(count)
            let here = disk.look(dir)
            for name in here.keys.sorted() where here[name] == .folder {
                let path = dir + "/" + name
                if let k = rule(name, beside: here, inside: { disk.look(path) }) { add(Leftover(path: path, kind: k, folder: dir, name: last(dir), touched: touched(dir, except: name, disk))) }
                else if level + 1 < depth, walkable(name) { walk(path, level + 1) }
            }
        }
        for r in roots where folder(r, disk) { walk(r, 0) }
        if let derived, folder(derived, disk) {
            let here = disk.look(derived)
            for name in here.keys.sorted() where here[name] == .folder { let p = derived + "/" + name; add(Leftover(path: p, kind: .derived, folder: p, name: plain(name), touched: touched(p, except: nil, disk))) }
        }
        return out
    }
    /// When the project was last worked on: the newest change among its top-level files and folders, the leftover itself aside.
    static func touched(_ folder: String, except: String?, _ disk: Disk) -> Date? {
        disk.look(folder).keys.filter { $0 != except && $0 != ".DS_Store" }.compactMap { disk.modified(folder + "/" + $0) }.max()
    }
    /// "Shop-bqkxyzabcdefghijklmnopqrstuv" is Shop: Xcode adds 28 letters to the name.
    static func plain(_ name: String) -> String {
        guard let i = name.lastIndex(of: "-"), i != name.startIndex, name[i...].count == 29, name[i...].dropFirst().allSatisfy({ $0.isLetter && $0.isLowercase }) else { return name }
        return String(name[..<i])
    }
    /// Ticked from the start only if the project has been left alone for that many days. One with no date stays unticked.
    static func preselected(_ l: Leftover, days: Int, now: Date) -> Bool { l.touched.map { now.timeIntervalSince($0) >= Double(days) * 86400 } ?? false }

    /// Moves each item to the Trash if, right now, it still is what the list showed. The rest is left alone.
    static func sweep(_ items: [Leftover], roots: [String], derived: String?, _ disk: Disk, trash: (String) throws -> Void) -> (moved: [Leftover], skipped: [Leftover]) {
        var moved: [Leftover] = [], skipped: [Leftover] = []
        for l in items {
            guard allowed(l.path, roots: roots, derived: derived, disk) == l.kind, (try? trash(l.path)) != nil else { skipped.append(l); continue }
            moved.append(l)
        }
        return (moved, skipped)
    }

    static func size(_ bytes: Int64) -> String {
        let b = Double(max(0, bytes))
        return b < 1e3 ? "0 KB" : b < 999_500 ? "\(Int((b / 1e3).rounded())) KB" : b < 999_500_000 ? "\(Int((b / 1e6).rounded())) MB" : String(format: "%.1f GB", b / 1e9)
    }
    static func ago(_ seconds: Double) -> String {
        let d = Int(max(0, seconds) / 86400)
        return d < 1 ? "today" : d == 1 ? "yesterday" : d < 60 ? "\(d) days ago" : d < 730 ? "\(d / 30) months ago" : "\(d / 365) years ago"
    }
    static func report(moved: Int, bytes: Int64, skipped: Int) -> String {
        (moved == 0 ? "Nothing was moved." : "Moved \(size(bytes)) to the Trash.") + (skipped == 0 ? "" : skipped == 1 ? " 1 was left alone: it had changed." : " \(skipped) were left alone: they had changed.")
    }
}

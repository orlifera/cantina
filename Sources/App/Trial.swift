#if DEBUG
import AppKit

/// Runs the real search and the real move to the Trash on an invented tree: CANTINA_TRIAL=/private/tmp/…/new-folder, with CANTINA_DATA.
/// The folder must not exist yet and must be under /private/tmp, so nothing of yours can be in it. Not part of release builds.
@MainActor enum Trial {
    private static var bad = 0
    private static func check(_ what: String, _ ok: Bool, _ more: String = "") { print(ok ? "  ok    \(what)" : "  FAIL  \(what) \(more)"); if !ok { bad += 1 } }

    static func run(in root: String) {
        let fm = FileManager.default
        guard root.hasPrefix("/private/tmp/"), Cellar.clean(root), !fm.fileExists(atPath: root), customData?.hasPrefix("/private/tmp/") == true else { print("The trial only runs in a new folder under /private/tmp"); exit(2) }
        func make(_ p: String) { let u = URL(fileURLWithPath: root + "/" + p); try! fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try! Data(repeating: 7, count: 5000).write(to: u) }
        func age(_ project: String, _ days: Double) { for n in try! fm.contentsOfDirectory(atPath: root + "/" + project) { try! fm.setAttributes([.modificationDate: Date.now.addingTimeInterval(-days * 86400)], ofItemAtPath: root + "/" + project + "/" + n) } }
        func has(_ p: String) -> Bool { fm.fileExists(atPath: root + "/" + p) }
        for f in ["old-site/package.json", "old-site/node_modules/x/index.js", "old-site/.next/cache/a", "fresh-site/package.json", "fresh-site/node_modules/y/index.js", "notes/project.yml", "notes/build/readme.txt",
                  "tool/Package.swift", "tool/.build/debug/tool", "app/project.yml", "app/build/Build/Products/app", "loose/node_modules/z/index.js", "linked/package.json", "changed/package.json", "changed/node_modules/q/index.js"] { make(f) }
        try! fm.createSymbolicLink(atPath: root + "/linked/node_modules", withDestinationPath: root + "/loose/node_modules")
        for p in ["old-site", "tool", "app", "linked", "changed"] { age(p, 40) }
        store.update { $0.folders = [root]; $0.derived = false; $0.days = 14 }
        let e = Engine.shared
        func settle() async { repeat { try? await Task.sleep(for: .seconds(0.2)) } while e.phase != .idle }
        func names(_ r: [Engine.Row]) -> [String] { r.map { String($0.id.dropFirst(root.count + 1)) }.sorted() }
        Task {
            e.scan(); await settle()
            check("only what the allow-list proves is listed", names(e.rows) == ["app/build", "changed/node_modules", "fresh-site/node_modules", "old-site/.next", "old-site/node_modules", "tool/.build"], "\(names(e.rows))")
            check("only projects left alone for 14 days are ticked", names(e.ticked) == ["app/build", "changed/node_modules", "old-site/.next", "old-site/node_modules", "tool/.build"], "\(names(e.ticked))")
            check("every row has a size", e.rows.allSatisfy { ($0.size ?? 0) >= 4096 }, "\(e.rows.map(\.size))")
            try! fm.removeItem(atPath: root + "/changed/package.json") // the proof goes away between the search and the click
            e.move(); await settle()
            check("the ticked ones are gone", !has("old-site/node_modules") && !has("old-site/.next") && !has("tool/.build") && !has("app/build"))
            check("the rest is where it was", ["fresh-site/node_modules/y/index.js", "notes/build/readme.txt", "loose/node_modules/z/index.js", "linked/node_modules", "old-site/package.json", "tool/Package.swift", "app/project.yml"].allSatisfy(has))
            check("one that changed in the meantime is left alone", has("changed/node_modules/q/index.js"))
            check("it says what it did", e.note?.hasPrefix("Moved ") == true && e.note?.hasSuffix("1 was left alone: it had changed.") == true, e.note ?? "nil")
            check("and it looked again", names(e.rows) == ["fresh-site/node_modules"], "\(names(e.rows))")
            print(bad == 0 ? "Everything passed" : "\(bad) failed"); exit(bad == 0 ? 0 : 1)
        }
    }
}
#endif

import XCTest

/// Every test works in its own new folder under the system's temporary one. Nothing is ever moved to the real Trash: the stand-in only notes the path.
final class CoreTests: XCTestCase {
    private var root = ""
    private let fm = FileManager.default
    private let disk = Disk.real
    override func setUpWithError() throws { root = fm.temporaryDirectory.appendingPathComponent("cantina-" + UUID().uuidString).path; try fm.createDirectory(atPath: root, withIntermediateDirectories: true) }
    override func tearDown() { try? fm.removeItem(atPath: root) }

    /// A name that ends with "/" is a folder, the others are files.
    private func make(_ paths: String...) {
        for p in paths {
            let u = URL(fileURLWithPath: root + "/" + p)
            if p.hasSuffix("/") { try! fm.createDirectory(at: u, withIntermediateDirectories: true) } else { try! fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try! Data("x".utf8).write(to: u) }
        }
    }
    private func link(_ at: String, to: String) { try! fm.createSymbolicLink(atPath: root + "/" + at, withDestinationPath: root + "/" + to) }
    private func found(_ roots: [String]? = nil, derived: String? = nil) -> [String] { Cellar.scan(roots ?? [root], derived: derived.map { root + "/" + $0 }, disk).map { String($0.path.dropFirst(root.count + 1)) }.sorted() }
    private func allowed(_ p: String, roots: [String]? = nil, derived: String? = nil) -> Kind? { Cellar.allowed(root + "/" + p, roots: roots ?? [root], derived: derived.map { root + "/" + $0 }, disk) }

    func testTheAllowList() {
        make("web/package.json", "web/node_modules/a/index.js", "web/.next/x", "web/.turbo/x", "web/dist/x", "web/.cache/x", "tool/Package.swift", "tool/.build/x", "ios/Podfile", "ios/Pods/x",
             "gen/project.yml", "gen/build/Build/x", "xc/App.xcodeproj/project.pbxproj", "xc/build/info.plist", "xc2/App.xcodeproj/x", "xc2/build/ModuleCache.noindex/x", "xc3/project.yml", "xc3/build/Index.noindex/x")
        XCTAssertEqual(found(), ["gen/build", "ios/Pods", "tool/.build", "web/.next", "web/.turbo", "web/node_modules", "xc/build", "xc2/build", "xc3/build"])
        XCTAssertEqual(allowed("web/node_modules"), .modules); XCTAssertEqual(allowed("web/.next"), .next); XCTAssertEqual(allowed("web/.turbo"), .turbo)
        XCTAssertEqual(allowed("tool/.build"), .swift); XCTAssertEqual(allowed("ios/Pods"), .pods); XCTAssertEqual(allowed("gen/build"), .build); XCTAssertEqual(allowed("xc/build"), .build)
        for no in ["web/dist", "web/.cache", "web", "web/package.json", "web/node_modules/a", "gen", "xc/App.xcodeproj", "nothing/node_modules"] { XCTAssertNil(allowed(no), no) }
    }
    func testWithoutItsProofNothingMatches() {
        make("a/node_modules/x", "a/.next/x", "a/.turbo/x", "b/.build/x", "c/Pods/x", "d/build/Build/x", "e/package.json/x", "e/node_modules/x", "f/Package.swift", "f/node_modules/x", "f/Pods/x", "g/package.json", "g/.build/x", "g/Pods/x", "g/build/Build/x")
        XCTAssertEqual(found(), []); for no in ["a/node_modules", "a/.next", "a/.turbo", "b/.build", "c/Pods", "d/build", "e/node_modules", "f/node_modules", "f/Pods", "g/.build", "g/build"] { XCTAssertNil(allowed(no), no) }
    }
    /// A folder that just happens to be called build is never matched.
    func testAnyFolderCalledBuildIsLeftAlone() {
        make("a/project.yml", "a/build/report.pdf", "a/build/src/x", "b/App.xcodeproj/x", "b/build/", "c/project.yml", "c/build/Info.plist", "c/build/build/x", "c/build/INDEX.NOINDEX/x",
             "d/.xcodeproj/x", "d/build/Build/x", "e/project.yml/x", "e/build/Build/x", "f/App.xcodeproj", "f/build/Build/x", "g/project.yml", "g/Build/Build/x", "h/project.yml", "h/out/Build/x", "i/project.yml", "i/build")
        XCTAssertEqual(found(), [])
        for no in ["a/build", "b/build", "c/build", "d/build", "e/build", "f/build", "g/Build", "h/out", "i/build"] { XCTAssertNil(allowed(no), no) }
    }
    /// "node_modules" is not "Node_Modules", even on a disk that would open either.
    func testNamesAreExact() {
        make("a/package.json", "a/Node_Modules/x", "b/Package.json", "b/node_modules/x", "c/podfile", "c/Pods/x", "d/package.swift", "d/.build/x")
        XCTAssertEqual(found(), [])
        for no in ["a/Node_Modules", "a/node_modules", "b/node_modules", "c/Pods", "c/pods", "d/.build"] { XCTAssertNil(allowed(no), no) }
    }
    func testLinksAreNeverMatchedOrFollowed() {
        make("real/package.json", "real/node_modules/x", "a/package.json", "b/x", "proof/package.json", "proof2/Build/x", "e/project.yml", "outside/web/package.json", "outside/web/node_modules/x")
        link("a/node_modules", to: "real/node_modules")       // the leftover is a link
        link("b/node_modules", to: "real/node_modules"); link("b/package.json", to: "proof/package.json") // the proof is a link too
        link("alias", to: "real")                             // a link to a project
        link("e/build", to: "proof2")
        make("f/project.yml", "f/build/x"); link("f/build/Build", to: "proof2/Build") // the proof inside is a link
        XCTAssertEqual(found(), ["outside/web/node_modules", "real/node_modules"])
        for no in ["a/node_modules", "b/node_modules", "alias/node_modules", "alias", "e/build", "f/build"] { XCTAssertNil(allowed(no), no) }
        make("in/x"); link("in/way", to: "outside")
        XCTAssertEqual(found([root + "/in"]), [], "a link is not a way out of the folder"); XCTAssertNil(allowed("in/way/web/node_modules", roots: [root + "/in"]))
        link("door", to: "outside"); XCTAssertEqual(found([root + "/door"]), [], "an added folder that became a link is not looked into"); XCTAssertNil(Cellar.allowed(root + "/door/web/node_modules", roots: [root + "/door"], derived: nil, disk))
    }
    func testOnlyInsideTheAddedFolders() {
        make("code/web/package.json", "code/web/node_modules/x", "code2/web/package.json", "code2/web/node_modules/x", "code/package.json", "code/node_modules/x")
        let code = [root + "/code"]
        XCTAssertEqual(allowed("code/web/node_modules", roots: code), .modules); XCTAssertEqual(allowed("code/node_modules", roots: code), .modules)
        XCTAssertNil(allowed("code2/web/node_modules", roots: code), "a folder whose name merely starts the same"); XCTAssertNil(allowed("code/web/node_modules", roots: []), "no folders, nothing allowed")
        XCTAssertNil(allowed("code/web/node_modules", roots: [root + "/code/web/node_modules"]), "never the added folder itself"); XCTAssertNil(allowed("code/web/node_modules", roots: [root + "/gone"]))
        XCTAssertNil(allowed("code/web/node_modules", roots: [root + "/code/"])); XCTAssertNil(allowed("code/web/node_modules", roots: ["/"])); XCTAssertNil(allowed("code/web/node_modules", roots: [""]))
        XCTAssertEqual(found([root + "/code", root + "/code/web", root + "/code"]), ["code/node_modules", "code/web/node_modules"], "found once, whatever the folders share")
        XCTAssertEqual(found([root + "/gone", "/", "", "relative", root + "/code/.."]), [])
    }
    func testOddPathsAreRefused() {
        make("code/web/package.json", "code/web/node_modules/x", "other/web/package.json", "other/web/node_modules/x")
        let code = [root + "/code"]
        for p in ["code/../other/web/node_modules", "code/web/../web/node_modules", "code/./web/node_modules", "code//web/node_modules", "code/web/node_modules/", "code/web/node_modules/.", "code/web/node_modules/..", "code/web/node_modules/../node_modules"] { XCTAssertNil(allowed(p, roots: code), p) }
        XCTAssertNil(Cellar.allowed("code/web/node_modules", roots: code, derived: nil, disk), "not from the root"); XCTAssertNil(Cellar.allowed("", roots: code, derived: nil, disk)); XCTAssertNil(Cellar.allowed("/", roots: ["/"], derived: nil, disk))
        XCTAssertNil(Cellar.allowed(root + "/code/web/node_modules", roots: [root + "/other/../code"], derived: nil, disk), "nor an added folder written that way")
        XCTAssertNil(Cellar.match(root + "/code/web/../web/node_modules", disk)); XCTAssertEqual(Cellar.match(root + "/code/web/node_modules", disk), .modules)
        XCTAssertTrue(["/a", "/a/b c/.d"].allSatisfy(Cellar.clean)); XCTAssertFalse(["", "/", "a", "a/b", "/a/", "/a//b", "/a/./b", "/a/../b", "/..", "~/a", "//a"].contains(where: Cellar.clean))
    }
    func testNeverInsideALeftoverOrAHiddenFolder() {
        make("web/package.json", "web/node_modules/dep/package.json", "web/node_modules/dep/node_modules/x", "loose/node_modules/dep/package.json", "loose/node_modules/dep/node_modules/x",
             ".git/hooks/package.json", ".git/hooks/node_modules/x", "Library/app/package.json", "Library/app/node_modules/x", ".Trash/old/package.json", ".Trash/old/node_modules/x", ".cache/p/package.json", ".cache/p/node_modules/x",
             "out/build/p/package.json", "out/build/p/node_modules/x", "sw/.build/checkouts/dep/Package.swift", "sw/.build/checkouts/dep/.build/x")
        XCTAssertEqual(found(), ["web/node_modules"])
        for no in ["web/node_modules/dep/node_modules", "loose/node_modules/dep/node_modules", ".git/hooks/node_modules", "Library/app/node_modules", ".Trash/old/node_modules", ".cache/p/node_modules", "out/build/p/node_modules", "sw/.build/checkouts/dep/.build"] { XCTAssertNil(allowed(no), no) }
        XCTAssertTrue(["src", "My Apps", "Build"].allSatisfy(Cellar.walkable)); XCTAssertFalse([".git", "Library", ".Trash", ".config", "node_modules", "build", "Pods", ".next"].contains(where: Cellar.walkable))
    }
    func testTheSearchStopsAtSixLevels() {
        make("1/2/3/4/5/package.json", "1/2/3/4/5/node_modules/x", "1/2/3/4/5/6/package.json", "1/2/3/4/5/6/node_modules/x")
        XCTAssertEqual(found(), ["1/2/3/4/5/node_modules"]); XCTAssertEqual(allowed("1/2/3/4/5/node_modules"), .modules); XCTAssertNil(allowed("1/2/3/4/5/6/node_modules"), "what the search cannot find cannot be moved either")
        XCTAssertEqual(allowed("1/2/3/4/5/6/node_modules", roots: [root + "/1"]), .modules)
        var n = 0; XCTAssertEqual(Cellar.scan([root], derived: nil, disk, stop: { n += 1; return n > 3 }).count, 0, "and it can be stopped")
        var seen = 0; _ = Cellar.scan([root], derived: nil, disk, seen: { seen = $0 }); XCTAssertEqual(seen, 6)
    }
    func testDerivedDataOnlyWhenOnAndOnlyItsChildren() {
        make("DD/Shop-abcdefghijklmnopqrstuvwxyzab/Build/x", "DD/ModuleCache.noindex/x", "DD/note.txt", "DD/Shop-abcdefghijklmnopqrstuvwxyzab/Index.noindex/x", "elsewhere/x"); link("DD/away", to: "elsewhere")
        XCTAssertEqual(found([], derived: nil), []); XCTAssertEqual(found([], derived: "DD"), ["DD/ModuleCache.noindex", "DD/Shop-abcdefghijklmnopqrstuvwxyzab"])
        XCTAssertEqual(allowed("DD/ModuleCache.noindex", roots: [], derived: "DD"), .derived); XCTAssertNil(allowed("DD/ModuleCache.noindex", roots: [], derived: nil), "switched off")
        for no in ["DD", "DD/note.txt", "DD/away", "DD/gone", "DD/Shop-abcdefghijklmnopqrstuvwxyzab/Build", "DD/../elsewhere", "elsewhere"] { XCTAssertNil(allowed(no, roots: [], derived: "DD"), no) }
        link("DD2", to: "DD"); XCTAssertNil(allowed("DD2/ModuleCache.noindex", roots: [], derived: "DD2"), "DerivedData itself must be a real folder"); XCTAssertEqual(found([], derived: "DD2"), [])
        let l = Cellar.scan([], derived: root + "/DD", disk); XCTAssertEqual(l.map(\.name), ["ModuleCache.noindex", "Shop"]); XCTAssertEqual(l.map(\.kind), [.derived, .derived]); XCTAssertEqual(l[1].folder, l[1].path); XCTAssertNotNil(l[1].touched)
        XCTAssertEqual(["Shop-abcdefghijklmnopqrstuvwxyzab", "my-app-abcdefghijklmnopqrstuvwxyzab", "my-app", "-abcdefghijklmnopqrstuvwxyzab", "Shop-ABCDEFGHIJKLMNOPQRSTUVWXYZAB", "Shop-abc"].map(Cellar.plain), ["Shop", "my-app", "my-app", "-abcdefghijklmnopqrstuvwxyzab", "Shop-ABCDEFGHIJKLMNOPQRSTUVWXYZAB", "Shop-abc"])
    }
    func testTheProjectsAgeLeavesTheLeftoverOut() throws {
        make("web/package.json", "web/src/x", "web/.DS_Store", "web/node_modules/x", "bare/x")
        let old = Date(timeIntervalSince1970: 1_700_000_000), older = old.addingTimeInterval(-5000)
        func set(_ p: String, _ d: Date) throws { try fm.setAttributes([.modificationDate: d], ofItemAtPath: root + "/" + p) }
        try set("web/package.json", old); try set("web/src", older)
        let l = try XCTUnwrap(Cellar.scan([root], derived: nil, disk).first); XCTAssertEqual(l.touched, old, "not the leftover's own date, nor the Finder's file"); XCTAssertEqual(l.name, "web"); XCTAssertEqual(l.folder, root + "/web"); XCTAssertEqual(l.id, l.path)
        XCTAssertNil(Cellar.touched(root + "/bare", except: "x", disk)); XCTAssertNil(Cellar.touched(root + "/gone", except: nil, disk))
    }
    func testOnlyOldProjectsStartTicked() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func l(_ days: Double?) -> Leftover { Leftover(path: "/x/node_modules", kind: .modules, folder: "/x", name: "x", touched: days.map { now.addingTimeInterval(-$0 * 86400) }) }
        XCTAssertTrue(Cellar.preselected(l(14), days: 14, now: now)); XCTAssertTrue(Cellar.preselected(l(300), days: 14, now: now)); XCTAssertFalse(Cellar.preselected(l(13.99), days: 14, now: now)); XCTAssertFalse(Cellar.preselected(l(0), days: 14, now: now))
        XCTAssertFalse(Cellar.preselected(l(-3), days: 14, now: now), "a date in the future"); XCTAssertFalse(Cellar.preselected(l(nil), days: 14, now: now), "no date, no tick"); XCTAssertTrue(Cellar.preselected(l(2), days: 1, now: now))
    }
    /// What changed between the search and the click is skipped, and only the stand-in for the Trash is ever called.
    func testTheMoveChecksEachOneAgain() throws {
        make("a/package.json", "a/node_modules/x", "b/package.json", "b/node_modules/x", "c/project.yml", "c/build/Build/x", "d/package.json", "d/node_modules/x", "e/package.json", "e/node_modules/x", "f/Package.swift", "f/.build/x", "g/package.json", "g/node_modules/x", "away/x")
        let items = Cellar.scan([root], derived: nil, disk); XCTAssertEqual(items.count, 7)
        try fm.removeItem(atPath: root + "/b/package.json")                                   // no proof any more
        try fm.removeItem(atPath: root + "/c/build/Build")                                    // no longer a build folder of Xcode
        try fm.removeItem(atPath: root + "/d/node_modules"); link("d/node_modules", to: "away") // now a link
        try fm.removeItem(atPath: root + "/e/node_modules")                                   // gone
        var asked: [String] = []
        let r = Cellar.sweep(items, roots: [root], derived: nil, disk) { p in if p.hasSuffix("g/node_modules") { throw CocoaError(.fileWriteNoPermission) }; asked.append(p) }
        XCTAssertEqual(asked, [root + "/a/node_modules", root + "/f/.build"]); XCTAssertEqual(r.moved.map(\.path), asked); XCTAssertEqual(r.skipped.map(\.name), ["b", "c", "d", "e", "g"], "one the Trash refused counts as left alone")
        XCTAssertTrue(fm.fileExists(atPath: root + "/a/node_modules/x"), "the test never moves anything for real")
        asked = []; XCTAssertEqual(Cellar.sweep(items, roots: [root + "/a"], derived: nil, disk) { asked.append($0) }.moved.map(\.name), ["a"], "a folder taken off the list protects what is in it"); XCTAssertEqual(asked.count, 1)
        asked = []; XCTAssertEqual(Cellar.sweep(items, roots: [], derived: nil, disk) { asked.append($0) }.skipped.count, 7); XCTAssertEqual(asked, [])
        var fake = items[0]; fake.kind = .pods; XCTAssertEqual(Cellar.sweep([fake], roots: [root], derived: nil, disk) { asked.append($0) }.skipped.count, 1, "it must still be the kind the list showed")
        fake = items[0]; fake.path = root + "/a/../a/node_modules"; XCTAssertEqual(Cellar.sweep([fake], roots: [root], derived: nil, disk) { asked.append($0) }.skipped.count, 1); XCTAssertEqual(asked, [])
    }
    func testDerivedDataIsCheckedAgainToo() {
        make("DD/One/x", "DD/Two/x")
        let items = Cellar.scan([], derived: root + "/DD", disk); var asked: [String] = []
        XCTAssertEqual(Cellar.sweep(items, roots: [], derived: nil, disk) { asked.append($0) }.skipped.count, 2, "switched off in the meantime"); XCTAssertEqual(asked, [])
        XCTAssertEqual(Cellar.sweep(items, roots: [root], derived: nil, disk) { asked.append($0) }.skipped.count, 2, "a plain folder is no leftover just because it is inside an added one")
        XCTAssertEqual(Cellar.sweep(items, roots: [], derived: root + "/DD", disk) { asked.append($0) }.moved.count, 2); XCTAssertEqual(asked.count, 2)
    }
    func testSizes() throws {
        let sizes: [Int64] = [-1, 0, 999, 1000, 1499, 999_499, 999_500, 1_400_000, 999_499_999, 999_500_000, 1_250_000_000, 31_000_000_000]
        XCTAssertEqual(sizes.map(Cellar.size), ["0 KB", "0 KB", "0 KB", "1 KB", "1 KB", "999 KB", "1 MB", "1 MB", "999 MB", "1.0 GB", "1.2 GB", "31.0 GB"])
        make("s/a/b", "empty/", "elsewhere/big"); try Data(repeating: 1, count: 300_000).write(to: URL(fileURLWithPath: root + "/s/a/big")); try Data(repeating: 1, count: 300_000).write(to: URL(fileURLWithPath: root + "/elsewhere/big")); link("s/out", to: "elsewhere")
        let s = Disk.size(root + "/s"); XCTAssertGreaterThanOrEqual(s, 300_000); XCTAssertLessThan(s, 500_000, "a link counts as a link, not as what it points to")
        XCTAssertEqual(Disk.size(root + "/empty"), 0); XCTAssertEqual(Disk.size(root + "/gone"), 0); XCTAssertEqual(Disk.size(root + "/s", stop: { true }), 0)
    }
    func testWords() {
        let days: [Double] = [-0.1, 0.5, 1, 2, 59, 60, 400, 730, 1200]
        XCTAssertEqual(days.map { Cellar.ago($0 * 86400) }, ["today", "today", "yesterday", "2 days ago", "59 days ago", "2 months ago", "13 months ago", "2 years ago", "3 years ago"])
        XCTAssertEqual(Cellar.report(moved: 3, bytes: 3_100_000_000, skipped: 0), "Moved 3.1 GB to the Trash."); XCTAssertEqual(Cellar.report(moved: 0, bytes: 0, skipped: 1), "Nothing was moved. 1 was left alone: it had changed.")
        XCTAssertEqual(Cellar.report(moved: 1, bytes: 5_000_000, skipped: 2), "Moved 5 MB to the Trash. 2 were left alone: they had changed.")
    }
    func testWhatTheDiskSays() {
        make("d/file", "d/folder/x"); link("d/link", to: "d/folder"); link("d/broken", to: "nowhere")
        XCTAssertEqual(disk.look(root + "/d"), ["file": .file, "folder": .folder, "link": .link, "broken": .link]); XCTAssertEqual(disk.look(root + "/gone"), [:]); XCTAssertEqual(disk.look(root + "/d/file"), [:])
        XCTAssertNotNil(disk.modified(root + "/d/file")); XCTAssertNil(disk.modified(root + "/gone"))
        XCTAssertTrue(Cellar.folder(root + "/d/folder", disk)); XCTAssertFalse(Cellar.folder(root + "/d/link", disk)); XCTAssertFalse(Cellar.folder(root + "/d/file", disk)); XCTAssertFalse(Cellar.folder("/", disk))
    }
    func testStoreKeepsDefaultsForMissingKeys() throws {
        let dir = URL(fileURLWithPath: root + "/data")
        Store(folder: dir).update { $0.folders = ["/x"] }; XCTAssertEqual(Store(folder: dir).state.folders, ["/x"]); XCTAssertEqual(Store(folder: dir).state.days, 14); XCTAssertFalse(Store(folder: dir).state.derived)
        try Data("oops".utf8).write(to: dir.appendingPathComponent("state.json")); XCTAssertEqual(Store(folder: dir).state, AppState())
    }
    func testADamagedFileIsKept() throws {
        let d = URL(fileURLWithPath: root + "/data"); try fm.createDirectory(at: d, withIntermediateDirectories: true)
        let file = d.appendingPathComponent("state.json"); try Data("oops".utf8).write(to: file)
        let s = Store(folder: d); XCTAssertEqual(s.state, AppState())
        var told = 0; s.onChange.append { told += 1 }
        s.update { $0.derived = true }; s.update { $0.derived = true }; XCTAssertEqual(told, 1, "the same value again is not a change")
        XCTAssertEqual(try String(contentsOf: file.appendingPathExtension("damaged"), encoding: .utf8), "oops"); XCTAssertTrue(Store(folder: d).state.derived)
        XCTAssertEqual(try fm.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int, 0o600)
    }
    func testAnEmptySettingsFileKeepsEveryDefault() throws {
        let s = try JSONDecoder().decode(AppState.self, from: Data("{}".utf8)); XCTAssertEqual(s, AppState()); XCTAssertEqual(s.folders, [], "no folder until the person adds one"); XCTAssertFalse(s.derived); XCTAssertEqual(s.days, 14)
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: Data(#"{"days":0}"#.utf8)).days, 1)
    }
}

import AppKit
import Observation

@MainActor @Observable final class Engine {
    static let shared = Engine()
    enum Phase: Equatable { case idle, looking, measuring, moving }
    struct Row: Identifiable, Equatable, Sendable { var item: Leftover, size: Int64? = nil; var id: String { item.path } }
    nonisolated static let derived = NSHomeDirectory() + "/Library/Developer/Xcode/DerivedData"

    private(set) var rows: [Row] = []
    private(set) var phase = Phase.idle
    /// Folders looked into so far.
    private(set) var looked = 0
    /// What the last move did. Kept here so that it is still there when the panel opens again.
    private(set) var note: String?
    /// Ticks the person set by hand. The others follow the age of the project.
    private var chosen: [String: Bool] = [:]
    @ObservationIgnored private var run = 0
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var scanned = Date.distantPast
    @ObservationIgnored var fixed = false
    /// The only thing that removes anything: the Trash, so it can all be put back. A stand-in is for tests.
    @ObservationIgnored var trash: @Sendable (String) throws -> Void = { try FileManager.default.trashItem(at: URL(fileURLWithPath: $0, isDirectory: true), resultingItemURL: nil) }

    var measured: Int { rows.filter { $0.size != nil }.count }
    var total: Int64 { rows.reduce(0) { $0 + ($1.size ?? 0) } }
    var ticked: [Row] { rows.filter { isTicked($0.item) } }
    var stale: Bool { phase == .idle && Date.now.timeIntervalSince(scanned) > 600 }
    func isTicked(_ l: Leftover) -> Bool { chosen[l.path] ?? Cellar.preselected(l, days: store.state.days, now: .now) }
    func tick(_ l: Leftover, _ on: Bool) { guard phase == .idle else { return }; chosen[l.path] = on; note = nil }

    func show(_ r: [Row]) { fixed = true; rows = r.sorted { ($0.size ?? 0) > ($1.size ?? 0) } }
    /// Looks for leftovers, then measures them one by one. Both away from the main thread.
    func scan(quiet: Bool = false) {
        guard !fixed, phase != .moving else { return }
        work?.cancel(); run += 1; phase = .looking; looked = 0; if !quiet { note = nil }
        let id = run, s = store.state, roots = s.folders, derived = s.derived ? Self.derived : nil
        work = Task.detached(priority: .utility) { [self] in
            let found = Cellar.scan(roots, derived: derived, .real, seen: { n in if n % 64 == 0 { Task { @MainActor in if self.run == id { self.looked = n } } } }, stop: { Task.isCancelled })
            guard await list(found, id) else { return }
            for l in found { let size = Disk.size(l.path, stop: { Task.isCancelled }); guard await sized(l.path, size, id) else { return } }
            await done(id)
        }
    }
    private func list(_ found: [Leftover], _ id: Int) -> Bool {
        guard run == id else { return false }
        rows = found.map { Row(item: $0) }; chosen = chosen.filter { c in found.contains { $0.path == c.key } }; phase = .measuring; return true
    }
    private func sized(_ path: String, _ size: Int64, _ id: Int) -> Bool {
        guard run == id else { return false }
        if let i = rows.firstIndex(where: { $0.id == path }) { rows[i].size = size }; return true
    }
    /// The list is put in order once, when every size is known, and only then can anything be ticked or moved.
    private func done(_ id: Int) {
        guard run == id else { return }
        rows.sort { ($0.size ?? 0, $1.item.path) > ($1.size ?? 0, $0.item.path) }; scanned = .now; phase = .idle
    }

    /// Moves the ticked rows to the Trash. Each is checked again against the rules just before.
    func move() {
        let these = ticked; guard !fixed, phase == .idle, !these.isEmpty else { return }
        work?.cancel(); run += 1; phase = .moving; note = nil
        let s = store.state, roots = s.folders, derived = s.derived ? Self.derived : nil, trash = trash
        Task {
            let r = await Task.detached(priority: .userInitiated) { Cellar.sweep(these.map(\.item), roots: roots, derived: derived, .real, trash: trash) }.value
            let gone = Set(r.moved.map(\.path))
            note = Cellar.report(moved: r.moved.count, bytes: these.filter { gone.contains($0.id) }.reduce(0) { $0 + ($1.size ?? 0) }, skipped: r.skipped.count)
            chosen = [:]; phase = .idle; scan(quiet: true)
        }
    }
}

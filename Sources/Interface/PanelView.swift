import ServiceManagement
import SwiftUI

struct PanelView: View {
    @State private var login = SMAppService.mainApp.status == .enabled
    private var engine: Engine { .shared }
    private var sources: Bool { !store.state.folders.isEmpty || store.state.derived }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Cantina").font(.system(size: 20, weight: .semibold)); Spacer()
                Text(status).foregroundStyle(.secondary).monospacedDigit()
            }.padding(EdgeInsets(top: 18, leading: 20, bottom: 12, trailing: 20))
            Divider()
            list.frame(maxHeight: 380).fixedSize(horizontal: false, vertical: true)
            if sources || engine.note != nil || !engine.rows.isEmpty { Divider(); bar }
            Divider()
            settings
        }.frame(width: 420)
    }
    private var status: String {
        let n = engine.rows.count
        switch engine.phase {
        case .looking where n == 0: return sources ? "Looking…" : ""
        case .measuring: return "Measuring \(engine.measured) of \(n)"
        case .moving: return "Moving…"
        default: return n == 0 ? "" : "\(Cellar.size(engine.total)) in \(n) \(n == 1 ? "leftover" : "leftovers")"
        }
    }
    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                if !sources, engine.rows.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Add a folder where your projects live. Cantina looks there for build leftovers that can be made again, such as node_modules, and nowhere else.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Button("Add folder…") { addFolder() }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 14).padding(.horizontal, 10)
                } else if engine.rows.isEmpty {
                    if engine.phase == .looking { HStack(spacing: 8) { ProgressView().controlSize(.small); Text(engine.looked > 0 ? "Looked into \(engine.looked) folders…" : "Looking…").monospacedDigit() }.foregroundStyle(.secondary).padding(.vertical, 14).padding(.horizontal, 10) }
                    else { Text("Nothing to clear: no leftovers in your folders.").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 14).padding(.horizontal, 10) }
                }
                ForEach(engine.rows) { Row(row: $0) }
            }.padding(10)
        }.scrollBounceBehavior(.basedOnSize)
    }
    /// The one button, with what it will free.
    private var bar: some View {
        let ticked = engine.ticked, free = ticked.reduce(Int64(0)) { $0 + ($1.size ?? 0) }
        return HStack(spacing: 10) {
            if let note = engine.note { Text(note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            else if engine.phase == .looking, !engine.rows.isEmpty { ProgressView().controlSize(.small); Text("Looking again…").foregroundStyle(.secondary) }
            Spacer(minLength: 8)
            Button { engine.scan() } label: { Image(systemName: "arrow.clockwise") }.help("Look again").accessibilityLabel("Look again").disabled(engine.phase != .idle)
            Button(ticked.isEmpty || engine.phase != .idle ? "Move to Trash" : "Move \(Cellar.size(free)) to Trash") { engine.move() }
                .buttonStyle(.glassProminent).disabled(ticked.isEmpty || engine.phase != .idle).help("Everything goes to the Trash, so you can put it back")
        }.padding(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
    }
    private var settings: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(store.state.folders, id: \.self) { f in
                HStack(spacing: 6) {
                    Image(systemName: "folder").foregroundStyle(.secondary); Text((f as NSString).abbreviatingWithTildeInPath).lineLimit(1).truncationMode(.middle).help(f); Spacer()
                    Button { store.update { $0.folders.removeAll { $0 == f } } } label: { Image(systemName: "minus.circle") }.buttonStyle(.plain).foregroundStyle(.secondary).help("Stop looking in this folder. Nothing in it is changed.").accessibilityLabel("Remove \(f)")
                }
            }
            if sources { Button("Add folder…") { addFolder() } }
            Toggle("Xcode's DerivedData too", isOn: Binding(get: { store.state.derived }, set: { v in store.update { $0.derived = v } }))
            Stepper("Tick what was not touched for \(store.state.days) \(store.state.days == 1 ? "day" : "days")", value: Binding(get: { store.state.days }, set: { v in store.update { $0.days = v } }), in: 1...365)
            HStack {
                Toggle("Open at login", isOn: Binding(get: { login }, set: { on in
                    guard customData == nil else { return }
                    try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister(); login = SMAppService.mainApp.status == .enabled
                })); Spacer(); Button("Quit") { NSApp.terminate(nil) }
            }
        }.toggleStyle(.checkbox).padding(EdgeInsets(top: 14, leading: 20, bottom: 16, trailing: 20))
    }
}
private struct Row: View {
    let row: Engine.Row
    var body: some View {
        let l = row.item, e = Engine.shared
        HStack(spacing: 10) {
            Toggle("", isOn: Binding(get: { e.isTicked(l) }, set: { e.tick(l, $0) })).labelsHidden().toggleStyle(.checkbox).disabled(e.phase != .idle)
                .accessibilityLabel(Text(verbatim: "Move \(l.kind.rawValue) of \(l.name) to the Trash"))
            VStack(alignment: .leading, spacing: 2) {
                Button { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: l.folder, isDirectory: true)]) } label: {
                    Text(verbatim: l.name).font(.system(size: 14, weight: .semibold)).lineLimit(1).truncationMode(.middle).contentShape(.rect)
                }.buttonStyle(.plain).help("Show in Finder: \(l.path)").accessibilityLabel(Text(verbatim: "Show \(l.name) in Finder"))
                Text(verbatim: l.kind.rawValue + ", " + (l.touched.map { "touched " + Cellar.ago(Date.now.timeIntervalSince($0)) } ?? "nothing else in the project")).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            if let s = row.size { Text(Cellar.size(s)).monospacedDigit() } else { ProgressView().controlSize(.small).accessibilityLabel("Measuring") }
        }.padding(.horizontal, 10).padding(.vertical, 8)
    }
}

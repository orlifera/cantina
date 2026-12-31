#if DEBUG
import AppKit
import SwiftUI

/// Draws the panel into a file without showing it, to look at it while developing. Not part of release builds.
@MainActor enum Snapshot {
    /// Invented projects, so that nobody's real ones end up in a picture.
    static func fill() {
        func r(_ n: String, _ k: Kind, _ gb: Double, _ days: Double) -> Engine.Row { Engine.Row(item: Leftover(path: "/tmp/\(n)/\(k.rawValue)", kind: k, folder: "/tmp/" + n, name: n, touched: Date.now.addingTimeInterval(-days * 86400)), size: Int64(gb * 1e9)) }
        Engine.shared.show([r("bakery-site", .modules, 1.4, 90), r("bakery-site", .next, 0.31, 90), r("tide-clock", .modules, 0.82, 0.2), r("lighthouse", .swift, 2.6, 400), r("photo-map", .build, 0.47, 20), r("field-notes", .pods, 0.12, 3)])
    }
    static func take(to path: String) {
        let v = NSHostingView(rootView: PanelView().background(Color(nsColor: .windowBackgroundColor))), w = NSWindow(contentRect: CGRect(origin: .zero, size: v.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        w.contentView = v; Shot.save(w, to: path, fit: true)
    }
}
#endif

import AppKit
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem?
    private lazy var panel = Dropdown(PanelView())

    func applicationDidFinishLaunching(_ n: Notification) {
        if customData == nil, let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) { NSApp.terminate(nil); return }
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if let p = env["CANTINA_SNAPSHOT"], customData != nil { if env["CANTINA_EMPTY"] == nil { Snapshot.fill() }; Snapshot.take(to: p); return }
        if let root = env["CANTINA_TRIAL"], customData != nil { Trial.run(in: root); return }
        #endif
        let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength); i.button?.target = self; i.button?.action = #selector(toggle)
        i.button?.image = NSImage(systemSymbolName: "shippingbox", accessibilityDescription: "Cantina"); item = i
        var last = (store.state.folders, store.state.derived)
        store.onChange.append { let now = (store.state.folders, store.state.derived); if now != last { last = now; Engine.shared.scan() } }
        showPanel = { [weak self] in if let self, !self.panel.isShown { self.panel.toggle(from: self.item?.button) } }
        Engine.shared.scan()
    }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { toggle(); return false }
    @objc private func toggle() {
        if !panel.isShown, Engine.shared.stale { Engine.shared.scan(quiet: true) }; panel.toggle(from: item?.button)
    }
}

import AppKit

/// Set CANTINA_DATA to run against another folder, for example while developing.
let customData = ProcessInfo.processInfo.environment["CANTINA_DATA"]
let dataFolder = customData.map { URL(fileURLWithPath: $0, isDirectory: true) }
    ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Cantina", isDirectory: true)
let store = Store(folder: dataFolder)

/// Opens the panel again, after a window of the system took its place.
@MainActor var showPanel: () -> Void = {}

/// Asks for folders to look in. The panel closes meanwhile, because the system's window takes the keyboard.
@MainActor func addFolder() {
    let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false; p.allowsMultipleSelection = true; p.prompt = "Add"; p.message = "Choose a folder where your projects live"
    NSApp.activate(); guard p.runModal() == .OK else { showPanel(); return }
    let new = p.urls.map { $0.resolvingSymlinksInPath().path }.filter(Cellar.clean)
    store.update { for n in new where !$0.folders.contains(n) { $0.folders.append(n) } }; showPanel()
}

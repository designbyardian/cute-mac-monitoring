import AppKit

/// Choices for one of the heavy apps.
final class AppCloser: NSObject {
    private let app: AppLoad
    private let running: NSRunningApplication

    private init(_ app: AppLoad, _ running: NSRunningApplication) {
        (self.app, self.running) = (app, running)
    }

    /// Nil when there is nothing to show; one line of explanation for parts of macOS.
    static func menu(for app: AppLoad) -> NSMenu? {
        let menu = NSMenu()
        guard let running = app.closable else {
            menu.addItem(note(tr("\(app.name) tidak bisa ditutup dari sini", "\(app.name) can't be closed from here")))
            menu.addItem(note(tr("Ini proses latar belakang atau bagian dari macOS.", "It is a background process or part of macOS.")))
            return menu
        }
        let closer = AppCloser(app, running)
        menu.addItem(note(tr("\(app.name) memakai \(Int(app.percent.rounded()))% CPU", "\(app.name) is using \(Int(app.percent.rounded()))% CPU")))
        for (title, action) in [(tr("Tampilkan \(app.name)", "Show \(app.name)"), #selector(show)), (tr("Tutup \(app.name)", "Quit \(app.name)"), #selector(quit)), (tr("Tutup paksa…", "Force quit…"), #selector(forceQuit))] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = closer
            // The menu item keeps its target alive.
            item.representedObject = closer
            menu.addItem(item)
        }
        return menu
    }

    private static func note(_ text: String) -> NSMenuItem {
        let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    @objc private func show() { running.activate(options: [.activateIgnoringOtherApps]) }

    /// Same as Command-Q: the app can still ask about unsaved work.
    @objc private func quit() {
        running.terminate()
        // Bring a "save changes?" question to the front instead of leaving it hidden.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [running] in
            if !running.isTerminated { running.activate(options: [.activateIgnoringOtherApps]) }
        }
    }

    @objc private func forceQuit() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = tr("Tutup paksa \(app.name)?", "Force quit \(app.name)?")
        alert.informativeText = tr("Pekerjaan yang belum disimpan di \(app.name) akan hilang.", "Unsaved work in \(app.name) will be lost.")
        alert.addButton(withTitle: tr("Batal", "Cancel"))
        alert.addButton(withTitle: tr("Tutup Paksa", "Force Quit")).hasDestructiveAction = true
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn { running.forceTerminate() }
    }
}

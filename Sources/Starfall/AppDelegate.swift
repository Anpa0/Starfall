import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var hud: HUDController?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        hud = HUDController()
        hud?.show()
        setupStatusItem()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "cloud.fill", accessibilityDescription: "Starfall")
        }
        let menu = NSMenu()
        let quit = NSMenuItem(title: "Quit Starfall", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
    }
}

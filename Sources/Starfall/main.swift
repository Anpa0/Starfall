import AppKit

// Unbuffered stdout/stderr so logs survive pkill/SIGTERM when run from a shell.
setbuf(stdout, nil)
setbuf(stderr, nil)

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}

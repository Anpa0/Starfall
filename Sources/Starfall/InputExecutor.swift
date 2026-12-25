import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

enum InputError: Error, LocalizedError {
    case accessibilityPermissionRequired
    case unknownKey(String)
    case eventCreationFailed

    var errorDescription: String? {
        switch self {
        case .accessibilityPermissionRequired:
            return "Accessibility permission needed — allow Starfall in System Settings, then retry"
        case .unknownKey(let k):
            return "Unknown key: \(k)"
        case .eventCreationFailed:
            return "Could not create input event"
        }
    }
}

/// Executes Starfall commands through CoreGraphics events (CGEvent).
/// Model coordinates are normalized 0–1000 across the main display (origin
/// top-left), matching the grounding convention of modern vision models; they
/// are converted to points on the main display's global coordinate space.
/// Before acting at a location the visible agent cursor glides there.
@MainActor
enum InputExecutor {
    private static let source = CGEventSource(stateID: .hidSystemState)

    // MARK: - Permissions

    /// Returns whether Accessibility (input monitoring) is granted; optionally
    /// triggers the macOS prompt once.
    @discardableResult
    static func isTrusted(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    // MARK: - Execution

    static func execute(_ command: StarfallCommand) async throws {
        guard isTrusted(prompt: false) else {
            throw InputError.accessibilityPermissionRequired
        }

        switch command {
        case .click(let x, let y):
            let p = point(x: x, y: y)
            await AgentCursor.shared.glide(to: p)
            await click(at: p, count: 1, right: false)

        case .doubleClick(let x, let y):
            let p = point(x: x, y: y)
            await AgentCursor.shared.glide(to: p)
            await click(at: p, count: 2, right: false)

        case .rightClick(let x, let y):
            let p = point(x: x, y: y)
            await AgentCursor.shared.glide(to: p)
            await click(at: p, count: 1, right: true)

        case .move(let x, let y):
            await AgentCursor.shared.glide(to: point(x: x, y: y))

        case .drag(let x1, let y1, let x2, let y2):
            let start = point(x: x1, y: y1)
            let end = point(x: x2, y: y2)
            await AgentCursor.shared.glide(to: start)
            await drag(from: start, to: end)
            AgentCursor.shared.jump(to: end)

        case .scroll(let x, let y, let dy):
            if let x, let y {
                await AgentCursor.shared.glide(to: point(x: x, y: y))
            }
            scrollBy(dy)

        case .type(let text):
            await typeText(text)

        case .key(let combo):
            try await pressKey(combo: combo)

        case .wait(let ms):
            try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)

        case .done:
            break
        }
    }

    // MARK: - Coordinates

    /// Normalized (0–1000) coordinates -> global CGEvent point (origin top-left
    /// of the main display, in points).
    static func point(x: Double, y: Double) -> CGPoint {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let frame = screen.frame
        let px = frame.minX + frame.width * CGFloat(x) / 1000.0
        let py = frame.minY + frame.height * CGFloat(y) / 1000.0
        return CGPoint(x: px, y: py)
    }

    // MARK: - Mouse

    static func moveMouse(to p: CGPoint) async {
        guard let e = CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left) else { return }
        e.post(tap: .cghidEventTap)
        try? await Task.sleep(nanoseconds: 40_000_000)
    }

    /// Finds the frontmost normal window (layer 0) containing a screen point
    /// and returns its owning process id and window number.
    private static func windowTarget(at point: CGPoint) -> (pid: pid_t, windowNumber: Int)? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        let myPID = ProcessInfo.processInfo.processIdentifier
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != myPID else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            if rect.contains(point) {
                let number = (info[kCGWindowNumber as String] as? Int) ?? 0
                return (pid, number)
            }
        }
        return nil
    }

    private static func click(at p: CGPoint, count: Int, right: Bool) async {
        let downType: CGEventType = right ? .rightMouseDown : .leftMouseDown
        let upType: CGEventType = right ? .rightMouseUp : .leftMouseUp
        let button: CGMouseButton = right ? .right : .left

        // Preferred: post the click directly into the target app's event stream.
        // It lands at the location without warping the user's system pointer —
        // only Starfall's own visible cursor travels. The window-number fields
        // tell AppKit which window the event belongs to.
        if let target = windowTarget(at: p) {
            for i in 1...max(1, count) {
                if let down = CGEvent(mouseEventSource: source, mouseType: downType, mouseCursorPosition: p, mouseButton: button),
                   let up = CGEvent(mouseEventSource: source, mouseType: upType, mouseCursorPosition: p, mouseButton: button) {
                    for event in [down, up] {
                        event.setIntegerValueField(.mouseEventClickState, value: Int64(i))
                        event.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: Int64(target.windowNumber))
                        event.setIntegerValueField(.mouseEventWindowUnderMousePointerThatCanHandleThisEvent, value: Int64(target.windowNumber))
                    }
                    down.postToPid(target.pid)
                    try? await Task.sleep(nanoseconds: 20_000_000)
                    up.postToPid(target.pid)
                    try? await Task.sleep(nanoseconds: 60_000_000)
                }
            }
            return
        }

        // Fallback (no window under the point): global events; the system
        // pointer moves to the location.
        await moveMouse(to: p)
        for i in 1...max(1, count) {
            if let down = CGEvent(mouseEventSource: source, mouseType: downType, mouseCursorPosition: p, mouseButton: button),
               let up = CGEvent(mouseEventSource: source, mouseType: upType, mouseCursorPosition: p, mouseButton: button) {
                down.setIntegerValueField(.mouseEventClickState, value: Int64(i))
                up.setIntegerValueField(.mouseEventClickState, value: Int64(i))
                down.post(tap: .cghidEventTap)
                try? await Task.sleep(nanoseconds: 20_000_000)
                up.post(tap: .cghidEventTap)
                try? await Task.sleep(nanoseconds: 60_000_000)
            }
        }
    }

    private static func drag(from start: CGPoint, to end: CGPoint) async {
        await moveMouse(to: start)
        guard let down = CGEvent(mouseEventSource: source, mouseType: .leftMouseDown, mouseCursorPosition: start, mouseButton: .left) else { return }
        down.post(tap: .cghidEventTap)
        try? await Task.sleep(nanoseconds: 60_000_000)

        let steps = 18
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let p = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
            if let move = CGEvent(mouseEventSource: source, mouseType: .leftMouseDragged, mouseCursorPosition: p, mouseButton: .left) {
                move.post(tap: .cghidEventTap)
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        if let up = CGEvent(mouseEventSource: source, mouseType: .leftMouseUp, mouseCursorPosition: end, mouseButton: .left) {
            up.post(tap: .cghidEventTap)
        }
        try? await Task.sleep(nanoseconds: 60_000_000)
    }

    private static func scrollBy(_ dy: Double) {
        // CGEvent wheel1 positive scrolls content down; our DSL says positive DY = down.
        if let e = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 1, wheel1: Int32(-dy), wheel2: 0, wheel3: 0) {
            e.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Keyboard

    static func typeText(_ text: String) async {
        let units = Array(text.utf16)
        guard !units.isEmpty else { return }
        if let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
           let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) {
            down.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            down.post(tap: .cghidEventTap)
            try? await Task.sleep(nanoseconds: 15_000_000)
            up.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            up.post(tap: .cghidEventTap)
            try? await Task.sleep(nanoseconds: 40_000_000)
        }
    }

    private static let keyCodes: [String: CGKeyCode] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
        "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26,
        "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35,
        "return": 36, "enter": 36, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42,
        ",": 43, "/": 44, "n": 45, "m": 46, ".": 47,
        "tab": 48, "space": 49, "`": 50, "delete": 51, "backspace": 51,
        "escape": 53, "esc": 53,
        "home": 115, "pageup": 116, "forwarddelete": 117, "end": 119, "pagedown": 121,
        "left": 123, "right": 124, "down": 125, "up": 126,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100,
        "f9": 101, "f10": 109, "f11": 103, "f12": 111
    ]

    /// Symbols that live on the shifted layer of a US-layout key.
    private static let shiftedSymbols: [String: String] = [
        "*": "8", "+": "=", "(": "9", ")": "0", ":": ";", "!": "1", "@": "2",
        "&": "7", "%": "5", "$": "4", "#": "3", "_": "-", "?": "/", "\"": "'",
        "<": ",", ">": ".", "~": "`", "{": "[", "}": "]", "|": "\\"
    ]

    static func pressKey(combo: String) async throws {
        let parts = combo.lowercased()
            .replacingOccurrences(of: " ", with: "")
            .split(separator: "+")
            .map(String.init)
        guard let keyName = parts.last else { throw InputError.unknownKey(combo) }

        var flags: CGEventFlags = []
        for mod in parts.dropLast() {
            switch mod {
            case "cmd", "command": flags.insert(.maskCommand)
            case "shift": flags.insert(.maskShift)
            case "alt", "option", "opt": flags.insert(.maskAlternate)
            case "ctrl", "control": flags.insert(.maskControl)
            default: break
            }
        }

        var resolvedName = keyName
        if keyCodes[keyName] == nil, let base = shiftedSymbols[keyName] {
            resolvedName = base
            flags.insert(.maskShift)
        }

        guard let code = keyCodes[resolvedName] else { throw InputError.unknownKey(keyName) }

        guard let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false) else {
            throw InputError.eventCreationFailed
        }
        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        try? await Task.sleep(nanoseconds: 25_000_000)
        up.post(tap: .cghidEventTap)
        try? await Task.sleep(nanoseconds: 40_000_000)
    }
}

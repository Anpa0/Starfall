import Foundation

/// Starfall's minimal command language. The model replies with one command per line;
/// coordinates are screenshot pixels with the origin at the top-left of the image.
enum StarfallCommand: Equatable {
    case click(x: Double, y: Double)
    case doubleClick(x: Double, y: Double)
    case rightClick(x: Double, y: Double)
    case move(x: Double, y: Double)
    case drag(x1: Double, y1: Double, x2: Double, y2: Double)
    case scroll(x: Double?, y: Double?, dy: Double)
    case type(String)
    case key(String)
    case wait(Int)
    case done(String)

    var statusLabel: String {
        switch self {
        case .click: return "Clicking…"
        case .doubleClick: return "Double-clicking…"
        case .rightClick: return "Right-clicking…"
        case .move: return "Moving…"
        case .drag: return "Dragging…"
        case .scroll: return "Scrolling…"
        case .type: return "Typing…"
        case .key: return "Pressing keys…"
        case .wait: return "Waiting…"
        case .done: return "Done"
        }
    }
}

enum CommandDSL {
    /// Parses the model's reply into commands. Lines that don't parse are ignored.
    static func parse(_ text: String) -> [StarfallCommand] {
        var result: [StarfallCommand] = []

        for rawLine in text.components(separatedBy: .newlines) {
            var line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("```") { continue }
            if line.hasPrefix("- ") || line.hasPrefix("* ") {
                line = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            }
            let lower = line.lowercased()

            // Commands whose argument is free text (preserve spaces and case).
            if lower == "done" {
                result.append(.done("Done"))
                continue
            }
            if lower.hasPrefix("done ") {
                let rest = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                result.append(.done(rest.isEmpty ? "Done" : rest))
                continue
            }
            if lower.hasPrefix("type ") {
                let rest = String(line.dropFirst(5))
                if !rest.isEmpty { result.append(.type(rest)) }
                continue
            }
            if lower.hasPrefix("key ") {
                let rest = String(line.dropFirst(4)).trimmingCharacters(in: .whitespaces)
                if !rest.isEmpty { result.append(.key(rest)) }
                continue
            }

            let parts = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard let verb = parts.first?.lowercased() else { continue }
            func num(_ i: Int) -> Double? {
                guard i < parts.count else { return nil }
                return Double(parts[i])
            }

            switch verb {
            case "click":
                if let x = num(1), let y = num(2) { result.append(.click(x: x, y: y)) }
            case "double_click", "doubleclick", "double":
                if let x = num(1), let y = num(2) { result.append(.doubleClick(x: x, y: y)) }
            case "right_click", "rightclick":
                if let x = num(1), let y = num(2) { result.append(.rightClick(x: x, y: y)) }
            case "move":
                if let x = num(1), let y = num(2) { result.append(.move(x: x, y: y)) }
            case "drag":
                if let x1 = num(1), let y1 = num(2), let x2 = num(3), let y2 = num(4) {
                    result.append(.drag(x1: x1, y1: y1, x2: x2, y2: y2))
                }
            case "scroll":
                if parts.count >= 4, let x = num(1), let y = num(2), let dy = num(3) {
                    result.append(.scroll(x: x, y: y, dy: dy))
                } else if parts.count >= 2, let dy = num(1) {
                    result.append(.scroll(x: nil, y: nil, dy: dy))
                }
            case "wait":
                if let ms = num(1) { result.append(.wait(Int(max(0, min(ms, 3000))))) }
            default:
                break
            }
        }
        return result
    }
}

enum AgentPrompt {
    static func userPrompt(task: String, history: [String]) -> String {
        var lines: [String] = []
        lines.append("Task: \(task)")
        lines.append("")
        lines.append("Coordinates are normalized 0–1000 relative to the screenshot (x right, y down, origin top-left).")
        if !history.isEmpty {
            lines.append("")
            lines.append("Previous steps:")
            lines.append(contentsOf: history.suffix(4))
        }
        lines.append("")
        lines.append("Reply with the next commands, or finish with: done <short summary>")
        return lines.joined(separator: "\n")
    }
}

import Foundation

/// User configuration, stored outside the repo at ~/.starfall/config.json:
///   { "openRouterAPIKey": "sk-or-...", "model": "google/gemma-4-26b-a4b-it" }
/// Environment variables OPENROUTER_API_KEY and STARFALL_MODEL override the file.
struct StarfallConfig: Codable {
    var openRouterAPIKey: String
    var model: String

    /// Chosen empirically (2026-12-25): 8/8 on the grounding eval and the only
    /// model that completed the fresh-state multi-step Calculator task cleanly
    /// in 4 steps (qwen3.8-omni-flash); tencent/hy4.1-flash also passed but is slower.
    static let defaultModel = "qwen/qwen3.8-omni-flash"

    init(openRouterAPIKey: String = "", model: String = StarfallConfig.defaultModel) {
        self.openRouterAPIKey = openRouterAPIKey
        self.model = model
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.openRouterAPIKey = try c.decodeIfPresent(String.self, forKey: .openRouterAPIKey) ?? ""
        self.model = try c.decodeIfPresent(String.self, forKey: .model) ?? StarfallConfig.defaultModel
    }

    static func load() -> StarfallConfig {
        var cfg = StarfallConfig()
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".starfall/config.json")
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(StarfallConfig.self, from: data) {
            cfg = decoded
        }
        let env = ProcessInfo.processInfo.environment
        if let key = env["OPENROUTER_API_KEY"], !key.isEmpty {
            cfg.openRouterAPIKey = key
        }
        if let model = env["STARFALL_MODEL"], !model.isEmpty {
            cfg.model = model
        }
        return cfg
    }
}

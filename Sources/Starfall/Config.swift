import Foundation

/// User configuration, stored outside the repo at ~/.starfall/config.json:
///   { "openRouterAPIKey": "sk-or-...", "model": "google/gemma-4-26b-a4b-it" }
/// Environment variables OPENROUTER_API_KEY and STARFALL_MODEL override the file.
struct StarfallConfig: Codable {
    var openRouterAPIKey: String
    var model: String

    /// Chosen empirically: fastest accurate grounding in the benchmark (1.1 s,
    /// 3.5/1000 normalized error) and the only model that completed the
    /// multi-step Calculator task correctly under the enforced loop.
    static let defaultModel = "google/gemini-3.1-flash-lite"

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

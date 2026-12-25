import Foundation

enum OpenRouterError: Error, LocalizedError {
    case missingKey
    case http(status: Int, body: String)
    case emptyReply

    var errorDescription: String? {
        switch self {
        case .missingKey:
            return "No OpenRouter API key configured"
        case .http(let status, let body):
            let snippet = body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120)
            return "OpenRouter HTTP \(status): \(snippet)"
        case .emptyReply:
            return "The model returned an empty reply"
        }
    }
}

/// Minimal OpenRouter chat-completions client for vision requests.
struct OpenRouterClient {
    let apiKey: String
    let model: String

    private static let endpoint = URL(string: "https://openrouter.ai/api/v1/chat/completions")!

    private static let systemPrompt = """
    You are Starfall, a macOS computer-use assistant. The user gives you a request and a \
    screenshot of their screen. Reply in one or two short sentences — say what you see \
    and what you would do. Keep it under 40 words.
    """

    func reply(prompt: String, imageJPEG: Data) async throws -> String {
        guard !apiKey.isEmpty else { throw OpenRouterError.missingKey }

        let dataURL = "data:image/jpeg;base64," + imageJPEG.base64EncodedString()
        let body: [String: Any] = [
            "model": model,
            "temperature": 0,
            "max_tokens": 300,
            "reasoning": ["enabled": false],
            "messages": [
                [
                    "role": "system",
                    "content": Self.systemPrompt
                ],
                [
                    "role": "user",
                    "content": [
                        ["type": "text", "text": prompt],
                        ["type": "image_url", "image_url": ["url": dataURL]]
                    ]
                ]
            ]
        ]

        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("https://starfall.local", forHTTPHeaderField: "HTTP-Referer")
        request.setValue("Starfall", forHTTPHeaderField: "X-Title")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw OpenRouterError.http(status: http.statusCode, body: String(data: data, encoding: .utf8) ?? "")
        }

        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = json["choices"] as? [[String: Any]],
            let message = choices.first?["message"] as? [String: Any],
            let content = message["content"] as? String,
            !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            throw OpenRouterError.emptyReply
        }
        return content
    }
}

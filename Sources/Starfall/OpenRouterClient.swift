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
    You are Starfall, a macOS computer-use agent. You see a screenshot of the user's \
    screen and control the mouse and keyboard by replying ONLY with short command lines, \
    one per line.

    Commands (X Y are normalized coordinates from 0 to 1000: X=0 left edge, X=1000 right edge, Y=0 top edge, Y=1000 bottom edge; 500 500 is the centre of the screen):
    click X Y
    double_click X Y
    right_click X Y
    move X Y
    drag X1 Y1 X2 Y2
    scroll X Y DY          (DY positive scrolls down)
    type TEXT              (types exactly this text; no quotes)
    key COMBO              (e.g. key return, key escape, key tab, key cmd+a, key cmd+c, key cmd+v, key cmd+l, key space, key up, key down)
    wait MS
    done TEXT              (always finish with this — one short sentence describing the result)

    Rules:
    - Read the screenshot carefully and estimate the target's normalized position precisely.
    - Reply with commands only — no explanations, no markdown, no bullet points.
    - Issue at most two commands per reply, then stop. The screen is captured again after every turn; verify the result in the next screenshot before continuing.
    - Continue from the current state of the screen — never redo a step that is already done (for example, do not press Clear again if the display is already empty).
    - Only reply "done TEXT" when the screenshot already shows the task is complete — never in the same reply as other commands.
    - Do not enter passwords or make payments.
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

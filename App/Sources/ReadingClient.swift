import Foundation
import HealthCore

/// The one place that talks to Claude. Only masked page images leave the device, with the fixed form the
/// reply must fit (structured output, `output_config.format`, checked 2026-11-30 on
/// https://platform.claude.com/docs/en/build-with-claude/structured-outputs). The reply is checked again on the
/// device (`ReadReply.parse`) — a reply that does not fit is a failure, never partly used.
enum ReadingClient {
    struct Problem: LocalizedError { let text: String; var errorDescription: String? { text } }
    struct Usage { var input = 0, output = 0 }

    static let keychainService = "com.schabbauer.AMSHealthMgt.claude"
    static var hasKey: Bool { !key.isEmpty }
    /// The key lives in this device's Keychain only — never in the synced file, never shown again.
    static var key: String {
        get { RunMode.isUITest ? "" : Keychain.read(service: keychainService) }
        set { Keychain.write(newValue.trimmingCharacters(in: .whitespacesAndNewlines), service: keychainService) }
    }

    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    /// The request, built without sending it.
    static func makeRequest(pages: [Data], key: String) throws -> URLRequest {
        var content: [[String: Any]] = []
        for (i, jpeg) in pages.enumerated() {
            content.append(["type": "text", "text": "Sida \(i + 1):"])
            content.append(["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]])
        }
        content.append(["type": "text", "text": ReadingPrompt.ask(pages: pages.count)])
        let body: [String: Any] = [
            "model": ReadingPrompt.model,
            "max_tokens": 16_000,
            "system": ReadingPrompt.system,
            "output_config": ["format": ["type": "json_schema", "schema": ReadingPrompt.schema]],
            "messages": [["role": "user", "content": content]],
        ]
        return try request(body: body, key: key, timeout: 180)
    }

    /// One masked receipt picture and the fixed receipt form (same call style as `makeRequest`). Built without sending.
    static func makeReceiptRequest(jpeg: Data, key: String) throws -> URLRequest {
        let content: [[String: Any]] = [
            ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]],
            ["type": "text", "text": ReceiptPrompt.ask],
        ]
        let body: [String: Any] = [
            "model": ReadingPrompt.model,
            "max_tokens": 4_000,
            "system": ReceiptPrompt.system,
            "output_config": ["format": ["type": "json_schema", "schema": ReceiptPrompt.schema]],
            "messages": [["role": "user", "content": content]],
        ]
        return try request(body: body, key: key, timeout: 90)
    }

    /// Sends ONE masked receipt picture; the reply is checked again on the device (`ReceiptReply.parse`).
    /// The usage is returned even when the reply does not fit, so the cost is still logged.
    static func readReceipt(jpeg: Data) async -> (result: Result<ReceiptReading, Problem>, usage: Usage) {
        let k = key
        guard !k.isEmpty else { return (.failure(Problem(text: "Ingen nyckel på den här enheten.")), Usage()) }
        let data: Data, resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: try makeReceiptRequest(jpeg: jpeg, key: k)) }
        catch let e as URLError where e.code == .timedOut { return (.failure(Problem(text: "Det tog för lång tid. Försök igen.")), Usage()) }
        catch { return (.failure(Problem(text: "Ingen kontakt med tjänsten. Kontrollera internet.")), Usage()) }
        let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let u = o["usage"] as? [String: Any] ?? [:]
        let usage = Usage(input: (u["input_tokens"] as? Int ?? 0) + (u["cache_creation_input_tokens"] as? Int ?? 0) + (u["cache_read_input_tokens"] as? Int ?? 0),
                          output: u["output_tokens"] as? Int ?? 0)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { return (.failure(Problem(text: sentence(status: status, body: o))), usage) }
        switch o["stop_reason"] as? String {
        case "max_tokens": return (.failure(Problem(text: "Svaret blev för långt och användes inte.")), usage)
        case "refusal": return (.failure(Problem(text: "Läsaren avböjde att läsa kvittot.")), usage)
        default: break
        }
        let text = (o["content"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        do { return (.success(try ReceiptReply.parse(text)), usage) }
        catch let p as ReceiptReply.Problem { return (.failure(Problem(text: p.text)), usage) }
        catch { return (.failure(Problem(text: "Svaret gick inte att läsa.")), usage) }
    }

    /// Two photos of one mark (older first) and the fixed comparison form. Built without sending.
    static func makeCompareRequest(old: Data, new: Data, oldDay: String, newDay: String, key: String) throws -> URLRequest {
        func block(_ d: Data) -> [String: Any] { ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": d.base64EncodedString()]] }
        let content: [[String: Any]] = [
            ["type": "text", "text": "Foto 1:"], block(old),
            ["type": "text", "text": "Foto 2:"], block(new),
            ["type": "text", "text": SkinComparePrompt.ask(oldDay: oldDay, newDay: newDay)],
        ]
        let body: [String: Any] = [
            "model": ReadingPrompt.model,
            "max_tokens": 4_000,
            "system": SkinComparePrompt.system,
            "output_config": ["format": ["type": "json_schema", "schema": SkinComparePrompt.schema]],
            "messages": [["role": "user", "content": content]],
        ]
        return try request(body: body, key: key, timeout: 120)
    }

    /// Sends two skin photos; the reply is checked again on the device (`SkinCompareReply.parse`). Usage is returned even on failure.
    static func compareSkin(old: Data, new: Data, oldDay: String, newDay: String) async -> (result: Result<SkinCompareReply, Problem>, usage: Usage) {
        let k = key
        guard !k.isEmpty else { return (.failure(Problem(text: "Ingen nyckel på den här enheten.")), Usage()) }
        let data: Data, resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: try makeCompareRequest(old: old, new: new, oldDay: oldDay, newDay: newDay, key: k)) }
        catch let e as URLError where e.code == .timedOut { return (.failure(Problem(text: "Det tog för lång tid. Försök igen.")), Usage()) }
        catch { return (.failure(Problem(text: "Ingen kontakt med tjänsten. Kontrollera internet.")), Usage()) }
        let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let u = o["usage"] as? [String: Any] ?? [:]
        let usage = Usage(input: (u["input_tokens"] as? Int ?? 0) + (u["cache_creation_input_tokens"] as? Int ?? 0) + (u["cache_read_input_tokens"] as? Int ?? 0),
                          output: u["output_tokens"] as? Int ?? 0)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { return (.failure(Problem(text: sentence(status: status, body: o))), usage) }
        switch o["stop_reason"] as? String {
        case "max_tokens": return (.failure(Problem(text: "Svaret blev för långt och användes inte.")), usage)
        case "refusal": return (.failure(Problem(text: "Läsaren avböjde att jämföra bilderna.")), usage)
        default: break
        }
        let text = (o["content"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        guard let reply = SkinCompareReply.parse(text) else { return (.failure(Problem(text: "Svaret gick inte att läsa.")), usage) }
        return (.success(reply), usage)
    }

    /// One meal photo and the fixed plate form (plan lines are the person's own, sent as plain text). Built without sending.
    static func makePlateRequest(jpeg: Data, plan: [String], key: String) throws -> URLRequest {
        let content: [[String: Any]] = [
            ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]],
            ["type": "text", "text": PlatePrompt.ask(plan: plan)],
        ]
        let body: [String: Any] = [
            "model": ReadingPrompt.model,
            "max_tokens": 2_000,
            "system": PlatePrompt.system,
            "output_config": ["format": ["type": "json_schema", "schema": PlatePrompt.schema]],
            "messages": [["role": "user", "content": content]],
        ]
        return try request(body: body, key: key, timeout: 90)
    }

    /// Sends one meal photo; the reply is checked again on the device (`PlateReply.parse`). Usage is returned even on failure.
    static func readPlate(jpeg: Data, plan: [String]) async -> (result: Result<PlateReply, Problem>, usage: Usage) {
        let k = key
        guard !k.isEmpty else { return (.failure(Problem(text: "Ingen nyckel på den här enheten.")), Usage()) }
        let data: Data, resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: try makePlateRequest(jpeg: jpeg, plan: plan, key: k)) }
        catch let e as URLError where e.code == .timedOut { return (.failure(Problem(text: "Det tog för lång tid. Försök igen.")), Usage()) }
        catch { return (.failure(Problem(text: "Ingen kontakt med tjänsten. Kontrollera internet.")), Usage()) }
        let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let u = o["usage"] as? [String: Any] ?? [:]
        let usage = Usage(input: (u["input_tokens"] as? Int ?? 0) + (u["cache_creation_input_tokens"] as? Int ?? 0) + (u["cache_read_input_tokens"] as? Int ?? 0),
                          output: u["output_tokens"] as? Int ?? 0)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { return (.failure(Problem(text: sentence(status: status, body: o))), usage) }
        switch o["stop_reason"] as? String {
        case "max_tokens": return (.failure(Problem(text: "Svaret blev för långt och användes inte.")), usage)
        case "refusal": return (.failure(Problem(text: "Läsaren avböjde att läsa fotot.")), usage)
        default: break
        }
        let text = (o["content"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        guard let reply = PlateReply.parse(text, plan: plan) else { return (.failure(Problem(text: "Svaret gick inte att läsa.")), usage) }
        return (.success(reply), usage)
    }

    private static func request(body: [String: Any], key: String, timeout: TimeInterval) throws -> URLRequest {
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue(ReadingPrompt.apiVersion, forHTTPHeaderField: "anthropic-version")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    /// Sends the masked pages and returns the reply as a ReadResult, with the tokens the API counted.
    /// The usage is returned even when the reply does not fit, so the cost is still logged.
    static func read(pages: [Data]) async -> (result: Result<ReadResult, Problem>, usage: Usage) {
        let k = key
        guard !k.isEmpty else { return (.failure(Problem(text: "Ingen nyckel på den här enheten.")), Usage()) }
        let data: Data, resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: try makeRequest(pages: pages, key: k)) }
        catch let e as URLError where e.code == .timedOut { return (.failure(Problem(text: "Det tog för lång tid. Försök igen.")), Usage()) }
        catch { return (.failure(Problem(text: "Ingen kontakt med tjänsten. Kontrollera internet.")), Usage()) }
        let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let u = o["usage"] as? [String: Any] ?? [:]
        let usage = Usage(input: (u["input_tokens"] as? Int ?? 0) + (u["cache_creation_input_tokens"] as? Int ?? 0) + (u["cache_read_input_tokens"] as? Int ?? 0),
                          output: u["output_tokens"] as? Int ?? 0)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { return (.failure(Problem(text: sentence(status: status, body: o))), usage) }
        switch o["stop_reason"] as? String {
        case "max_tokens": return (.failure(Problem(text: "Svaret blev för långt och användes inte.")), usage)
        case "refusal": return (.failure(Problem(text: "Läsaren avböjde att läsa papperet.")), usage)
        default: break
        }
        let text = (o["content"] as? [[String: Any]] ?? []).filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        do { return (.success(try ReadReply.parse(text)), usage) }
        catch let p as ReadReply.Problem { return (.failure(Problem(text: p.text)), usage) }
        catch { return (.failure(Problem(text: "Svaret gick inte att läsa.")), usage) }
    }

    /// "Testa nyckeln": the smallest possible call (a few tokens, well under 1 öre).
    static func test(key: String) async -> String {
        let body: [String: Any] = ["model": ReadingPrompt.model, "max_tokens": 16, "messages": [["role": "user", "content": "Svara OK."]]]
        guard let req = try? request(body: body, key: key, timeout: 30) else { return "Kunde inte testa." }
        guard let (data, resp) = try? await URLSession.shared.data(for: req) else { return "Ingen kontakt med tjänsten. Kontrollera internet." }
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(status) { return "Nyckeln fungerar." }
        return sentence(status: status, body: (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:])
    }

    static func sentence(status: Int, body: [String: Any]) -> String {
        switch status {
        case 401, 403: return "Nyckeln godtogs inte."
        case 429, 529: return "Tjänsten är upptagen just nu. Försök igen om en stund."
        default:
            if let e = body["error"] as? [String: Any], let m = e["message"] as? String, !m.isEmpty { return "Tjänsten svarade: \(m)" }
            return "Läsningen misslyckades (felkod \(status))."
        }
    }
}

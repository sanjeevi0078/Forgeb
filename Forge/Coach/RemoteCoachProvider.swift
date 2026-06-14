import Foundation

// MARK: - RemoteCoachProvider
//
// Posts CoachFacts as JSON to a configurable proxy URL and decodes the response.
// The proxy sits between the app and any LLM — NO API keys live in this file or
// anywhere in the app. The proxy URL is intentionally empty; set it to enable.
//
// Fallback: any network failure, bad status, or empty URL → TemplateCoachProvider.
// Swap ActiveCoachProvider typealias in CoachProvider.swift to activate.

@MainActor
final class RemoteCoachProvider: CoachProvider {

    // Set this to your proxy URL to enable remote coaching.
    // Keep empty to stay on the template provider (default, safe, free).
    private let proxyURL: URL? = nil   // e.g. URL(string: "https://your-proxy.example.com/coach")

    private let template = TemplateCoachProvider()

    func coachMessage(from facts: CoachFacts) async -> CoachMessage? {
        guard let url = proxyURL else {
            return await template.coachMessage(from: facts)
        }
        do {
            let remote = try await fetchRemote(url: url, facts: facts)
            return remote
        } catch {
            // Silent fallback — user never sees a network error, just gets the template message.
            return await template.coachMessage(from: facts)
        }
    }

    // MARK: - Network

    private func fetchRemote(url: URL, facts: CoachFacts) async throws -> CoachMessage {
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(facts)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw CoachNetworkError.badStatus
        }

        let decoded = try JSONDecoder().decode(RemoteResponse.self, from: data)
        return CoachMessage(
            headline: decoded.message.headline,
            body: decoded.message.body,
            suggestedAction: decoded.message.suggestedAction
        )
    }

    // MARK: - Response shape

    private struct RemoteResponse: Decodable {
        let message: RemoteMessage
    }

    private struct RemoteMessage: Decodable {
        let headline: String
        let body: String
        let suggestedAction: String?
    }
}

// MARK: - Error

private enum CoachNetworkError: Error {
    case badStatus
}

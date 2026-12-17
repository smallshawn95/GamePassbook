import Foundation

/// 呼叫 Steam 商店的公開 API（不需要 key）。價格固定用台灣區（cc=tw）。
struct SteamStoreService: Sendable {
    private let session: URLSession
    private let baseURL = URL(string: "https://store.steampowered.com/api")!

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// 遊戲名稱和類型跟著 App 的語言
    private var language: String {
        let preferred = Bundle.main.preferredLocalizations.first ?? "zh-Hant"
        return preferred.hasPrefix("en") ? "english" : "tchinese"
    }

    func search(term: String) async throws -> [CatalogSearchResult] {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let url = baseURL.appending(path: "storesearch/").appending(queryItems: [
            URLQueryItem(name: "term", value: trimmed),
            URLQueryItem(name: "l", value: language),
            URLQueryItem(name: "cc", value: "tw"),
        ])
        let data = try await fetch(url)
        do {
            return try SteamStoreParser.searchResults(from: data)
        } catch {
            throw ServiceError.invalidResponse
        }
    }

    func appDetails(appID: Int) async throws -> CatalogGame {
        let url = baseURL.appending(path: "appdetails").appending(queryItems: [
            URLQueryItem(name: "appids", value: String(appID)),
            URLQueryItem(name: "l", value: language),
            URLQueryItem(name: "cc", value: "tw"),
        ])
        let data = try await fetch(url)
        do {
            return try SteamStoreParser.catalogGame(from: data, appID: appID)
        } catch let error as ServiceError {
            throw error
        } catch {
            throw ServiceError.invalidResponse
        }
    }

    private func fetch(_ url: URL) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw ServiceError.network
        }
        guard let http = response as? HTTPURLResponse else { throw ServiceError.invalidResponse }
        switch http.statusCode {
        case 200: return data
        case 429: throw ServiceError.rateLimited
        default: throw ServiceError.invalidResponse
        }
    }
}

import Foundation

/// 正式模式的 Steam 遊玩時數：呼叫自己的 Cloudflare Worker（`worker/`），
/// Steam Web API key 只存在 Worker 的 secret，不會出現在 App 裡。
///
/// Worker 的回應格式（階段 9 的 worker/ 照這個實作）：
/// - `GET /playtime?steamid=…` → 200 `{ "games": [{ "appid", "name", "playtime_forever", "img_icon_url" }] }`
///   遊戲詳細資料沒有公開時 → 403 `{ "error": "private" }`
/// - `GET /resolve?vanity=…` → 200 `{ "steamid": "7656…" }`，找不到 → 404
/// - 每個請求都要帶 `Authorization: Bearer <Firebase ID token>`，沒帶或過期 → 401
struct WorkerSteamPlaytimeService: SteamPlaytimeServicing {
    let baseURL: URL
    /// 取得目前使用者的 Firebase ID token
    let idToken: @Sendable () async throws -> String
    var session: URLSession = .shared

    func resolveVanity(_ vanity: String) async throws -> String {
        let data = try await get("resolve", query: [URLQueryItem(name: "vanity", value: vanity)])
        return try WorkerResponseParser.steamID(from: data)
    }

    func ownedGames(steamID: String) async throws -> [SteamOwnedGame] {
        let data = try await get("playtime", query: [URLQueryItem(name: "steamid", value: steamID)])
        return try WorkerResponseParser.ownedGames(from: data)
    }

    private func get(_ path: String, query: [URLQueryItem]) async throws -> Data {
        var url = baseURL.appending(path: path)
        url.append(queryItems: query)

        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("Bearer \(try await idToken())", forHTTPHeaderField: "Authorization")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw error.code == .cancelled ? CancellationError() as any Error : ServiceError.network
        }

        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200: return data
        case 401: throw ServiceError.notSignedIn
        case 403: throw ServiceError.steamProfilePrivate
        case 404: throw ServiceError.notFound
        case 429: throw ServiceError.rateLimited
        default: throw ServiceError.invalidResponse
        }
    }
}

/// 解析 Worker 的 JSON（純函式，方便測試）
enum WorkerResponseParser {
    private struct PlaytimeResponse: Decodable {
        struct Game: Decodable {
            let appid: Int
            let name: String?
            let playtime_forever: Int?
            let img_icon_url: String?
        }

        let games: [Game]
    }

    private struct ResolveResponse: Decodable {
        let steamid: String
    }

    static func ownedGames(from data: Data) throws -> [SteamOwnedGame] {
        let response: PlaytimeResponse
        do {
            response = try JSONDecoder().decode(PlaytimeResponse.self, from: data)
        } catch {
            throw ServiceError.invalidResponse
        }
        return response.games.map { game in
            SteamOwnedGame(
                appID: game.appid,
                name: game.name ?? "App \(game.appid)",
                playtimeMinutes: max(game.playtime_forever ?? 0, 0),
                iconURL: iconURL(appID: game.appid, hash: game.img_icon_url)
            )
        }
    }

    static func steamID(from data: Data) throws -> String {
        guard
            let response = try? JSONDecoder().decode(ResolveResponse.self, from: data),
            SteamIDInput.isSteamID64(response.steamid)
        else { throw ServiceError.invalidResponse }
        return response.steamid
    }

    /// Steam 的遊戲圖示網址：用 appid 和 img_icon_url 的雜湊組出來
    static func iconURL(appID: Int, hash: String?) -> URL? {
        guard let hash, !hash.isEmpty else { return nil }
        return URL(string: "https://media.steampowered.com/steamcommunity/public/images/apps/\(appID)/\(hash).jpg")
    }
}

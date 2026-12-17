// 呼叫 Steam Web API。API key 只存在 Worker 的 secret（STEAM_API_KEY），不會出現在 App。
// - IPlayerService/GetOwnedGames：https://partner.steamgames.com/doc/webapi/IPlayerService#GetOwnedGames
// - ISteamUser/ResolveVanityURL：https://partner.steamgames.com/doc/webapi/ISteamUser#ResolveVanityURL

const STEAM_API = "https://api.steampowered.com";

/** 回傳給 App 的一款遊戲（欄位名稱和 Steam 相同，App 的 WorkerResponseParser 依這個格式解析） */
export interface OwnedGame {
  appid: number;
  name: string;
  playtime_forever: number;
  img_icon_url: string;
}

/** Steam 回應不正常（金鑰錯誤、被限流、伺服器錯誤） */
export class SteamError extends Error {
  constructor(readonly status: number) {
    super(`Steam responded with ${status}`);
    this.name = "SteamError";
  }
}

export const STEAM_ID_PATTERN = /^7656119\d{10}$/;
export const VANITY_PATTERN = /^[A-Za-z0-9_-]{2,32}$/;

type Fetch = typeof fetch;

/**
 * 取得使用者擁有的遊戲和遊玩時數（分鐘）。
 * 「遊戲詳細資料」沒有公開時，Steam 會回傳空的 response（沒有 game_count），這裡回傳 "private"。
 */
export async function getOwnedGames(steamId: string, apiKey: string, fetchImpl: Fetch = fetch): Promise<OwnedGame[] | "private"> {
  const url = new URL(`${STEAM_API}/IPlayerService/GetOwnedGames/v1/`);
  url.searchParams.set("key", apiKey);
  url.searchParams.set("steamid", steamId);
  url.searchParams.set("include_appinfo", "1");
  url.searchParams.set("include_played_free_games", "1");
  url.searchParams.set("format", "json");

  const body = await getJson(url, fetchImpl);
  const response = (body as { response?: { game_count?: number; games?: unknown[] } }).response;
  if (!response || typeof response.game_count !== "number") return "private";

  return (response.games ?? []).flatMap((raw) => {
    const game = raw as Partial<Record<keyof OwnedGame, unknown>>;
    if (typeof game.appid !== "number") return [];
    return [{
      appid: game.appid,
      name: typeof game.name === "string" ? game.name : `App ${game.appid}`,
      playtime_forever: typeof game.playtime_forever === "number" ? Math.max(0, game.playtime_forever) : 0,
      img_icon_url: typeof game.img_icon_url === "string" ? game.img_icon_url : "",
    }];
  });
}

/** 自訂網址名稱轉成 SteamID64；找不到回傳 undefined */
export async function resolveVanity(vanity: string, apiKey: string, fetchImpl: Fetch = fetch): Promise<string | undefined> {
  const url = new URL(`${STEAM_API}/ISteamUser/ResolveVanityURL/v1/`);
  url.searchParams.set("key", apiKey);
  url.searchParams.set("vanityurl", vanity);
  url.searchParams.set("url_type", "1"); // 1 = 個人檔案
  url.searchParams.set("format", "json");

  const body = await getJson(url, fetchImpl);
  const response = (body as { response?: { success?: number; steamid?: string } }).response;
  // success 1 = 找到；42 = 沒有這個名稱
  if (response?.success === 1 && typeof response.steamid === "string" && STEAM_ID_PATTERN.test(response.steamid)) {
    return response.steamid;
  }
  return undefined;
}

async function getJson(url: URL, fetchImpl: Fetch): Promise<unknown> {
  const response = await fetchImpl(url.toString(), { headers: { Accept: "application/json" } });
  if (!response.ok) throw new SteamError(response.status);
  try {
    return await response.json();
  } catch {
    throw new SteamError(502);
  }
}

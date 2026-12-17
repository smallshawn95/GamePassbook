// 遊戲存摺 GamePassbook 的 Cloudflare Worker：替 App 呼叫 Steam Web API。
//
// 端點（都需要 `Authorization: Bearer <Firebase ID token>`）：
// - GET /playtime?steamid=7656…  → 200 { games: [{ appid, name, playtime_forever, img_icon_url }] }
//                                  403 { error: "private" }（Steam 遊戲詳細資料沒有公開）
// - GET /resolve?vanity=名稱       → 200 { steamid }，404 { error: "not_found" }
// 其他狀態：400 參數錯誤、401 沒登入或 token 無效、404 路徑不存在、405 方法錯誤、
//          429 Steam 限流、502 Steam 暫時無法使用、500 Worker 沒設定好
//
// 同一個 SteamID（或自訂網址）的結果用 Workers KV 快取 1 小時。
// 注意：KV 免費方案每天只能寫入 1000 次；使用者變多時改用付費方案，或改成 Cache API（見 docs/SETUP.md）。

import { AuthError, bearerToken, googleKeyProvider, verifyFirebaseToken, type KeyProvider } from "./auth";
import { getOwnedGames, resolveVanity, SteamError, STEAM_ID_PATTERN, VANITY_PATTERN } from "./steam";

export interface Env {
  /** Steam Web API key（wrangler secret put STEAM_API_KEY） */
  STEAM_API_KEY: string;
  /** Firebase 專案 ID，用來驗證 ID token 的 aud 和 iss（wrangler secret put FIREBASE_PROJECT_ID） */
  FIREBASE_PROJECT_ID: string;
  /** 快取 Steam 回應（wrangler.toml 的 kv_namespaces） */
  CACHE: KVNamespace;
}

/** 測試時可以替換的外部依賴 */
export interface Dependencies {
  keyProvider: KeyProvider;
  fetch: typeof fetch;
}

export const CACHE_TTL_SECONDS = 60 * 60;

const defaultDependencies: Dependencies = {
  keyProvider: googleKeyProvider,
  fetch: (input, init) => fetch(input, init),
};

export default {
  fetch(request: Request, env: Env): Promise<Response> {
    return handleRequest(request, env, defaultDependencies);
  },
} satisfies ExportedHandler<Env>;

export async function handleRequest(request: Request, env: Env, deps: Dependencies): Promise<Response> {
  const url = new URL(request.url);
  const route = ROUTES[url.pathname];
  if (!route) return json({ error: "not_found" }, 404);
  if (request.method !== "GET") return json({ error: "method_not_allowed" }, 405, { Allow: "GET" });

  if (!env.STEAM_API_KEY || !env.FIREBASE_PROJECT_ID) {
    console.error("Worker secrets are missing: set STEAM_API_KEY and FIREBASE_PROJECT_ID");
    return json({ error: "not_configured" }, 500);
  }

  // 每個請求都要先驗證登入
  const token = bearerToken(request);
  if (!token) return json({ error: "unauthorized" }, 401);
  try {
    await verifyFirebaseToken(token, env.FIREBASE_PROJECT_ID, deps.keyProvider);
  } catch (error) {
    if (error instanceof AuthError) return json({ error: "unauthorized" }, 401);
    console.error("Token verification failed", error);
    return json({ error: "auth_unavailable" }, 502);
  }

  try {
    return await route(url, env, deps);
  } catch (error) {
    if (error instanceof SteamError) {
      if (error.status === 429) return json({ error: "rate_limited" }, 429);
      console.error("Steam API error", error.status);
      return json({ error: "steam_unavailable" }, 502);
    }
    console.error("Unexpected error", error);
    return json({ error: "steam_unavailable" }, 502);
  }
}

type Route = (url: URL, env: Env, deps: Dependencies) => Promise<Response>;

const ROUTES: Record<string, Route> = {
  "/playtime": handlePlaytime,
  "/resolve": handleResolve,
};

async function handlePlaytime(url: URL, env: Env, deps: Dependencies): Promise<Response> {
  const steamId = url.searchParams.get("steamid") ?? "";
  if (!STEAM_ID_PATTERN.test(steamId)) return json({ error: "invalid_steamid" }, 400);

  const cacheKey = `playtime:${steamId}`;
  const cached = await readCache(env, cacheKey);
  if (cached) return jsonText(cached, 200, { "X-Cache": "HIT" });

  const games = await getOwnedGames(steamId, env.STEAM_API_KEY, deps.fetch);
  // 沒公開的結果不快取：使用者改完隱私設定後可以馬上再試
  if (games === "private") return json({ error: "private" }, 403);

  const body = JSON.stringify({ games });
  await writeCache(env, cacheKey, body);
  return jsonText(body, 200, { "X-Cache": "MISS" });
}

async function handleResolve(url: URL, env: Env, deps: Dependencies): Promise<Response> {
  const vanity = url.searchParams.get("vanity") ?? "";
  if (!VANITY_PATTERN.test(vanity)) return json({ error: "invalid_vanity" }, 400);

  // Steam 的自訂網址不分大小寫
  const cacheKey = `resolve:${vanity.toLowerCase()}`;
  const cached = await readCache(env, cacheKey);
  if (cached) return jsonText(cached, 200, { "X-Cache": "HIT" });

  const steamId = await resolveVanity(vanity, env.STEAM_API_KEY, deps.fetch);
  if (!steamId) return json({ error: "not_found" }, 404);

  const body = JSON.stringify({ steamid: steamId });
  await writeCache(env, cacheKey, body);
  return jsonText(body, 200, { "X-Cache": "MISS" });
}

// 快取只是為了少呼叫 Steam，讀寫失敗（例如超過 KV 免費方案每天 1000 次寫入）時
// 照樣回傳 Steam 的結果，不讓整個請求失敗。
async function readCache(env: Env, key: string): Promise<string | null> {
  try {
    return await env.CACHE.get(key);
  } catch (error) {
    console.error("KV read failed", error);
    return null;
  }
}

async function writeCache(env: Env, key: string, value: string): Promise<void> {
  try {
    await env.CACHE.put(key, value, { expirationTtl: CACHE_TTL_SECONDS });
  } catch (error) {
    console.error("KV write failed", error);
  }
}

function json(body: unknown, status: number, headers: Record<string, string> = {}): Response {
  return jsonText(JSON.stringify(body), status, headers);
}

function jsonText(body: string, status: number, headers: Record<string, string> = {}): Response {
  return new Response(body, {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      // 回應因人而異（需要登入），不能被中間的快取存起來
      "Cache-Control": "private, no-store",
      ...headers,
    },
  });
}

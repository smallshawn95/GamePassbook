// 驗證 Firebase ID token（Firebase Authentication 簽發的 JWT）。
// Worker 沒有 Firebase Admin SDK，所以照 Firebase 文件自己驗：
// https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library
//
// 檢查項目：
// - header：alg 必須是 RS256，kid 必須對得到 Google 目前的公鑰
// - payload：exp 還沒過期、iat 和 auth_time 不在未來、aud 是專案 ID、
//   iss 是 https://securetoken.google.com/<專案 ID>、sub（uid）不是空字串
// - 簽章：用對應的公鑰驗 RSASSA-PKCS1-v1_5 + SHA-256

/** Google 用來簽 Firebase ID token 的公鑰（JWK 格式，比 x509 憑證好轉成 CryptoKey） */
export const GOOGLE_JWKS_URL =
  "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

/** 允許的時鐘誤差（秒） */
const CLOCK_SKEW_SECONDS = 60;

export class AuthError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "AuthError";
  }
}

export interface FirebaseUser {
  uid: string;
}

/** 依 kid 取得公鑰；找不到回傳 undefined */
export type KeyProvider = (kid: string) => Promise<CryptoKey | undefined>;

interface JwtHeader {
  alg?: string;
  kid?: string;
}

interface JwtPayload {
  aud?: string;
  iss?: string;
  sub?: string;
  exp?: number;
  iat?: number;
  auth_time?: number;
}

export async function verifyFirebaseToken(
  token: string,
  projectId: string,
  keyProvider: KeyProvider = googleKeyProvider,
  now: number = Math.floor(Date.now() / 1000),
): Promise<FirebaseUser> {
  if (!projectId) throw new AuthError("FIREBASE_PROJECT_ID is not configured");

  const parts = token.split(".");
  if (parts.length !== 3) throw new AuthError("malformed token");
  const [encodedHeader, encodedPayload, encodedSignature] = parts as [string, string, string];

  const header = decodeJson<JwtHeader>(encodedHeader);
  const payload = decodeJson<JwtPayload>(encodedPayload);

  if (header.alg !== "RS256") throw new AuthError("unexpected algorithm");
  if (typeof header.kid !== "string" || header.kid.length === 0) throw new AuthError("missing key id");

  if (typeof payload.exp !== "number" || payload.exp <= now) throw new AuthError("token expired");
  if (typeof payload.iat !== "number" || payload.iat > now + CLOCK_SKEW_SECONDS) throw new AuthError("issued in the future");
  if (typeof payload.auth_time !== "number" || payload.auth_time > now + CLOCK_SKEW_SECONDS) {
    throw new AuthError("authenticated in the future");
  }
  if (payload.aud !== projectId) throw new AuthError("wrong audience");
  if (payload.iss !== `https://securetoken.google.com/${projectId}`) throw new AuthError("wrong issuer");
  if (typeof payload.sub !== "string" || payload.sub.length === 0 || payload.sub.length > 128) {
    throw new AuthError("missing subject");
  }

  const key = await keyProvider(header.kid);
  if (!key) throw new AuthError("unknown key id");

  const signed = new TextEncoder().encode(`${encodedHeader}.${encodedPayload}`);
  const valid = await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, base64UrlDecode(encodedSignature), signed);
  if (!valid) throw new AuthError("bad signature");

  return { uid: payload.sub };
}

/** 從 `Authorization: Bearer <token>` 取出 token */
export function bearerToken(request: Request): string | undefined {
  const header = request.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(\S+)$/i.exec(header);
  return match?.[1];
}

// MARK: - Google 公鑰（依 Cache-Control 快取）

interface KeyCache {
  keys: Map<string, CryptoKey>;
  expiresAt: number;
}

// 同一個 Worker isolate 內共用，避免每個請求都去抓公鑰
let cachedKeys: KeyCache | undefined;

export async function googleKeyProvider(kid: string): Promise<CryptoKey | undefined> {
  const now = Date.now();
  if (!cachedKeys || cachedKeys.expiresAt <= now) {
    cachedKeys = await fetchGoogleKeys(now);
  }
  let key = cachedKeys.keys.get(kid);
  if (!key) {
    // Google 換了新的公鑰但快取還沒過期：重抓一次
    cachedKeys = await fetchGoogleKeys(now);
    key = cachedKeys.keys.get(kid);
  }
  return key;
}

async function fetchGoogleKeys(now: number): Promise<KeyCache> {
  const response = await fetch(GOOGLE_JWKS_URL);
  if (!response.ok) throw new Error(`fetching Google keys failed: ${response.status}`);
  const body = (await response.json()) as { keys?: (JsonWebKey & { kid?: string })[] };
  const keys = new Map<string, CryptoKey>();
  for (const jwk of body.keys ?? []) {
    if (!jwk.kid) continue;
    keys.set(jwk.kid, await importRsaKey(jwk));
  }
  return { keys, expiresAt: now + maxAgeSeconds(response.headers.get("Cache-Control")) * 1000 };
}

export function importRsaKey(jwk: JsonWebKey): Promise<CryptoKey> {
  return crypto.subtle.importKey("jwk", jwk, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
}

/** 讀 Cache-Control 的 max-age；沒有就快取 1 小時 */
export function maxAgeSeconds(cacheControl: string | null): number {
  const match = /max-age=(\d+)/.exec(cacheControl ?? "");
  return match ? Number(match[1]) : 3600;
}

// MARK: - base64url

function decodeJson<T>(segment: string): T {
  try {
    return JSON.parse(new TextDecoder().decode(base64UrlDecode(segment))) as T;
  } catch {
    throw new AuthError("malformed token");
  }
}

export function base64UrlDecode(segment: string): Uint8Array {
  const base64 = segment.replace(/-/g, "+").replace(/_/g, "/");
  const padded = base64 + "=".repeat((4 - (base64.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

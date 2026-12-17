// 測試用工具：自己產生 RSA 金鑰來簽 Firebase ID token，不需要連到 Google
import type { KeyProvider } from "../src/auth";

export const PROJECT_ID = "demo-gamepassbook";
export const KEY_ID = "test-key";

export interface TestKeys {
  privateKey: CryptoKey;
  publicKey: CryptoKey;
  provider: KeyProvider;
}

export async function makeKeys(kid = KEY_ID): Promise<TestKeys> {
  const pair = (await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  )) as CryptoKeyPair;
  return {
    privateKey: pair.privateKey,
    publicKey: pair.publicKey,
    provider: async (requested) => (requested === kid ? pair.publicKey : undefined),
  };
}

export function nowSeconds(): number {
  return Math.floor(Date.now() / 1000);
}

export function validClaims(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  const now = nowSeconds();
  return {
    iss: `https://securetoken.google.com/${PROJECT_ID}`,
    aud: PROJECT_ID,
    sub: "user-123",
    iat: now - 10,
    auth_time: now - 10,
    exp: now + 3600,
    ...overrides,
  };
}

export async function signToken(
  privateKey: CryptoKey,
  claims: Record<string, unknown> = validClaims(),
  header: Record<string, unknown> = { alg: "RS256", kid: KEY_ID, typ: "JWT" },
): Promise<string> {
  const encodedHeader = base64UrlEncode(new TextEncoder().encode(JSON.stringify(header)));
  const encodedPayload = base64UrlEncode(new TextEncoder().encode(JSON.stringify(claims)));
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    privateKey,
    new TextEncoder().encode(`${encodedHeader}.${encodedPayload}`),
  );
  return `${encodedHeader}.${encodedPayload}.${base64UrlEncode(new Uint8Array(signature))}`;
}

export function base64UrlEncode(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** 用 Map 模擬 Workers KV，記錄寫入時的 TTL */
export class FakeKV {
  readonly store = new Map<string, string>();
  readonly ttls = new Map<string, number | undefined>();
  /** 模擬 KV 故障或超過免費方案的額度 */
  failing = false;

  async get(key: string): Promise<string | null> {
    if (this.failing) throw new Error("KV get failed");
    return this.store.get(key) ?? null;
  }

  async put(key: string, value: string, options?: { expirationTtl?: number }): Promise<void> {
    if (this.failing) throw new Error("KV put limit exceeded");
    this.store.set(key, value);
    this.ttls.set(key, options?.expirationTtl);
  }
}

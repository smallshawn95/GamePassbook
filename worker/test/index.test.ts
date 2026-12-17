import { beforeAll, beforeEach, describe, expect, it } from "vitest";
import { CACHE_TTL_SECONDS, handleRequest, type Dependencies, type Env } from "../src/index";
import { FakeKV, makeKeys, PROJECT_ID, signToken, type TestKeys } from "./helpers";

const STEAM_ID = "76561198000000042";
const API_KEY = "secret-steam-key";

let keys: TestKeys;
let token: string;
let kv: FakeKV;
let steamCalls: string[];
let steamResponse: () => Response;

beforeAll(async () => {
  keys = await makeKeys();
  token = await signToken(keys.privateKey);
});

beforeEach(() => {
  kv = new FakeKV();
  steamCalls = [];
  steamResponse = () => Response.json({ response: {} });
});

function env(overrides: Partial<Env> = {}): Env {
  return {
    STEAM_API_KEY: API_KEY,
    FIREBASE_PROJECT_ID: PROJECT_ID,
    CACHE: kv as unknown as KVNamespace,
    ...overrides,
  };
}

function deps(): Dependencies {
  return {
    keyProvider: keys.provider,
    fetch: (async (input: RequestInfo | URL) => {
      steamCalls.push(String(input));
      return steamResponse();
    }) as typeof fetch,
  };
}

function get(path: string, init: RequestInit = {}): Promise<Response> {
  const request = new Request(`https://worker.test${path}`, {
    headers: { Authorization: `Bearer ${token}` },
    ...init,
  });
  return handleRequest(request, env(), deps());
}

const ownedGames = {
  response: {
    game_count: 2,
    games: [
      { appid: 1145360, name: "Hades", playtime_forever: 3720, img_icon_url: "abc" },
      { appid: 620, playtime_forever: 0 },
    ],
  },
};

describe("authentication", () => {
  it("rejects requests without a token", async () => {
    const response = await handleRequest(new Request(`https://worker.test/playtime?steamid=${STEAM_ID}`), env(), deps());
    expect(response.status).toBe(401);
    expect(steamCalls).toHaveLength(0);
  });

  it("rejects an invalid token", async () => {
    const response = await get(`/playtime?steamid=${STEAM_ID}`, { headers: { Authorization: "Bearer not.a.token" } });
    expect(response.status).toBe(401);
    expect(steamCalls).toHaveLength(0);
  });

  it("returns 500 when secrets are missing", async () => {
    const request = new Request(`https://worker.test/playtime?steamid=${STEAM_ID}`, { headers: { Authorization: `Bearer ${token}` } });
    const response = await handleRequest(request, env({ STEAM_API_KEY: "" }), deps());
    expect(response.status).toBe(500);
  });
});

describe("routing", () => {
  it("returns 404 for unknown paths", async () => {
    expect((await get("/admin")).status).toBe(404);
  });

  it("only allows GET", async () => {
    const response = await get(`/playtime?steamid=${STEAM_ID}`, { method: "POST" });
    expect(response.status).toBe(405);
  });
});

describe("GET /playtime", () => {
  it("validates the Steam ID", async () => {
    for (const steamid of ["", "123", "7656119800000004x", "12345678901234567"]) {
      expect((await get(`/playtime?steamid=${steamid}`)).status).toBe(400);
    }
    expect(steamCalls).toHaveLength(0);
  });

  it("returns games in the format the app parses", async () => {
    steamResponse = () => Response.json(ownedGames);
    const response = await get(`/playtime?steamid=${STEAM_ID}`);
    expect(response.status).toBe(200);
    expect(response.headers.get("X-Cache")).toBe("MISS");
    expect(response.headers.get("Cache-Control")).toContain("no-store");
    expect(await response.json()).toEqual({
      games: [
        { appid: 1145360, name: "Hades", playtime_forever: 3720, img_icon_url: "abc" },
        { appid: 620, name: "App 620", playtime_forever: 0, img_icon_url: "" },
      ],
    });
    expect(steamCalls[0]).toContain("IPlayerService/GetOwnedGames");
    expect(steamCalls[0]).toContain(`steamid=${STEAM_ID}`);
    expect(steamCalls[0]).toContain("include_appinfo=1");
  });

  it("caches results for one hour", async () => {
    steamResponse = () => Response.json(ownedGames);
    await get(`/playtime?steamid=${STEAM_ID}`);
    const second = await get(`/playtime?steamid=${STEAM_ID}`);
    expect(second.headers.get("X-Cache")).toBe("HIT");
    expect(steamCalls).toHaveLength(1);
    expect(kv.ttls.get(`playtime:${STEAM_ID}`)).toBe(CACHE_TTL_SECONDS);
  });

  it("still answers when the KV cache fails", async () => {
    steamResponse = () => Response.json(ownedGames);
    kv.failing = true;
    const response = await get(`/playtime?steamid=${STEAM_ID}`);
    expect(response.status).toBe(200);
    expect(response.headers.get("X-Cache")).toBe("MISS");
    expect(((await response.json()) as { games: unknown[] }).games).toHaveLength(2);
  });

  it("reports private profiles with 403 and does not cache them", async () => {
    steamResponse = () => Response.json({ response: {} });
    const response = await get(`/playtime?steamid=${STEAM_ID}`);
    expect(response.status).toBe(403);
    expect(await response.json()).toEqual({ error: "private" });
    expect(kv.store.size).toBe(0);
  });

  it("passes Steam rate limiting through as 429", async () => {
    steamResponse = () => new Response("Too Many Requests", { status: 429 });
    expect((await get(`/playtime?steamid=${STEAM_ID}`)).status).toBe(429);
  });

  it("returns 502 when Steam fails", async () => {
    steamResponse = () => new Response("oops", { status: 500 });
    expect((await get(`/playtime?steamid=${STEAM_ID}`)).status).toBe(502);
    steamResponse = () => new Response("<html>", { status: 200 });
    expect((await get(`/playtime?steamid=${STEAM_ID}`)).status).toBe(502);
  });

  it("never sends the Steam API key back to the app", async () => {
    steamResponse = () => Response.json(ownedGames);
    const text = await (await get(`/playtime?steamid=${STEAM_ID}`)).text();
    expect(text).not.toContain(API_KEY);
  });
});

describe("GET /resolve", () => {
  it("validates the custom URL name", async () => {
    for (const vanity of ["", "a", "has space", "遊戲玩家", "x".repeat(33)]) {
      expect((await get(`/resolve?vanity=${encodeURIComponent(vanity)}`)).status).toBe(400);
    }
    expect(steamCalls).toHaveLength(0);
  });

  it("resolves a custom URL to a SteamID64", async () => {
    steamResponse = () => Response.json({ response: { success: 1, steamid: STEAM_ID } });
    const response = await get("/resolve?vanity=Gaben");
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ steamid: STEAM_ID });
    expect(steamCalls[0]).toContain("ISteamUser/ResolveVanityURL");
    expect(steamCalls[0]).toContain("vanityurl=Gaben");
  });

  it("caches by lowercase name", async () => {
    steamResponse = () => Response.json({ response: { success: 1, steamid: STEAM_ID } });
    await get("/resolve?vanity=Gaben");
    const second = await get("/resolve?vanity=gaben");
    expect(second.headers.get("X-Cache")).toBe("HIT");
    expect(steamCalls).toHaveLength(1);
  });

  it("returns 404 when no profile uses the name", async () => {
    steamResponse = () => Response.json({ response: { success: 42, message: "No match" } });
    const response = await get("/resolve?vanity=nobody");
    expect(response.status).toBe(404);
    expect(kv.store.size).toBe(0);
  });
});

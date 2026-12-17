import { beforeAll, describe, expect, it } from "vitest";
import { AuthError, bearerToken, maxAgeSeconds, verifyFirebaseToken } from "../src/auth";
import { KEY_ID, makeKeys, PROJECT_ID, signToken, validClaims, type TestKeys } from "./helpers";

let keys: TestKeys;

beforeAll(async () => {
  keys = await makeKeys();
});

describe("verifyFirebaseToken", () => {
  it("accepts a valid token and returns the uid", async () => {
    const token = await signToken(keys.privateKey);
    await expect(verifyFirebaseToken(token, PROJECT_ID, keys.provider)).resolves.toEqual({ uid: "user-123" });
  });

  it.each([
    ["expired", { exp: Math.floor(Date.now() / 1000) - 1 }],
    ["wrong audience", { aud: "someone-else" }],
    ["wrong issuer", { iss: "https://securetoken.google.com/someone-else" }],
    ["empty subject", { sub: "" }],
    ["issued in the future", { iat: Math.floor(Date.now() / 1000) + 600 }],
    ["authenticated in the future", { auth_time: Math.floor(Date.now() / 1000) + 600 }],
    ["missing exp", { exp: undefined }],
  ])("rejects a token that is %s", async (_, overrides) => {
    const token = await signToken(keys.privateKey, validClaims(overrides));
    await expect(verifyFirebaseToken(token, PROJECT_ID, keys.provider)).rejects.toBeInstanceOf(AuthError);
  });

  it("rejects a token signed by another key", async () => {
    const other = await makeKeys();
    const token = await signToken(other.privateKey);
    await expect(verifyFirebaseToken(token, PROJECT_ID, keys.provider)).rejects.toThrow("bad signature");
  });

  it("rejects an unknown key id", async () => {
    const token = await signToken(keys.privateKey, validClaims(), { alg: "RS256", kid: "rotated-away" });
    await expect(verifyFirebaseToken(token, PROJECT_ID, keys.provider)).rejects.toThrow("unknown key id");
  });

  it("rejects the none algorithm", async () => {
    const token = await signToken(keys.privateKey, validClaims(), { alg: "none", kid: KEY_ID });
    await expect(verifyFirebaseToken(token, PROJECT_ID, keys.provider)).rejects.toThrow("unexpected algorithm");
  });

  it("rejects a tampered payload", async () => {
    const token = await signToken(keys.privateKey);
    const [header, , signature] = token.split(".");
    const forged = await signToken(keys.privateKey, validClaims({ sub: "admin" }));
    const forgedPayload = forged.split(".")[1];
    await expect(
      verifyFirebaseToken(`${header}.${forgedPayload}.${signature}`, PROJECT_ID, keys.provider),
    ).rejects.toThrow("bad signature");
  });

  it.each(["", "abc", "a.b", "a.b.c.d", "!!!.###.$$$"])("rejects malformed token %j", async (token) => {
    await expect(verifyFirebaseToken(token, PROJECT_ID, keys.provider)).rejects.toBeInstanceOf(AuthError);
  });

  it("refuses to run without a project id", async () => {
    const token = await signToken(keys.privateKey);
    await expect(verifyFirebaseToken(token, "", keys.provider)).rejects.toThrow("FIREBASE_PROJECT_ID");
  });
});

describe("bearerToken", () => {
  it("reads the token from the Authorization header", () => {
    const request = new Request("https://worker.test/", { headers: { Authorization: "Bearer abc.def.ghi" } });
    expect(bearerToken(request)).toBe("abc.def.ghi");
  });

  it("returns undefined without a bearer token", () => {
    expect(bearerToken(new Request("https://worker.test/"))).toBeUndefined();
    expect(bearerToken(new Request("https://worker.test/", { headers: { Authorization: "Basic xyz" } }))).toBeUndefined();
  });
});

describe("maxAgeSeconds", () => {
  it("reads max-age from Cache-Control", () => {
    expect(maxAgeSeconds("public, max-age=21600, must-revalidate")).toBe(21600);
  });

  it("falls back to one hour", () => {
    expect(maxAgeSeconds(null)).toBe(3600);
    expect(maxAgeSeconds("no-cache")).toBe(3600);
  });
});

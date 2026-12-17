// firestore.rules 的測試。用 Firebase 模擬器執行：npm test（在 firestore-tests/ 裡）
// 專案 ID 用 demo- 開頭，模擬器保證不會連到任何正式專案。
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  arrayRemove,
  arrayUnion,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  collection,
  query,
  where,
  orderBy,
  limit,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  addDoc,
} from "firebase/firestore";
import { readFileSync } from "node:fs";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";

const ALICE = "alice";
const BOB = "bob";
const STEAM_ID = "76561198000000042";

let env: RulesTestEnvironment;

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-gamepassbook",
    firestore: {
      rules: readFileSync(new URL("../../firestore.rules", import.meta.url), "utf8"),
      host: "127.0.0.1",
      port: 8080,
    },
  });
});

afterAll(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
});

const db = (uid?: string) => (uid ? env.authenticatedContext(uid).firestore() : env.unauthenticatedContext().firestore());

/** 跳過規則直接放資料，模擬已經存在的文件 */
async function seed(path: string, data: Record<string, unknown>) {
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), path), data);
  });
}

// MARK: - games

describe("games/{appID}", () => {
  const game = (uid: string) => ({
    name: "Hades",
    nameLower: "hades",
    headerImage: "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1145360/header.jpg",
    originalPrice: 468,
    isFree: false,
    genres: ["動作", "獨立製作"],
    developers: ["Supergiant Games"],
    releaseDate: "2020 年 9 月 17 日",
    createdAt: serverTimestamp(),
    createdBy: uid,
  });

  it("anyone can read, including guests", async () => {
    await seed("games/1145360", { name: "Hades" });
    await assertSucceeds(getDoc(doc(db(), "games/1145360")));
  });

  it("signed-in users can add a game", async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), "games/1145360"), game(ALICE)));
  });

  it("guests cannot add a game", async () => {
    await assertFails(setDoc(doc(db(), "games/1145360"), game(ALICE)));
  });

  it("existing games cannot be changed or deleted", async () => {
    await seed("games/1145360", { name: "Hades", originalPrice: 468 });
    await assertFails(setDoc(doc(db(ALICE), "games/1145360"), game(ALICE)));
    await assertFails(updateDoc(doc(db(ALICE), "games/1145360"), { originalPrice: 1 }));
    await assertFails(deleteDoc(doc(db(ALICE), "games/1145360")));
  });

  it("rejects prices outside 0 to 100000", async () => {
    await assertFails(setDoc(doc(db(ALICE), "games/1"), { ...game(ALICE), originalPrice: 100001 }));
    await assertFails(setDoc(doc(db(ALICE), "games/2"), { ...game(ALICE), originalPrice: -1 }));
    await assertFails(setDoc(doc(db(ALICE), "games/3"), { ...game(ALICE), originalPrice: 9.5 }));
  });

  it("rejects bad fields", async () => {
    await assertFails(setDoc(doc(db(ALICE), "games/1"), { ...game(BOB) }));
    await assertFails(setDoc(doc(db(ALICE), "games/2"), { ...game(ALICE), name: "" }));
    await assertFails(setDoc(doc(db(ALICE), "games/3"), { ...game(ALICE), name: "x".repeat(201) }));
    await assertFails(setDoc(doc(db(ALICE), "games/4"), { ...game(ALICE), extra: true }));
    await assertFails(setDoc(doc(db(ALICE), "games/not-a-number"), game(ALICE)));
  });
});

// MARK: - users

describe("users/{uid}", () => {
  const profile = (showAmounts: boolean) => ({
    displayName: "Alice",
    showAmounts,
    stats: showAmounts
      ? { gameCount: 3, totalHours: 12.5, totalSpent: 500, totalValue: 1000, totalSaved: 500 }
      : { gameCount: 3, totalHours: 12.5 },
    updatedAt: serverTimestamp(),
  });

  it("signed-in users can read profiles for the leaderboard", async () => {
    await seed(`users/${BOB}`, { displayName: "Bob" });
    await assertSucceeds(getDoc(doc(db(ALICE), `users/${BOB}`)));
    await assertFails(getDoc(doc(db(), `users/${BOB}`)));
  });

  it("users write only their own profile", async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), `users/${ALICE}`), profile(true)));
    await assertFails(setDoc(doc(db(ALICE), `users/${BOB}`), profile(true)));
  });

  it("amounts must be removed when showAmounts is off", async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), `users/${ALICE}`), profile(false)));
    await assertFails(setDoc(doc(db(ALICE), `users/${ALICE}`), {
      ...profile(false),
      stats: { gameCount: 3, totalHours: 1, totalSpent: 500 },
    }));
  });

  it("turning amounts off with a merge that deletes them is allowed", async () => {
    await seed(`users/${ALICE}`, { displayName: "Alice", showAmounts: true, stats: { gameCount: 1, totalSpent: 100 } });
    await assertSucceeds(setDoc(doc(db(ALICE), `users/${ALICE}`), {
      showAmounts: false,
      stats: { gameCount: 1, totalHours: 0, totalSpent: deleteField(), totalValue: deleteField(), totalSaved: deleteField() },
    }, { merge: true }));
  });

  it("rejects unknown fields such as invite codes", async () => {
    await assertFails(setDoc(doc(db(ALICE), `users/${ALICE}`), { ...profile(true), joinedGroups: ["ABC123"] }));
  });

  it("rejects negative stats and long names", async () => {
    await assertFails(setDoc(doc(db(ALICE), `users/${ALICE}`), { ...profile(false), stats: { gameCount: -1 } }));
    await assertFails(setDoc(doc(db(ALICE), `users/${ALICE}`), { ...profile(false), displayName: "x".repeat(31) }));
  });

  it("steamID must be linked to the same user first", async () => {
    await assertFails(setDoc(doc(db(ALICE), `users/${ALICE}`), { steamID: STEAM_ID }, { merge: true }));
    await seed(`steamLinks/${STEAM_ID}`, { uid: BOB });
    await assertFails(setDoc(doc(db(ALICE), `users/${ALICE}`), { steamID: STEAM_ID }, { merge: true }));
    await seed(`steamLinks/${STEAM_ID}`, { uid: ALICE });
    await assertSucceeds(setDoc(doc(db(ALICE), `users/${ALICE}`), { steamID: STEAM_ID }, { merge: true }));
  });

  it("stats uploads keep working after linking Steam", async () => {
    await seed(`steamLinks/${STEAM_ID}`, { uid: ALICE });
    await seed(`users/${ALICE}`, { steamID: STEAM_ID });
    await assertSucceeds(setDoc(doc(db(ALICE), `users/${ALICE}`), profile(true), { merge: true }));
    await assertSucceeds(setDoc(doc(db(ALICE), `users/${ALICE}`), { lastPlaytimeSync: Timestamp.now() }, { merge: true }));
  });

  it("users can delete their own profile", async () => {
    await seed(`users/${ALICE}`, { displayName: "Alice" });
    await assertFails(deleteDoc(doc(db(BOB), `users/${ALICE}`)));
    await assertSucceeds(deleteDoc(doc(db(ALICE), `users/${ALICE}`)));
  });

  it("supports the leaderboard queries", async () => {
    await seed(`users/${BOB}`, { displayName: "Bob", showAmounts: true, stats: { gameCount: 1, totalSpent: 10 } });
    const users = collection(db(ALICE), "users");
    await assertSucceeds(getDocs(query(users, orderBy("stats.gameCount", "desc"), limit(50))));
    await assertSucceeds(getDocs(query(users, where("showAmounts", "==", true), orderBy("stats.totalSpent", "desc"), limit(50))));
  });
});

// MARK: - library

describe("users/{uid}/library/{gameID}", () => {
  const id = "3F2504E0-4F89-11D3-9A0C-0305E82C3301";
  const record = {
    id,
    appID: 1145360,
    name: "Hades",
    headerImageURL: "https://example.com/h.jpg",
    originalPrice: 468,
    genres: ["動作"],
    purchasePrice: 187,
    purchaseDate: Timestamp.now(),
    playtimeHours: 62.5,
    playtimeFromSteam: true,
    note: "特賣買的",
    createdAt: Timestamp.now(),
    updatedAt: Timestamp.now(),
  };

  it("only the owner can read and write", async () => {
    const path = `users/${ALICE}/library/${id}`;
    await assertSucceeds(setDoc(doc(db(ALICE), path), record));
    await assertSucceeds(getDoc(doc(db(ALICE), path)));
    await assertFails(getDoc(doc(db(BOB), path)));
    await assertFails(setDoc(doc(db(BOB), path), record));
    await assertFails(deleteDoc(doc(db(BOB), path)));
    await assertSucceeds(deleteDoc(doc(db(ALICE), path)));
  });

  it("accepts a manual entry without optional fields", async () => {
    const { appID, headerImageURL, playtimeHours, note, ...manual } = record;
    await assertSucceeds(setDoc(doc(db(ALICE), `users/${ALICE}/library/${id}`), manual));
  });

  it("rejects bad records", async () => {
    const path = `users/${ALICE}/library/${id}`;
    await assertFails(setDoc(doc(db(ALICE), path), { ...record, id: "other-id" }));
    await assertFails(setDoc(doc(db(ALICE), path), { ...record, purchasePrice: 100001 }));
    await assertFails(setDoc(doc(db(ALICE), path), { ...record, note: "x".repeat(2001) }));
    await assertFails(setDoc(doc(db(ALICE), path), { ...record, purchaseDate: "2026-12-17" }));
    await assertFails(setDoc(doc(db(ALICE), path), { ...record, hacked: true }));
  });
});

// MARK: - groups

describe("groups/{code}", () => {
  const group = { name: "宿舍 304", ownerUid: ALICE, memberUids: [ALICE], createdAt: serverTimestamp() };

  it("a signed-in user can create a group they own", async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), "groups/DRM304"), group));
    await assertFails(setDoc(doc(db(ALICE), "groups/DRM305"), { ...group, ownerUid: BOB }));
    await assertFails(setDoc(doc(db(ALICE), "groups/DRM306"), { ...group, memberUids: [ALICE, BOB] }));
    await assertFails(setDoc(doc(db(ALICE), "groups/bad-code"), group));
  });

  it("an existing invite code cannot be taken over", async () => {
    await seed("groups/DRM304", { name: "宿舍 304", ownerUid: BOB, memberUids: [BOB] });
    await assertFails(setDoc(doc(db(ALICE), "groups/DRM304"), group));
  });

  it("only members can read a group", async () => {
    await seed("groups/DRM304", { name: "宿舍 304", ownerUid: ALICE, memberUids: [ALICE] });
    await assertSucceeds(getDoc(doc(db(ALICE), "groups/DRM304")));
    await assertFails(getDoc(doc(db(BOB), "groups/DRM304")));
  });

  it("users can list their own groups", async () => {
    await seed("groups/DRM304", { name: "宿舍 304", ownerUid: ALICE, memberUids: [ALICE] });
    await assertSucceeds(getDocs(query(collection(db(ALICE), "groups"), where("memberUids", "array-contains", ALICE))));
    await assertFails(getDocs(collection(db(ALICE), "groups")));
  });

  it("anyone with the code can join by adding only themselves", async () => {
    await seed("groups/DRM304", { name: "宿舍 304", ownerUid: ALICE, memberUids: [ALICE] });
    await assertSucceeds(updateDoc(doc(db(BOB), "groups/DRM304"), { memberUids: arrayUnion(BOB) }));
    await assertSucceeds(getDoc(doc(db(BOB), "groups/DRM304")));
  });

  it("joining a group you are already in succeeds", async () => {
    await seed("groups/DRM304", { name: "宿舍 304", ownerUid: ALICE, memberUids: [ALICE] });
    await assertSucceeds(updateDoc(doc(db(ALICE), "groups/DRM304"), { memberUids: arrayUnion(ALICE) }));
  });

  it("users cannot add or remove other people", async () => {
    await seed("groups/DRM304", { name: "宿舍 304", ownerUid: ALICE, memberUids: [ALICE] });
    await assertFails(updateDoc(doc(db(BOB), "groups/DRM304"), { memberUids: arrayUnion(BOB, "carol") }));
    await assertFails(updateDoc(doc(db(BOB), "groups/DRM304"), { memberUids: [BOB] }));
    await assertFails(updateDoc(doc(db(BOB), "groups/DRM304"), { memberUids: arrayRemove(ALICE) }));
  });

  it("members can leave but cannot rename the group", async () => {
    await seed("groups/DRM304", { name: "宿舍 304", ownerUid: ALICE, memberUids: [ALICE, BOB] });
    await assertFails(updateDoc(doc(db(BOB), "groups/DRM304"), { name: "Bob 的群組" }));
    await assertSucceeds(updateDoc(doc(db(BOB), "groups/DRM304"), { memberUids: arrayRemove(BOB) }));
  });

  it("joining a missing group fails", async () => {
    await assertFails(updateDoc(doc(db(BOB), "groups/NOPE00"), { memberUids: arrayUnion(BOB) }));
  });

  it("groups cannot be deleted from the app", async () => {
    await seed("groups/DRM304", { name: "宿舍 304", ownerUid: ALICE, memberUids: [ALICE] });
    await assertFails(deleteDoc(doc(db(ALICE), "groups/DRM304")));
  });
});

// MARK: - steamLinks

describe("steamLinks/{steamID}", () => {
  const link = (uid: string) => ({ uid, createdAt: serverTimestamp() });

  it("first come, first served", async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), `steamLinks/${STEAM_ID}`), link(ALICE)));
    await assertFails(setDoc(doc(db(BOB), `steamLinks/${STEAM_ID}`), link(BOB)));
  });

  it("cannot claim a Steam ID for someone else", async () => {
    await assertFails(setDoc(doc(db(ALICE), `steamLinks/${STEAM_ID}`), link(BOB)));
  });

  it("rejects IDs that are not SteamID64", async () => {
    await assertFails(setDoc(doc(db(ALICE), "steamLinks/12345"), link(ALICE)));
  });

  it("signed-in users can check whether an ID is taken", async () => {
    await seed(`steamLinks/${STEAM_ID}`, { uid: BOB });
    await assertSucceeds(getDoc(doc(db(ALICE), `steamLinks/${STEAM_ID}`)));
    await assertFails(getDoc(doc(db(), `steamLinks/${STEAM_ID}`)));
  });

  it("only the owner can unlink", async () => {
    await seed(`steamLinks/${STEAM_ID}`, { uid: BOB });
    await assertFails(deleteDoc(doc(db(ALICE), `steamLinks/${STEAM_ID}`)));
    await assertSucceeds(deleteDoc(doc(db(BOB), `steamLinks/${STEAM_ID}`)));
  });
});

// MARK: - reports

describe("reports/{reportID}", () => {
  const report = (reporterUid: string) => ({
    type: "steamIDClaim",
    reporterUid,
    message: "This is my Steam account.",
    status: "open",
    createdAt: serverTimestamp(),
    steamID: STEAM_ID,
  });

  it("signed-in users can file a report as themselves", async () => {
    await assertSucceeds(addDoc(collection(db(ALICE), "reports"), report(ALICE)));
    await assertSucceeds(addDoc(collection(db(ALICE), "reports"), {
      type: "nickname",
      reporterUid: ALICE,
      message: "[offensive] BadName",
      status: "open",
      createdAt: serverTimestamp(),
      targetUid: BOB,
    }));
  });

  it("rejects reports for someone else, closed reports and guests", async () => {
    await assertFails(addDoc(collection(db(ALICE), "reports"), report(BOB)));
    await assertFails(addDoc(collection(db(ALICE), "reports"), { ...report(ALICE), status: "resolved" }));
    await assertFails(addDoc(collection(db(ALICE), "reports"), { ...report(ALICE), type: "spam" }));
    await assertFails(addDoc(collection(db(), "reports"), report(ALICE)));
  });

  it("reports cannot be read or changed by users", async () => {
    await seed("reports/r1", { ...report(ALICE), createdAt: Timestamp.now() });
    await assertFails(getDoc(doc(db(ALICE), "reports/r1")));
    await assertFails(updateDoc(doc(db(ALICE), "reports/r1"), { status: "resolved" }));
    await assertFails(deleteDoc(doc(db(ALICE), "reports/r1")));
  });
});

// MARK: - 其他路徑

describe("everything else", () => {
  it("is denied", async () => {
    await assertFails(setDoc(doc(db(ALICE), "admin/config"), { open: true }));
    await assertFails(getDoc(doc(db(ALICE), "admin/config")));
  });
});

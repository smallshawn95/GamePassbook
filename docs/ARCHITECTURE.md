# Steam 收藏庫統計 App：專案架構

> App 名稱：**遊戲存摺（GamePassbook）**。名稱和圖示不能使用「Steam」字樣或 Steam logo。

## 1. 技術總覽

| 項目 | 選擇 |
|---|---|
| UI | SwiftUI，最低支援 iOS 18 |
| 本機資料 | SwiftData |
| 雲端 | Firebase 免費方案：Auth、Firestore、AI Logic（Gemini）、App Check；第二階段加 FCM |
| 登入 | Sign in with Apple＋Google；訪客模式（只存本機） |
| 遊戲資料來源 | Steam 商店 API `storesearch`、`appdetails`（不需要 key），結果寫入 Firestore 共用 |
| 遊玩時數 | 使用者自己輸入 Steam ID；透過 Cloudflare Workers 代理呼叫 Steam Web API `GetOwnedGames`（key 放在 Worker） |
| SPM 套件 | Firebase iOS SDK、GoogleSignIn、Kingfisher（Kingfisher 是用來滿足「第三方套件」這一項） |
| 其他 | TipKit、Swift Charts、String Catalog（繁中、英文） |
| 第二階段 | WidgetKit、截圖辨識（Gemini 讀圖）、願望清單降價通知（Cloudflare Workers 定時排程，或 Ubuntu cron＋FCM） |

## 2. 資料夾結構

```
GamePassbook/
├─ App/
│  ├─ GamePassbookApp.swift        // 建立 ModelContainer、Firebase.configure、Tips.configure
│  └─ RootView.swift             // 依登入狀態切換：登入畫面 / 主畫面 TabView
├─ Models/
│  ├─ OwnedGame.swift            // SwiftData @Model
│  ├─ CatalogGame.swift          // Firestore games/{appID} 的 Codable 結構
│  ├─ SteamDTO.swift             // storesearch / appdetails 回傳的 JSON 結構
│  ├─ UserStats.swift            // 排行榜統計
│  └─ LeaderboardGroup.swift
├─ Services/
│  ├─ SteamStoreService.swift    // 呼叫 Steam 商店 API
│  ├─ SteamPlaytimeService.swift // 透過 Worker 查詢遊玩時數、解析 Steam ID
│  ├─ GameCatalogService.swift   // 先查 Firestore，查不到才呼叫 Steam，再寫回 Firestore
│  ├─ AuthService.swift          // Apple / Google 登入、登出、刪除帳號
│  ├─ LibrarySyncService.swift   // SwiftData 和 Firestore 的收藏庫同步
│  ├─ StatsCalculator.swift      // 純函式：從 [OwnedGame] 算出各項統計（寫單元測試）
│  ├─ LeaderboardService.swift   // 上傳統計、讀取排行、建立和加入群組
│  ├─ AIService.swift            // Gemini：解析一句話、消費分析
│  └─ ReportService.swift        // 申訴 Steam ID 冒用、檢舉不當暱稱
├─ Features/
│  ├─ Auth/        LoginView
│  ├─ Library/     LibraryView、LibraryRow、GameDetailView
│  ├─ AddGame/     AddGameView（搜尋＋AI 輸入）、PurchaseFormView、ManualEntryView
│  ├─ Stats/       StatsView、SpendingChart、GenreChart、CostPerHourList、AIInsightView
│  ├─ Leaderboard/ LeaderboardView、GroupListView、JoinGroupView
│  ├─ Settings/    SettingsView（帳號、隱私、刪除帳號、語言、關於）、SteamIDView、ReportView
│  └─ Import/      SteamImportView（列出 Steam 上有、但還沒記錄購買金額的遊戲）
├─ Tips/
│  └─ AppTips.swift              // SearchTip、AIAddTip、LeaderboardTip
├─ Shared/
│  ├─ Formatters.swift           // 台幣格式、日期格式
│  └─ Components/                // GameCoverView（Kingfisher）、StatCard…
└─ Resources/
   ├─ Localizable.xcstrings
   └─ Assets.xcassets

GamePassbookTests/               // StatsCalculator、Steam JSON 解析、Steam ID 解析、AI 輸出解析

worker/                          // Cloudflare Workers（TypeScript）：Steam Web API 代理

（第二階段）
GamePassbookWidget/                // 本月花費／預算 Widget
worker/ 加上定時排程，或 Ubuntu cron：檢查願望清單價格並推播
```

## 3. 資料模型

### 3.1 SwiftData：`OwnedGame`

```swift
@Model final class OwnedGame {
    @Attribute(.unique) var id: UUID
    var appID: Int?              // 手動輸入的遊戲為 nil
    var name: String
    var headerImageURL: String?
    var originalPrice: Int       // 台幣，整數元；免費遊戲為 0
    var genres: [String]
    var purchasePrice: Int       // 使用者輸入
    var purchaseDate: Date
    var playtimeHours: Double?   // 選填
    var playtimeFromSteam: Bool  // true：由 Steam 同步，手動修改時改回 false
    var note: String?
    var createdAt: Date
    var updatedAt: Date
}
```

- 遊戲資料（名稱、封面、原價、類型）在新增時從共用資料**複製一份**，離線也能顯示和統計。
- 同一款遊戲可以有多筆紀錄（例如送禮），所以不把 `appID` 設成唯一。

### 3.2 Firestore

```
games/{appID}                         // 所有人共用的遊戲資料
  name, nameLower, headerImage, originalPrice, isFree,
  genres[], developers[], releaseDate, createdAt, createdBy

users/{uid}                           // 排行榜用的公開資料
  displayName, showAmounts, joinedGroups[], steamID?, lastPlaytimeSync?,
  stats: { gameCount, totalSpent, totalValue, totalSaved, totalHours },
  updatedAt

users/{uid}/library/{ownedGameID}     // 收藏庫備份（只有本人能讀寫）
  與 OwnedGame 相同的欄位

groups/{inviteCode}                   // 好友群組
  name, ownerUid, memberUids[], createdAt

steamLinks/{steamID}                  // 一個 Steam ID 只能被一個帳號使用（先登記先贏）
  uid, createdAt

reports/{reportID}                    // 申訴與檢舉，你在 Firebase 主控台處理
  type (steamIDClaim / nickname), reporterUid, targetUid?, steamID?,
  message, status (open / resolved), createdAt

（第二階段）
users/{uid}/wishlist/{appID}          // targetPrice, lastNotifiedPrice
users/{uid}/private/device            // fcmToken
```

### 3.3 Security Rules 重點
- `games/{appID}`：登入後才能**新增**，不能修改或刪除；檢查欄位型別和字串長度，`originalPrice` 必須介於 0 到 100000。
- `users/{uid}`：所有登入使用者都能讀（排行榜要用），只有本人能寫。
- `users/{uid}/library/**`、`wishlist/**`、`private/**`：只有本人能讀寫。
- `groups/{code}`：成員能讀；加入群組時只允許把自己的 uid 加進 `memberUids`。
- `steamLinks/{steamID}`：登入就能讀；只能在文件不存在時新增，且 `uid` 必須是自己；只有本人能刪除（解除綁定）。
- `reports/{id}`：登入就能新增，`reporterUid` 必須是自己；一般使用者不能讀取或修改。

## 4. 主要流程

### 4.1 新增遊戲（優先用共用資料）
1. 輸入關鍵字，先用 `GameCatalogService.searchCatalog` 在 Firestore 對 `nameLower` 做前綴查詢，最多 20 筆
2. 結果下方有「在 Steam 搜尋更多」，按了才呼叫 `storesearch?term=…&l=tchinese&cc=tw`
3. 選定遊戲後：如果 `games/{appID}` 已存在就直接用；不存在才呼叫 `appdetails?appids=…&cc=tw&l=tchinese` 取得資料，寫入 Firestore
4. 進入 `PurchaseFormView`：顯示原價，使用者輸入購買金額、日期、遊玩時數（選填）
5. 儲存到 SwiftData，再交給 `LibrarySyncService` 上傳

- `appdetails` 的 `price_overview.initial` 單位是「分」，要除以 100。免費遊戲沒有這個欄位。
- 查不到的遊戲（已下架、鎖區），用 `ManualEntryView` 手動輸入名稱和原價。

### 4.2 收藏庫同步
- 本機以 SwiftData 為主。每次新增、修改或刪除，同時寫入 `users/{uid}/library/{id}`。Firestore SDK 內建離線佇列，離線時的寫入會在恢復連線後自動送出。
- 登入時：
  - 本機空的、雲端有資料：從雲端還原（換手機或重裝 App）
  - 從訪客模式登入、本機有資料：上傳本機資料，用 `updatedAt` 合併
- 登出時詢問「要保留本機資料嗎？」
- 刪除帳號：刪除 `library`、`users/{uid}`，退出所有群組，再刪除 Auth 帳號

### 4.3 統計（`StatsCalculator`，純函式）
- 總花費 = Σ 購買價
- 收藏總價值 = Σ 原價
- 省下金額 = Σ max(原價 − 購買價, 0)
- 平均折扣 = 1 − 總花費 ÷ 總價值
- 每小時成本 = 購買價 ÷ 遊玩時數，只計算有填時數的遊戲；列出最划算和最虧各 5 款
- 每月花費、類型分布、每年趨勢

### 4.4 排行榜
- 收藏庫有變動時，延遲 3 秒再上傳統計到 `users/{uid}.stats`，避免連續修改時一直寫入
- 排行項目：遊戲數量、總花費、收藏總價值、省下金額、總遊玩時數
- 範圍：全站前 50 名，或好友群組（用 6 碼邀請碼加入）
- `showAmounts = false` 時，只參加「遊戲數量」和「總遊玩時數」排行，金額欄位顯示為隱藏
- 需要建立 Firestore 複合索引（`showAmounts` 加上各統計欄位）

### 4.5 Steam 遊玩時數（使用者自行輸入 Steam ID）
**設定 Steam ID**（設定頁 → `SteamIDView`）
- 接受三種輸入：17 碼 SteamID64、`steamcommunity.com/profiles/7656…`、`steamcommunity.com/id/自訂名稱`（自訂名稱由 Worker 呼叫 `ResolveVanityURL` 轉成 SteamID64）
- 儲存前先用 Worker 試查一次：查不到遊戲時，提示使用者把 Steam 的「遊戲詳細資料」設成公開，並附上設定步驟
- 寫入 `steamLinks/{steamID}`。如果已經被別的帳號使用，顯示「這個 Steam ID 已被其他帳號使用」，並提供「申訴」按鈕
- 訪客模式不能設定 Steam ID（Worker 需要登入憑證）

**Cloudflare Worker**（`worker/`，免費方案每天 10 萬次請求）
- `GET /playtime?steamid=…`：呼叫 `IPlayerService/GetOwnedGames?include_appinfo=1`，回傳 `[{ appid, name, playtime_forever(分鐘), img_icon_url }]`
- `GET /resolve?vanity=…`：呼叫 `ISteamUser/ResolveVanityURL`
- 每個請求都要驗證 Firebase ID token（用 Google 公鑰驗 JWT），沒登入一律拒絕
- 同一個 SteamID 的結果用 Workers KV 或 Cache API 快取 1 小時
- Steam Web API key 存在 Worker 的 secret，不會出現在 App 或 GitHub

**更新規則**（Steam Web API 上限每個 key 每天 10 萬次）
- App 回到前景時，距離 `lastPlaytimeSync` 超過 6 小時才自動更新
- 收藏庫可以下拉手動更新，兩次之間至少隔 10 分鐘
- 呼叫一次就能拿到使用者所有遊戲，所以每人每天最多約 4 到 6 次
- 依 `appID` 對應：`playtimeFromSteam == true` 或時數是空的，才用 Steam 的時數覆蓋；使用者手動改過的保留不動

**從 Steam 匯入**（`SteamImportView`）
- 用 `GetOwnedGames` 的結果列出「Steam 上有、收藏庫還沒有」的遊戲，使用者勾選後逐一輸入購買金額
- 遊戲資料一樣走 4.1 第 3 步：先查 Firestore，沒有才呼叫 `appdetails`。一次最多處理 20 款，避免撞到商店 API 的頻率限制

### 4.6 申訴與檢舉（`ReportService`）
- **Steam ID 被冒用**：寫入 `reports`（type = steamIDClaim），附上說明。你在 Firebase 主控台確認後，手動刪除冒用者的 `steamLinks`，並清掉對方的 `steamID`
- **不當暱稱**：排行榜每一列長按可以「檢舉」，也寫入 `reports`
- 排行榜的暱稱屬於使用者產生的內容，Apple 審查指南 1.2 要求要有檢舉機制，這個功能剛好一起滿足
- 設定頁提供聯絡信箱，處理其他問題

### 4.7 AI（Firebase AI Logic，Gemini Flash）
- **一句話新增**：用 `responseSchema` 要求固定的 JSON 格式 `{ games: [{ name, price, date? }] }`，再逐筆走 4.1 的搜尋流程，顯示確認清單後才存檔
- **消費分析**：只送統計摘要（總額、類型分布、每月花費、每小時成本前 5 名），不送完整清單；用串流顯示
- 開啟 App Check，避免 API 被別人盜用
- AI 回覆的語言跟著 App 目前的語言

## 5. 畫面

| Tab | 畫面 | 內容 |
|---|---|---|
| 收藏庫 | LibraryView | 頂部摘要（款數、總花費）、排序和篩選、遊戲清單；右上角「＋」打開新增畫面 |
| 統計 | StatsView | 4 張統計卡、月花費長條圖、類型圓餅圖、每小時成本排行、「AI 分析」按鈕 |
| 排行榜 | LeaderboardView | 全站／好友切換、排行項目選擇、名次清單、我的名次；訪客顯示登入提示 |
| 設定 | SettingsView | 帳號、暱稱、Steam ID、從 Steam 匯入、公開金額開關、群組管理、語言、申訴與聯絡、隱私權政策、刪除帳號 |

彈出畫面：AddGameView（搜尋＋AI 輸入）、PurchaseFormView、GameDetailView、AIInsightView

## 6. TipKit

| Tip | 出現時機 |
|---|---|
| `AddGameTip` | 收藏庫是空的，指向「＋」按鈕 |
| `AIAddTip` | 第一次打開新增畫面，介紹「用一句話新增」 |
| `SteamSearchTip` | 共用資料搜尋不到時，介紹「在 Steam 搜尋更多」 |
| `LeaderboardPrivacyTip` | 第一次進入排行榜，說明可以隱藏金額 |
| `SteamIDTip` | 有填時數的遊戲少於 3 款時，提示可以設定 Steam ID 自動同步 |

## 7. 開發階段

| 階段 | 內容 | 完成標準 |
|---|---|---|
| 1. 基礎 | 專案建立、SwiftData 模型、收藏庫清單、手動新增 | 可以新增、編輯、刪除遊戲 |
| 2. 遊戲資料 | Steam 商店 API、Firestore 共用資料、搜尋流程、Kingfisher | 搜尋後自動帶入遊戲資料和原價 |
| 3. 統計 | StatsCalculator＋單元測試、Swift Charts | 統計畫面完成 |
| 4. 帳號 | Apple／Google 登入、訪客模式、收藏庫同步、刪除帳號 | 換裝置登入後資料能還原 |
| 5. 排行榜 | 上傳統計、全站排行、群組、隱私開關、Security Rules | 兩個帳號可以互相比較 |
| 6. Steam 時數 | Cloudflare Worker、Steam ID 設定、時數同步、從 Steam 匯入、申訴與檢舉 | 輸入 Steam ID 後時數自動更新 |
| 7. AI | 一句話新增、消費分析、App Check | 輸入一句話就能建檔 |
| 8. 完善 | TipKit、多國語言、空狀態和錯誤處理、App 圖示 | 可以送審 |
| 9. 上架 | 隱私權政策、landing page、截圖、送審 | 上架送審 |
| 第二階段 | Widget、截圖辨識、降價通知 | — |

## 8. 送審檢查清單
- [ ] 有 Google 登入，也有 Sign in with Apple
- [ ] App 內可以刪除帳號
- [ ] 不登入也能使用（訪客模式），或附上測試帳號
- [ ] 隱私權政策網址；App Privacy 問卷填寫：使用者識別碼、購買紀錄（使用者自填）
- [ ] App 名稱、圖示、截圖都沒有 Steam 商標
- [ ] 沒有網路時有錯誤提示，不會閃退
- [ ] Gemini 開啟 App Check
- [ ] 排行榜有檢舉功能（審查指南 1.2）
- [ ] Steam Web API key 只存在 Worker secret，沒有進 GitHub

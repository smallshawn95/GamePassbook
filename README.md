# 遊戲存摺 GamePassbook

記下每一款遊戲花了多少、省了多少、玩了多久的 iOS App。SwiftUI iOS App 課程期末專題。

- 從 Steam 商店搜尋遊戲，自動帶入封面、類型和原價，只要再填購買價格。
- 統計總花費、等特賣省下的金額、每月趨勢、類型分布和「每小時成本」。
- 用一句話新增遊戲（「昨天特賣 90 塊買了 Hades」），讓 AI 分析你的買遊戲習慣。
- 連結 Steam 帳號，自動帶入遊玩時數。
- 和全站玩家或好友群組比較收藏數量、遊玩時數和花費。

> **不需要任何設定就能執行，而且連的是真的 Firebase**：專案附有 Firebase 設定檔。註冊或登入後，收藏庫、排行榜和好友群組都會存到 Cloud Firestore，清掉手機資料再登入就能還原。設定頁最下方會顯示「正式模式」。
>
> - 訪客的資料只存在手機，登入後才會上傳。
> - Steam 遊玩時數沒有設定自己的 Cloudflare Worker 時，使用示範資料。
> - AI 依序使用 Apple Intelligence（裝置端）、Gemini、內建規則，設定頁會顯示目前用的是哪一種。模擬器要先登記 App Check debug token 才能使用 Gemini，否則會改用內建規則。

## 執行方式

需要 **Xcode 27 以上**（用 27.2 測試過），因為裝置端 AI 用到 iOS 27 SDK 的型別。App 本身可以在 iOS 18 以上執行。

1. 用 Xcode 打開 `GamePassbook.xcodeproj`。
   - 專案是用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 從 `project.yml` 產生的，但產生好的 `.xcodeproj` 已經 commit，沒有安裝 XcodeGen 也能直接打開。
2. 選 `GamePassbook` scheme 和任何一台 iPhone 模擬器，按 ⌘R。
   - 第一次需要網路，會花幾分鐘下載 Swift 套件，並需要大約 3 GB 的空間。
   - 請用模擬器執行。要裝到實機，先照 [docs/SETUP.md](docs/SETUP.md) 第 3 節設定開發團隊；免費的 Personal Team 不支援 Sign in with Apple。
3. 在登入畫面選「使用 Email 登入 → 註冊新帳號」或 Google 登入，就會在 Firebase 建立帳號。也可以點「先以訪客身分使用」。
   - Apple 登入的程式已經寫好，但需要付費的 Apple Developer Program 才能啟用，所以正式模式預設不顯示按鈕。
4. 第一次打開時收藏庫是空的。想直接看到 12 款範例遊戲和統計圖表：Xcode 選單「Product → Scheme → Edit Scheme… → Run → Arguments」，在 Arguments Passed On Launch 加入 `-seedSampleData YES`，再按 ⌘R。只在收藏庫是空的時候才會放入，不會蓋掉自己新增的遊戲。登入後，這些範例也會同步到你的帳號。
5. 想用不連網的示範模式（Mock），用同樣方式加入 `-demoMode YES`。

改了 `project.yml` 之後，要執行 `xcodegen generate` 重新產生專案；不要直接修改 `project.pbxproj`。

要換成自己的 Firebase 專案、設定 Cloudflare Worker 和 Steam Web API 並上架，照 [docs/SETUP.md](docs/SETUP.md) 一步一步做。

## 功能和課程要求

| 課程要求 | 在 App 裡的哪裡 | 主要程式 |
|---|---|---|
| **AI** | 「用一句話新增」和「AI 消費分析」（串流顯示）。優先使用 Apple 裝置端模型（Foundation Models，iOS 26 以上）：免費、不用網路，資料不離開手機，並由程式核對價格和日期。裝置不支援時改用 Gemini（Firebase AI Logic，用 `responseSchema` 回傳 JSON、App Check 保護），兩者都不能用時改用內建規則 | `Services/Live/AppleAIService.swift`、`Services/AdaptiveAIService.swift`、`Services/OnDevicePurchaseFilter.swift`、`Services/Live/FirebaseAIService.swift` |
| **登入** | Firebase Authentication：Email／密碼（註冊、登入、忘記密碼）、Google 登入、Sign in with Apple，另有訪客模式。登入後收藏庫同步到 Firestore；App 內可以刪除帳號，刪除時會撤銷 Apple 授權 | `Services/Live/FirebaseAuthService.swift`、`Features/Auth/`、`App/SessionStore.swift` |
| **SwiftData** | 收藏庫的每一筆遊戲（`OwnedGame`）。可以排序、篩選、滑動刪除、編輯；登入後和 Firestore 雙向合併 | `Models/OwnedGame.swift`、`Services/LibraryMerge.swift` |
| **TipKit** | 5 個 Tip：空收藏庫的新增提示、AI 新增、在 Steam 搜尋更多、排行榜隱私、設定 Steam ID | `Shared/AppTips.swift` |
| **SPM 第三方套件** | Kingfisher（封面圖片快取）、Firebase iOS SDK（Auth、Firestore、AI Logic、App Check）、GoogleSignIn | `project.yml` 的 `packages` |
| **多國語言** | 繁體中文（預設）和英文。所有文字都在 String Catalog，包含英文的複數變化。可以在「設定 → 語言」切換，重新打開 App 後生效 | `Models/AppLanguage.swift`、`Resources/Localizable.xcstrings`、`Resources/InfoPlist.xcstrings` |
| **其他特別功能** | 見下方 | |

**其他特別功能**

- **Swift Charts**：月花費長條圖、類型圓餅圖、每小時成本排行。
- **Steam 整合**：
  - 搜尋時直接呼叫公開的 Steam 商店 API。
  - 遊玩時數透過自己寫的 Cloudflare Worker 代理，Steam API key 不會放進 App。
  - Steam ID 支援三種輸入格式（SteamID64、個人檔案網址、自訂網址名稱）。
  - 同步規則：6 小時自動同步，手動同步有 10 分鐘冷卻。
- **排行榜**：
  - 全站和好友群組（6 碼邀請碼）兩種範圍，五種排行項目。
  - 「公開金額」開關關閉時，金額根本不會上傳。
  - 長按暱稱可以檢舉；Steam ID 被別人用走時可以申訴。
- **後端**：
  - Firestore 安全規則逐一檢查每個欄位，用 Firebase 模擬器跑 38 個測試。
  - Cloudflare Worker 用 Google 公鑰驗證 Firebase ID token，結果快取 1 小時，有 39 個測試。
- **架構**：
  - 所有外部服務都是 protocol，各有正式實作和 Mock 實作。
  - 啟動時依照設定檔自動選擇要用哪一組，自動測試一律用 Mock（`App/AppEnvironment.swift`）。
  - 用 `@Observable` 搭配 Environment 傳遞服務。
- **無障礙**：
  - 支援深色模式和 Dynamic Type；最大字級時清單和統計卡片會改成直向排列。
  - SF Symbols 都有無障礙標籤。
- **錯誤處理**：載入中、空資料、沒有網路時，都有 `ProgressView` 或 `ContentUnavailableView`。

## 專案結構

```
GamePassbook/
├─ App/           App 進入點、AppEnvironment（選 Mock 或正式實作）、SessionStore、SteamStore
├─ Models/        SwiftData 模型和各種資料型別
├─ Services/      所有服務的 protocol 和純邏輯（統計、合併、Steam ID 解析…）
│  ├─ Live/       正式實作：Firebase、Cloudflare Worker
│  └─ Mock/       示範模式用的實作
├─ Features/      各個畫面：Library、AddGame、Stats、Leaderboard、Settings、Steam、Auth
├─ Shared/        共用元件、TipKit、格式化、示範資料
└─ Resources/     String Catalog、Assets（App 圖示、AccentColor）
GamePassbookTests/    單元測試（Swift Testing）
GamePassbookUITests/  自動操作並截圖的 UI 測試
worker/               Cloudflare Worker（TypeScript）：/playtime、/resolve
firestore.rules       Firestore 安全規則
firestore.indexes.json  排行榜用的複合索引
firestore-tests/      安全規則的模擬器測試
Configs/              xcconfig；私密設定放在 Secrets.xcconfig（不進 git）
docs/                 ARCHITECTURE（規格）、SETUP（設定指南）、PRIVACY（隱私權政策草稿）
scripts/              遠端編譯、後端測試、產生 App 圖示的腳本
```

## 測試

每次 push 都會在 GitHub Actions 的雲端 Mac 執行全部測試（`.github/workflows/tests.yml`），執行結果頁面可以下載每個畫面的截圖。

| 測試 | 數量 | 怎麼執行 |
|---|---|---|
| iOS 單元測試（統計計算、合併、Steam ID 解析、AI 回應解析、規則類邏輯…） | 190 | Xcode ⌘U，或 `xcodebuild test -scheme GamePassbook -destination 'platform=iOS Simulator,name=iPhone 17'` |
| UI 截圖測試（自動操作主要流程並截圖，使用示範資料） | 24 | scheme 選 `GamePassbookScreenshots` 後 ⌘U |
| 正式 Firebase 實測（登入 → 寫入 Firestore → 清除手機 → 從雲端還原） | 1 | 在 GitHub Actions 自動執行，需要設定測試帳號，見 [docs/SETUP.md](docs/SETUP.md) 5.4 |
| Cloudflare Worker | 39 | `pwsh scripts/test-backend.ps1 -WorkerOnly`，或在 `worker/` 執行 `npm ci && npm test` |
| Firestore 安全規則（需要 Java 25 以上） | 38 | `pwsh scripts/test-backend.ps1 -RulesOnly`，或在 `firestore-tests/` 執行 `npm ci && npm test` |

> **Windows 注意**：專案路徑含中文時，Node 22 在 Windows 上載入套件會當掉。`scripts/test-backend.ps1` 會先把檔案複製到暫存資料夾的英文路徑再執行。

## 文件

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)：完整規格，包含資料模型、Firestore 結構、流程、畫面。
- [docs/SETUP.md](docs/SETUP.md)：從示範模式到上架，每個外部服務的申請和設定步驟。
- [docs/PRIVACY.md](docs/PRIVACY.md)：隱私權政策草稿，有中文和英文。

## 聲明

本 App 和 Valve Corporation 沒有關聯，也沒有得到 Valve 的認可。Steam 是 Valve Corporation 的商標。遊戲資料和封面來自 Steam 商店公開的資訊。

# 遊戲存摺 設定指南：從示範模式到正式上架

這份指南帶你一步一步把 App 從「示範模式（Mock）」切換成「正式模式」，最後送上 App Store。照著順序做就好，每一節最後都有「確認方式」，可以檢查那一步有沒有成功。

> **還沒設定任何服務時，App 也能完整操作**：登入、排行榜和 Steam 時數會使用內建的示範資料；AI 在支援 Apple Intelligence 的裝置上直接就能用（第 7 節）。所以你可以只做需要的部分，例如只想在課堂上展示，什麼都不設定也可以。

## 目錄

0. [總覽](#0-總覽)
1. [開始之前](#1-開始之前)
2. [Apple Developer Program](#2-apple-developer-program)
3. [改成自己的 Bundle ID 和開發團隊](#3-改成自己的-bundle-id-和開發團隊)
4. [Firebase 專案和 iOS App](#4-firebase-專案和-ios-app)
5. [登入：Apple 和 Google](#5-登入apple-和-google)
6. [Firestore 資料庫、安全規則和索引](#6-firestore-資料庫安全規則和索引)
7. [AI 功能：Firebase AI Logic（Gemini）](#7-ai-功能firebase-ai-logicgemini)
8. [App Check](#8-app-check)
9. [Steam Web API key](#9-steam-web-api-key)
10. [Cloudflare Worker](#10-cloudflare-worker)
11. [用 GitHub Pages 放隱私權政策](#11-用-github-pages-放隱私權政策)
12. [App Store Connect 和送審](#12-app-store-connect-和送審)
13. [常見錯誤](#13-常見錯誤)
14. [附錄：設定檔放在哪裡](#14-附錄設定檔放在哪裡)

---

## 0. 總覽

| 服務 | 用途 | 費用 | 是否必要 | 大約時間 |
|---|---|---|---|---|
| Apple Developer Program | Sign in with Apple、App Attest、上架 | 每年 99 美元（台灣以當地價格收費） | 上架和 Apple 登入必要 | 申請 10 分鐘，審核 1～2 天 |
| Firebase（Spark 免費方案） | 登入、雲端資料庫、排行榜、App Check | 免費 | 正式模式必要 | 40 分鐘 |
| Firebase AI Logic（Gemini Developer API） | 不支援 Apple Intelligence 的裝置使用 AI 功能 | 免費額度內免費，不需要綁信用卡 | 選用 | 10 分鐘 |
| Steam Web API key | 讀取 Steam 遊玩時數 | 免費 | 選用 | 5 分鐘 |
| Cloudflare Workers（免費方案） | 替 App 呼叫 Steam Web API，保護 key | 免費（每天 10 萬次請求；KV 每天 1000 次寫入） | 選用 | 30 分鐘 |
| GitHub Pages | 放隱私權政策網頁 | 免費 | 上架必要 | 10 分鐘 |
| App Store Connect | 建立 App、填寫資料、送審 | 包含在 Apple Developer Program | 上架必要 | 1～2 小時，審查約 1～3 天 |

**沒做的部分會怎樣**

| 沒設定 | App 的行為 |
|---|---|
| Firebase（沒有 `GoogleService-Info.plist`） | 整個 App 是示範模式，所有雲端功能都用示範資料 |
| Cloudflare Worker（沒有 `WORKER_BASE_URL`） | 其他功能是正式模式，只有 Steam 遊玩時數用示範資料 |
| AI Logic 沒開啟 | 支援 Apple Intelligence 的裝置不受影響；其他裝置的 AI 功能改用內建規則 |
| 隱私權政策網址（沒有 `PRIVACY_POLICY_URL`） | 設定頁不顯示「隱私權政策」連結 |

---

## 1. 開始之前

### 1.1 你需要

- 一台裝了 Xcode 和 XcodeGen 的 Mac（`brew install xcodegen`）。
- 只有在部署後端時才需要 Node.js（建議 22 以上的 LTS 版本，https://nodejs.org ）。
- 一個 Google 帳號（Firebase 用）、一個 Steam 帳號、一個 GitHub 帳號。

> **在 Windows 開發、透過 SSH 到 Mac 編譯的人**：
> - **一般編譯**：照常用 `./scripts/remote-build.sh build`。腳本會把 `Configs/Secrets.xcconfig` 一起傳到 Mac。
> - **只能在 Mac 上做的步驟**：登入 Apple ID、選開發團隊、看 Xcode 主控台的 App Check debug token。這些要在 Mac 的畫面上操作，可以用螢幕共享或直接在 Mac 前面做。

### 1.2 建立你的私密設定檔

所有私密設定都放在 `Configs/Secrets.xcconfig`。這個檔案已經列在 `.gitignore`，不會進 git。

1. 複製範本：

   ```powershell
   Copy-Item Configs/Secrets.example.xcconfig Configs/Secrets.xcconfig
   ```

   在 Mac 上是 `cp Configs/Secrets.example.xcconfig Configs/Secrets.xcconfig`。

2. 之後每一節會告訴你要填哪一行。

> **注意**：xcconfig 會把 `//` 當成註解的開頭，所以網址裡的 `//` 要寫成 `/$()/`，例如：
> `WORKER_BASE_URL = https:/$()/gamepassbook-worker.你的子網域.workers.dev`

### 1.3 怎麼看現在是哪種模式

打開 App →「設定」分頁 → 拉到最下面，看「目前模式」：
- **示範模式（Mock）**：沒有偵測到 Firebase 設定檔，或用啟動參數 `-demoMode YES` 開啟。
- **正式模式**：使用 Firebase。

---

## 2. Apple Developer Program

**為什麼需要**：Sign in with Apple、App Attest（App Check 用）、上架 App Store 都需要付費的開發者帳號。免費的 Personal Team 只能在模擬器和自己的手機上跑一般功能，**不能使用 Sign in with Apple**。

1. 用你的 Apple 帳號登入 https://developer.apple.com/programs/enroll/ ，選擇 **Individual / Sole Proprietor（個人）**。
2. 填寫真實姓名和地址，付款（每年 99 美元，台灣以當地價格收費）。
3. 等審核通過，通常 1～2 天，會收到 email。
4. 到 https://developer.apple.com/account →「Membership details（會員資格詳細資訊）」，記下 **Team ID**（10 個英數字，例如 `AB12CD34EF`），下一節會用到。

**確認方式**：https://developer.apple.com/account 上方顯示「Apple Developer Program」，而且看得到 Certificates, IDs & Profiles。

---

## 3. 改成自己的 Bundle ID 和開發團隊

Bundle ID 是 App 在全世界唯一的識別碼，專案目前用的是 `com.smallshawn95.gamepassbook`。如果你要用自己的 Firebase 專案或開發者帳號，要改成你自己的，例如 `com.你的名字.gamepassbook`（全部小寫英文、數字、點和減號）。

1. 打開根目錄的 `project.yml`，修改：

   ```yaml
   options:
     bundleIdPrefix: com.你的名字          # 原本是 com.smallshawn95

   settings:
     base:
       DEVELOPMENT_TEAM: "AB12CD34EF"     # 第 2 節記下的 Team ID

   targets:
     GamePassbook:
       settings:
         base:
           PRODUCT_BUNDLE_IDENTIFIER: com.你的名字.gamepassbook
     GamePassbookTests:      # 也一起改
           PRODUCT_BUNDLE_IDENTIFIER: com.你的名字.gamepassbook.tests
     GamePassbookUITests:    # 也一起改
           PRODUCT_BUNDLE_IDENTIFIER: com.你的名字.gamepassbook.uitests
   ```

   > **為什麼要把 Team ID 寫在 project.yml**：只在 Xcode 裡選團隊的話，下次執行 `xcodegen generate` 會被清掉。Team ID 不是秘密，可以放心 commit。

2. 重新產生 Xcode 專案。在 Mac 上執行 `xcodegen generate`；在 Windows 上執行：

   ```powershell
   ./scripts/remote-build.sh generate
   ```

3. 在 Mac 上打開 Xcode →「Settings → Accounts」→ 左下角「+」→「Apple Account」，登入你的開發者帳號。
4. 打開 `GamePassbook.xcodeproj` → 左邊點專案 → TARGETS 選「GamePassbook」→「Signing & Capabilities」：
   - 勾選 **Automatically manage signing**。
   - Team 應該已經是你的團隊（因為步驟 1 寫在 project.yml 裡）。
   - 應該看得到 **Sign in with Apple** 和 **App Attest** 兩個 capability（來自 `GamePassbook.entitlements`）。
   - 如果有紅字錯誤，按「Try Again」，Xcode 會自動到 Apple 註冊 App ID 和這兩個 capability。
5. 接上你的 iPhone，選它當執行目標，按 ⌘R 執行一次。這一步會讓 App ID 出現在 Apple 開發者網站，第 5 節建立 key 時要用到。

**確認方式**：
- App 能裝到實機上執行。
- https://developer.apple.com/account/resources/identifiers/list 看得到你的 Bundle ID，點進去「Sign in with Apple」和「App Attest」都有勾選。

---

## 4. Firebase 專案和 iOS App

> **專案已經附有設定檔**：`Configs/GoogleService-Info.plist` 連到作者的 Firebase 專案，直接執行就是正式模式。只有要換成自己的 Firebase 專案時才需要做這一節。
>
> **這個檔案為什麼可以公開**：裡面是專案的識別資料，不是密碼，任何人都能從上架的 App 裡取出來。真正的保護是 `firestore.rules`（每個人只能讀寫自己的資料）和 App Check（擋下不是從 App 來的 Gemini 請求）。要注意的是，別人也能用它在你的專案註冊帳號，並用掉免費額度；Spark 方案不會收費，用完當天額度就會暫停服務。

1. 到 https://console.firebase.google.com ，按「建立專案」（Create a project）：
   - 專案名稱：例如 `gamepassbook`。下方顯示的 **專案 ID**（例如 `gamepassbook-1a2b3`）要記下來，第 10 節會用到。
   - Google Analytics：**關閉**（App 沒有用到，隱私權政策也寫了不收集分析資料）。
   - 方案保持 **Spark（免費）**，不需要綁信用卡。
2. 在專案首頁按 iOS 圖示（「新增應用程式」→ iOS+）：
   - **Apple 軟體包 ID**：第 3 節設定的 Bundle ID，要一字不差。
   - App 暱稱：`遊戲存摺`（自己看的）。
   - App Store ID：先留空。
   - 按「註冊應用程式」。
3. 下載 **`GoogleService-Info.plist`**，先不要放進專案。下一節開啟 Google 登入後要重新下載一次，因為開了 Google 登入的檔案裡才會有 `REVERSED_CLIENT_ID`。
4. 精靈後面的「新增 Firebase SDK」、「新增初始化程式碼」都已經寫好了，一直按「下一步」到結束。

> **檔案位置**：這個檔案要放在 `Configs/GoogleService-Info.plist`，**不要**拖進 Xcode。
> 編譯時，建置腳本「Copy GoogleService-Info.plist」會自動把它複製進 App。這樣 `project.pbxproj` 不會因為這個檔案改變，刪掉這個檔案也能直接編譯（變成示範模式）。
> 檔案名稱要完全一樣：瀏覽器重複下載時常會變成 `GoogleService-Info (1).plist`，要改回來。

---

## 5. 登入：Apple、Google 和 Email

### 5.1 開啟 Apple 登入

1. Firebase 主控台 → 左邊「建構（Build）→ Authentication」→「開始使用」→「登入方式（Sign-in method）」→「新增供應商」→ **Apple** → 開啟「啟用」。
2. 只有 iOS App 時，「服務 ID」可以留空。
3. **建議填寫「OAuth 程式碼流程設定」**：刪除帳號時，App 會撤銷使用者對 Apple 的授權（審查指南 5.1.1(v) 要求），而撤銷需要這組設定。
   1. 到 https://developer.apple.com/account/resources/authkeys/list → 「+」。
   2. Key Name 隨便取（例如 `GamePassbook SIWA`），勾選 **Sign in with Apple** →「Configure」→ Primary App ID 選你的 App →「Save」→「Continue」→「Register」。
   3. **下載 `.p8` 檔（只能下載一次，要好好保存，不要放進專案）**，並記下 **Key ID**。
   4. 回到 Firebase 的 Apple 設定，填入：
      - Apple 團隊 ID（Team ID）
      - 金鑰 ID（Key ID）
      - 私密金鑰：用記事本打開 `.p8`，整個內容貼上。
4. 按「儲存」。
5. 在 `Configs/Secrets.xcconfig` 加上 `APPLE_SIGN_IN_ENABLED = YES`。預設是 `NO`，正式模式不會顯示 Apple 登入按鈕。

> **不確定的地方**：Firebase 文件沒有寫清楚，只有 iOS App 時撤銷是否一定要這組設定。沒填的話，刪除帳號還是會成功，只是 Xcode 主控台會出現 `Revoking Apple token failed`，使用者需要自己到 iPhone 設定停用 Apple 登入。建議照上面填好。

### 5.2 開啟 Google 登入

1. 同一個「登入方式」頁面 →「新增供應商」→ **Google** → 開啟「啟用」。
2. 「專案的公開名稱」填 `遊戲存摺`，「專案支援電子郵件」選你的信箱 → 儲存。
3. 回到「專案設定（齒輪）→ 一般 → 你的應用程式」，**重新下載 `GoogleService-Info.plist`**，放到 `Configs/GoogleService-Info.plist`。
4. 用文字編輯器打開這個 plist，找到 `REVERSED_CLIENT_ID`，複製它下一行 `<string>` 裡的值，例如 `com.googleusercontent.apps.1234567890-abcdefg`。
5. 填進 `Configs/Secrets.xcconfig`（會蓋過 `Base.xcconfig` 裡作者專案的值）：

   ```
   GOOGLE_REVERSED_CLIENT_ID = com.googleusercontent.apps.1234567890-abcdefg
   ```

   這個值會透過 `project.yml` 變成 Info.plist 的 URL scheme（`CFBundleURLTypes`）。Google 登入完成後，就是靠這個 scheme 回到 App。

### 5.3 開啟 Email 登入

同一個「登入方式」頁面 →「新增供應商」→ **電子郵件/密碼** → 開啟第一個「啟用」→ 儲存。「電子郵件連結」保持關閉，App 沒有用到。

### 5.4 讓 GitHub Actions 實測登入和同步（選用）

`.github/workflows/tests.yml` 的 **Live Firebase** 會在雲端 Mac 上登入正式的 Firebase、新增一款遊戲、直接向 Firestore 確認資料存在，再清掉手機資料並從雲端還原。它需要一個**測試專用**帳號：

1. Firebase 主控台 → Authentication →「使用者」→「新增使用者」，填測試用的信箱和密碼。不要用你平常的密碼。
2. GitHub 專案 → Settings → Secrets and variables → Actions →「New repository secret」，新增 `FIREBASE_TEST_EMAIL` 和 `FIREBASE_TEST_PASSWORD`。

沒有設定時，這個測試會略過。

### 確認方式

1. 重新編譯並執行。「設定」最下方的「目前模式」應該顯示 **正式模式**。
2. 「設定」→「登入以備份資料」→「使用 Apple 登入」：
   - 建議用實機測。在模擬器測的話，要先在模擬器的「設定」App 登入 Apple 帳號。
   - 登入後，「設定」上方會顯示你的帳號，暱稱是「玩家」加 4 位數字。
3. 登出後再用 Google 和 Email 各登入一次。
4. Firebase 主控台 → Authentication →「使用者」應該看得到這些帳號。

---

## 6. Firestore 資料庫、安全規則和索引

### 6.1 建立資料庫

1. Firebase 主控台 →「建構 → Firestore Database」→「建立資料庫」。
2. 版本選 **Standard**，位置選 **`asia-east1`（台灣）**。位置建立後不能改。
3. 安全規則選「**以正式版模式啟動**」（先全部拒絕，下一步部署我們寫好的規則）。

### 6.2 部署安全規則和索引

專案裡已經寫好：
- `firestore.rules`：誰能讀寫哪些資料。
- `firestore.indexes.json`：排行榜要用的 3 個複合索引。

規則的測試在 `firestore-tests/`，部署前可以先跑一次。

> **Windows 注意**：這台電腦的 Node 22.11 在含中文的路徑（例如 `iOS期末專題`）下載入套件會直接當掉，錯誤代碼是 `0xC0000005`，有時顯示成 `-1073741819`。所以下面的指令先用腳本把檔案複製到暫存資料夾的英文路徑再執行。如果你的專案路徑只有英文，或更新 Node 後問題消失，也可以直接在專案資料夾執行。

在 Windows 的 PowerShell 執行：

1. 先跑規則測試。這一步會把檔案複製到 `%TEMP%\gp-backend` 並安裝 Firebase CLI；最後顯示「後端測試全部通過」才繼續。需要 Java 25 以上。

   ```powershell
   pwsh scripts/test-backend.ps1 -RulesOnly
   ```

2. 進入暫存資料夾：

   ```powershell
   cd $env:TEMP\gp-backend\firestore-tests
   ```

3. 登入 Firebase。會打開瀏覽器，用你建立 Firebase 專案的 Google 帳號登入：

   ```powershell
   npx firebase login
   ```

4. 部署規則和索引，把 `你的專案ID` 換成第 4 節記下的專案 ID：

   ```powershell
   npx firebase deploy --only firestore --config ..\firebase.json --project 你的專案ID
   ```

**沒辦法用指令時的替代做法**：
- **規則**：Firebase 主控台 → Firestore →「規則」分頁，把 `firestore.rules` 整個內容貼上 →「發布」。
- **索引**：照 `firestore.indexes.json` 的內容，在「索引」分頁手動建立 3 個複合索引。集合都是 `users`，欄位是 `showAmounts` 遞增，再加上下面其中一個欄位遞減：
  - `stats.totalSpent`
  - `stats.totalValue`
  - `stats.totalSaved`

### 確認方式

1. 主控台 Firestore →「索引」分頁，3 個索引的狀態從「建立中」變成「已啟用」，要等幾分鐘。
2. 在 App 登入後新增一款遊戲。「設定」會顯示「收藏庫已備份到雲端」。
3. 主控台的「資料」分頁會出現 `users/{你的uid}/library/...`。
4. 「排行榜」分頁看得到自己。用另一個帳號（例如另一台手機或模擬器）登入，兩個人應該會出現在同一個排行榜。

---

## 7. AI 功能：Firebase AI Logic（Gemini）

### 7.1 Apple 裝置端模型（不需要設定）

App 會優先使用 Apple Intelligence 的裝置端模型，免費、不需要帳號和網路。需要：
- iPhone 15 Pro 以上，iOS 26 以上。
- 在 iPhone「設定 → Apple Intelligence 與 Siri」開啟 Apple Intelligence，並等模型下載完成。

**在模擬器使用**：模擬器會借用 Mac 的模型，所以 Mac 要開啟 Apple Intelligence，而且 **macOS 的版本不能比模擬器的 iOS 舊**。例如 iOS 27 的模擬器要搭配 macOS 27；搭配 macOS 26 時模型會執行失敗，App 會自動改用備援。

**確認方式**：App 的「設定」最下方，「AI 功能」顯示「Apple Intelligence（裝置端）」，而且用過一次 AI 功能後仍然是這個值。如果變成「示範規則」或「Gemini」，代表裝置端模型執行失敗。

只用支援的裝置展示的話，可以跳過 7.2。

### 7.2 Gemini（給其他裝置使用）


1. Firebase 主控台 → 左邊「**AI Logic**」（在「建構」或「AI」分類下）→「開始使用」。
2. 選 **Gemini Developer API**（可以用 Spark 免費方案）。**不要**選 Vertex AI Gemini API，那個需要 Blaze 付費方案。
3. 照畫面按「啟用 API」。Firebase 會自動建立 Gemini 的 API key 並由 Firebase 管理，**不需要**把 key 放進 App 或任何檔案。

> **關於模型名稱**：App 使用的模型寫在 `GamePassbook/Services/Live/FirebaseAIService.swift` 的 `modelName`（目前是 `gemini-3.1-flash-lite`）。Google 會定期淘汰舊模型。如果 AI 功能出現「模型不存在」的錯誤，到 https://firebase.google.com/docs/ai-logic/models 找目前支援的 Flash 或 Flash-Lite 模型，改掉這一行。
>
> **免費方案的隱私**：依 Google 條款，免費方案送出的內容可能被用來改善 Google 的產品。`docs/PRIVACY.md` 已經寫進這一點。

**確認方式**：
- **一句話新增**：「收藏庫」→「＋」→「用一句話新增」→ 輸入「昨天特賣 90 塊買了 Hades」→「解析」，應該會列出 Hades 和 90 元。要測試 Gemini，請用不支援或沒開啟 Apple Intelligence 的裝置，「設定」的「AI 功能」會顯示 Gemini。
- **消費分析**：「統計」→「AI 消費分析」，文字應該一段一段跑出來（串流），而且不會出現「示範模式」的說明。

如果出現 App Check 相關錯誤，先完成下一節。

---

## 8. App Check

App Check 確認呼叫 Firebase 的確實是你的 App，避免 Gemini 額度被別人盜用。程式已經設定好：
- 模擬器和 Debug 版：使用 **Debug provider**。
- 實機的 Release 版：使用 **App Attest**。

程式碼在 `GamePassbook/App/AppCheckSetup.swift`。

### 8.1 註冊 App Attest

1. Firebase 主控台 →「建構 → App Check」→「應用程式」分頁 → 點你的 iOS App。
2. 展開 **App Attest** → 填入 Team ID（第 2 節）→ 儲存。

### 8.2 登記 Debug token（模擬器和用 Xcode 直接執行時需要）

1. 在 **Mac 上用 Xcode** 執行 App（模擬器或接線的實機都可以）。
2. 在 Xcode 下方的主控台搜尋 `App Check debug token`，會看到類似這一行：

   ```
   [AppCheckCore][I-GAC004001] App Check debug token: '12345678-ABCD-...'
   ```

3. 複製引號裡的 token。
4. Firebase 主控台 → App Check →「應用程式」→ 你的 App 右邊的「⋮」→「管理偵錯權杖」→「新增偵錯權杖」→ 貼上 → 儲存。

> **注意**：
> - 每個模擬器、每次重新安裝 App 都會產生新的 token，換裝置時要再登記一次。
> - Debug token 等於通行證，不要貼在公開的地方。
> - GitHub 的雲端測試用另一組 debug token，存在 Secrets 的 `FIREBASE_APP_CHECK_DEBUG_TOKEN`。用 `firebase appcheck:debugtokens:create --no-save-local` 建立，沒有設定時 Live Gemini 測試會略過。

### 8.3 開啟強制執行（Enforcement）

1. 先用 App 操作一陣子。App Check →「API」分頁會看到 **Firebase AI Logic** 和 **Cloud Firestore** 的請求統計。
2. 確認「已驗證的要求」佔大多數後，對 **Firebase AI Logic** 按「強制執行」。
3. Cloud Firestore 也可以強制執行。但開啟後，沒有登記 debug token 的模擬器會讀不到資料，建議等上架前再開。

**確認方式**：
- 開啟強制執行後，在已登記 debug token 的模擬器上，AI 功能正常。
- 把 App 刪掉重裝、還沒登記新 token 時，AI 會顯示錯誤。這代表 App Check 有在保護。

### 8.4 上架前：App Attest 改成 production

`project.yml` 裡的 entitlement 目前是 `development`。送審前改成：

```yaml
entitlements:
  properties:
    com.apple.developer.devicecheck.appattest-environment: production
```

改完要執行 `xcodegen generate`（Windows 上是 `./scripts/remote-build.sh generate`）。

---

## 9. Steam Web API key

**條件**：
- **Steam 帳號不能是「受限帳號」**：要在 Steam 商店累積消費至少 5 美元（或等值金額）。
- **帳號要開啟 Steam Guard 行動驗證器**：用手機的 Steam App 設定。

申請步驟：

1. 用瀏覽器登入 https://steamcommunity.com/dev/apikey 。
2. **網域名稱**：隨便填一個你擁有或會用到的網域，例如之後的 Worker 網址 `gamepassbook-worker.你的子網域.workers.dev`。這個欄位只是登記用途，不會被檢查。
3. 勾選同意 **Steam Web API 使用條款** →「註冊」。
4. 畫面會顯示 32 個字元的 key，複製起來，第 10 節會用到。

> **安全**：
> - 這個 key 等同你的 Steam 帳號權限，**只能放在 Cloudflare Worker 的 secret 裡**，不能放進 App、xcconfig 或 git。
> - Steam 規定每個 key 每天最多呼叫 10 萬次。
> - 不小心外洩時，回到同一頁按「撤銷我的 Steam Web API 金鑰」，再重新申請。

**確認方式**：在瀏覽器打開下面的網址（換成你的 key 和自己的 SteamID64），會看到 JSON 格式的遊戲清單：

```
https://api.steampowered.com/IPlayerService/GetOwnedGames/v1/?key=你的key&steamid=你的SteamID64&include_appinfo=1
```

---

## 10. Cloudflare Worker

Worker 的程式在 `worker/`。它驗證使用者的 Firebase 登入，再用你的 Steam key 呼叫 Steam，結果快取 1 小時。

### 10.1 建立帳號

1. 到 https://dash.cloudflare.com/sign-up 註冊，免費方案就夠用。
2. 左邊「**Workers 和 Pages**」→ 第一次進入時會要你設定 **workers.dev 子網域**，例如 `yourname`。之後 Worker 的網址會是 `https://gamepassbook-worker.yourname.workers.dev`。

### 10.2 安裝並測試 Worker

Windows 上同樣要先複製到英文路徑。這一步會安裝 wrangler（Cloudflare 的命令列工具），並跑型別檢查和 39 個測試：

```powershell
pwsh scripts/test-backend.ps1 -WorkerOnly
```

```powershell
cd $env:TEMP\gp-backend\worker
```

```powershell
npx wrangler login
```

最後一個指令會打開瀏覽器，按「Allow」授權 wrangler 使用你的 Cloudflare 帳號。

### 10.3 建立 KV（快取）

```powershell
npx wrangler kv namespace create CACHE
```

輸出會包含一段：

```toml
[[kv_namespaces]]
binding = "CACHE"
id = "0123456789abcdef0123456789abcdef"
```

1. 把這個 `id` 貼到**專案裡**的 `worker/wrangler.toml`，取代 `REPLACE_WITH_YOUR_KV_NAMESPACE_ID`。要改的是專案裡的檔案，不是暫存資料夾裡的；KV 的 id 不是秘密，可以 commit。
2. 重新複製一次到暫存資料夾：

   ```powershell
   pwsh scripts/test-backend.ps1 -WorkerOnly
   ```

   ```powershell
   cd $env:TEMP\gp-backend\worker
   ```

### 10.4 部署並設定 secret

1. 部署：

   ```powershell
   npx wrangler deploy
   ```

   最後會印出網址 `https://gamepassbook-worker.你的子網域.workers.dev`，記下來。

2. 設定 Steam key。執行後會要你貼上第 9 節的 key：

   ```powershell
   npx wrangler secret put STEAM_API_KEY
   ```

3. 設定 Firebase 專案 ID。執行後貼上第 4 節記下的專案 ID（不是專案名稱）：

   ```powershell
   npx wrangler secret put FIREBASE_PROJECT_ID
   ```

secret 設定完會立即生效，不用重新部署。

### 10.5 把 Worker 網址填進 App

在 `Configs/Secrets.xcconfig` 填入（注意 `/$()/` 的寫法）：

```
WORKER_BASE_URL = https:/$()/gamepassbook-worker.你的子網域.workers.dev
```

### 確認方式

1. 用 PowerShell 打 Worker（沒帶登入憑證）：

   ```powershell
   curl.exe -i "https://gamepassbook-worker.你的子網域.workers.dev/playtime?steamid=76561198000000000"
   ```

   - 回傳 `401` 和 `{"error":"unauthorized"}`：Worker 和 secret 都設定好了。
   - 回傳 `500` 和 `{"error":"not_configured"}`：secret 還沒設好，回到 10.4。
2. 重新編譯 App，登入後到「設定」→「Steam 帳號」，輸入你的 SteamID64 或個人檔案網址 →「連結」，應該會顯示「已連結！更新了 N 款遊戲的遊玩時數」。
   - 如果顯示「Steam 遊戲資料沒有公開」，照畫面的步驟把 Steam 的「遊戲詳細資料」設成公開。
3. Cloudflare 主控台 → Workers 和 Pages → `gamepassbook-worker` →「記錄（Logs）」看得到請求和錯誤。

> **免費方案的限制**：
> - KV 每天最多寫入 1000 次（UTC 00:00 重設），大約等於每天 1000 次「沒有快取」的查詢。
> - 超過上限時，Worker 仍然會回傳 Steam 的結果，只是不再快取，每次都直接查 Steam。
> - 使用者變多時，可以升級 Workers Paid（每月 5 美元），或把快取改成 Cloudflare 的 Cache API。

---

## 11. 用 GitHub Pages 放隱私權政策

App Store 要求一定要有隱私權政策網址，App 裡也要能打開。

1. 打開 `docs/PRIVACY.md`：
   - 把【開發者名稱】、【聯絡信箱】、【生效日期】換成真實資料。
   - 刪掉最上面「給開發者的提醒」那一段。
2. 到 https://github.com/new 建立一個 **Public** 的新 repository，例如 `gamepassbook-privacy`。
   - 免費帳號的 GitHub Pages 只能用公開 repo，所以另外開一個，App 的原始碼 repo 可以維持私人。
3. 在新 repo 按「Add file → Create new file」，檔名打 `index.md`，把改好的 `PRIVACY.md` 內容整個貼上 →「Commit changes」。
4. repo 的「Settings → Pages」→ Source 選「**Deploy from a branch**」→ Branch 選 `main`、`/ (root)` →「Save」。
5. 等 1～2 分鐘，頁面上方會出現網址 `https://你的帳號.github.io/gamepassbook-privacy/`。
6. 填進 `Configs/Secrets.xcconfig`：

   ```
   PRIVACY_POLICY_URL = https:/$()/你的帳號.github.io/gamepassbook-privacy/
   ```

**確認方式**：
- 瀏覽器打得開那個網址。
- 重新編譯 App 後，「設定 → 關於」會出現「隱私權政策」，點下去會打開那個網頁。

這個網址也可以當作 App Store Connect 的「支援網址」（Support URL），只要頁面上有聯絡信箱就好。

---

## 12. App Store Connect 和送審

### 12.1 建立 App

1. https://appstoreconnect.apple.com →「App」→ 左上「+」→「新增 App」。
2. 填寫：
   - **平台**：iOS
   - **名稱**：`遊戲存摺`（全 App Store 不能重複；被用走的話可以改成 `遊戲存摺 - 記錄遊戲花費` 之類的）
   - **主要語言**：繁體中文
   - **套裝組 ID（Bundle ID）**：選第 3 節註冊的那個
   - **SKU**：自己看的代號，例如 `gamepassbook`
   - **使用者存取權限**：完整存取權限
3. 「App 資訊」頁：
   - 類別：「工具程式」或「財務」
   - 隱私權政策網址：第 11 節的網址
   - **年齡分級**：問卷全部選「無」，排行榜有使用者自訂暱稱，「使用者產生內容」選「是」。
4. 名稱、副標題、截圖、描述裡**都不能出現 Steam 的商標或 logo**（`docs/ARCHITECTURE.md` 第 8 節）。
   - 描述可以寫「支援從 Steam 商店搜尋遊戲」這類說明性的文字。
   - 建議在描述最後加一句：「本 App 與 Valve Corporation 無關。」

### 12.2 App 隱私權問卷建議答案

「App 隱私權」→「開始使用」。依照 App 實際的行為：
- **追蹤**：沒有。App 沒有廣告，也沒有分析工具。
- **只存在手機上的資料**（訪客模式）不算「收集」。

| 資料類型 | 是否收集 | 與使用者身分連結 | 用於追蹤 | 用途 |
|---|---|---|---|---|
| 聯絡資訊 → 電子郵件地址 | 是（Apple、Google 登入） | 是 | 否 | App 功能 |
| 識別碼 → 使用者 ID | 是（Firebase uid、Steam ID） | 是 | 否 | App 功能 |
| 購買項目 → 購買記錄 | 是（使用者自己輸入的遊戲購買紀錄） | 是 | 否 | App 功能 |
| 使用者內容 → 客戶支援 | 是（申訴和檢舉） | 是 | 否 | App 功能 |
| 使用者內容 → 其他使用者內容 | 是（暱稱、備註、群組名稱、送給 AI 的句子） | 是 | 否 | App 功能 |
| 其他資料 → 其他資料類型 | 是（Steam 遊玩時數） | 是 | 否 | App 功能 |
| 位置、聯絡人、健康、財務資訊、瀏覽記錄、搜尋記錄、診斷、廣告資料 | 否 | — | — | — |

> 「財務資訊」指的是信用卡、銀行帳戶這類資料，App 沒有收集。使用者輸入的遊戲價格屬於上面的「購買記錄」。

### 12.3 審查備註範例

「App 審查資訊」→「備註」可以參考這段。審查人員看英文，可以兩種都附上：

```
感謝審查。

1. 不需要帳號即可使用：首次開啟後在登入畫面點「先以訪客身分使用」，所有記帳、統計、AI 功能都能使用，資料只存在裝置上。
2. 登入：支援 Sign in with Apple 與 Google，登入後可備份資料並參加排行榜。新帳號暱稱預設為「玩家」加 4 位數字，不會公開真實姓名。
3. 刪除帳號：設定 → 刪除帳號，重新驗證後立即刪除帳號與所有雲端資料，並撤銷 Sign in with Apple 授權。
4. 使用者產生內容（指南 1.2）：排行榜上長按任一玩家暱稱 →「檢舉暱稱」。我們會在 24 小時內處理檢舉。
5. Steam 遊玩時數（選用）：設定 → Steam 帳號，可輸入任何公開的 Steam 個人檔案網址，例如 https://steamcommunity.com/id/你的自訂網址。不設定不影響其他功能。
6. AI 功能：收藏庫 →「＋」→「用一句話新增」，輸入「昨天特賣 90 塊買了 Hades」；統計 →「AI 消費分析」。
7. 本 App 與 Valve Corporation 無關，只使用 Steam 公開的商店資料和 Steam Web API。

Thank you for reviewing.
1. No account required: tap "Continue as Guest" on the sign-in screen. All tracking, stats and AI features work, and data stays on the device.
2. Sign in with Apple and Google are supported for backup and leaderboards. New accounts get a generated nickname, never the user's real name.
3. Account deletion: Settings → Delete Account. After re-authentication the account and all cloud data are deleted, and the Sign in with Apple token is revoked.
4. User-generated content (Guideline 1.2): long-press any nickname on the leaderboard → "Report Nickname". Reports are handled within 24 hours.
5. Steam playtime (optional): Settings → Steam Account, then enter any public Steam profile URL.
6. AI: Library → "+" → "Add with One Sentence"; Stats → "AI Spending Analysis".
7. This app is not affiliated with Valve Corporation.
```

> 第 4 點寫了 24 小時內處理，送審後要記得定期到 Firebase 主控台 → Firestore → `reports` 集合查看檢舉，處理完把 `status` 改成 `resolved`。

### 12.4 送審前檢查清單

- [ ] `project.yml` 的 App Attest 改成 `production`（第 8.4 節）。
- [ ] 在支援 Apple Intelligence 的實機上測過兩個 AI 功能（第 7.1 節）。
- [ ] App Check 對 Firebase AI Logic 開啟強制執行（第 8.3 節）。
- [ ] `Configs/Secrets.xcconfig` 三個網址（`WORKER_BASE_URL`、`PRIVACY_POLICY_URL`、`GOOGLE_REVERSED_CLIENT_ID`）都填了。
- [ ] 「設定」顯示「正式模式」，用 Apple 和 Google 各登入一次，也測過刪除帳號。
- [ ] 關掉網路（飛航模式）打開 App，不會閃退，會顯示錯誤提示。
- [ ] 截圖：至少準備 6.9 吋 iPhone 的截圖。可以參考 `scripts/remote-build.sh ui` 產生在 `.screenshots/` 的畫面，但截圖裡不能有 Steam logo。
- [ ] Xcode →「Product → Archive」→「Distribute App」→「App Store Connect」上傳，然後在 App Store Connect 選這個 build 送審。

---

## 13. 常見錯誤

| 症狀 | 原因 | 解決方式 |
|---|---|---|
| 放了 plist，「目前模式」還是示範模式 | 檔案位置或檔名不對 | 確認路徑是 `Configs/GoogleService-Info.plist`（不是 `GoogleService-Info (1).plist`），然後重新編譯。編譯紀錄裡應該看到 `Copied GoogleService-Info.plist (live mode)` |
| 編譯錯誤：網址只剩 `https:` | xcconfig 把 `//` 後面當成註解 | 網址寫成 `https:/$()/...` |
| 按 Google 登入就閃退，或主控台出現 `missing support for the following URL schemes` | 沒填 `GOOGLE_REVERSED_CLIENT_ID`，或填的值和 plist 不一致 | 照第 5.2 節重新複製 `REVERSED_CLIENT_ID` |
| Google 登入出現錯誤「無法登入」 | plist 是開 Google 登入**之前**下載的，裡面沒有 `CLIENT_ID` | 重新下載 plist（第 5.2 節第 3 步） |
| Apple 登入出現錯誤 1000 或沒反應 | 沒選開發團隊、沒有 Sign in with Apple capability，或模擬器沒登入 Apple 帳號 | 檢查第 3 節第 4 步；改用實機測試 |
| Apple 登入顯示 `invalid-credential` 或 audience 錯誤 | Firebase 裡的 Bundle ID 和 Xcode 的不一致 | Firebase 專案設定的 Apple 軟體包 ID 要和 `project.yml` 一樣 |
| 同步失敗，Xcode 主控台出現 `Missing or insufficient permissions` | 規則還沒部署，或資料庫還是預設的全部拒絕 | 做第 6.2 節 |
| 排行榜錯誤，主控台出現 `The query requires an index` | 索引沒部署或還在建立中 | 做第 6.2 節，或等索引狀態變成「已啟用」 |
| AI 出現 `App Check` 或 `403` 錯誤 | 開了強制執行，但這台裝置的 debug token 沒登記 | 做第 8.2 節 |
| AI 出現模型不存在（`404` / `not found`） | Gemini 模型被淘汰或改名 | 改 `FirebaseAIService.modelName`（第 7 節） |
| 「AI 功能」原本是 Apple Intelligence，用過後變成「示範規則」或「Gemini」 | 裝置端模型執行失敗，最常見的原因是模擬器的 iOS 比 Mac 的 macOS 新 | 更新 macOS，或改用實機（第 7.1 節），再重新啟動 App |
| AI 出現 `429` 或額度用完 | Gemini 免費額度的每分鐘或每天上限 | 等一下再試；要更多額度需要升級 Blaze |
| Steam 連結顯示「Steam 遊戲資料沒有公開」 | Steam 隱私設定 | Steam →「編輯個人檔案」→「隱私設定」→ 個人檔案和遊戲詳細資料都設成公開，等幾分鐘 |
| Steam 同步一直失敗，Worker 記錄顯示 `401` | `FIREBASE_PROJECT_ID` 填錯（例如填成專案名稱） | 重新執行 `npx wrangler secret put FIREBASE_PROJECT_ID`，填專案 ID |
| Worker 記錄顯示 `Steam API error 403` | Steam key 錯誤或被撤銷 | 重新申請 key，再 `npx wrangler secret put STEAM_API_KEY` |
| `wrangler deploy` 出現 `KV namespace ... is not valid` | `wrangler.toml` 的 id 還是 `REPLACE_WITH_...` | 做第 10.3 節 |
| Windows 執行 `npm`、`npx` 時直接結束，代碼 `-1073741819` 或 `0xC0000005` | Node 在含中文的路徑載入套件會當掉 | 用 `scripts/test-backend.ps1` 複製到英文路徑再執行（第 6.2、10.2 節），或試著更新到最新的 Node LTS |
| `npm` 出現 `EBADENGINE` 警告 | Node 版本比套件要求的舊 | 只是警告，測試通過就沒問題；要消除就更新 Node |
| 拿掉 plist 後還是正式模式 | 舊的 build 還在 | 重新編譯一次；建置腳本會刪掉 App 裡的舊檔案 |

---

## 14. 附錄：設定檔放在哪裡

| 檔案 | 內容 | 會進 git 嗎 |
|---|---|---|
| `Configs/GoogleService-Info.plist` | Firebase 設定 | 會（可以公開，原因見第 4 節） |
| `Configs/Secrets.xcconfig` | `WORKER_BASE_URL`、`GOOGLE_REVERSED_CLIENT_ID`、`PRIVACY_POLICY_URL`、`APPLE_SIGN_IN_ENABLED` | 不會 |
| `Configs/Secrets.example.xcconfig` | 上面那個檔案的空白範本 | 會 |
| `project.yml` | Bundle ID、Team ID、App Attest 環境 | 會 |
| `worker/wrangler.toml` | Worker 名稱、KV id | 會（沒有秘密） |
| Cloudflare 的 secret | `STEAM_API_KEY`、`FIREBASE_PROJECT_ID` | 不在任何檔案裡 |
| `worker/.dev.vars` | 只有本機執行 `wrangler dev` 時用的 secret | 不會 |
| Apple 的 `.p8` 金鑰 | Sign in with Apple 撤銷用 | **絕對不要放進專案** |

完整的 `Configs/Secrets.xcconfig` 範例：

```
WORKER_BASE_URL = https:/$()/gamepassbook-worker.yourname.workers.dev
GOOGLE_REVERSED_CLIENT_ID = com.googleusercontent.apps.1234567890-abcdefg
PRIVACY_POLICY_URL = https:/$()/yourname.github.io/gamepassbook-privacy/
```

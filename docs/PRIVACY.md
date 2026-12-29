# 遊戲存摺 隱私權政策（草稿）

> **給開發者的提醒（發布前刪除這段）**
> - 把【開發者名稱】、【聯絡信箱】、【生效日期】換成真實資料。
> - 這份草稿依照目前的程式碼撰寫。之後新增功能（例如 Widget、推播通知、分析工具），要同步更新這份政策和 App Store Connect 的 App Privacy 問卷。
> - 這不是法律意見。正式上架前，建議再對照 Apple 的 App Store 審查指南 5.1 和個人資料保護法自行確認。

**生效日期：【生效日期】**

「遊戲存摺」（以下簡稱「本 App」）由【開發者名稱】（以下簡稱「我們」）開發。本政策說明本 App 會收集哪些資料、怎麼使用、存在哪裡，以及你可以怎麼刪除。

## 一、不登入也能使用

不登入（訪客模式）時，你輸入的遊戲、價格、日期和備註都只存在你的手機上，不會上傳到我們的伺服器。

## 二、我們收集的資料

| 資料 | 什麼時候收集 | 用途 | 存在哪裡 |
|---|---|---|---|
| 登入帳號資訊：帳號代碼（uid）、電子郵件；用 Apple 登入時可能是 Apple 的轉寄信箱。用 Email 登入的密碼由 Firebase 保管，我們看不到 | 用 Apple、Google 或 Email 登入時 | 識別你的帳號、讓你在不同裝置還原資料 | Google Firebase Authentication |
| 收藏庫：遊戲名稱、原價、購買價格、購買日期、遊玩時數、類型、備註 | 登入後，新增或修改遊戲時 | 備份和跨裝置同步 | Google Cloud Firestore，只有你自己能讀取 |
| 排行榜資料：暱稱、收藏統計（款數、總時數；開啟「公開金額」時另含總花費、收藏總價值、省下金額） | 登入後自動上傳 | 顯示在排行榜上 | Google Cloud Firestore，**所有登入的使用者都看得到** |
| Steam ID 和最後同步時間 | 你在設定頁連結 Steam 帳號時 | 取得 Steam 上的遊玩時數；確保一個 Steam 帳號只能連結一個 App 帳號 | Google Cloud Firestore，所有登入的使用者都看得到 |
| 好友群組：群組名稱、建立者和成員的帳號代碼 | 建立或加入群組時 | 顯示好友排行 | Google Cloud Firestore，只有群組成員看得到 |
| 申訴和檢舉內容：你寫的文字、相關的帳號代碼或 Steam ID | 你送出申訴或檢舉時 | 處理爭議和不當暱稱 | Google Cloud Firestore，只有我們看得到 |
| 遊戲資料：Steam 商店上的公開資訊（名稱、封面、原價、類型） | 搜尋並新增遊戲時 | 讓其他使用者新增同一款遊戲時不用重查 | Google Cloud Firestore，所有人共用，會記錄第一個寫入的帳號代碼 |

新帳號的暱稱預設是「玩家」加上 4 位隨機數字，不會使用你在 Apple 或 Google 上的姓名，你可以在設定頁修改。

我們**不會**收集：位置、通訊錄、照片、廣告識別碼（IDFA）、瀏覽紀錄。本 App 沒有廣告，也沒有安裝任何分析或追蹤工具，不會在其他公司的 App 或網站上追蹤你。

## 三、交給第三方處理的資料

本 App 的部分功能需要把資料傳給下列服務。它們各自依照自己的隱私權政策處理資料：

- **Google Firebase**（登入、雲端資料庫、App Check、AI 功能）：資料存放在 Google 的伺服器上。App Check 會向 Apple 確認請求確實來自本 App，用來防止 API 被盜用。
- **Google Gemini（透過 Firebase AI Logic）**：
  - 在支援並開啟 Apple Intelligence 的裝置上，AI 功能由 Apple 的模型直接在手機上執行，內容**不會**送到 Google 或我們的伺服器。
  - 只有裝置端模型不能使用時，才會改用 Gemini。使用前，畫面下方會說明目前由誰處理；「設定 → AI 功能」也看得到。以下說明只適用於使用 Gemini 的情況。
  - 使用「用一句話新增」時，你輸入的句子會送給 Gemini 解析。
  - 使用「AI 消費分析」時，只會送出統計摘要（總額、類型比例、每月花費、每小時成本前幾名），不會送出完整的收藏清單。
  - 依照 Google 的服務條款，免費方案送出的內容可能被 Google 用來改善產品，也可能經過人工審閱。所以**請不要在這兩個功能裡輸入個人資料**。
- **Valve（Steam）**：
  - 搜尋遊戲和顯示封面時，你的手機會直接連到 Steam 商店。這時 Valve 會看到你的 IP 位址和搜尋的關鍵字。
  - 同步遊玩時數時，我們的伺服器會用你的 Steam ID 向 Steam 查詢公開的遊戲清單和時數。
- **Cloudflare**（我們的 Steam 查詢伺服器）：
  - 同步遊玩時數時，你的 Steam ID 和登入憑證會送到我們架在 Cloudflare Workers 上的伺服器。伺服器只用登入憑證確認你是本 App 的使用者，不會另外保存。
  - 查詢結果會暫存 1 小時，避免重複查詢。
  - Cloudflare 會依照它的政策短期保留請求紀錄。

我們不會販售你的資料，也不會把資料提供給上述以外的第三方。

## 四、資料保存多久

- **手機上的資料**：保存到你刪除遊戲、刪除 App，或在 App 裡刪除帳號為止。
- **雲端資料**：保存到你刪除帳號為止。
- **Steam 查詢結果**：在 Cloudflare 暫存 1 小時。
- **申訴和檢舉**：保存到處理完成後，最多一年。

## 五、刪除帳號和資料

在 App 的「設定 → 刪除帳號」可以刪除帳號。重新驗證身分後，我們會立即刪除：

- 登入帳號（用 Apple 登入的帳號，會一併撤銷對 Apple 的授權）
- 雲端收藏庫和排行榜資料
- Steam ID 連結（之後可以重新連結到其他帳號）
- 你在所有好友群組的成員資格
- 這支手機上的收藏庫

以下資料不會隨帳號刪除：

- **你建立的群組**：群組名稱會保留給其他成員使用。
- **共用的遊戲資料**：這些是 Steam 商店上的公開資訊，會繼續提供給其他使用者。
- **已送出的申訴和檢舉**：依第四點的期限保存。

這些資料裡可能留有你已經刪除的帳號代碼，但這個代碼已經無法再對應到任何人。如果你想一併刪除，請來信聯絡我們。

只停用 Apple 登入（iPhone「設定 → Apple 帳號 → 登入與安全性 → 使用 Apple 登入」）不會刪除本 App 的資料，請在 App 裡刪除帳號。

## 六、你的權利

你可以隨時：

- **查看和修改資料**：在 App 裡查看和修改收藏庫和暱稱。
- **隱藏金額**：在設定頁關閉「公開金額」，排行榜上就不會顯示你的金額。
- **解除 Steam 連結**：在設定頁解除連結 Steam 帳號。
- **其他要求**：要查詢、複製或刪除資料，請來信聯絡我們，我們會在 30 天內回覆。

## 七、兒童

本 App 不是專為 13 歲以下兒童設計，我們也不會刻意收集兒童的個人資料。如果你發現兒童在未經家長同意的情況下提供了資料，請聯絡我們刪除。

## 八、政策變更

政策內容有重大變更時，我們會更新本頁面的生效日期，並在 App 更新說明中告知。

## 九、聯絡我們

【開發者名稱】
電子郵件：【聯絡信箱】

本 App 和 Valve Corporation 沒有關聯，也沒有得到 Valve 的認可。Steam 是 Valve Corporation 的商標。

---

# GamePassbook Privacy Policy (Draft)

**Effective date: [Effective date]**

GamePassbook ("the App") is developed by [Developer name] ("we"). This policy explains what data the App collects, how it is used and stored, and how you can delete it.

## 1. You can use the App without signing in

In guest mode, the games, prices, dates and notes you enter are stored only on your device and are never uploaded to our servers.

## 2. Data we collect

| Data | When | Purpose | Where it is stored |
|---|---|---|---|
| Account info: user ID (uid) and email address (may be an Apple private relay address). For email sign-in, Firebase stores your password and we cannot see it | When you sign in with Apple, Google or email | Identify your account and restore data on other devices | Google Firebase Authentication |
| Library: game name, original price, price paid, purchase date, playtime, genres, notes | After signing in, whenever you add or edit a game | Backup and sync | Google Cloud Firestore, readable only by you |
| Leaderboard data: nickname and library stats (game count and total hours; with "Share Amounts" on, also total spent, collection value and amount saved) | Uploaded automatically after signing in | Shown on leaderboards | Google Cloud Firestore, **visible to every signed-in user** |
| Steam ID and last sync time | When you link a Steam account in Settings | Fetch your Steam playtime; ensure each Steam account is linked to one App account | Google Cloud Firestore, visible to every signed-in user |
| Friend groups: group name, user IDs of the owner and members | When you create or join a group | Friend leaderboards | Google Cloud Firestore, visible only to group members |
| Appeals and reports: your message and the related user ID or Steam ID | When you send an appeal or report | Resolve disputes and inappropriate nicknames | Google Cloud Firestore, visible only to us |
| Game data: public Steam store information (name, cover, price, genres) | When you search for and add a game | Shared so other users don't have to look it up again | Google Cloud Firestore, shared by everyone, with the user ID of the first writer |

New accounts get a default nickname such as "Player 4821" and never use the name on your Apple or Google account. You can change it in Settings.

We do **not** collect location, contacts, photos, the advertising identifier (IDFA), or browsing history. The App has no ads and no analytics or tracking SDKs, and it does not track you across other companies' apps or websites.

## 3. Data processed by third parties

Some features send data to the following services, each of which handles it under its own privacy policy:

- **Google Firebase** (sign-in, cloud database, App Check, AI features): data is stored on Google servers. App Check checks with Apple that requests really come from the App, to prevent API abuse.
- **Google Gemini (via Firebase AI Logic)**:
  - On devices with Apple Intelligence turned on, AI features run on your iPhone with Apple's model, and nothing is sent to Google or to us.
  - Gemini is used only when the on-device model is not available. The note at the bottom of each AI screen, and Settings → AI, show which one is in use. The points below apply only when Gemini is used.
  - "Add with one sentence" sends the sentence you type to Gemini.
  - "AI spending analysis" sends only a statistical summary (totals, genre shares, monthly spending, top cost-per-hour games), never your full library.
  - Under Google's terms, content sent through the free tier may be used to improve Google products and may be reviewed by humans. **Please do not enter personal information in these features.**
- **Valve (Steam)**:
  - When you search for games or view covers, your device connects directly to the Steam store, so Valve sees your IP address and search terms.
  - When syncing playtime, our server uses your Steam ID to request your public game list and playtime from Steam.
- **Cloudflare** (our Steam lookup server):
  - Playtime sync sends your Steam ID and sign-in token to our server on Cloudflare Workers. The token is used only to check that you are a user of the App, and it is not stored.
  - Results are cached for 1 hour to avoid repeated lookups.
  - Cloudflare keeps short-term request logs under its own policy.

We do not sell your data or share it with anyone other than the services above.

## 4. Retention

- **On your device**: until you delete the game, the App, or your account.
- **In the cloud**: until you delete your account.
- **Steam lookup results**: cached on Cloudflare for 1 hour.
- **Appeals and reports**: kept until resolved, for at most one year.

## 5. Deleting your account and data

Go to Settings → Delete Account. After you verify your identity, we immediately delete:

- Your sign-in account (for Sign in with Apple, we also revoke the App's access to your Apple account)
- Your cloud library and leaderboard data
- Your Steam ID link (the Steam account can then be linked again)
- Your membership in every friend group
- The library on this device

The following are not deleted with your account:

- **Groups you created**: the group name stays for the other members.
- **Shared game data**: this is public Steam store information that stays available to other users.
- **Appeals and reports you sent**: kept for the period in section 4.

These may still contain the user ID of your deleted account, which no longer links to anyone. Email us if you want them removed too.

Turning off Sign in with Apple in iOS Settings does not delete your data in the App; please delete your account in the App.

## 6. Your rights

At any time you can:

- **View and edit your data**: view and edit your library and nickname in the App.
- **Hide amounts**: turn off "Share Amounts" in Settings to hide your amounts on leaderboards.
- **Unlink Steam**: unlink your Steam account in Settings.
- **Other requests**: email us to access, export or delete your data. We reply within 30 days.

## 7. Children

The App is not directed at children under 13, and we do not knowingly collect their personal information. If you believe a child has given us data without parental consent, contact us and we will delete it.

## 8. Changes

If this policy changes materially, we will update the effective date on this page and mention it in the App's release notes.

## 9. Contact

[Developer name]
Email: [Contact email]

The App is not affiliated with or endorsed by Valve Corporation. Steam is a trademark of Valve Corporation.

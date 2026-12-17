# BrewBell · 產品需求與驗收草案

**2026-12-18 · 需求討論中**

本文記錄預期行為與待確認的建議。尚未實作、安裝或註冊背景服務。英文版接在中文版之後。

## 繁體中文

### 1. 使用情境與範圍

使用者在 Mac 上透過 Homebrew 管理不常開啟的 App、命令列工具與函式庫。即使目標程式一直關閉，BrewBell 也會檢查更新，在需要選擇時顯示視窗，使用者按下「更新」才透過 Homebrew 安裝。Tendedero 與 XnView MP 是兩個驗收案例。清單從本機 Homebrew 動態取得，後續新安裝的項目會自動納入。

- **第一版涵蓋**所有已安裝的 Formula、Cask、相依套件、CLI 與既有第三方 Tap 的項目。顯示名稱及 Homebrew 可提供的目標版本。保留原有安裝來源、使用者設定及版本鎖定。
- **第一版範圍外**包括非 Homebrew 安裝的軟體、跨套件管理器升級、無人同意就安裝套件、擅自解除鎖定、刪除 Homebrew 管理範圍外的同名 App、代管密碼及自行架設推播伺服器。
- **圖示**採用[第二輪 D](BrewBell-concepts-02.png)的深綠底、像素啤酒杯與雙上箭頭。[獨立 PNG](BrewBell-D.png)與[設計紀錄](Icon-design.md)供後續製作使用。

### 2. 已確認的使用流程

| 情境 | 可觀察的行為 |
| --- | --- |
| 語言 | 跟隨 macOS 主要語言。中文使用繁體中文，英文及其他語言使用英文。沒有語言選單。 |
| 背景 | 在「系統設定」的背景活動清單可辨認 BrewBell。平時不顯示 Dock 或選單列圖示，不開檢查進度視窗。沒有更新時保持安靜。 |
| 開機與喚醒 | 開機進入使用者工作階段、從睡眠喚醒時都檢查。保存提醒時間，過期就補查，尚未到期就維持原訂時間。睡眠中不使用高效小睡，不要求系統喚醒。 |
| 手動開啟 | 點 App 圖示時立即顯示 Dock 圖示和「正在檢查更新」視窗，檢查全部項目，包含已延後的項目。有更新進入清單，確實沒有更新才顯示「沒有需要更新的 App／套件」及右下角「關閉」。 |
| 選擇更新 | 有符合提醒條件的更新時顯示 Dock 圖示並要求切到前景。每列有勾選框、名稱、最新可用版本。左下「全選」「全不選」，右下「取消」「更新」。 |
| 取消 | 取消或按選擇視窗紅色關閉鈕都關閉清單，再開提醒視窗。沒有選取任何項目時，建議「更新」反灰，使用者可按「取消」設定提醒。 |
| 提醒 | 使用下拉選單與右下角「確定」。按確定儲存選擇。按紅色關閉鈕一律套用 24 小時，即使下拉選單曾改成別的選項。退回背景，隱藏 Dock 圖示。 |
| 部分更新 | 未勾選且沒有被必要相依更新涵蓋的項目自動延後 24 小時。必要相依套件一併更新並顯示明細，無須第二次確認。 |
| 正在執行 | 使用者按「更新」後關閉選擇頁，顯示逐項進度。查核前景、背景程式及相關服務。每個需處理的目標詢問「稍後提醒」或「關閉 App」。詢問視窗位於 BrewBell 其他視窗之上，後出現的在最上層。 |
| 安全關閉 | 「稍後提醒」直接延後 24 小時，不再顯示時間選單。「關閉 App」請求正常退出。確認本次仍要更新的目標全數停止後才開始安裝，安裝前再檢查。若未儲存文件、使用者取消退出或程序重新啟動，就保持等待或延後，禁止強制終止。 |
| 更新進度 | 顯示每個目標與必要相依項目的實際狀態。所有本次更新目標經驗證成功前，右下角「確定」維持反灰。成功後按確定回背景。 |
| 更新失敗 | 保留成功結果，列出失敗原因。「確定」維持反灰。可按「重試失敗項目」或「稍後處理」。後者只將未完成項目延後 24 小時，避免反覆處理成功項目。 |

### 3. 提醒規則

| 選項 | 排程 |
| --- | --- |
| 一小時後提醒我 | 自確認時間起算一小時 |
| **今天晚上 (20:00) 提醒我** | Mac 當地時間當天 20:00。到達或超過 20:00 後保留完整文字並反灰。視窗若跨過 20:00 要立即重算。 |
| **24 小時後提醒我** | 預設。自確認起算 24 小時，跨過重開機與睡眠仍保留原截止時間。 |
| 下一版本更新時提醒我 | 記住目前整批的項目及候選版本。任何一項有後續版本，或有其他項目首次可更新，就重新顯示完整可更新清單。 |

**提醒觸發與清單內容分開判斷。** 同一批候選版本重複查到時維持安靜。單純移除一個項目、清單重新排序、檢查失敗都不構成新版本。手動開啟隨時可查看全部。建議只在使用者確認操作時重設提醒，檢查本身不延後原有時間。

| 操作 | 預期 |
| --- | --- |
| A 0.0.3、B 1.0.3、C 2.5 選「下一版本」後重開機，版本未變 | 背景查詢完成，保持安靜 |
| A 升到 0.0.4，B、C 也仍未更新 | 列 A、B、C |
| 另一個已安裝項目 D 首次可更新 | 列 A、B、C、D |
| 19:59 打開下拉選單，停留至 20:00 | 保留「今天晚上 (20:00) 提醒我」並反灰。若原本選了這項，建議回到 24 小時預設值，等使用者確認 |
| 先選「一小時後提醒我」再按提醒視窗的紅色關閉鈕 | 套用 24 小時，重開機不重算起點 |
| 08:00 設 24 小時提醒，翌日 07:50 喚醒 | 07:50 檢查但不提早提醒，當日 08:00 到期再評估 |
| 19:00 選今晚，20:00 睡眠，21:10 才喚醒 | 21:10 補查，有更新才提醒，沒有主動喚醒 |
| 只更新 A，B、C 都不是必要相依項目 | A 驗證成功後移出清單，B、C 在 24 小時後重查 |

### 4. 調查結果與建議，待確認

**檢查方式。** [Homebrew 的 Tap 文件](https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap)說明用戶端會在執行 `brew update` 時取得 Tap 異動。官方套件資料也可以透過 [Homebrew API](https://brew.sh/2023/02/16/homebrew-4.0.0/) 提供。沒有找到能訂閱全部已安裝項目的通用推播介面。[GitHub 儲存庫 Webhook](https://docs.github.com/en/webhooks/types-of-webhooks)通常需要管理權限，且一次提交不必然代表本機有適用更新。建議清醒期間每 6 小時檢查一次，登入、實際喚醒和手動啟動加查，提醒到期獨立處理。若同時觸發，合併成一次查詢。這個間隔是建議值。

**取得並判斷版本。** 以 [Homebrew CLI](https://docs.brew.sh/Manpage) 更新來源，搭配 [JSON 安裝清單](https://docs.brew.sh/Querying-Brew) 與 `brew outdated --json=v2 --greedy` 取得候選項目。遇到 HEAD 安裝再檢查上游提交。以安裝位置、套件種類、Tap 和完整套件名稱識別項目，避免同名混淆。以 Homebrew 的版本判斷為準，保留 build 與修訂版本。檢查階段的 `brew update` 可能更新 Homebrew 本身及執行必要遷移。套件升級使用選定的明確目標，不執行無參數的全量升級。

- [無固定版本的 Cask](https://docs.brew.sh/Cask-Cookbook) 可能要下載檔案比對，增加流量。顯示「最新版本號未提供」，有可靠內容指紋才用於下一版本提醒。遇到無可靠版本或指紋時，建議標明無法判斷，避免反覆彈窗或宣稱已是最新版。
- 套件被鎖定、停用、來源失聯或需要新授權時，保留狀態並解釋原因。CLI 失敗、離線及部分來源失敗不可宣稱「沒有更新」。建議背景採有上限的延遲重試，手動檢查顯示原因。
- 先預覽升級影響。必要相依項目依已確認規則加入明細。Homebrew 也可能升級反向相依套件或修復連結。若無法確定屬於必要異動，建議停止受影響項目並說明。若有人從 Terminal 同時修改安裝，先重查再執行。
- App 目錄已有多份同名程式時，以 Homebrew 管理路徑核對目標。歸屬不明就暫停該項。升級後核對安裝紀錄、實際 App 路徑與可取得的版本，避免把其他副本誤判為成功。保留其他來源的副本與使用者設定。

**macOS 行為。** 建議以原生 Swift、AppKit 與 [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) 評估背景工作與前景視窗，技術架構待驗證。使用者層級的背景服務會在[登入](https://developer.apple.com/documentation/servicemanagement/smappservice/register%28%29)後運行，系統授權由使用者控制。透過[喚醒事件](https://developer.apple.com/documentation/AppKit/NSWorkspace/didWakeNotification)和持久化提醒處理睡眠或關機錯過的時間。鎖定期間避免顯示視窗。macOS [保留前景焦點決定權](https://developer.apple.com/documentation/appkit/passing-control-from-one-app-to-another-with-cooperative-activation)，無法取得時建議顯示 Dock 圖示並請求注意。

**安全與資源。** [送出結束要求](https://developer.apple.com/documentation/appkit/nsrunningapplication/terminate%28%29)後，必須實際驗證退出。[一般結束通知](https://developer.apple.com/documentation/appkit/nsworkspace/didterminateapplicationnotification)可能漏掉背景 App。CLI 工作、服務或無法辨識的程序若不能安全關閉，就延後受影響的項目及依賴它的更新，讓無關項目繼續。保留服務原啟動設定，不強制停止工作。套件管理器共用安裝目錄及鎖，寫入操作需協調，獨立查詢可在限制資源下並行。使用真實進度，無可用百分比時顯示階段。預設資料留在本機，更新檢查會聯絡 Homebrew、現有 Tap 和必要的上游來源。無須自建伺服器，發佈方式、簽章、時程與預算待確認。

### 5. 建議的實作與驗收順序

1. 先用測試資料及唯讀查詢驗證 Formula、Cask、第三方 Tap、鎖定與特殊版本判定。新增套件不需修改 App。
2. 驗證英語、繁中、Dock 切換、手動與背景差異、兩個關閉鈕、三種時間提醒和下一版本的全部案例。
3. 在隔離環境驗證相依異動、正常關閉、拒絕退出、背景程式、服務、部分失敗、重試與升級後核對。
4. 驗證登入、喚醒、睡眠、時區變更、斷網、系統停用背景權限及同時操作 Homebrew。確認正式安裝後可在「系統設定」辨認背景程式，真實套件升級由使用者按下「更新」啟動。

**進入實作前**請確認建議的檢查頻率、無法安全結束程序時的延後策略及上述範圍。

---

## English

### 1. Purpose and scope

BrewBell helps Mac users maintain infrequently opened apps, command-line tools and libraries installed through Homebrew. Checks run while those programs are closed. The user chooses what to install before BrewBell requests a package upgrade. Tendedero and XnView MP are acceptance cases. New installations enter the list automatically through Homebrew inventory.

- **In scope** are all installed formulae, casks, dependencies, CLI tools and items from existing third-party taps. Show names and available target versions. Respect installation sources, settings and pins.
- **Outside the first release** are software installed outside Homebrew, cross-manager upgrades, unattended package installation without user confirmation, removing pins, deleting unrelated app copies, storing passwords and running a custom push server.
- **Artwork** uses [round two, option D](BrewBell-concepts-02.png), with a dark green tile, pixel-art mug and two upward chevrons. See the [standalone PNG](BrewBell-D.png) and [design record](Icon-design.md).

### 2. Confirmed user experience

| Situation | Observable behavior |
| --- | --- |
| Language | Follow the primary macOS language. Use Traditional Chinese for Chinese and English for all other languages. Provide no separate language setting. |
| Background | BrewBell is identifiable in System Settings under background activity. No persistent Dock or menu bar icon. No background checking window or routine up-to-date dialog. |
| Startup and wake | Check on login after startup and on wake. Persist deadlines, catch up on missed reminders and honor future deadlines. Do not request Power Nap or wake the Mac. |
| Manual launch | Opening the app icon shows a Dock icon and a checking window. Check everything, including deferred items. Show the update list or, on a successful empty check, “No apps or packages need updating” with Close at bottom right. |
| Selection | When an update qualifies for a reminder, display the Dock icon and request foreground activation. Include a checkbox, name and available version per item. Put Select All and Deselect All at bottom left, Cancel and Update at bottom right. |
| Cancel | Cancel and the red window close control both dismiss selection and open the reminder dialog. Proposed behavior when nothing is selected is to disable Update and keep Cancel available. |
| Reminder | Show a dropdown with OK at bottom right. OK saves the selection. Closing with the red button always uses 24 hours, even if another option was highlighted. Return to the background and hide the Dock icon. |
| Partial upgrades | Defer unchecked items for 24 hours unless a required dependency upgrade covers them. Include necessary dependencies automatically and disclose them in the details, with no second confirmation. |
| Running software | Update closes selection and opens per-item progress. Check foreground and background apps and related services. Show Remind Me Later and Quit App per affected target. Prompts stay above BrewBell’s own windows, newest on top. |
| Safe exit | Remind Me Later defers for 24 hours without another dropdown. Quit App requests normal termination. Confirm that all targets remaining in the batch have stopped before installation and recheck before applying the changes. Wait or defer if a document is unsaved, termination is cancelled or a process relaunches. Never force quit. |
| Progress | Display verified state for each target and required dependency. Keep OK at bottom right disabled until all targets in the active batch are verified successful. OK returns to the background. |
| Failure | Keep successful results and show failure reasons. Keep OK disabled. Offer Retry Failed Items and Handle Later. Handle Later defers only unfinished items for 24 hours. |

### 3. Reminder rules

| Option | Behavior |
| --- | --- |
| Remind me in 1 hour | One hour after confirmation |
| **Remind me tonight (20:00)** | 20:00 in the Mac’s local time zone. Keep the full label visible but disabled at or after 20:00. Re-evaluate it if the dialog stays open across that time. |
| **Remind me in 24 hours** | Default. Persist the original 24-hour deadline across sleep and restarts. |
| Remind me when a new version is available | Remember the candidates and their target versions as a group. A later version of any member or a newly upgradable item brings back the complete current list. |

**Evaluate the trigger and the visible list separately.** An unchanged candidate set, removing an item, reordering the list or failing to check does not count as a new release. A manual launch can always show everything. Proposed behavior is to change a reminder only on a confirmed action, leaving the deadline unchanged during routine checks.

| Test | Expected behavior |
| --- | --- |
| Defer A 0.0.3, B 1.0.3 and C 2.5 until a new version, then restart with no change | Run the check silently |
| A reaches 0.0.4 and B and C remain outdated | Show A, B and C |
| A separate installed item D becomes upgradable | Show A, B, C and D |
| Open the dropdown at 19:59 and keep it open until 20:00 | Keep “Remind me tonight (20:00)” visible and disabled. If it was selected, the proposed fallback is the 24-hour default pending confirmation |
| Select one hour and then close the reminder dialog with its red button | Apply 24 hours and preserve the start time across restarts |
| Set a 24-hour reminder at 08:00 and wake at 07:50 the next day | Check silently at 07:50 and evaluate the deadline at 08:00 |
| Choose tonight at 19:00, sleep through 20:00 and wake at 21:10 | Catch up at 21:10 and alert only if updates remain, without waking the Mac early |
| Upgrade only A when B and C are unrelated | Remove A upon verification and recheck B and C after 24 hours |

### 4. Research and proposals for review

**Scheduling.** [Homebrew’s tap documentation](https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap) describes client refreshes through `brew update`. Official metadata can also come from the [Homebrew API](https://brew.sh/2023/02/16/homebrew-4.0.0/). No general push subscription covering all installed packages was identified. [GitHub repository webhooks](https://docs.github.com/en/webhooks/types-of-webhooks) normally require administrative rights, and a commit does not imply an applicable upgrade. The proposed interval is six hours while awake, with additional checks at login, actual wake and manual launch. Reminders have their own deadlines. Coalesce simultaneous triggers into a single check.

**Inventory and versions.** Refresh sources through the [Homebrew CLI](https://docs.brew.sh/Manpage). Use the [JSON inventory](https://docs.brew.sh/Querying-Brew) and `brew outdated --json=v2 --greedy` to identify candidates. Check upstream revisions for HEAD installations. Use the installation prefix, package kind, tap and full package name to disambiguate entries. Preserve revisions and build numbers, and rely on Homebrew’s version decisions. Source refresh can update Homebrew itself and perform migrations. Only request upgrades for explicit targets.

- [Unversioned casks](https://docs.brew.sh/Cask-Cookbook) may require downloading a file for comparison. Label a missing version as “Version unavailable”. Use a reliable content fingerprint when possible. If neither is available, indicate that detection is inconclusive to avoid repeated prompts or a false all-clear.
- Surface pins, disabled packages, unavailable sources and authorization requirements. Offline checks, command failures and partial results must never produce a false all-clear. Use bounded retries for background failures and show reasons during manual checks.
- Preview the upgrade impact. Include required dependencies as agreed. Homebrew can also upgrade dependents or repair broken linkage. If the necessity of an extra change cannot be established, the proposed behavior is to hold the affected item and explain why. Recheck if another Homebrew operation changes the installation.
- Identify the Homebrew-managed app by path when duplicates exist. Pause on ambiguous ownership. Verify the receipt, path and available version after upgrading, preserving unrelated copies and user settings.

**macOS behavior.** Evaluate native Swift, AppKit and [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) for the UI and background work. Architecture remains open. User-level services run after [login](https://developer.apple.com/documentation/servicemanagement/smappservice/register%28%29) subject to approval. Combine persisted deadlines with [wake events](https://developer.apple.com/documentation/AppKit/NSWorkspace/didWakeNotification) to recover missed work. Avoid displaying over a locked screen. [macOS controls activation](https://developer.apple.com/documentation/appkit/passing-control-from-one-app-to-another-with-cooperative-activation). If focus is unavailable, show the Dock icon and request attention.

**Safety and resources.** Verify actual exit after [requesting normal termination](https://developer.apple.com/documentation/appkit/nsrunningapplication/terminate%28%29). [Ordinary termination notifications](https://developer.apple.com/documentation/appkit/nsworkspace/didterminateapplicationnotification) can omit background apps. Defer affected targets and their dependent upgrades when active CLI jobs, services or unidentified processes cannot be stopped safely. Let independent targets proceed. Preserve service startup settings. Coordinate writes that share the Homebrew prefix and locks. Bound concurrent independent reads. Show actual phases where percentages are unavailable. Keep state local, with checks contacting Homebrew, existing taps and necessary upstream sources. There is no need for a custom server. Distribution, signing, schedule and budget remain open.

### 5. Proposed implementation and verification order

1. Validate discovery with fixtures and read-only queries, including formulae, casks, third-party taps, pins, unusual versions and newly installed packages.
2. Verify localization, Dock transitions, manual and background behavior, both close controls, time-based reminders and the new-version test matrix.
3. In an isolated environment, test dependencies, graceful exit, refused exits, background apps, services, partial failure, retries and post-upgrade verification.
4. Test login, wake, sleep, time zone changes, connectivity failures, disabled background access and concurrent Homebrew use. Verify the installed app is identifiable in System Settings and only starts package upgrades after the user clicks Update.

**Before implementation**, confirm the proposed interval, deferral behavior for processes that cannot safely exit and the intended scope.

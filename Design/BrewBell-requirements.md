# BrewBell · 產品需求與驗收草案

**2026-12-18 · 需求討論中**

本文記錄預期行為與待確認的建議。尚未實作、安裝或註冊背景服務。英文版接在中文版之後。

## 繁體中文

### 1. 使用情境與範圍

使用者在 Mac 上透過 Homebrew 管理不常開啟的 App、命令列工具與函式庫。即使目標程式一直關閉，BrewBell 也會檢查使用者勾選監控的項目，在需要選擇時顯示視窗，使用者按下「更新」才透過 Homebrew 安裝。Tendedero 與 XnView MP 是兩個驗收案例。監控選擇頁從本機 Homebrew 動態取得完整安裝清單。只有監控中的項目可獨立觸發提醒。

- **第一版可選擇監控**所有已安裝的 Formula、Cask、相依套件、CLI 與既有第三方 Tap 的項目。顯示名稱及 Homebrew 可提供的目標版本。保留原有安裝來源、使用者設定及版本鎖定。
- **第一版範圍外**包括非 Homebrew 安裝的軟體、跨套件管理器升級、無人同意就安裝套件、擅自解除鎖定、刪除 Homebrew 管理範圍外的同名 App、代管密碼及自行架設推播伺服器。
- **圖示**採用[第二輪 D](BrewBell-concepts-02.png)的深綠底、像素啤酒杯與雙上箭頭。[獨立 PNG](BrewBell-D.png)與[設計紀錄](Icon-design.md)供後續製作使用。

### 2. 監控項目與啟動方式

**監控清單**決定哪些已安裝項目可以觸發檢查和提醒，跨啟動保存。**本次更新清單**只決定這一批要升級什麼。兩個視窗各自提供「全選」「全不選」。在更新清單取消勾選或延後，保留原監控設定。

| 入口 | 視窗與操作 | 確定後的行為 |
| --- | --- | --- |
| 安裝後第一次開啟 | 顯示 Dock 圖示，直接開「監控項目選擇」。從本機列出可監控的 Homebrew 項目。左下「全選」「全不選」，右下「確定」。即使選了零項也可按確定。 | 儲存清單後關閉視窗並隱藏 Dock 圖示。有勾選時才在背景檢查，只有符合提醒條件的更新會再叫出視窗。 |
| 已設定後手動點選 Launchpad 或 App 圖示 | 顯示 Dock 圖示和主視窗。左下「選擇程式要監控的項目」，右下「檢查更新」。即使 BrewBell 已在背景執行也使用相同入口。 | 開啟主視窗本身不發動更新查詢。兩個按鈕各自進入下列流程。 |
| 主視窗 → 選擇程式要監控的項目 | 開啟同一個「監控項目選擇」視窗，帶入已儲存的勾選，並更新本機安裝清單。 | 按「確定」後儲存新清單。有勾選時留在前景，立即顯示「正在檢查更新」並檢查新清單。 |
| 主視窗 → 檢查更新 | 有監控項目時，顯示「正在檢查更新」。手動檢查包含監控清單內已延後提醒的項目。 | 有更新就顯示本次可更新清單。成功查完且沒有更新，顯示「沒有需要更新的 App／套件」及右下角「確定」。 |
| 已設定後登入、喚醒或排程到期 | 有監控項目時在背景檢查。正常登入和喚醒不重跑首次設定。 | 只有符合提醒條件的更新才開前景視窗。沒有更新時不顯示結果視窗。 |

**空清單優先。** 「全不選」再按「確定」會儲存空清單，關閉視窗、隱藏 Dock 圖示，保留背景程式。此時所有入口都略過版本檢查、來源刷新、升級和更新提醒，包含登入、喚醒、排程、舊提醒到期和手動檢查。開啟選擇頁仍可列出本機安裝項目。主視窗建議顯示「尚未選擇監控項目」並將「檢查更新」反灰，讓使用者可從左下角重新選擇。沒有查詢就不顯示「沒有需要更新的 App／套件」。

**空清單的下次啟動。** 依目前描述，確認零項後本次維持停查。下次 BrewBell 程序重新啟動時再開監控選擇頁。程序仍在執行時的一般喚醒不算重新啟動。從 Launchpad 叫回已執行的程式仍進主視窗。這個例外只適用於空清單，已確認的非空清單不重複設定。

**新增項目，待確認。** 新安裝項目會出現在監控選擇頁。建議預設不勾選，待使用者納入監控才查詢版本。「全選」作用於當下清單，並不自動選取未來安裝的開發套件。

**清單完整性。** 先列出本機已安裝的全部項目，再以安裝紀錄標示類型及是否為相依套件。分組查詢若少列項目，保留完整清單中的紀錄。無法確認分組時標示「未分類」，不可默默消失。分類與排序不能改動使用者勾選。

**監控設定與關閉。** 建議首次未確認就關閉時不儲存、不查詢，下次啟動重新顯示選擇頁。由主視窗編輯時按紅色關閉鈕，建議放棄未儲存的修改並返回主視窗。選擇頁可按 Cask、直接安裝的 Formula、相依套件分組，讓使用者在同一份清單中選擇。分組只影響顯示，不推定使用者已同意更新。

**介面收尾。** 前景更新驗證成功或確定無更新後，按「確定」即關閉工作視窗、隱藏 Dock 圖示並退回背景。跳過所有更新先走原本的提醒時間流程，確認或關閉提醒視窗後回背景。所有檢查、更新、錯誤及重試都在原生 GUI 內完成，BrewBell 不開啟 Terminal、iTerm 或嵌入式終端機。需要授權時使用系統提供的安全介面，無法處理則顯示原因並暫停該項，不代收密碼。

### 3. 更新與提醒視窗

| 情境 | 可觀察的行為 |
| --- | --- |
| 語言 | 跟隨 macOS 主要語言。中文使用繁體中文，英文及其他語言使用英文。沒有語言選單。 |
| 背景 | 在「系統設定」的背景活動清單可辨認 BrewBell。平時不顯示 Dock 或選單列圖示，不開檢查進度視窗。沒有更新時保持安靜。 |
| 開機與喚醒 | 遵守監控清單與既有提醒時間。過期就補查，尚未到期就維持原訂時間。睡眠中不使用高效小睡，不要求系統喚醒。 |
| 選擇更新 | 有符合提醒條件的更新時顯示 Dock 圖示並要求切到前景。每列有勾選框、名稱、最新可用版本。左下「全選」「全不選」，右下「取消」「更新」。 |
| 取消 | 取消或按選擇視窗紅色關閉鈕都關閉清單，再開提醒視窗。沒有選取任何項目時，建議「更新」反灰，使用者可按「取消」設定提醒。 |
| 提醒 | 使用下拉選單與右下角「確定」。按確定儲存選擇。按紅色關閉鈕一律套用 24 小時，即使下拉選單曾改成別的選項。退回背景，隱藏 Dock 圖示。 |
| 部分更新 | 本批未勾選且未連帶更新的監控項目自動延後 24 小時。已同意的必要相依套件隨本批更新並顯示明細。涉及未監控的開發套件時，是否需額外同意仍待確認。 |
| 正在執行 | 使用者按「更新」後關閉選擇頁，顯示逐項進度。查核前景、背景程式及相關服務。每個需處理的目標詢問「稍後提醒」或「關閉 App」。詢問視窗位於 BrewBell 其他視窗之上，後出現的在最上層。 |
| 安全關閉 | 「稍後提醒」直接延後 24 小時，不再顯示時間選單。「關閉 App」請求正常退出。確認本次仍要更新的目標全數停止後才開始安裝，安裝前再檢查。若未儲存文件、使用者取消退出或程序重新啟動，就保持等待或延後，禁止強制終止。 |
| 更新進度 | 顯示每個目標與必要相依項目的實際狀態。所有本次更新目標經驗證成功前，右下角「確定」維持反灰。成功後按確定回背景。 |
| 更新失敗 | 保留成功結果，列出失敗原因。「確定」維持反灰。可按「重試失敗項目」或「稍後處理」。後者只將未完成項目延後 24 小時，避免反覆處理成功項目。 |

### 4. 提醒規則

| 選項 | 排程 |
| --- | --- |
| 一小時後提醒我 | 自確認時間起算一小時 |
| **今天晚上 (20:00) 提醒我** | Mac 當地時間當天 20:00。到達或超過 20:00 後保留完整文字並反灰。視窗若跨過 20:00 要立即重算。 |
| **24 小時後提醒我** | 預設。自確認起算 24 小時，跨過重開機與睡眠仍保留原截止時間。 |
| 下一版本更新時提醒我 | 記住目前整批監控項目及候選版本。任何一項有後續版本，或有其他已監控項目首次可更新，就重新列出目前所有已監控且可更新的項目。 |

**提醒觸發與清單內容分開判斷。** 同一批候選版本重複查到時維持安靜。單純移除一個項目、清單重新排序、檢查失敗都不構成新版本。取消監控後不再為該項目彈出舊提醒。按「檢查更新」可查看全部已監控的更新。建議只在使用者確認操作時重設提醒，檢查本身不延後原有時間。

| 操作 | 預期 |
| --- | --- |
| 完整安裝清單有一項未被相依套件篩選列出 | 該項仍可以勾選，分類可由收據補足。變更分組或排序不遺失選取狀態 |
| 新安裝後第一次開啟，勾選 A、B 並確認 | 先出現監控選擇頁。確認後 Dock 圖示消失，從背景檢查 A、B，沒有更新就保持安靜 |
| 已有監控清單時從 Launchpad 開啟 | 顯示主視窗，不自行啟動檢查。按「檢查更新」才在前景檢查，按結果頁「確定」退回背景 |
| 從主視窗把 A、B 改為只監控 B 並確認 | 立即在前景檢查 B。A 以前的排程或尚未送達的查詢結果不能再觸發提醒 |
| 全不選並按確定，而舊提醒到期或電腦喚醒 | 背景程式保留。來源刷新、版本查詢、升級與更新彈窗的次數均為零 |
| 監控清單為空，結束程序後重新啟動 | 依目前解讀，重新開啟監控選擇頁，未確認非空清單前不執行版本檢查 |
| 監控 A、B、C，但未監控的 D 出現新版本 | D 不觸發「下一版本」提醒，也不以獨立更新項目出現在清單 |
| 更新視窗取消或按紅色關閉鈕，跳過全部 | 完成提醒選擇或關閉提醒視窗後回背景，Dock 圖示消失，原監控清單不變 |
| 任一已監控項目更新時失敗 | 不開啟終端機。顯示可讀的錯誤與重試選項，成功後才可按「確定」 |
| A 0.0.3、B 1.0.3、C 2.5 選「下一版本」後重開機，版本未變 | 背景查詢完成，保持安靜 |
| A 升到 0.0.4，B、C 也仍未更新 | 列 A、B、C |
| 另一個已監控項目 D 首次可更新 | 列 A、B、C、D |
| 19:59 打開下拉選單，停留至 20:00 | 保留「今天晚上 (20:00) 提醒我」並反灰。若原本選了這項，建議回到 24 小時預設值，等使用者確認 |
| 先選「一小時後提醒我」再按提醒視窗的紅色關閉鈕 | 套用 24 小時，重開機不重算起點 |
| 08:00 設 24 小時提醒，翌日 07:50 喚醒 | 07:50 檢查但不提早提醒，當日 08:00 到期再評估 |
| 19:00 選今晚，20:00 睡眠，21:10 才喚醒 | 21:10 補查，有更新才提醒，沒有主動喚醒 |
| 只更新 A，B、C 都不是必要相依項目 | A 驗證成功後移出清單，B、C 在 24 小時後重查 |

### 5. 調查結果與建議，待確認

**檢查方式。** [Homebrew 的 Tap 文件](https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap)說明用戶端會在執行 `brew update` 時取得 Tap 異動。官方套件資料也可以透過 [Homebrew API](https://brew.sh/2023/02/16/homebrew-4.0.0/) 提供。沒有找到能訂閱全部已安裝項目的通用推播介面。[GitHub 儲存庫 Webhook](https://docs.github.com/en/webhooks/types-of-webhooks)通常需要管理權限，且一次提交不必然代表本機有適用更新。監控清單非空時，建議清醒期間每 6 小時檢查一次，登入及實際喚醒加查，提醒到期獨立處理。從主視窗手動操作時，等使用者按下「檢查更新」或確認非空監控清單才查。若同時觸發，合併成一次查詢。這個間隔是建議值。

**取得並判斷版本。** 先讀取已儲存的監控設定。空清單直接結束，不呼叫 Homebrew。非空清單與本機安裝項目核對後，若已無有效目標，同樣停止，不把空參數傳給 Homebrew。非空時用 [Homebrew CLI](https://docs.brew.sh/Manpage) 刷新來源，搭配[安裝資訊](https://docs.brew.sh/Querying-Brew)與指定目標的 `brew outdated --json=v2` 判斷版本。只對已監控的 Cask 使用必要的 `--greedy` 檢查，只對已監控的 HEAD 安裝查上游提交。Homebrew 共用套件來源資料，刷新來源可能取得整個 Tap 的資訊。以安裝位置、套件種類、Tap 和完整套件名稱識別項目，避免同名混淆。以 Homebrew 的版本判斷為準，保留 build 與修訂版本。檢查階段的 `brew update` 可能更新 Homebrew 本身及執行必要遷移。套件升級使用選定的明確目標，不執行無參數的全量升級。

- [無固定版本的 Cask](https://docs.brew.sh/Cask-Cookbook) 可能要下載檔案比對，增加流量。顯示「最新版本號未提供」，有可靠內容指紋才用於下一版本提醒。遇到無可靠版本或指紋時，建議標明無法判斷，避免反覆彈窗或宣稱已是最新版。
- 套件被鎖定、停用、來源失聯或需要新授權時，保留狀態並解釋原因。CLI 失敗、離線及部分來源失敗不可宣稱「沒有更新」。建議背景採有上限的延遲重試，手動檢查顯示原因。
- 先預覽升級影響。必要相依項目依已確認規則加入明細。Homebrew 也可能升級反向相依套件或修復連結。若無法確定屬於必要異動，建議停止受影響項目並說明。若有人從 Terminal 同時修改安裝，先重查再執行。
- App 目錄已有多份同名程式時，以 Homebrew 管理路徑核對目標。歸屬不明就暫停該項。升級後核對安裝紀錄、實際 App 路徑與可取得的版本，避免把其他副本誤判為成功。保留其他來源的副本與使用者設定。

**macOS 行為。** 建議以原生 Swift、AppKit 與 [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) 評估背景工作與前景視窗，技術架構待驗證。使用者層級的背景服務會在[登入](https://developer.apple.com/documentation/servicemanagement/smappservice/register%28%29)後運行，系統授權由使用者控制。透過[喚醒事件](https://developer.apple.com/documentation/AppKit/NSWorkspace/didWakeNotification)和持久化提醒處理睡眠或關機錯過的時間。鎖定期間避免顯示視窗。macOS [保留前景焦點決定權](https://developer.apple.com/documentation/appkit/passing-control-from-one-app-to-another-with-cooperative-activation)，無法取得時建議顯示 Dock 圖示並請求注意。

**安全與資源。** [送出結束要求](https://developer.apple.com/documentation/appkit/nsrunningapplication/terminate%28%29)後，必須實際驗證退出。[一般結束通知](https://developer.apple.com/documentation/appkit/nsworkspace/didterminateapplicationnotification)可能漏掉背景 App。CLI 工作、服務或無法辨識的程序若不能安全關閉，就延後受影響的項目及依賴它的更新，讓無關項目繼續。保留服務原啟動設定，不強制停止工作。套件管理器共用安裝目錄及鎖，寫入操作需協調，獨立查詢可在限制資源下並行。使用真實進度，無可用百分比時顯示階段。預設資料留在本機，更新檢查會聯絡 Homebrew、現有 Tap 和必要的上游來源。無須自建伺服器，發佈方式、簽章、時程與預算待確認。

### 6. 建議的實作與驗收順序

1. 先用測試資料及唯讀查詢驗證 Formula、Cask、第三方 Tap、鎖定與特殊版本判定。新增套件不需修改 App。
2. 驗證英語與繁中、首次設定、空清單、重新啟動、手動入口、前景和背景檢查、Dock 圖示、兩個關閉鈕與全部提醒案例。測試全程不得開啟終端機視窗。
3. 在隔離環境驗證相依異動、正常關閉、拒絕退出、背景程式、服務、部分失敗、重試與升級後核對。
4. 驗證登入、喚醒、睡眠、時區變更、斷網、系統停用背景權限及同時操作 Homebrew。確認正式安裝後可在「系統設定」辨認背景程式，真實套件升級由使用者按下「更新」啟動。

**進入實作前**請確認建議的檢查頻率、無法安全結束程序時的延後策略及上述範圍。

---

## English

### 1. Purpose and scope

BrewBell helps Mac users maintain infrequently opened apps, command-line tools and libraries installed through Homebrew. Checks cover the user’s monitored items while those programs are closed. The user chooses what to install before BrewBell requests a package upgrade. Tendedero and XnView MP are acceptance cases. The picker reads the full local Homebrew inventory. Only monitored items can independently trigger reminders.

- **Available for monitoring** are all installed formulae, casks, dependencies, CLI tools and items from existing third-party taps. Show names and available target versions. Respect installation sources, settings and pins.
- **Outside the first release** are software installed outside Homebrew, cross-manager upgrades, unattended package installation without user confirmation, removing pins, deleting unrelated app copies, storing passwords and running a custom push server.
- **Artwork** uses [round two, option D](BrewBell-concepts-02.png), with a dark green tile, pixel-art mug and two upward chevrons. See the [standalone PNG](BrewBell-D.png) and [design record](Icon-design.md).

### 2. Monitoring and launch behavior

The **monitoring list** controls which installed items can trigger checks and reminders. It persists across launches. The **update selection** controls the current batch only. Each window has its own Select All and Deselect All controls. Deferring or deselecting an update preserves the monitoring choice.

| Entry point | Window and controls | Result |
| --- | --- | --- |
| First launch after installation | Show the Dock icon and open Select Items to Monitor directly. List installed Homebrew items locally. Put Select All and Deselect All at bottom left and OK at bottom right. OK remains available for an empty selection. | Save the selection, close the window and hide the Dock icon. With a nonempty selection, check in the background and open a window only for an eligible update. |
| Manual launch from Launchpad or the app icon after setup | Show the Dock icon and a home window. Place Select Items to Monitor at bottom left and Check for Updates at bottom right. Reopening a running background instance has the same effect. | Opening this window alone does not start an update check. The buttons lead to the two actions below. |
| Home → Select Items to Monitor | Open the same picker with saved selections and refresh the local inventory. | OK saves the selection. With a nonempty selection, stay in the foreground, show Checking for Updates and immediately check that selection. |
| Home → Check for Updates | For a nonempty selection, show Checking for Updates. Include monitored items even if their reminders were deferred. | Show available updates or, after a successful empty check, “No apps or packages need updating” with OK at bottom right. |
| Login, wake or scheduled event after setup | With a nonempty selection, check in the background. Ordinary login and wake do not repeat onboarding. | Only eligible updates bring up a foreground window. An empty result stays silent. |

**An empty selection takes precedence.** Deselect All followed by OK saves an empty list, dismisses the window, hides the Dock icon and keeps BrewBell running. Skip version checks, source refreshes, upgrades and reminders across all entry points, including login, wake, timers, old reminders and manual checks. The picker can still show local inventory. The proposed home window displays “No items selected for monitoring” and disables Check for Updates, leaving the picker accessible. Never claim that everything is up to date without running a check.

**Relaunch with an empty list.** Under the current interpretation, confirming an empty list suspends checks for this run. Reopen the picker at the next launch of the BrewBell process. Waking a still-running process does not count as a relaunch. Reopening the existing instance through Launchpad still leads to the home window. A valid nonempty list skips onboarding.

**New installations, pending confirmation.** Newly installed items appear in the picker. The recommendation is to leave them unchecked until explicitly monitored. Select All would cover only the current inventory, avoiding automatic enrollment of future development tools.

**Inventory completeness.** Start with the full local inventory. Use receipts to classify items by type and dependency status. Retain items omitted by a category filter. Use “Unclassified” if the group cannot be determined. Sorting and grouping must preserve selections.

**Saving and closing.** The proposed behavior for closing initial setup without confirmation is to leave it incomplete, run no check and reopen it on next launch. Closing an edit from the home window would discard unsaved changes and return home. A proposed grouping separates casks, requested formulae and dependencies. Grouping affects display only and grants no permission to upgrade.

**Returning to the background.** After verified success or a successful check with no updates, OK closes the task window, hides the Dock icon and returns to the background. Skipping all updates retains the reminder dialog. Confirming or closing that dialog returns to the background. All checks, updates, errors and retries use native windows. BrewBell never opens Terminal, iTerm or an embedded terminal. Use system authorization UI when available. If a prompt cannot be handled safely, explain why and hold the affected item without collecting passwords.

### 3. Update and reminder windows

| Situation | Observable behavior |
| --- | --- |
| Language | Follow the primary macOS language. Use Traditional Chinese for Chinese and English for all other languages. Provide no separate language setting. |
| Background | BrewBell is identifiable in System Settings under background activity. No persistent Dock or menu bar icon. No background checking window or routine up-to-date dialog. |
| Startup and wake | Honor the monitoring list and persisted deadlines. Catch up on missed reminders without moving future deadlines. Do not request Power Nap or wake the Mac. |
| Selection | When an update qualifies for a reminder, display the Dock icon and request foreground activation. Include a checkbox, name and available version per item. Put Select All and Deselect All at bottom left, Cancel and Update at bottom right. |
| Cancel | Cancel and the red window close control both dismiss selection and open the reminder dialog. Proposed behavior when nothing is selected is to disable Update and keep Cancel available. |
| Reminder | Show a dropdown with OK at bottom right. OK saves the selection. Closing with the red button always uses 24 hours, even if another option was highlighted. Return to the background and hide the Dock icon. |
| Partial upgrades | Defer monitored items left unchecked and unchanged for 24 hours. Include authorized required dependencies and show their details. Whether unmonitored development dependencies require additional approval is pending. |
| Running software | Update closes selection and opens per-item progress. Check foreground and background apps and related services. Show Remind Me Later and Quit App per affected target. Prompts stay above BrewBell’s own windows, newest on top. |
| Safe exit | Remind Me Later defers for 24 hours without another dropdown. Quit App requests normal termination. Confirm that all targets remaining in the batch have stopped before installation and recheck before applying the changes. Wait or defer if a document is unsaved, termination is cancelled or a process relaunches. Never force quit. |
| Progress | Display verified state for each target and required dependency. Keep OK at bottom right disabled until all targets in the active batch are verified successful. OK returns to the background. |
| Failure | Keep successful results and show failure reasons. Keep OK disabled. Offer Retry Failed Items and Handle Later. Handle Later defers only unfinished items for 24 hours. |

### 4. Reminder rules

| Option | Behavior |
| --- | --- |
| Remind me in 1 hour | One hour after confirmation |
| **Remind me tonight (20:00)** | 20:00 in the Mac’s local time zone. Keep the full label visible but disabled at or after 20:00. Re-evaluate it if the dialog stays open across that time. |
| **Remind me in 24 hours** | Default. Persist the original 24-hour deadline across sleep and restarts. |
| Remind me when a new version is available | Remember the monitored candidates and their target versions as a group. A later version of any member or a newly upgradable monitored item brings back the complete current list of monitored updates. |

**Evaluate the trigger and the visible list separately.** An unchanged candidate set, removing an item, reordering the list or failing to check does not count as a new release. Stop old reminders for items removed from monitoring. Check for Updates can show all monitored updates at any time. Proposed behavior is to change a reminder only on a confirmed action, leaving the deadline unchanged during routine checks.

| Test | Expected behavior |
| --- | --- |
| The dependency filter omits one installed item | Keep it selectable, using its receipt if available. Preserve selections across sorting or regrouping |
| On first launch, select A and B and confirm | Start with the picker. Hide the Dock icon on confirmation and check A and B in the background. Stay silent if current |
| Launch from Launchpad with a saved monitoring list | Show the home window and wait. Check for Updates starts a foreground check. OK on the results window returns to the background |
| From home, change A and B to B only and confirm | Check B immediately in the foreground. Old reminders or late results for A cannot trigger an alert |
| Confirm an empty selection, then wake the Mac or reach a previous deadline | Keep running in the background. Perform zero source refreshes, version queries or upgrades and display no update windows |
| Start a new process after confirming an empty list | Under the current interpretation, reopen the picker and skip version checks until a nonempty selection is confirmed |
| Monitor A, B and C while unmonitored D gets an update | D cannot trigger a new-version reminder or appear as an independent update |
| Cancel or close the update window and skip all items | After confirming or closing the reminder dialog, return to the background, hide the Dock icon and preserve the monitoring list |
| Any monitored upgrade fails | Do not open a terminal. Present a readable error and retry options. Enable OK only after success |
| Defer A 0.0.3, B 1.0.3 and C 2.5 until a new version, then restart with no change | Run the check silently |
| A reaches 0.0.4 and B and C remain outdated | Show A, B and C |
| A separate monitored item D becomes upgradable | Show A, B, C and D |
| Open the dropdown at 19:59 and keep it open until 20:00 | Keep “Remind me tonight (20:00)” visible and disabled. If it was selected, the proposed fallback is the 24-hour default pending confirmation |
| Select one hour and then close the reminder dialog with its red button | Apply 24 hours and preserve the start time across restarts |
| Set a 24-hour reminder at 08:00 and wake at 07:50 the next day | Check silently at 07:50 and evaluate the deadline at 08:00 |
| Choose tonight at 19:00, sleep through 20:00 and wake at 21:10 | Catch up at 21:10 and alert only if updates remain, without waking the Mac early |
| Upgrade only A when B and C are unrelated | Remove A upon verification and recheck B and C after 24 hours |

### 5. Research and proposals for review

**Scheduling.** [Homebrew’s tap documentation](https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap) describes client refreshes through `brew update`. Official metadata can also come from the [Homebrew API](https://brew.sh/2023/02/16/homebrew-4.0.0/). No general push subscription covering all installed packages was identified. [GitHub repository webhooks](https://docs.github.com/en/webhooks/types-of-webhooks) normally require administrative rights, and a commit does not imply an applicable upgrade. For a nonempty monitoring list, the proposed interval is six hours while awake, with additional checks on login and actual wake. The home window waits for Check for Updates or confirmation of a nonempty selection. Reminders have their own deadlines. Coalesce simultaneous triggers into a single check.

**Inventory and versions.** Read the saved monitoring selection first. If it is empty, skip Homebrew entirely. For a nonempty selection, reconcile it against local inventory and stop if no eligible targets remain. Never use an empty argument list for a version check. Otherwise use the [Homebrew CLI](https://docs.brew.sh/Manpage) to refresh sources, then [installation data](https://docs.brew.sh/Querying-Brew) and `brew outdated --json=v2` with explicit targets to evaluate versions. Limit `--greedy` checks to monitored casks and upstream HEAD checks to monitored HEAD installations. Refreshing shared metadata can retrieve information for an entire tap. Use the installation prefix, package kind, tap and full package name to disambiguate entries. Preserve revisions and build numbers, and rely on Homebrew’s version decisions. Source refresh can update Homebrew itself and perform migrations. Only request upgrades for explicit targets.

- [Unversioned casks](https://docs.brew.sh/Cask-Cookbook) may require downloading a file for comparison. Label a missing version as “Version unavailable”. Use a reliable content fingerprint when possible. If neither is available, indicate that detection is inconclusive to avoid repeated prompts or a false all-clear.
- Surface pins, disabled packages, unavailable sources and authorization requirements. Offline checks, command failures and partial results must never produce a false all-clear. Use bounded retries for background failures and show reasons during manual checks.
- Preview the upgrade impact. Include required dependencies as agreed. Homebrew can also upgrade dependents or repair broken linkage. If the necessity of an extra change cannot be established, the proposed behavior is to hold the affected item and explain why. Recheck if another Homebrew operation changes the installation.
- Identify the Homebrew-managed app by path when duplicates exist. Pause on ambiguous ownership. Verify the receipt, path and available version after upgrading, preserving unrelated copies and user settings.

**macOS behavior.** Evaluate native Swift, AppKit and [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) for the UI and background work. Architecture remains open. User-level services run after [login](https://developer.apple.com/documentation/servicemanagement/smappservice/register%28%29) subject to approval. Combine persisted deadlines with [wake events](https://developer.apple.com/documentation/AppKit/NSWorkspace/didWakeNotification) to recover missed work. Avoid displaying over a locked screen. [macOS controls activation](https://developer.apple.com/documentation/appkit/passing-control-from-one-app-to-another-with-cooperative-activation). If focus is unavailable, show the Dock icon and request attention.

**Safety and resources.** Verify actual exit after [requesting normal termination](https://developer.apple.com/documentation/appkit/nsrunningapplication/terminate%28%29). [Ordinary termination notifications](https://developer.apple.com/documentation/appkit/nsworkspace/didterminateapplicationnotification) can omit background apps. Defer affected targets and their dependent upgrades when active CLI jobs, services or unidentified processes cannot be stopped safely. Let independent targets proceed. Preserve service startup settings. Coordinate writes that share the Homebrew prefix and locks. Bound concurrent independent reads. Show actual phases where percentages are unavailable. Keep state local, with checks contacting Homebrew, existing taps and necessary upstream sources. There is no need for a custom server. Distribution, signing, schedule and budget remain open.

### 6. Proposed implementation and verification order

1. Validate discovery with fixtures and read-only queries, including formulae, casks, third-party taps, pins, unusual versions and newly installed packages.
2. Verify localization, first run, empty lists, relaunch, the home window, foreground and background checks, Dock transitions, both close controls and the reminder test matrix. No terminal window should appear in any flow.
3. In an isolated environment, test dependencies, graceful exit, refused exits, background apps, services, partial failure, retries and post-upgrade verification.
4. Test login, wake, sleep, time zone changes, connectivity failures, disabled background access and concurrent Homebrew use. Verify the installed app is identifiable in System Settings and only starts package upgrades after the user clicks Update.

**Before implementation**, confirm the proposed interval, deferral behavior for processes that cannot safely exit and the intended scope.

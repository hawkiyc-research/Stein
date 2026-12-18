# Stein

## 繁體中文

Stein 是 macOS 的 Homebrew 更新工具。它會在背景檢查你選擇監控的 App、命令列工具和函式庫。偵測到可用更新時，你可以看過版本與相依項目，再決定這次要安裝什麼。

### 安裝與第一次使用

1. 需要 macOS 14 以上與已安裝的 [Homebrew](https://brew.sh/)。Stein 優先使用 `/opt/homebrew`，其次為 `/usr/local`。每次只管理一個安裝位置。
2. 把 `Stein.app` 放到「應用程式」後開啟。Stein 會透過 [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) 檢查登入服務。若找不到登錄紀錄，手動開啟時會嘗試註冊，再向 macOS 確認結果。
3. 第一次開啟會顯示「監控項目選擇」。勾選項目後按「確定」，Stein 會將清單儲存在本機，回到主畫面供你確認權限。日後修改清單也會回到主畫面。第一次未確認就關閉，下次開啟會再問。
4. 若按「全不選」再確認，請閱讀「已暫停監控」說明。按「確定」或關閉視窗後，Stein 會在背景待命。直到再次勾選並儲存項目之前，Stein 會暫停更新檢查和新安裝項目詢問。
5. 再次開啟 Stein 可修改清單或手動檢查，手動檢查也包含已延後提醒的項目。系統語言為中文時使用繁體中文，其他語言使用英文。背景待命時不顯示 Dock 或選單列圖示。

### 桌面與視窗

Stein 在同一次前景操作中會沿用主視窗。切換桌面後，點選 Dock 中的 Stein 可回到原視窗。退回背景後，下次開啟會建立新的視窗。桌面切換也受 macOS 的「指揮中心」和 Dock 指定桌面設定影響。

關閉主視窗會讓 Stein 留在背景。若 macOS 在變更權限後要求重新啟動，請依系統提示操作。

### 確認 App 管理權限與背景執行

主畫面會分別顯示「App 管理權限」和「背景執行」。有監控項目且兩項均顯示綠燈時，才能按「檢查更新」。已允許的項目會保留說明並隱藏設定按鈕。

- **App 管理權限**讓 Stein 透過 Homebrew 更新你選取的 App。首次選好項目且尚未決定權限時，Stein 會向 macOS 請求授權。若沒有看到提示，按「開啟設定」，前往「隱私權與安全性 → App 管理」。若清單中沒有 Stein，請按「＋」加入「應用程式」裡的 Stein，再開啟開關。
- **背景執行**讓 Stein 在登入後定期檢查更新。若需要核准，按「開啟設定」前往「一般 → 登入項目」。手動停用後需由你重新允許。若無法確認註冊，可按「重試登錄」。若登入服務檔案不完整，請重新安裝完整的 `Stein.app`。
- 登入服務負責在登入時啟動 Stein，完成後就會結束。持續檢查更新的是 Stein 主程式。關閉主視窗後可在「活動監視器」搜尋 `Stein`，確認程式仍在執行。按 ⌘Q 會結束本次執行。
- 「登入項目」頁面分成[登入時打開的項目與 App 背景活動](https://support.apple.com/zh-tw/guide/mac-help/mtusr003/mac)。Stein 透過背景服務 `SteinLogin` 啟動。請查看背景活動區的開關，無需再按「＋」加入主程式，否則登入時可能會打開主視窗。

Stein 的視窗開著時，兩項狀態約每秒更新一次。切換到「系統設定」也能看到燈號變化。退回背景、隱藏或最小化視窗及睡眠時都停止輪詢。背景更新排程照常運作。按「檢查更新」「更新」或「重試失敗項目」時會再查一次。若權限不足或無法確認，按鈕會停用。恢復授權後請再按一次。

### 更新與提醒

- 有監控項目時，在登入、實際喚醒與清醒期間每 6 小時檢查。提醒到期時另行檢查，休眠期間不要求喚醒。來源查詢失敗時會提早重試一次，預設等待 15 分鐘。
- 每次檢查先詢問是否監控新安裝的項目。關閉這個詢問視窗等同「不監控」。只有監控中的項目能獨立觸發更新提醒。
- 在可用更新清單勾選至少一項才可按「更新」。取消或關閉清單可選擇 1 小時後、今天晚上 20:00、24 小時後或下一版本。晚上 20:00 起當日選項停用。關閉提醒視窗固定延後 24 小時。
- 選擇「下一版本」後，有監控項目出現新版本或首次有可用更新，會再次列出仍適用的整批更新。獨立設定的時間尚未到期時仍予保留。部分更新時，未勾選且未連帶完成的項目延後 24 小時。

### 相依套件與失敗處理

Stein 透過 [Homebrew CLI](https://docs.brew.sh/Manpage) 的 `brew update` 刷新來源，再用 `brew outdated` 查詢指定項目。刷新來源可能更新 Homebrew 本身及其共用資料。安裝前會預覽相依項目，並逐一對選定目標執行 `brew upgrade`。已監控的必要相依套件會顯示在明細，未監控的變更需要單次同意。拒絕會讓相關目標等到下一版本。

| 狀況 | Stein 的處理 |
| --- | --- |
| A 還在使用共用套件 F，使用者略過 A 或選擇稍後提醒 | 保護 F。需要變更 F 的 B 延後 24 小時，無關項目繼續。 |
| A 的關閉流程開始 90 秒後仍未結束 | 將 A 列為失敗，繼續保護 F。使用者自行處理儲存提示，Stein 不強制結束程式。 |
| A 已退出，Homebrew 下載 A 逾時 | 顯示 A 的錯誤，重新檢查安裝紀錄。若安全，繼續更新 B 和 F。網路逾時與重試由 Homebrew 控制。 |
| 仍有失敗項目 | 「確定」停用。可重試失敗項目，或按「稍後處理」延後 24 小時。 |

### 關閉與重開 App

- 更新前，請先儲存所有視窗的工作，確認資料庫連線、遠端工作及容器可以中斷。單一 App 的多個視窗可能一起關閉。Stein 不擷取文件內容、視窗標題、登入資訊或啟動參數。分頁、專案、連線與尚未儲存的內容能否復原，取決於 App 和 [macOS 的視窗設定](https://support.apple.com/zh-tw/102318)。
- 確認視窗會顯示主實例和輔助程式的數量。同一份 App 的多個主實例共用一次確認和 90 秒期限。若偵測到新主實例，Stein 會停止發出後續退出要求，延後受影響的更新 24 小時。已送出的要求仍由目標 App 處理。
- Stein 先等待主程式帶走子程序，再請已確認歸屬的輔助程式正常退出。辨識時會比對安裝位置、簽章和程序身分。若主程式已退出，仍有程序尚未結束，錯誤會列出剩餘程序的名稱和 PID。可用「活動監視器」查找。Stein 不會強制結束工作。
- 若在 Homebrew 管理路徑、執行中程式及 macOS 已登錄的 App 中發現相同 Bundle ID 的不同安裝，Stein 會列出路徑並停止該項更新。已失效的登錄和指向同一份 App 的符號連結不算重複。未登錄且未執行的副本可能無法偵測。
- 取得同意後，Stein 透過 [Docker Desktop 的停止指令](https://docs.docker.com/reference/cli/docker/desktop/stop/)要求正常退出，並在同一個 90 秒期限內核對程序。若仍在執行，先確認容器工作可以中斷，再從 Docker Desktop 正常退出。重開 Desktop 後，容器是否重新執行取決於其[重新啟動原則](https://docs.docker.com/engine/containers/start-containers-automatically/)。
- 整批更新結束後，Stein 只重開它要求退出、且已確認退出的 App，每份最多一次。原本沒開、使用者已重開或安裝程式已重開的 App 不會再啟動。更新成功時核對路徑、身分、簽章與開發者。失敗或延後時，還要確認原版本和簽章雜湊相同。無法驗證時顯示原因。重開失敗不會重新安裝已更新的項目。

### 需要 sudo 權限的項目

在完整封裝的 Stein 中，已知需要管理員授權的項目會顯示提示，仍可勾選。只有確認更新後，Homebrew 才能透過 [SUDO_ASKPASS](https://docs.brew.sh/Manpage#environment) 讓 sudo 開啟隨附的 SteinAskPass 視窗。請確認顯示的套件和預期的更新相符。密碼預設遮蔽，按住「按住顯示」可查看，放開即隱藏。背景檢查和相依預覽不要求密碼。

每個更新項目分開處理授權。等待輸入時，Stein 的進度頁會標出項目並顯示「等待管理員授權」。SteinAskPass 是獨立的 App，Dock 圖示的啤酒杯右下角有紫色的 `>_` 徽章。可點選該圖示，或在進度頁按「重新顯示授權視窗」找回原本的輸入框。SteinAskPass 在確認或取消後結束。關閉授權視窗或在 SteinAskPass 按 ⌘Q 等同取消。

**使用者取消授權時，Homebrew 可能已經開始移除舊版或安裝相依套件。** 取消會把該項延後 24 小時。Stein 等待 Homebrew 結束後重新查核安裝紀錄。取消不保證回復原狀，若有警告請檢查安裝。

密碼由獨立工具直接交給 sudo。Stein 主程式只接收授權工具的狀態。工具不把密碼寫到檔案、偏好設定、命令列、環境變數或日誌。送出後會清除傳送緩衝區並結束。輸入元件與作業系統可能保有短暫副本。

授權工具不存在、無法驗證或系統停用 sudo 時，Stein 保留手動更新指引。等 Stein 的更新完成後，請自行開啟「終端機」，確認可中斷相關工作，執行該項顯示的指令。以 fuse-t 為例，執行 `brew upgrade --cask fuse-t`，由 Homebrew 在需要的步驟要求授權。請勿在整條 brew 指令前加上 sudo。[Homebrew 權限說明](https://docs.brew.sh/FAQ#why-does-homebrew-say-sudo-is-bad)

完成後可從 Stein 主視窗重新「檢查更新」。

### 使用限制與資料

- App 管理狀態透過 macOS 的非公開 TCC 介面查詢。短暫的子程序只查詢自身狀態，不讀取 TCC 資料庫，不需要「完整取用磁碟」。若系統更新導致查詢失效，Stein 會顯示「無法確認」並停用上述操作。
- 監控清單和提醒儲存在 `~/Library/Application Support/Stein/monitoring.json`。查詢會連線到 Homebrew、已設定的 Tap 和必要的上游來源。沒有固定版本的 Cask 可能需要下載檔案比對，未提供可比較的版本時無法只靠該項判定「下一版本」。
- 進程辨識使用可讀取的執行檔路徑、App 識別碼和 Homebrew 安裝收據。由其他直譯器啟動的工作、外部程式動態載入的函式庫及部分受限制的服務可能無法辨識。更新期間請避免在其他地方同時操作 Homebrew。
- 預覽依照 Homebrew 的輸出格式解析，無法確認範圍時會停止該項。需要互動式終端機或額外權限的安裝可能失敗。Stein 不會解除版本鎖定。安裝腳本仍由各套件的發佈者提供。
- 本機封裝預設使用臨時簽章，未經 Apple 公證。是否允許登入服務由 macOS 決定。從系統設定停用服務可阻止下次登入啟動。可在前景用 ⌘Q 結束，升級期間會等工作完成後才允許結束。

### 從原始碼建置

使用具備 macOS SDK、Swift 5.9 以上和 `iconutil` 的 Xcode 開發工具。專案不需要第三方 Swift 套件。

```sh
swift build
swift test
bash Scripts/package.sh
```

產物位於 `dist/Stein.app`。建置腳本只封裝及驗證簽章。可透過 `STEIN_SIGN_IDENTITY` 指定簽署身分，以 `STEIN_BUILD_JOBS` 調整建置平行度。執行時以 `STEIN_WORKERS` 限制盤點與查詢的並行度，實際數量另受 CPU、可用記憶體及服務上限限制。共用 Homebrew 目錄的升級循序執行。

下列選用測試會讀取本機收據、查詢版本並使用預覽指令，可能連網和寫入 Homebrew 快取，不執行實際安裝。Debug 版的視窗預覽使用範例資料，不會註冊登入服務或儲存正式設定。

```sh
STEIN_LOCAL_CHECK=1 swift test
.build/debug/Stein --render-examples -AppleLanguages '(zh-Hant)' .build/Previews/zh-Hant
```

在已登入的 Mac 上，`STEIN_TEST_APP_SESSIONS=1 swift test --filter SessionTests` 會建立臨時測試 App，實際驗證多實例、內嵌與同目錄的輔助程式、拒絕退出、途中新增實例和單次重開。若已安裝 Docker Desktop，可用 `STEIN_TEST_LOCAL_DOCKER=1 swift test` 核對簽章、停止工具與執行中實例的分組，不會啟停 Docker。

只要核對授權工具的參數，可執行 `STEIN_LOCAL_CHECK=1 swift test --filter AuthorizationTests`。測試透過本機 `brew ruby` 檢查環境變數，停用 sudo，不會開啟密碼視窗或升級套件。

可加上 `STEIN_TEST_SESSION_ROUNDS=40` 重複驗證同一個測試 App 的雙實例退出和單次重開。預設執行 1 輪，最多 40 輪。`swift test --filter QuitCheckTests` 則可模擬退出期間讀取到不完整的程序資訊，無需開啟任何 App。

`swift test --filter PermissionMonitorTests` 可驗證授權狀態與延遲回覆。已登入 Mac 時，執行 `STEIN_TEST_APP_SESSIONS=1 swift test --filter PermissionWindowTests` 可測試監控清單、背景待命與權限變更。這兩組測試使用模擬授權，不變更系統設定。

若要實測 90 秒關閉期限，可執行 `STEIN_TEST_APP_SESSIONS=1 STEIN_TEST_QUIT_DEADLINE=1 swift test --filter SessionTests`。測試會讓一個輔助程式拒絕退出，確認主程式關閉後，Stein 仍等到期限才回報逾時。一般測試使用較短的模擬期限。

請參閱[產品需求與驗收規格](Design/Stein-requirements.md)及[介面設計](Design/Stein-interface.md)。

---

## English

Stein checks selected Homebrew apps, command-line tools and libraries for updates in the background on macOS. Review versions and dependencies, then choose which updates to install.

### Installation and first launch

1. Use macOS 14 or later with [Homebrew](https://brew.sh/). Stein checks `/opt/homebrew` first and then `/usr/local`. It manages one prefix at a time.
2. Place `Stein.app` in Applications and open it. Stein checks its login agent through [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice). When the registration is missing, a manual launch attempts registration and checks the result with macOS.
3. The first launch opens Items to Monitor. Select items and click OK. Stein saves the list locally and returns home for permission checks. Editing a saved list follows the same flow. Closing before the first confirmation leaves setup pending.
4. To pause monitoring, click Deselect All and confirm. Read the Monitoring Paused message, then click OK or close the window. Stein stays idle in the background without checking for updates or asking about new installations until you save a nonempty list.
5. Reopen Stein to edit the list or check manually, including snoozed items. Chinese system languages use Traditional Chinese. All others use English. Stein stays out of the Dock and menu bar in the background.

### Desktops and windows

Stein reuses its main window throughout a foreground session. After switching desktops, click Stein in the Dock to return to that window. After Stein returns to the background, opening it again creates a new window. Mission Control settings and desktop assignments in the Dock can also affect how macOS switches desktops.

Closing the home window leaves Stein running in the background. If macOS asks you to restart Stein after changing permissions, follow the system prompt.

### Checking App Management and background activity

The home window shows App Management and Background Activity separately. Check for Updates requires at least one monitored item and two green indicators. Each approved row keeps its description and hides its settings button.

- **App Management** lets Stein update selected apps through Homebrew. When you first select items and no decision is on file, Stein requests permission from macOS. If no prompt appears, click Open Settings and go to Privacy & Security → App Management. If Stein is missing, use the plus button to add Stein from Applications and enable it.
- **Background Activity** lets Stein check periodically after login. Click Open Settings to go to General → Login Items if approval is required. Only you can re-enable an item you disabled. Use Retry Registration if registration is unconfirmed. If login files are missing or invalid, reinstall the complete `Stein.app` bundle.
- The login agent starts Stein at login and then exits. The main app handles ongoing checks. After closing the home window, look for `Stein` in Activity Monitor to confirm it is still running. Pressing ⌘Q ends the current session.
- System Settings separates [Open at Login and App Background Activity](https://support.apple.com/guide/mac-help/mtusr003/mac). Stein starts through its background agent, `SteinLogin`. Check the background activity section. Adding the main app with the plus button is unnecessary and may open its home window at login.

While Stein’s window is open, both indicators refresh about once a second, even while you work in System Settings. Polling stops when Stein returns to the background, is hidden or minimized, or the Mac sleeps. Scheduled background checks continue independently. Check for Updates, Update and Retry Failed Items each recheck access before starting. If either permission is missing or unconfirmed, the actions stay disabled. Click again after restoring access.

### Updates and reminders

- With monitoring enabled, Stein checks at login, on wake, every six hours while awake and when a reminder falls due. It never schedules a wake. An unsuccessful source check gets one early retry after 15 minutes.
- Each check first asks whether to monitor newly installed items. Closing a prompt means Don’t Monitor. Only monitored items can trigger reminders independently.
- Select at least one update to enable Update. Cancel or close the list to choose one hour, tonight at 20:00, 24 hours or the next version. Tonight is unavailable from 20:00 onward. Closing the reminder window always selects 24 hours.
- After choosing the next version, a newer version or a newly available monitored update brings back the eligible batch. Independent time-based snoozes stay in effect. Unselected items that were not upgraded as dependencies are deferred for 24 hours.

### Dependencies and failures

Stein uses the [Homebrew CLI](https://docs.brew.sh/Manpage) to refresh sources with `brew update` and check named items with `brew outdated`. Refreshing may update Homebrew itself and its shared metadata. Stein previews changes and runs `brew upgrade` separately for each selected target. Required monitored dependencies appear in the details. Changes to unmonitored dependencies require one-time approval. Declining defers affected targets until the next version.

| Situation | Behavior |
| --- | --- |
| A is using F and the user skips or defers A | Protect F, defer B for 24 hours if it must change F, and continue unrelated updates. |
| A is still open 90 seconds after shutdown begins | Mark A as failed and keep F protected. Stein leaves save dialogs to the user and never forces a quit. |
| A exited and Homebrew times out downloading A | Display A’s error, recheck receipts and continue with B and F if safe. Homebrew controls network timeouts and retries. |
| There are failed updates | OK stays disabled. Retry failed items or choose Handle Later for a 24-hour reminder. |

### Quitting and reopening apps

- Save work in every window and check active database connections, remote jobs and containers before approving a quit. Multiple windows in one app can close together. Stein does not capture documents, window titles, credentials or launch arguments. The app and [macOS window settings](https://support.apple.com/102318) determine what returns, including tabs, projects, connections and unsaved work.
- The prompt counts main instances and helper apps. All main instances of a single installation share one approval and a 90-second deadline. A new main instance stops further quit requests and defers affected upgrades for 24 hours. The target app controls requests already sent.
- Stein gives the main app time to stop its children before requesting normal exits from verified helpers. It checks locations, signatures and process identities. If the main app exits first, the error lists remaining process names and PIDs for lookup in Activity Monitor. Stein never forces a quit.
- Stein compares Homebrew paths, running apps and macOS application registrations. Different installations with the same bundle ID block the affected upgrade and display the paths. Stale registrations and symlinks to the same app do not count. A closed, unregistered copy may escape detection.
- With approval, Stein uses the [Docker Desktop stop command](https://docs.docker.com/reference/cli/docker/desktop/stop/) and checks for remaining processes within the same 90-second deadline. If processes remain, confirm that containers can be interrupted before quitting Desktop normally. Containers follow their own [restart policies](https://docs.docker.com/engine/containers/start-containers-automatically/) when Desktop reopens.
- After the batch, Stein reopens only apps it asked to quit and verified had exited, once per installation. It skips apps that were initially closed or have already reopened. Successful updates require matching identity, location and publisher with a valid signature. Failed or deferred updates also require the original version and code directory hash. Unverified apps stay closed with a notice. A launch warning never triggers another installation.

### Updates requiring sudo

In the packaged app, known updates requiring administrator privileges remain selectable and carry a warning. After you approve an upgrade, Homebrew can use [SUDO_ASKPASS](https://docs.brew.sh/Manpage#environment) to let sudo invoke the bundled SteinAskPass window. Check that the package matches the intended update. Hold the reveal button to see the masked password. Background checks and previews cannot request a password.

Each upgrade has its own authorization session. When input is needed, the progress view identifies the item and shows “Waiting for authorization”. SteinAskPass runs separately. Look for the purple `>_` badge on the lower right of its beer mug in the Dock. Click that icon or choose “Show Authorization Window” in Stein to return to the existing prompt. SteinAskPass exits after confirmation or cancellation. Closing the prompt or pressing ⌘Q in SteinAskPass cancels the request.

**If you cancel authorization, Homebrew may already have started removing the previous version or installing dependencies.** Stein defers the item for 24 hours and rechecks receipts once Homebrew exits. Cancellation does not guarantee rollback. Review any installation warning.

The standalone tool sends input directly to sudo. The Stein app observes only helper status. The tool keeps passwords out of files, preferences, arguments, environment variables and logs. It wipes the transmission buffer and exits. The input control and operating system may hold temporary copies.

Manual instructions remain available when the helper is missing, cannot be verified or sudo is disabled. Wait for Stein to finish and confirm that any related work can be interrupted. Open Terminal and run the displayed command, for example `brew upgrade --cask fuse-t`. Let Homebrew request authorization for the steps that require it. Avoid adding sudo before brew. See [Homebrew’s explanation of privileges](https://docs.brew.sh/FAQ#why-does-homebrew-say-sudo-is-bad).

Use Check for Updates from the Stein home window to refresh the results after the manual upgrade.

### Data and limitations

- Stein checks App Management through a private macOS TCC interface. A short-lived child process checks its own status without reading the TCC database or requiring Full Disk Access. If an OS change breaks that interface, Stein reports the status as unavailable and disables those actions.
- Monitoring and reminder state lives in `~/Library/Application Support/Stein/monitoring.json`. Checks can contact Homebrew, configured taps and upstream sources. Unversioned casks may require downloads to compare content. Without a comparable version, an item cannot trigger the next-version reminder on its own.
- Process detection relies on readable executable paths, app identifiers and Homebrew receipts. Interpreter-hosted jobs, dynamically loaded libraries in external software and some restricted services may escape detection. Avoid concurrent Homebrew changes during updates.
- Preview parsing depends on Homebrew output. Unclear plans stop the affected operation. Installers requiring an interactive terminal or additional privileges can fail. Stein preserves pins. Package publishers control installer scripts.
- The local build uses an ad hoc signature by default and has no Apple notarization. macOS controls login agent approval. Disable background execution in System Settings to stop launching at login. Use ⌘Q in the foreground to exit once upgrades have finished.

### Build from source

Use Xcode developer tools with the macOS SDK, Swift 5.9 or later and `iconutil`. No third-party Swift packages are required.

```sh
swift build
swift test
bash Scripts/package.sh
```

The script assembles and verifies `dist/Stein.app` without installing it. Use `STEIN_SIGN_IDENTITY` for signing and `STEIN_BUILD_JOBS` for build parallelism. At runtime `STEIN_WORKERS` caps concurrency. CPU, available memory and service limits further constrain concurrent reads. Upgrades sharing a Homebrew prefix run serially.

The optional local checks below read receipts, query versions and run dry runs. They can use the network and Homebrew cache, without installing packages. Debug previews use sample data, skip login registration and leave production settings untouched.

```sh
STEIN_LOCAL_CHECK=1 swift test
.build/debug/Stein --render-examples -AppleLanguages '(en)' .build/Previews/en
```

On a logged-in Mac, `STEIN_TEST_APP_SESSIONS=1 swift test --filter SessionTests` builds a temporary app and tests multiple instances, embedded and adjacent helpers, refusal, new launches during shutdown and a single relaunch. If Docker Desktop is installed, `STEIN_TEST_LOCAL_DOCKER=1 swift test` verifies its signature, stop tool and active instance grouping without starting or stopping Docker.

Run `STEIN_LOCAL_CHECK=1 swift test --filter AuthorizationTests` to check the helper metadata through the installed `brew ruby` launcher. The test disables sudo and does not prompt for a password or upgrade packages.

Set `STEIN_TEST_SESSION_ROUNDS=40` to repeat the two-instance quit and single relaunch cycle for the same fixture. The default is one cycle and the limit is 40. Run `swift test --filter QuitCheckTests` to simulate incomplete process information during shutdown without launching an app.

Run `swift test --filter PermissionMonitorTests` to test permission changes and delayed responses. In a logged-in Mac session, run `STEIN_TEST_APP_SESSIONS=1 swift test --filter PermissionWindowTests` to check selection, idle behavior and revocations. Both suites use simulated permissions and leave System Settings unchanged.

Run `STEIN_TEST_APP_SESSIONS=1 STEIN_TEST_QUIT_DEADLINE=1 swift test --filter SessionTests` to exercise the full 90-second deadline. A fixture helper refuses to exit after its main app closes. The test confirms that Stein waits for the shared deadline before reporting the timeout. Routine tests use a shorter deadline.

See the [requirements and acceptance criteria](Design/Stein-requirements.md) and [interface design](Design/Stein-interface.md).

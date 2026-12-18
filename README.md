# Stein

## 繁體中文

Stein 是 macOS 的 Homebrew 更新工具。它會在背景檢查你選擇監控的 App、命令列工具和函式庫。偵測到可用更新時，你可以看過版本與相依項目，再決定這次要安裝什麼。

### 安裝與第一次使用

1. 需要 macOS 14 以上與已安裝的 [Homebrew](https://brew.sh/)。Stein 優先使用 `/opt/homebrew`，其次為 `/usr/local`。每次只管理一個安裝位置。
2. 把 `Stein.app` 放到「應用程式」後開啟。第一次手動啟動時會透過 [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) 註冊使用者登入服務。若系統要求核准，請在「系統設定 → 一般 → 登入項目」允許 Stein 在背景執行。
3. 在「監控項目選擇」勾選想追蹤的項目，按「確定」。清單會保存在本機。第一次未確認就關閉時，下次開啟會再問。按「全不選」再確認可持續暫停檢查，期間也不詢問新安裝項目。
4. 再次開啟 Stein 可重新選擇監控清單或手動檢查。手動檢查包含已延後提醒的項目。介面跟隨系統，中文使用繁體中文，其他語言使用英文。背景執行時不占用 Dock 或選單列。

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
| A 在正常退出要求送出 60 秒後仍未結束 | 將 A 列為失敗，繼續保護 F。使用者自行處理儲存提示，Stein 不強制結束程式。 |
| A 已退出，Homebrew 下載 A 逾時 | 顯示 A 的錯誤，重新檢查安裝紀錄。若安全，繼續更新 B 和 F。網路逾時與重試由 Homebrew 控制。 |
| 仍有失敗項目 | 「確定」停用。可重試失敗項目，或按「稍後處理」延後 24 小時。 |

### 使用限制與資料

- 監控清單和提醒儲存在 `~/Library/Application Support/Stein/monitoring.json`。查詢會連線到 Homebrew、已設定的 Tap 和必要的上游來源。沒有固定版本的 Cask 可能需要下載檔案比對，未提供可比較的版本時無法只靠該項判定「下一版本」。
- 進程辨識使用可讀取的執行檔路徑、App 識別碼和 Homebrew 安裝收據。由其他直譯器啟動的工作、外部程式動態載入的函式庫及部分受限制的服務可能無法辨識。更新期間請避免在其他地方同時操作 Homebrew。
- 預覽依照 Homebrew 的輸出格式解析，無法確認範圍時會停止該項。需要互動式終端機或額外權限的安裝可能失敗。Stein 不代收密碼或解除版本鎖定。安裝腳本仍由各套件的發佈者提供。
- 本機封裝預設使用臨時簽章，未經 Apple 公證。是否允許登入服務由 macOS 決定。從系統設定停用服務可阻止下次登入啟動。可在前景用 ⌘Q 結束，升級期間會等工作完成後才允許結束。

### 從原始碼建置

使用具備 macOS SDK、Swift 5.9 以上和 `iconutil` 的 Xcode 開發工具。專案不需要第三方 Swift 套件。

```sh
swift test
bash Scripts/package.sh
```

產物位於 `dist/Stein.app`。建置腳本只封裝及驗證簽章。可透過 `STEIN_SIGN_IDENTITY` 指定簽署身分，以 `STEIN_BUILD_JOBS` 調整建置平行度。執行時以 `STEIN_WORKERS` 限制盤點與查詢的並行度，實際數量另受 CPU、可用記憶體及服務上限限制。共用 Homebrew 目錄的升級循序執行。

下列選用測試會讀取本機收據、查詢版本並使用預覽指令，可能連網和寫入 Homebrew 快取，不執行實際安裝。Debug 版的視窗預覽使用範例資料，不會註冊登入服務或儲存正式設定。

```sh
STEIN_LOCAL_CHECK=1 swift test
.build/debug/Stein --render-examples -AppleLanguages '(zh-Hant)' .build/Previews/zh-Hant
```

請參閱[產品需求與驗收規格](Design/BrewBell-requirements.md)及[介面設計](Design/Stein-interface.md)。

---

## English

Stein checks selected Homebrew apps, command-line tools and libraries for updates in the background on macOS. Review versions and dependencies, then choose which updates to install.

### Installation and first launch

1. Use macOS 14 or later with [Homebrew](https://brew.sh/). Stein checks `/opt/homebrew` first and then `/usr/local`. It manages one prefix at a time.
2. Place `Stein.app` in Applications and open it. The first manual launch registers a per-user login agent through [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice). If macOS requests approval, allow Stein to run in the background in System Settings → General → Login Items.
3. In Items to Monitor, select packages and click OK to save the selection locally. Closing before the first confirmation leaves setup pending. Confirming Deselect All pauses checks and new installation prompts until you change the selection.
4. Reopen Stein to edit the list or check manually, including snoozed items. Chinese system languages use Traditional Chinese. All others use English. Stein stays out of the Dock and menu bar in the background.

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
| A is still open 60 seconds after a normal quit request | Mark A as failed and keep F protected. Stein leaves save dialogs to the user and never forces a quit. |
| A exited and Homebrew times out downloading A | Display A’s error, recheck receipts and continue with B and F if safe. Homebrew controls network timeouts and retries. |
| There are failed updates | OK stays disabled. Retry failed items or choose Handle Later for a 24-hour reminder. |

### Data and limitations

- Monitoring and reminder state lives in `~/Library/Application Support/Stein/monitoring.json`. Checks can contact Homebrew, configured taps and upstream sources. Unversioned casks may require downloads to compare content. Without a comparable version, an item cannot trigger the next-version reminder on its own.
- Process detection relies on readable executable paths, app identifiers and Homebrew receipts. Interpreter-hosted jobs, dynamically loaded libraries in external software and some restricted services may escape detection. Avoid concurrent Homebrew changes during updates.
- Preview parsing depends on Homebrew output. Unclear plans stop the affected operation. Installers requiring an interactive terminal or additional privileges can fail. Stein never collects passwords or removes pins. Package publishers control installer scripts.
- The local build uses an ad hoc signature by default and has no Apple notarization. macOS controls login agent approval. Disable background execution in System Settings to stop launching at login. Use ⌘Q in the foreground to exit once upgrades have finished.

### Build from source

Use Xcode developer tools with the macOS SDK, Swift 5.9 or later and `iconutil`. No third-party Swift packages are required.

```sh
swift test
bash Scripts/package.sh
```

The script assembles and verifies `dist/Stein.app` without installing it. Use `STEIN_SIGN_IDENTITY` for signing and `STEIN_BUILD_JOBS` for build parallelism. At runtime `STEIN_WORKERS` caps concurrency. CPU, available memory and service limits further constrain concurrent reads. Upgrades sharing a Homebrew prefix run serially.

The optional local checks below read receipts, query versions and run dry runs. They can use the network and Homebrew cache, without installing packages. Debug previews use sample data, skip login registration and leave production settings untouched.

```sh
STEIN_LOCAL_CHECK=1 swift test
.build/debug/Stein --render-examples -AppleLanguages '(en)' .build/Previews/en
```

See the [requirements and acceptance criteria](Design/BrewBell-requirements.md) and [interface design](Design/Stein-interface.md).

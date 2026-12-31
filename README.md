> [!WARNING]
> **Stein 0.4.0 及更早版本不支援自我更新。** 請先按 ⌘Q 結束 Stein，再[手動升級 Homebrew 或 ZIP 版](#從舊版升級-stein)。從 Stein 0.5.0 起，只要 Stein 和 SteinUpdater 都由 Homebrew 管理，在 App 內確認更新後，Stein 就能自動升級並重新開啟。只安裝 ZIP 的版本仍需自行更新。
>
> **Stein 0.4.0 and earlier cannot update themselves.** Quit with ⌘Q, then [upgrade manually using the Homebrew or ZIP steps](#upgrade-an-older-version-of-stein). Starting with Stein 0.5.0, you can confirm updates in the app when Homebrew manages both Stein and SteinUpdater. Stein then upgrades itself and reopens automatically. ZIP-only installations still need manual updates.

# Stein

[繁體中文](#繁體中文) · [English](#english)

## 繁體中文

### 從舊版升級 Stein

**Stein 0.4.0 及更早版本不支援自我更新。** 請勿在舊版的更新清單勾選 Stein。等目前的更新完成，按 ⌘Q 完全結束 Stein。只關閉視窗仍會在背景執行。

**原本透過 Homebrew 安裝**

若你透過 Homebrew 安裝的是 Stein 0.4.0 或更早版本，請在「終端機」手動執行以下三行。先用 `brew trust` 信任 SteinUpdater 的 Cask。`brew update` 會刷新套件資訊，執行 `brew upgrade` 才會升級 Stein 並自動安裝 SteinUpdater。

```sh
brew trust --cask hawkiyc-research/tap/stein-updater
brew update
brew upgrade --cask hawkiyc-research/tap/stein
```

**原本從 GitHub 下載 ZIP 安裝**

[下載最新版 Stein ZIP](https://github.com/hawkiyc-research/Stein/releases/latest)。解壓縮後，用新版取代 `/Applications/Stein.app`，保留原本的設定資料夾。只複製 App 不會建立 Homebrew 安裝紀錄，即使升到 0.5.0 或更新版本，仍須自行下載以後的更新。

**想改用 Homebrew 管理 ZIP 版？** 先確認剛換上的 Stein 來自官方發行版，且版本與組建編號都和目前 Cask 相同。保持 Stein 關閉，執行下列指令。若 Homebrew 回報不符，請停下來核對副本，勿強制覆蓋。

```sh
brew trust --cask hawkiyc-research/tap/stein-updater
brew update
brew install --cask --adopt hawkiyc-research/tap/stein
```

從 0.5.0 起，只有透過 Homebrew 管理 Stein 與 SteinUpdater，才能在 App 內更新。重新開啟 Stein，分別允許兩個 App 的「App 管理」與 Stein 的「背景執行」，再於監控清單勾選 Stein。

**[下載最新正式版 · Apple 晶片版 ZIP](https://github.com/hawkiyc-research/Stein/releases/latest)**

Stein 是 macOS 上的通用 Homebrew 更新管理工具，支援 Homebrew 安裝的 App、命令列工具和函式庫。即使你很少開啟某個 App，Stein 也能在背景替它檢查更新。**你決定長期監控哪些項目，也決定這次要安裝哪些更新。** 例如，你可以追蹤常用的看圖工具，先不追蹤開發專案使用的編譯器。若更新需要連帶變更未監控的相依套件，Stein 會先徵求你的同意。

| 主畫面 · 確認權限與監控數量 | 可用更新 · 比較版本並勾選項目 |
| --- | --- |
| [![Stein 主畫面顯示已允許的兩項權限](Design/Screenshots/home-zh-Hant.png)](Design/Screenshots/home-zh-Hant.png) | [![更新清單列出目前版本、最新版本與授權提示](Design/Screenshots/updates-zh-Hant.png)](Design/Screenshots/updates-zh-Hant.png) |

以上是 0.3.6 的介面預覽，採用範例資料。點圖片可放大。

[安裝](#下載與安裝) · [首次設定](#第一次使用) · [權限](#確認-app-管理權限與背景執行) · [更新與提醒](#更新與提醒) · [常見問題](#常見問題) · [自行建置](#從原始碼建置)

### 下載與安裝

- **系統需求**　發行版 ZIP 適用於搭載 Apple 晶片（M 系列）的 Mac，需 macOS 14 或更新版本。下載檔僅含 arm64 執行檔。
- **先安裝 [Homebrew](https://brew.sh/)**　若已安裝，可在「終端機」執行 `brew --version` 確認。Stein 先找 `/opt/homebrew/bin/brew`，再找 `/usr/local/bin/brew`，每次只使用第一個找到的安裝位置。
- **適用範圍**　Stein 會列出該 Homebrew 管理的圖形化 App 和其他 Cask、直接安裝的 Formula（例如命令列工具）及其相依套件。僅透過 App Store、DMG 或其他套件管理工具安裝的項目不在清單內。

#### 透過 Homebrew 安裝

使用 [hawkiyc-research 維護的第三方 Tap](https://github.com/hawkiyc-research/homebrew-tap)，就能用 Homebrew 管理 Stein 本身。第一行只信任 SteinUpdater 的 Cask，不會安裝軟體。第二行安裝 Stein 時，Homebrew 會一併安裝 SteinUpdater。若 Homebrew 要求確認，請先核對來源與套件名稱。

```sh
brew trust --cask hawkiyc-research/tap/stein-updater
brew install --cask hawkiyc-research/tap/stein
```

安裝完成後，從「應用程式」開啟 Stein。只有主程式會出現在這裡。首次啟動時，macOS 可能顯示下方的提示。

#### 從 GitHub 下載 ZIP 安裝

1. 到[最新發行版](https://github.com/hawkiyc-research/Stein/releases/latest)的 **Assets** 下載 `Stein-版本號.zip`。若要安裝 0.7.1，可[直接下載 ZIP](https://github.com/hawkiyc-research/Stein/releases/download/v0.7.1/Stein-0.7.1.zip)。GitHub 自動產生的 `Source code` 壓縮檔供自行編譯使用。
2. 在 Finder 連按兩下 ZIP，將解壓縮後的整個 `Stein.app` 拖進「應用程式」（`/Applications`）。請保留 App 內附的登入服務與授權工具。若已裝舊版，請先看[從舊版升級 Stein](#從舊版升級-stein)。
3. 從「應用程式」開啟 Stein，完成下方的監控選擇與兩項授權。

<details>
<summary>如何核對 ZIP 的 SHA-256</summary>

每個版本的發行說明末尾都有該版 ZIP 的 SHA-256。若將 0.7.1 的 ZIP 存在「下載項目」，可在解壓縮前執行下列指令，將結果與[同版本的發行說明](https://github.com/hawkiyc-research/Stein/releases/tag/v0.7.1)逐字比對。若數值不同，請停止安裝。

```sh
shasum -a 256 ~/Downloads/Stein-0.7.1.zip
```

</details>

> **首次開啟的 macOS 提示**
>
> 從 0.5.0 起，Stein.app 和 SteinUpdater.app 沿用同一張自簽憑證，各有獨立的 App 識別碼。兩者均未經 Apple 公證。首次啟動或更新後，macOS 可能分別阻擋這兩個 App。若提示「Apple 無法驗證」，先按「完成」。確認來源可信且檔案與發行版相符後，前往「系統設定 → 隱私權與安全性」，在被攔下的 App 旁按「強制打開」，再確認「打開」。另一個 App 若被阻擋，請核對名稱後再操作一次。若系統指出含有惡意軟體或檔案已損毀，請停止安裝。 [Apple 安全開啟指引](https://support.apple.com/zh-tw/102445)
>
> 「強制打開」只處理啟動限制。請另行檢查兩個 App 的「App 管理」以及 Stein 的「背景執行」。若只有更新工具被擋，完成上述步驟後回到 Stein 查看燈號，再重試未完成的更新。

### 第一次使用

1. 首次啟動會顯示「監控項目選擇」。勾選希望長期追蹤的項目，或用「全選」「全不選」調整，再按「確定」。首次設定若直接關閉視窗，下次開啟會再詢問。
2. 儲存至少一項後會回到主畫面。將列出的權限都設成綠色「已允許」，再按「檢查更新」。若重開機後仍看到「已防止修改 App」，請[核對目前權限與通知](#授權後仍出現-app-管理警示)。
3. 想修改清單時，從「應用程式」或 Spotlight 重新開啟 Stein，按「選擇程式要監控的項目」。有勾選項目時，按「確定」會儲存清單並回到主畫面。
4. 若要暫停監控，按「全不選」再按「確定」。關閉「已暫停監控」說明後，Stein 會在背景待命，暫停檢查更新與詢問新安裝項目。重新勾選並儲存至少一項即可恢復。

### 檢查更新頻率與語言

開啟 Stein 後，按螢幕左上方的 **Stein** 選單即可修改兩項偏好。勾號代表目前選項，下次啟動時仍會沿用。這兩個子選單從 0.4.0 起提供。

- **Stein → 檢查更新頻率**　預設「每天」。選「每週」會在週一檢查，選「每月」會在每月 1 日檢查。三種排程都使用 Mac 當地時間上午 10 點。切換頻率不會立即發起檢查，也不會更動已排好的提醒。
- **Stein → 語言**　從 0.7.0 起新增韓文（한국어）。你可以選擇 English、繁體中文、Español、Deutsch、Français、日本語、한국어 或「跟隨系統」（預設）。Stein 依 macOS 的第一偏好語言顯示介面。中文一律顯示繁體中文，未支援的語言顯示英文。選單和視窗會立即切換，SteinAskPass 會在下次授權時套用，SteinUpdater 會在下次接手更新時套用。

### 確認 App 管理權限與背景執行

主畫面會分別顯示「App 管理權限」和「背景執行」。有監控項目且所有列出的權限均顯示綠燈時，才能按「檢查更新」。已允許的項目會保留說明並隱藏設定按鈕。

- **SteinUpdater 的 App 管理權限**適用於 Homebrew 版。兩個 App 會分別向 macOS 要求授權，不必手動加入清單。若尚未看到更新工具，先確認 macOS 允許它啟動，回到 Stein 後按該列的「開啟設定」。單獨下載的 Stein ZIP 不需要這個元件。
- **App 管理權限**讓 Stein 透過 Homebrew 更新你選取的 App。首次選好項目後，若收到 macOS 提示，請選擇開啟系統設定並在「隱私權與安全性 → App 管理」允許對應的 App。
- **背景執行**讓 Stein 在登入後定期檢查更新。手動開啟 Stein 時，程式會透過 [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) 檢查登入服務，若缺少登錄便嘗試註冊。若需要核准，按「開啟設定」前往「一般 → 登入項目」。手動停用後需由你重新允許。若無法確認註冊，可按「重試登錄」。若登入服務檔案不完整，請重新安裝完整的 `Stein.app`。
- 登入服務負責在登入時啟動 Stein，完成後就會結束。持續檢查更新的是 Stein 主程式。
- 部分 macOS 版本將這頁稱為「登入項目與延伸功能」。其中分為[登入時打開的項目與 App 背景活動](https://support.apple.com/zh-tw/guide/mac-help/mtusr003/mac)。Stein 透過背景服務 `SteinLogin` 啟動。請查看背景活動區的開關，無需再按「＋」加入主程式，否則登入時可能會打開主視窗。

主畫面顯示時，各列狀態約每秒更新一次。切換到「系統設定」也能看到燈號變化。退回背景、隱藏或最小化視窗及睡眠時都停止輪詢。退回背景後，更新檢查仍依排程執行。按「檢查更新」、「更新」或「重試失敗項目」時會再查一次。若權限不足或無法確認，按鈕會停用。恢復授權後請再按一次。

#### 授權後仍出現 App 管理警示

**無論透過哪種方式安裝 Stein，都可能收到 macOS 的「App 管理」通知。** 這包括透過 Homebrew 安裝、下載 GitHub 發行版 ZIP 或自行從原始碼建置。首次設定監控項目時，若你尚未決定是否授權，Stein 會先向 macOS 要求「App 管理」權限。因此，即使還沒有執行任何更新，也可能看到「已防止『Stein.app』在你的 Mac 上修改 App」的系統通知。

**為什麼 Homebrew 版可能有兩則通知？** Homebrew 會一併安裝 `Stein.app` 和 `SteinUpdater.app`。macOS 將兩者視為獨立的 App，兩者各自要求「App 管理」權限，因此你可能收到兩則通知，每個 App 各一則。

**為什麼授權後還會看到警示？** macOS 可能在你按下允許前就建立通知，直到重新登入或重開機後才第一次顯示，也可能再次顯示同一則舊通知。單憑橫幅無法判斷權限是否已失效或更新是否失敗。

1. **核對目前的權限。** 到「系統設定 → 隱私權與安全性 → App 管理」核對開關，再回 Stein 主畫面查看「App 管理」燈號。Homebrew 版請核對 Stein 和 SteinUpdater 兩項，若只安裝了 Stein（例如單獨使用 ZIP 版），只需核對 Stein。
2. **確認權限正常後，清除舊通知。** 若開關已開啟、對應燈號都是綠色「已允許」，且沒有更新遭拒，請點選選單列的日期與時間，打開「通知中心」，逐一按「×」清除相關舊通知即可。無須切換權限開關、重新安裝或再次「強制打開」。
3. **留意再次出現的警示。** 若清除後又收到警示、燈號沒有變綠或更新遭拒，請核對通知時間、App 名稱與更新結果。只為尚未允許的項目開啟權限。若 macOS 要求重開 Stein，請等更新結束後按 ⌘Q 完全結束，再重新開啟。若權限已開仍反覆出現，請記下發生時間、macOS 和 Stein 版本，以及當時是否正在更新，並[回報問題](https://github.com/hawkiyc-research/Stein/issues)。

### 桌面與視窗

- **關閉主畫面**會讓 Stein 退回背景，Dock 圖示隨之隱藏。Stein 沒有選單列圖示。可在「活動監視器」搜尋 `Stein` 確認是否仍在執行。
- **結束 Stein**（⌘Q）會連同背景排程一起停止，直到重新開啟或下次由登入服務啟動。更新進行中請等待整批處理完畢。macOS 若要求重啟 Stein 才能套用權限，請依系統提示操作。
- Stein 在同一次前景操作中會沿用主視窗。切換桌面後，點選 Dock 中的 Stein 可回到原視窗。退回背景後，下次開啟會建立新的視窗。桌面切換也受 macOS 的「指揮中心」和 Dock 指定桌面設定影響。

### 更新與提醒

**背景檢查**每日、每週或每月最多例行檢查一次。每週從當地時間週一開始。登入或喚醒時，Stein 會先讀取上次保存的排程。只有例行檢查、提醒或重試已到期，才會查詢 Homebrew。若正在操作 Stein 或執行更新，等程式回到背景再處理。Stein 不會主動喚醒 Mac。

錯過多次排程只補查一次，並算入補查當天所屬的日、週或月。以每週檢查為例，週一休假後若週二開機，當天補查，下一次仍是下週一 10:00。若整週都沒開機，直到下週一 06:30 才開機，便在 06:30 補查，當天 10:00 略過。

首次使用、舊版尚無排程紀錄，或暫停後重新啟用監控時，從下一個排程時段開始。手動檢查、到期提醒和來源查詢失敗後的單次 15 分鐘重試可在例行排程之外執行。多項檢查同時到期會合併查詢，尚未到期的提醒仍保留原時間。

**手動檢查**也會列出已延後提醒的項目。若檢查成功且沒有更新，按「確定」即可回到背景。背景檢查沒有發現更新時，Stein 會保持安靜。

1. **確認新項目。** 每次檢查前，Stein 會先逐一詢問是否監控新安裝的項目。關閉詢問視窗等同「不監控」。之後仍可從主畫面更改決定。
2. **選擇本次更新。** 有可用更新時，Stein 會顯示 Dock 圖示與「可用更新」清單。比較「目前版本」和「最新版本」，取消勾選暫時不想升級的項目。至少勾選一項且權限齊全，才能按「更新」。只更新部分項目時，未勾選且未隨相依關係完成更新的項目會延後 24 小時提醒。
3. **確認影響範圍。** Stein 會預覽相依套件，必要時詢問是否一併更新，以及是否可關閉執行中的 App。請先儲存工作。需要管理員授權時，請核對 SteinAskPass 顯示的套件名稱。
4. **查看結果。** 「更新進度」會逐一顯示處理狀態。全部處理完畢且沒有待處理的失敗或手動項目時，按「確定」退回背景。若有失敗，可只重試失敗項目。

若這一輪都不想更新，按「取消」或關閉「可用更新」即可選擇提醒時間。

| 選項 | 何時再提醒 |
| --- | --- |
| 一小時後提醒我 | 從確認時起算 1 小時。 |
| 今天晚上 (20:00) 提醒我 | 依 Mac 當地時間，20:00 起此選項停用。 |
| 24 小時後提醒我 | 預設值。直接關閉「提醒時間」視窗也固定採用 24 小時。 |
| 下一版本更新時提醒我 | 任一已監控且符合提醒條件的項目出現更新版本，或首次有可用更新時，重新列出整批仍適用的更新。 |

例如，這次將 Tendedero 和 XnView MP 一起延至下一版。只要其中一個再出新版，兩個仍待更新的項目都會列出。若新加入監控的 wget 先有更新，三項會一起出現。其他設有獨立提醒時間的項目會等到指定時間才顯示。

### 相依套件與失敗處理

Stein 透過 [Homebrew CLI](https://docs.brew.sh/Manpage) 的 `brew update` 刷新來源，再用 `brew outdated` 查詢指定項目。Cask 查詢使用 `--greedy`，也涵蓋自行檢查更新或未標明固定版本的項目。刷新來源可能更新 Homebrew 本身及共用資料。監控清單中的軟體只有在你按「更新」後才會進入安裝流程。安裝前會預覽相依項目，並逐一對選定目標執行 `brew upgrade`。已監控的必要相依套件會顯示在明細，若需要變更未監控的相依項目，Stein 會另行詢問。這次同意不會將該項目永久加入監控。拒絕會讓相關目標等到下一版本。

假設 A 和 B 都需要升級同一個相依套件 F，如果 A 仍在使用 F，Stein 也會暫緩 B 的更新。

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
- Finder 和「快速查看」可以在 App 退出後繼續執行擴充功能。從 0.7.1 起，若只剩已確認屬於該 App 的 Finder Sync、快速查看預覽或縮圖擴充功能，Stein 會繼續更新，無須關閉 Finder 或停用擴充功能。主程式、其他背景工作及無法辨識的程序仍會阻擋更新。
- 若在 Homebrew 管理路徑、執行中程式及 macOS 已登錄的 App 中發現相同 Bundle ID 的不同安裝，Stein 會列出路徑並停止該項更新。已失效的登錄和指向同一份 App 的符號連結不算重複。未登錄且未執行的副本可能無法偵測。
- 取得同意後，Stein 透過 [Docker Desktop 的停止指令](https://docs.docker.com/reference/cli/docker/desktop/stop/)要求正常退出，並在同一個 90 秒期限內核對程序。若仍在執行，先確認容器工作可以中斷，再從 Docker Desktop 正常退出。重開 Desktop 後，容器是否重新執行取決於其[重新啟動原則](https://docs.docker.com/engine/containers/start-containers-automatically/)。
- 整批更新結束後，Stein 只重開它要求退出、且已確認退出的 App，每份最多一次。原本沒開、使用者已重開或安裝程式已重開的 App 不會再啟動。
- 自動重開新版前，Stein 會驗證簽章並核對安裝路徑、Bundle ID 和簽章識別碼。若任一版有 Apple Team ID，兩版的 Team ID 必須相同。只有兩版都沒有 Team ID 時，才會比對簽署憑證的 SHA-256 指紋。缺少憑證或指紋不同時，新版會保持關閉。
- 更新失敗或延後時，只重開版本與程式碼雜湊都相符的原版。無法驗證時會顯示提示，重開失敗不會觸發重新安裝。

### 需要 sudo 權限的項目

在完整封裝的 Stein 中，已知需要管理員授權的項目會顯示提示，仍可勾選。只有確認更新後，Homebrew 才能透過 [SUDO_ASKPASS](https://docs.brew.sh/Manpage#environment) 讓 sudo 開啟隨附的 SteinAskPass 視窗。請確認顯示的套件和預期的更新相符。密碼預設遮蔽，按住「按住顯示」可查看，放開即隱藏。背景檢查和相依預覽不要求密碼。

每個更新項目分開處理授權。等待輸入時，Stein 的進度頁會標出項目並顯示「等待管理員授權」。SteinAskPass 是獨立的 App，Dock 圖示的啤酒杯右下角有紫色的 `>_` 徽章。可點選該圖示，或在進度頁按「重新顯示授權視窗」找回原本的輸入框。SteinAskPass 在確認或取消後結束。關閉授權視窗或在 SteinAskPass 按 ⌘Q 等同取消。

**取消授權時，Homebrew 可能已經開始移除舊版或安裝相依套件。** 取消會把該項延後 24 小時。Stein 等待 Homebrew 結束後重新查核安裝紀錄。取消不保證回復原狀，若有警告請檢查安裝。

密碼由獨立工具直接交給 sudo。Stein 主程式只接收授權工具的狀態。工具不把密碼寫到檔案、偏好設定、命令列、環境變數或日誌。送出後會清除傳送緩衝區並結束。輸入元件與作業系統可能保有短暫副本。

授權工具不存在、無法驗證或系統停用 sudo 時，Stein 保留手動更新指引。等 Stein 的更新完成後，請自行開啟「終端機」，確認可中斷相關工作，執行該項顯示的指令。以 fuse-t 為例，執行 `brew upgrade --cask fuse-t`，由 Homebrew 在需要的步驟要求授權。請勿在整條 brew 指令前加上 sudo。[Homebrew 權限說明](https://docs.brew.sh/FAQ#why-does-homebrew-say-sudo-is-bad)

完成後可從 Stein 主視窗重新「檢查更新」。

### 使用限制與資料

- App 管理狀態透過 macOS 的非公開 TCC 介面查詢。短暫的子程序只查詢自身狀態，不讀取 TCC 資料庫，不需要「完整取用磁碟」。若系統更新導致查詢失效，Stein 會顯示「無法確認」並停用上述操作。
- 檢查更新頻率、語言、下次例行檢查日期、上次例行檢查日期與重試狀態儲存在 Stein 的 macOS 偏好設定。監控清單和待處理的提醒儲存在 `~/Library/Application Support/Stein/monitoring.json`。提醒在重新開機後仍有效。確認項目已更新、已無可用更新或取消監控時，Stein 會清除對應提醒。
- 查詢會連線到 Homebrew、已設定的套件來源（Tap）和必要的上游來源。沒有固定版本的 Cask 可能需要下載檔案比對，未提供可比較的版本時無法只靠該項判定「下一版本」。
- 程序辨識使用可讀取的執行檔路徑、App 識別碼和 Homebrew 安裝收據。由其他直譯器啟動的工作、外部程式動態載入的函式庫及部分受限制的服務可能無法辨識。更新期間請避免在其他地方同時操作 Homebrew。
- 預覽依照 Homebrew 的輸出格式解析，無法確認範圍時會停止該項。需要互動式終端機或額外權限的安裝可能失敗。Stein 不會解除版本鎖定。安裝腳本仍由各套件的發佈者提供。

### 常見問題

| 看到的情況 | 建議處理方式 |
| --- | --- |
| 已允許「App 管理」，重開機後仍看到「已防止修改 App」 | [核對目前權限、清除舊通知並查明重複警示的原因](#授權後仍出現-app-管理警示)。 |
| 「檢查更新」反灰 | 確認監控數量大於零，並檢查各列權限。若剛變更權限，依照 macOS 提示完整結束再重開 Stein。 |
| 清單少了一個 App | 確認是由 Stein 選用的 Homebrew 安裝。可用 `brew --prefix` 和 `brew list --versions` 核對。若裝有兩套 Homebrew，請對照上方的搜尋順序。 |
| 已關閉要更新的 App 視窗，Stein 仍在等待 | App 可能仍有背景程序。查看 Stein 列出的名稱和 PID，先處理儲存提示，再正常退出 App 或相關工具。 |
| 更新卡在「等待管理員授權」 | 在進度頁按「重新顯示授權視窗」，或點 Dock 的 SteinAskPass。 |
| 顯示來源查詢失敗 | 先檢查網路及出錯的 Tap。部分來源失敗時，畫面可能僅包含其餘來源的結果。恢復後再按「檢查更新」。 |

若問題仍在，請到 [GitHub Issues](https://github.com/hawkiyc-research/Stein/issues) 提供 Stein、macOS 和 Homebrew 版本、套件名稱、重現步驟及已遮蔽個資的錯誤訊息。請勿附上密碼、憑證或存取權杖。

### 更新 Stein 或解除安裝

**透過 Homebrew 安裝的 Stein**　從 0.5.0 起，「監控項目」和「選擇更新」把 SteinUpdater 列在 Stein 下方。只要勾選 Stein 即可一起監控、更新或延後提醒。兩個元件各有版號，只更新有新版的元件。其他軟體會先更新。若只有 SteinUpdater 有新版，Stein 會留在原本的程序中。若兩者都有新版，Homebrew 先升級已退出的 SteinUpdater。只要 Stein 需要更新，就由已安裝的相容 SteinUpdater 確認授權、接手並等待 Stein 結束，再透過 Homebrew 升級 Stein，最後重新開啟 Stein 顯示整批結果。直接啟動 SteinUpdater 不會執行更新。

從舊版臨時簽章轉換到固定自簽憑證，或日後更換簽署身分時，macOS 可能要求重新授權。請以 Stein 主畫面的實際權限狀態為準。若 SteinUpdater 已更新而 Stein 暫停，請在「系統設定」返回上一頁再進入「App 管理」，確認新版 SteinUpdater 的開關已開啟，再回到 Stein 按「重試失敗項目」。已完成的元件不會重裝。若無法重新開啟，請在終端機檢查兩個 Cask 的安裝狀態。

**解除安裝 Homebrew 版**　移除時先停用背景活動並結束程式，再執行 `brew uninstall --cask hawkiyc-research/tap/stein hawkiyc-research/tap/stein-updater`。省略 `--zap` 可保留設定。

**透過 ZIP 更新**　從[最新發行版](https://github.com/hawkiyc-research/Stein/releases/latest)下載新 ZIP。等目前的更新批次結束後，按 ⌘Q 完全結束 Stein。解壓縮後用新版取代 `/Applications/Stein.app`，重新開啟並核對監控數量與權限。監控清單和提醒存放在 App 外，更新時請保留。若需備份監控清單與待處理的提醒，可在 Stein 結束後複製 `~/Library/Application Support/Stein/monitoring.json`。這份備份不包含 macOS 偏好設定中的語言、檢查頻率與例行排程。

**解除安裝 ZIP 版本**　先在「系統設定 → 一般 → 登入項目」關閉 Stein 的背景活動，結束 Stein，再將 `Stein.app` 移到垃圾桶。若要保留重新安裝時的設定，請留下上述資料夾。移除 Stein 不會移除 Homebrew 或其管理的套件。

### 從原始碼建置

使用具備 macOS SDK、Swift 5.9 以上和 `iconutil` 的 Xcode 開發工具。專案不需要第三方 Swift 套件。

```sh
git clone https://github.com/hawkiyc-research/Stein.git
cd Stein
swift build
swift test
bash Scripts/package.sh
```

建置會產生兩個獨立的 App 與 ZIP。開發版可以使用臨時簽章。測試完整交接需要 macOS 15 以上的建置環境，測試腳本會另外產生一張短效自簽憑證供整輪測試使用。

**維護者發行方式**　分別在 `Packaging/Info.plist` 與 `Packaging/SteinUpdater-Info.plist` 管理版本與組建編號。兩個元件都必須支援交接協定 1。只在保管固定金鑰的 Mac 上執行 `STEIN_SIGNING=release STEIN_COMPONENT=stein bash Scripts/package.sh` 或把元件改成 `stein-updater`。設定為 `both` 可一起建置。

Stein 和 SteinUpdater 共用加密的發行金鑰 `~/.release-signing/Stein.p12`。目錄權限為 `0700`。建立金鑰時，腳本會把檔案設為僅本人可讀（`0400`），並加上 macOS 的 `uchg` 鎖定旗標。密碼單獨保存在登入鑰匙圈。正式建置會檢查權限、鎖定狀態與 `Packaging/ReleaseSigner.sha256` 的公開指紋。若檢查失敗或金鑰遺失，請還原原本的簽署身分。請將金鑰和密碼分開安全備份。

主程式使用 `vX.Y.Z` 和 `Stein-X.Y.Z.zip`，更新工具使用 `updater-vA.B.C` 和 `SteinUpdater-A.B.C.zip`。發布更新工具時，請取消 GitHub 的「設為最新發行版」，讓下載連結持續指向主程式。每次只同步相應的 Cask。

若要測試交接，在相鄰目錄準備相容的 `homebrew-tap`，執行 `bash Scripts/test-handoff.sh`。此測試需要已登入的 macOS 圖形環境、可複製的 Homebrew Git 安裝及兩個 Lab 測試身分的「App 管理」授權。測試會下載 Homebrew 資料，在 `~/Applications/stein-dual.*` 內使用獨立的 Homebrew，建置檔則放在 `/private/tmp/stein-dual.*`。測試版以模擬的登入服務狀態避免新增登入項目。兩個測試 App 都會向 macOS 要求實際的「App 管理」授權。測試完成後，請結束測試 App、移除兩個 Lab 的授權並清理測試目錄。

請使用封裝完成的 `dist/Stein.app`。單獨執行 `swift build` 產生的程式缺少完整 App 內的登入、授權與資源配置。建置腳本會封裝及驗證簽章，安裝時再自行將 App 拖入「應用程式」。可透過 `STEIN_SIGN_IDENTITY` 指定簽署身分，以 `STEIN_BUILD_JOBS` 調整建置平行度。執行時以 `STEIN_WORKERS` 限制盤點與查詢的並行度，實際數量另受 CPU、可用記憶體及服務上限限制。共用 Homebrew 目錄的升級循序執行。

<details>
<summary>選用測試與介面預覽</summary>

下列選用測試會讀取本機收據、查詢版本並使用預覽指令，可能連網和寫入 Homebrew 快取，不執行實際安裝。Debug 版的視窗預覽使用範例資料，不會註冊登入服務或儲存正式設定。

```sh
STEIN_LOCAL_CHECK=1 swift test
.build/debug/Stein --render-examples -AppleLanguages '(zh-Hant)' .build/Previews/zh-Hant
```

在已登入的 Mac 上，`STEIN_TEST_APP_SESSIONS=1 swift test --filter SessionTests` 會建立臨時測試 App，實際驗證多實例、內嵌與同目錄的輔助程式、拒絕退出、途中新增實例和單次重開。若已安裝 Docker Desktop，可用 `STEIN_TEST_LOCAL_DOCKER=1 swift test` 核對簽章、停止工具與執行中實例的分組，不會啟停 Docker。

只要核對授權工具的參數，可執行 `STEIN_LOCAL_CHECK=1 swift test --filter AuthorizationTests`。測試透過本機 `brew ruby` 檢查環境變數，停用 sudo，不會開啟密碼視窗或升級套件。

可加上 `STEIN_TEST_SESSION_ROUNDS=40` 重複驗證同一個測試 App 的雙實例退出和單次重開。預設執行 1 輪，最多 40 輪。`swift test --filter QuitCheckTests` 則可模擬退出期間讀取到不完整的程序資訊，無需開啟任何 App。

關閉目標 App、保留其執行中的擴充功能後，可用 `STEIN_TEST_EXTENSION_CASK=example swift test --filter FinderIntegrationTests` 唯讀核對收據和程序，請將 `example` 換成實際套件代號。另可用 `STEIN_TEST_EXTENSION_PIDS` 指定以逗號分隔的擴充功能 PID。測試不會啟停 App 或執行 Homebrew 升級。

`swift test --filter 'CheckScheduleTests|SchedulePreferencesTests'` 可驗證跨啟動保存、兩種週一補查情境、登入與喚醒計時器、日曆邊界、時區與夏令時間，以及重試和提醒的優先順序。已登入 Mac 時，執行 `STEIN_TEST_APP_SESSIONS=1 swift test --filter ApplicationMenuTests` 可使用隔離的偏好設定驗證選單切換、視窗狀態與設定保存。

`swift test --filter PermissionMonitorTests` 可驗證授權狀態與延遲回覆。已登入 Mac 時，執行 `STEIN_TEST_APP_SESSIONS=1 swift test --filter PermissionWindowTests` 可測試監控清單、背景待命與權限變更。這兩組測試使用模擬授權，不變更系統設定。

若要實測 90 秒關閉期限，可執行 `STEIN_TEST_APP_SESSIONS=1 STEIN_TEST_QUIT_DEADLINE=1 swift test --filter SessionTests`。測試會讓一個輔助程式拒絕退出，確認主程式關閉後，Stein 仍等到期限才回報逾時。一般測試使用較短的模擬期限。

</details>

請參閱[產品需求與驗收規格](Design/Stein-requirements.md)及[介面設計](Design/Stein-interface.md)。

---

## English

### Upgrade an older version of Stein

**Stein 0.4.0 and earlier cannot update themselves.** Leave Stein unchecked in the old update list. Wait for the current batch to finish, then quit Stein with ⌘Q. Closing the window leaves it running in the background.

**Installed with Homebrew**

If you installed Stein 0.4.0 or earlier with Homebrew, run these three commands manually in Terminal. First, use `brew trust` to trust the SteinUpdater cask. `brew update` refreshes package information. `brew upgrade` upgrades Stein and installs SteinUpdater automatically.

```sh
brew trust --cask hawkiyc-research/tap/stein-updater
brew update
brew upgrade --cask hawkiyc-research/tap/stein
```

**Installed from a GitHub ZIP**

[Download the latest Stein ZIP](https://github.com/hawkiyc-research/Stein/releases/latest). Extract it and replace `/Applications/Stein.app`. Keep the settings folder intact. Copying the app alone does not register it with Homebrew. Even on 0.5.0 or later, ZIP-only installations need new downloads for future updates.

**Want Homebrew to manage your ZIP installation?** Check that the replacement is an official release with the same version and build number as the current cask. Keep Stein closed and run the commands below. If Homebrew reports a mismatch, stop and check your copy before proceeding.

```sh
brew trust --cask hawkiyc-research/tap/stein-updater
brew update
brew install --cask --adopt hawkiyc-research/tap/stein
```

In-app updates from 0.5.0 onward require Homebrew to manage both Stein and SteinUpdater. Reopen Stein, allow App Management for each app and background activity for Stein, then select Stein in the monitoring list.

**[Download the latest stable release · Apple silicon ZIP](https://github.com/hawkiyc-research/Stein/releases/latest)**

Stein is a universal update manager for Homebrew-installed apps, command-line tools and libraries on macOS. It checks for updates in the background even when the apps you track are closed. **Choose what to monitor, then decide what to install each time.** You can keep an image viewer up to date while leaving a compiler off your watch list. If an upgrade needs to change an unmonitored dependency, Stein asks first.

| Home · Check permissions and monitoring status | Available updates · Compare versions and select items |
| --- | --- |
| [![Stein home with both permissions allowed](Design/Screenshots/home-en.png)](Design/Screenshots/home-en.png) | [![Available updates showing installed and latest versions and an authorization notice](Design/Screenshots/updates-en.png)](Design/Screenshots/updates-en.png) |

These previews show Stein 0.3.6 with sample data. Click an image to enlarge it.

[Installation](#download-and-installation) · [First launch](#first-launch) · [Permissions](#checking-app-management-and-background-activity) · [Updates](#updates-and-reminders) · [Troubleshooting](#troubleshooting) · [Build from source](#build-from-source)

### Download and installation

- **Requirements** — The release ZIP is built for Macs with Apple silicon (M series) running macOS 14 or later. The binaries are arm64 only.
- **Install [Homebrew](https://brew.sh/) first.** If you already have Homebrew, run `brew --version` in Terminal to confirm. Stein looks for `/opt/homebrew/bin/brew` first, then `/usr/local/bin/brew`. It uses the first installation it finds.
- **Supported items** — Stein lists that Homebrew installation’s apps and other casks, requested formulae such as command-line tools, and their dependencies. Apps installed exclusively through the App Store, a DMG or another package manager are outside its scope.

#### Install with Homebrew

Use the [third-party tap maintained by hawkiyc-research](https://github.com/hawkiyc-research/homebrew-tap) to manage Stein itself through Homebrew. The first command trusts only the SteinUpdater cask and installs nothing. The second installs Stein and automatically includes its dependency, SteinUpdater. If Homebrew prompts for confirmation, check the source and package names before accepting.

```sh
brew trust --cask hawkiyc-research/tap/stein-updater
brew install --cask hawkiyc-research/tap/stein
```

Open Stein from Applications. Only the main app appears there. See the macOS first-launch note below.

#### Download the ZIP directly

1. Open the [latest release](https://github.com/hawkiyc-research/Stein/releases/latest) and choose `Stein-<version>.zip` under **Assets**, or [download the 0.7.1 ZIP directly](https://github.com/hawkiyc-research/Stein/releases/download/v0.7.1/Stein-0.7.1.zip). GitHub’s `Source code` archives are for building the app yourself.
2. Double-click the ZIP in Finder and drag the entire `Stein.app` bundle to Applications (`/Applications`). Keep the login agent and authorization helper inside the bundle. If you already have Stein, see [Upgrade an older version of Stein](#upgrade-an-older-version-of-stein).
3. Open Stein from Applications, choose what to track and set up both permissions as described below.

<details>
<summary>Verify the ZIP with SHA-256</summary>

The release notes for each version include the SHA-256 digest of its ZIP. For 0.7.1 saved to Downloads, run this command before extracting the archive. Compare the result with the [0.7.1 release notes](https://github.com/hawkiyc-research/Stein/releases/tag/v0.7.1). Stop if the values differ.

```sh
shasum -a 256 ~/Downloads/Stein-0.7.1.zip
```

</details>

> **If macOS blocks the first launch**
>
> From 0.5.0 onward, Stein.app and SteinUpdater.app have distinct bundle IDs and share a stable self-signed certificate. Neither app is notarized by Apple. macOS may block each separately at first launch or after an update. If Apple cannot verify the app, click Done. Check the source and release files. Only if you trust that copy, go to System Settings → Privacy & Security, click Open Anyway next to the blocked app and confirm Open. If the other app is blocked, check its name and repeat. Stop if macOS reports malware or damage. [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445)
>
> Open Anyway only affects launching the app. Check App Management separately for both apps, and Background Activity for Stein. If only the companion was blocked, return to Stein, check the indicators and retry unfinished updates.

### First launch

1. In **Items to monitor**, select the items you want to track. Use **Select All** or **Deselect All** as needed, then click **OK**. Closing this window before the first confirmation leaves setup pending for the next launch.
2. Save at least one item to return home. When all listed permissions show a green Allowed indicator, click Check for Updates. If an alert appears after restarting your Mac, [check current access and the notification](#app-management-alerts-after-approval).
3. To edit your list later, reopen Stein from Applications or Spotlight and click **Select Items to Monitor**. With at least one item selected, click **OK** to save and return home.
4. To pause, choose **Deselect All** and click **OK**. Dismiss **Monitoring paused**. Stein stays idle in the background, suspending checks and prompts about new installations until you save at least one item again.

### Check frequency and language

Open Stein and choose **Stein** in the macOS menu bar. A checkmark identifies each current choice. Stein remembers both choices across launches. Both submenus are available starting in Stein 0.4.0.

- **Stein → Update Check Frequency** defaults to **Daily**. **Weekly** checks on Monday and **Monthly** checks on the first of the month. All three run at 10 AM local time on your Mac. Changing the frequency keeps existing reminders and waits for the next scheduled check.
- **Stein → Language** adds Korean (한국어) in 0.7.0. Choose English, 繁體中文, Español, Deutsch, Français, 日本語, 한국어 or **Follow System** (default). Follow System uses your first preferred macOS language. All Chinese variants display Traditional Chinese. Unsupported languages fall back to English. Menus and windows switch immediately. SteinAskPass uses your choice at the next authorization prompt and SteinUpdater at the next update handoff.

### Checking App Management and background activity

The home window shows App Management and Background Activity separately. Check for Updates requires at least one monitored item and green indicators for all listed permissions. Each approved row keeps its description and hides its settings button.

- **App Management for SteinUpdater** applies to Homebrew installations. Both apps request permission automatically. If the updater is missing, confirm macOS allows it to launch, return to Stein and click Open Settings on its row. Standalone ZIP installations do not require this component.
- **App Management** lets Stein update the selected apps through Homebrew. After saving your first selection, follow the macOS prompts to open System Settings and allow the named apps under Privacy & Security → App Management.
- **Background Activity** lets Stein check periodically after login. Opening Stein manually checks the login agent through [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) and attempts registration if missing. Click Open Settings to go to General → Login Items if approval is required. Only you can re-enable an item you disabled. Use Retry Registration if registration is unconfirmed. If login files are missing or invalid, reinstall the complete `Stein.app` bundle.
- The login agent starts Stein at login and then exits. The main app handles ongoing checks.
- Depending on your macOS version, this page may be called **Login Items & Extensions**. It separates [Open at Login and App Background Activity](https://support.apple.com/guide/mac-help/mtusr003/mac). Stein starts through its background agent, `SteinLogin`. Check the background activity section. Adding the main app with the plus button is unnecessary and may open its home window at login.

While the home window is visible, all indicators refresh about once a second, even while you work in System Settings. Polling stops when Stein returns to the background, is hidden or minimized, or the Mac sleeps. Scheduled background checks continue independently. Check for Updates, Update and Retry Failed Items each recheck access before starting. If any required permission is missing or unconfirmed, the actions stay disabled. Click again after restoring access.

#### App Management alerts after approval

**You may see a macOS App Management notification no matter how you installed Stein.** This includes installations from Homebrew, a GitHub release ZIP or a build from source. When you first set up monitoring, Stein requests App Management access if you haven’t already made a choice. Even before you run an update, a Privacy & Security notification may say that macOS prevented `Stein.app` from modifying apps on your Mac.

**Why might I see two notifications with Homebrew?** Homebrew installs both `Stein.app` and `SteinUpdater.app`. macOS treats them as separate apps. Each requests App Management access independently, so you may see two notifications, one for each app.

**Why can an alert appear after approval?** macOS may create a notification before you grant access and first show it when you sign in again or restart your Mac. It can also display an earlier notification again. The banner alone cannot tell you whether access was revoked or an update failed.

1. **Check current access.** Open System Settings → Privacy & Security → App Management, then check the App Management indicators on Stein’s home screen. For Homebrew, check both Stein and SteinUpdater. If you installed Stein alone, for example from a ZIP, check only Stein.
2. **Clear old alerts after checking access.** If the switches are on, the indicators are green and say Allowed, and no update was blocked, click the date and time in the menu bar to open Notification Center. Click × on each matching old notification. You do not need to toggle permissions, reinstall or use Open Anyway again.
3. **Investigate recurring alerts.** If an alert returns after you clear it, an indicator stays off or an update is blocked, compare the alert time and app name with the update result. Enable only missing permissions. If macOS asks you to relaunch Stein, wait for the update to finish, quit with ⌘Q and open Stein again. If alerts persist with access enabled, [report the issue](https://github.com/hawkiyc-research/Stein/issues) with the time, your macOS and Stein versions and whether an update was running.

### Desktops and windows

- **Closing the home window** leaves Stein running in the background and hides its Dock icon. Stein has no menu bar icon. Look for `Stein` in Activity Monitor to confirm it is running.
- **Quit Stein** (⌘Q) ends the current session and stops scheduled checks until you open Stein again or the login agent starts it. Wait for any active batch to finish before quitting. If macOS requests a restart after a permission change, follow the system prompt.
- Stein reuses its main window throughout a foreground session. After switching desktops, click Stein in the Dock to return to that window. After Stein returns to the background, opening it again creates a new window. Mission Control settings and desktop assignments in the Dock can also affect how macOS switches desktops.

### Updates and reminders

**Routine background checks** run at most once per calendar day, week or month on the selected schedule. Weeks start on Monday in the Mac’s local time zone. At login or wake, Stein reads the saved schedule. It queries Homebrew only when a routine check, reminder or retry is due. If you are using Stein or updating packages, pending checks wait until Stein returns to the background. Stein never wakes a sleeping Mac.

One catch-up covers all missed checks and counts toward the current day, week or month. For example, if you miss Monday’s weekly check and start your Mac on Tuesday, Stein checks on Tuesday and again the following Monday at 10 AM. If the Mac stays off all week and starts the following Monday at 6:30 AM, Stein checks at 6:30 AM and skips 10 AM that day.

New installations, upgrades without a saved schedule and resumed monitoring start with the next scheduled slot. Manual checks, due reminders and one retry 15 minutes after a failed source check can run outside the routine schedule. Simultaneous checks share a single query. Future reminders keep their original deadlines.

**Manual checks** include snoozed items. If everything is current, click **OK** to return to the background. A successful background check with no updates stays silent.

1. **Review new installations.** Before each check, Stein asks whether to monitor newly installed items one by one. Closing a prompt means **Don’t Monitor**. You can change your choice later on the home screen.
2. **Choose this batch.** When updates are available, Stein appears in the Dock and opens **Available updates**. Compare the **Installed** and **Latest** columns and deselect anything you want to skip. **Update** requires a selection and both permissions. Skipped items get a 24-hour reminder unless they were upgraded as dependencies.
3. **Review the impact.** Stein previews dependencies and asks for approval where needed. Save your work before letting it quit an app. If administrator approval is required, check the package name in SteinAskPass.
4. **Check the results.** **Update progress** shows each item’s status. When the batch finishes with no outstanding failures or manual steps, click **OK** to return to the background. You can retry failed items separately.

To defer the whole list, click **Cancel** or close **Available updates** and choose a reminder.

| Option | When Stein will remind you |
| --- | --- |
| Remind me in 1 hour | One hour from confirmation. |
| Remind me tonight (20:00) | At 20:00 local time. Disabled from 20:00 onward. |
| Remind me in 24 hours | The default. Closing the reminder window always applies 24 hours. |
| Remind me when a new version is available | When a monitored item gets a newer version or its first available update, the whole batch reappears, subject to any separate timed reminders. |

For example, defer Tendedero and XnView MP until a new version. Once either gets another release, both reappear if still outdated. If a newly monitored tool like wget gets an update first, all three appear. Items on separate timed reminders stay hidden until their deadlines.

### Dependencies and failures

Stein uses the [Homebrew CLI](https://docs.brew.sh/Manpage) to refresh sources with `brew update` and check named items with `brew outdated`. Cask checks use `--greedy` to include self-updating and unversioned casks. Refreshing can update Homebrew itself and its shared metadata. Stein starts installing selected items only when you click **Update**. Stein previews changes and runs `brew upgrade` separately for each selected target. Required monitored dependencies appear in the details. Changes to unmonitored dependencies require one-time approval and leave your monitoring choices intact. Declining defers affected targets until the next version.

Suppose A and B both need to upgrade a shared dependency F. The outcome depends on whether A is still using F.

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
- Finder and Quick Look can keep extensions running after an app quits. Starting in 0.7.1, Stein proceeds if the only remaining processes are the app’s confirmed Finder Sync, Quick Look preview or thumbnail extensions. You can leave Finder open and the extensions enabled. The main app, other background jobs and unidentified processes still block the update.
- Stein compares Homebrew paths, running apps and macOS application registrations. Different installations with the same bundle ID block the affected upgrade and display the paths. Stale registrations and symlinks to the same app do not count. A closed, unregistered copy may escape detection.
- With approval, Stein uses the [Docker Desktop stop command](https://docs.docker.com/reference/cli/docker/desktop/stop/) and checks for remaining processes within the same 90-second deadline. If processes remain, confirm that containers can be interrupted before quitting Desktop normally. Containers follow their own [restart policies](https://docs.docker.com/engine/containers/start-containers-automatically/) when Desktop reopens.
- After the batch, Stein reopens only apps it asked to quit and verified had exited, once per installation. It skips apps that were initially closed or have already reopened.
- Before reopening a new build, Stein verifies the signature and checks the installation path, bundle ID and signing identifier. If either build has an Apple Team ID, both must have the same Team ID. Only when both builds lack a Team ID does Stein compare the SHA-256 fingerprints of their signing certificates. A missing certificate or a different fingerprint keeps the new build closed.
- After a failed or deferred update, Stein reopens only the original build with the same version and code directory hash. If verification fails, Stein displays a notice. A launch warning never triggers another installation.

### Updates requiring sudo

In the packaged app, known updates requiring administrator privileges remain selectable and carry a warning. After you approve an upgrade, Homebrew can use [SUDO_ASKPASS](https://docs.brew.sh/Manpage#environment) to let sudo invoke the bundled SteinAskPass window. Check that the package matches the intended update. Hold the reveal button to see the masked password. Background checks and previews cannot request a password.

Each upgrade has its own authorization session. When input is needed, the progress view identifies the item and shows “Waiting for authorization”. SteinAskPass runs separately. Look for the purple `>_` badge on the lower right of its beer mug in the Dock. Click that icon or choose “Show Authorization Window” in Stein to return to the existing prompt. SteinAskPass exits after confirmation or cancellation. Closing the prompt or pressing ⌘Q in SteinAskPass cancels the request.

**If you cancel authorization, Homebrew may already have started removing the previous version or installing dependencies.** Stein defers the item for 24 hours and rechecks receipts once Homebrew exits. Cancellation does not guarantee rollback. Review any installation warning.

The standalone tool sends input directly to sudo. The Stein app observes only helper status. The tool keeps passwords out of files, preferences, arguments, environment variables and logs. It wipes the transmission buffer and exits. The input control and operating system may hold temporary copies.

Manual instructions remain available when the helper is missing, cannot be verified or sudo is disabled. Wait for Stein to finish and confirm that any related work can be interrupted. Open Terminal and run the displayed command, for example `brew upgrade --cask fuse-t`. Let Homebrew request authorization for the steps that require it. Avoid adding sudo before brew. See [Homebrew’s explanation of privileges](https://docs.brew.sh/FAQ#why-does-homebrew-say-sudo-is-bad).

Use Check for Updates from the Stein home window to refresh the results after the manual upgrade.

### Data and limitations

- Stein checks App Management through a private macOS TCC interface. A short-lived child process checks its own status without reading the TCC database or requiring Full Disk Access. If an OS change breaks that interface, Stein reports the status as unavailable and disables those actions.
- Stein stores the check frequency, language, next and last routine check dates, and retry state in its macOS preferences. Stein saves the monitoring list and pending reminders in `~/Library/Application Support/Stein/monitoring.json`. Reminders survive a restart. Stein clears each reminder when it verifies the upgrade, finds no update for that item or you stop monitoring it.
- Checks can contact Homebrew, configured taps and upstream sources. Unversioned casks may require downloads to compare content. Without a comparable version, an item cannot trigger the next-version reminder on its own.
- Process detection relies on readable executable paths, app identifiers and Homebrew receipts. Interpreter-hosted jobs, dynamically loaded libraries in external software and some restricted services may escape detection. Avoid concurrent Homebrew changes during updates.
- Preview parsing depends on Homebrew output. Unclear plans stop the affected operation. Installers requiring an interactive terminal or additional privileges can fail. Stein preserves pins. Package publishers control installer scripts.

### Troubleshooting

| Symptom | What to check |
| --- | --- |
| Privacy & Security alerts after a restart despite approval | [Check current access, clear old notifications and investigate recurring alerts](#app-management-alerts-after-approval). |
| Check for Updates is disabled | Select at least one item and check each indicator. If macOS requested a restart, quit Stein completely and open it again. |
| An app is missing from the list | Check `brew --prefix` and `brew list --versions`. On a Mac with two Homebrew installations, compare the prefix with Stein’s search order above. |
| An app window closed but the update is still waiting | A helper may still be running. Look up the reported name and PID in Activity Monitor, resolve save prompts and quit the app or helper normally. |
| Waiting for authorization | Click **Show Authorization Window** on the progress screen or click SteinAskPass in the Dock. |
| A source could not refresh | Check the connection and the affected tap. Results may include only the sources that responded. Run **Check for Updates** again when the source is available. |

If the problem persists, open a [GitHub issue](https://github.com/hawkiyc-research/Stein/issues) with the Stein, macOS and Homebrew versions, package name, reproduction steps and a redacted error message. Omit passwords, credentials and access tokens.

### Updating or removing Stein

**Homebrew installations** — Starting with 0.5.0, SteinUpdater appears under Stein in the monitoring and update lists. Select Stein once to track, upgrade or defer the pair. The components have independent versions. Stein finishes other items first and updates only outdated components. Stein stays open for a companion-only update. If both need updates, Homebrew replaces the stopped companion first. Whenever Stein needs an update, the installed compatible SteinUpdater verifies its permission, takes over, waits for Stein to quit, upgrades it through Homebrew and reopens it with the batch results. Launching SteinUpdater by itself does nothing.

When moving from an older ad hoc build or changing signing identities, macOS may request fresh approval even if the previous switch still looks enabled. If SteinUpdater upgraded but Stein stopped, leave and reopen App Management in System Settings, allow the new SteinUpdater, then click **Retry Failed Items** in Stein. Completed components are left in place. If Stein cannot reopen, inspect both casks in Terminal.

**Removing a Homebrew installation** — To uninstall, disable background activity, quit Stein and run `brew uninstall --cask hawkiyc-research/tap/stein hawkiyc-research/tap/stein-updater`. Omit `--zap` to keep settings.

**Updating a ZIP installation** — Download the ZIP from the [latest release](https://github.com/hawkiyc-research/Stein/releases/latest). Wait for the current batch to finish and quit Stein with ⌘Q. Extract the ZIP, replace `/Applications/Stein.app` and reopen it. Check your monitoring count and both permissions. Keep the settings file outside the app intact. To back up the monitoring list and pending reminders, copy `~/Library/Application Support/Stein/monitoring.json` while Stein is closed. This backup excludes the language, check frequency and routine schedule stored in macOS preferences.

**Removing a ZIP installation** — Disable Stein’s background activity in System Settings → General → Login Items, quit Stein and move `Stein.app` to the Trash. Keep the settings folder if you want to reuse it after reinstalling. Homebrew and the software it manages remain installed.

### Build from source

The build produces separate apps and ZIPs. Development builds can use ad hoc signing. The handoff test requires a macOS 15 or newer build host and creates a separate short-lived certificate for all builds in one run.

**Maintainers** manage versions and build numbers in `Packaging/Info.plist` and `Packaging/SteinUpdater-Info.plist` independently. Both components must support handoff protocol 1. On the Mac holding the release identity, run `STEIN_SIGNING=release STEIN_COMPONENT=stein bash Scripts/package.sh`. Set the component to `stein-updater` for the companion or `both` for both archives.

Stein and SteinUpdater share the encrypted release identity at `~/.release-signing/Stein.p12`. The directory has mode `0700`. On creation, the signing script makes the file readable only by its owner (`0400`) and sets the macOS `uchg` flag. The password stays in the login keychain. Release builds verify permissions, the lock and the public fingerprint in `Packaging/ReleaseSigner.sha256`. Restore the original identity if the key is missing or verification fails. Keep separate secure backups of the key and password.

Publish `Stein-X.Y.Z.zip` under `vX.Y.Z` and `SteinUpdater-A.B.C.zip` under `updater-vA.B.C`. Leave “Set as the latest release” unchecked for the companion so the download link keeps pointing to Stein. Each release syncs only its own cask.

With the matching `homebrew-tap` checkout beside this repository, run `bash Scripts/test-handoff.sh` in a logged-in macOS session. It requires a cloneable Homebrew Git installation and App Management approval for both Lab identities. It downloads Homebrew metadata, uses a private Homebrew installation in `~/Applications/stein-dual.*` and keeps build artifacts in `/private/tmp/stein-dual.*`. The lab simulates login registration to avoid adding a login item. Both test apps request real App Management access. When finished, quit the test apps, remove the two Lab grants and clean up the test directories.

Use Xcode developer tools with the macOS SDK, Swift 5.9 or later and `iconutil`. No third-party Swift packages are required.

```sh
git clone https://github.com/hawkiyc-research/Stein.git
cd Stein
swift build
swift test
bash Scripts/package.sh
```

Use the packaged `dist/Stein.app` for normal operation. The bare executable from `swift build` lacks the complete bundle layout for login, authorization and resources. The packaging script assembles and verifies the app. Drag it to Applications to install it. Use `STEIN_SIGN_IDENTITY` for signing and `STEIN_BUILD_JOBS` for build parallelism. At runtime `STEIN_WORKERS` caps concurrency. CPU, available memory and service limits further constrain concurrent reads. Upgrades sharing a Homebrew prefix run serially.

<details>
<summary>Optional tests and interface previews</summary>

The optional local checks below read receipts, query versions and run dry runs. They can use the network and Homebrew cache, without installing packages. Debug previews use sample data, skip login registration and leave production settings untouched.

```sh
STEIN_LOCAL_CHECK=1 swift test
.build/debug/Stein --render-examples -AppleLanguages '(en)' .build/Previews/en
```

On a logged-in Mac, `STEIN_TEST_APP_SESSIONS=1 swift test --filter SessionTests` builds a temporary app and tests multiple instances, embedded and adjacent helpers, refusal, new launches during shutdown and a single relaunch. If Docker Desktop is installed, `STEIN_TEST_LOCAL_DOCKER=1 swift test` verifies its signature, stop tool and active instance grouping without starting or stopping Docker.

Run `STEIN_LOCAL_CHECK=1 swift test --filter AuthorizationTests` to check the helper metadata through the installed `brew ruby` launcher. The test disables sudo and does not prompt for a password or upgrade packages.

Set `STEIN_TEST_SESSION_ROUNDS=40` to repeat the two-instance quit and single relaunch cycle for the same fixture. The default is one cycle and the limit is 40. Run `swift test --filter QuitCheckTests` to simulate incomplete process information during shutdown without launching an app.

With the target app closed and its extensions running, use `STEIN_TEST_EXTENSION_CASK=example swift test --filter FinderIntegrationTests` to check the receipt and live processes. Replace `example` with the cask token. Optionally set `STEIN_TEST_EXTENSION_PIDS` to a comma-separated list of extension PIDs. These checks do not start or stop apps or run a Homebrew upgrade.

Run `swift test --filter 'CheckScheduleTests|SchedulePreferencesTests'` to verify persistence across launches, both missed-Monday scenarios, login and wake timers, calendar boundaries, time zones, daylight saving, retries and reminders. In a logged-in Mac session, `STEIN_TEST_APP_SESSIONS=1 swift test --filter ApplicationMenuTests` uses isolated preferences to verify menu actions, window state and persistence.

Run `swift test --filter PermissionMonitorTests` to test permission changes and delayed responses. In a logged-in Mac session, run `STEIN_TEST_APP_SESSIONS=1 swift test --filter PermissionWindowTests` to check selection, idle behavior and revocations. Both suites use simulated permissions and leave System Settings unchanged.

Run `STEIN_TEST_APP_SESSIONS=1 STEIN_TEST_QUIT_DEADLINE=1 swift test --filter SessionTests` to exercise the full 90-second deadline. A fixture helper refuses to exit after its main app closes. The test confirms that Stein waits for the shared deadline before reporting the timeout. Routine tests use a shorter deadline.

</details>

See the [requirements and acceptance criteria](Design/Stein-requirements.md) and [interface design](Design/Stein-interface.md).

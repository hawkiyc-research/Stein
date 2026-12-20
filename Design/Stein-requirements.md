# Stein · 產品需求與驗收規格

**2026-12-20 · 開發版 / Development build**

本文件列出程式的行為與驗收情境。實際的安裝方式、測試與限制請見 [README](../README.md)。英文版接在中文版之後。

## 繁體中文

### 第一版決策摘要

| 主題 | 決策與理由 |
| --- | --- |
| 問題與使用者 | 用 Homebrew 管理 Mac 的使用者可能很少開啟某些 App，容易錯過更新。開發工具與函式庫則可能需要維持特定版本。 |
| 核心價值 | 使用者決定長期監控哪些項目，再逐批選擇要升級的項目。Stein 在背景查詢，透過 Homebrew 處理已同意的升級，減少手動下載安裝檔的操作。 |
| 第一版範圍 | 繁中與英文原生視窗、首次設定、新安裝詢問、手動與背景檢查、延後提醒、相依套件明細與授權、確認程式退出、更新進度、結果驗證與失敗重試。 |
| 排除方案 | 全量自動升級會影響刻意保留的開發環境。跨套件管理器更新、手動覆蓋同名 App 與自行架設推播服務均超出第一版範圍。 |
| 限制與風險 | 依賴本機 Homebrew、可用的套件來源與 macOS 背景執行權限。升級前檢查共用相依套件與執行中的程式。保護仍在使用的套件，延後會動到它們的升級。關閉逾時的目標列為失敗，其他獨立更新繼續。 |
| 驗收重點 | 在監控清單確認零項會停查。在更新清單未勾選任何項目時，「更新」反灰。已監控的必要相依套件只列明細，未監控的須先同意。更新完成、前景查無更新與跳過全部三條流程均按第 3 節規則退回背景並隱藏 Dock 圖示。 |
| 實作順序 | 先用唯讀查詢驗證清單與版本，再驗證介面、提醒與選擇保存，接著在隔離環境測試升級，最後驗證登入、喚醒與錯誤復原。 |

### 1. 使用情境與範圍

使用者在 Mac 上透過 Homebrew 管理不常開啟的 App、命令列工具與函式庫。即使目標程式一直關閉，Stein 也會檢查使用者勾選監控的項目，在需要選擇時顯示視窗，使用者按下「更新」才透過 Homebrew 安裝。Tendedero 與 XnView MP 是兩個驗收案例。監控選擇頁從本機 Homebrew 動態取得完整安裝清單。只有監控中的項目可獨立觸發提醒。

- **第一版可選擇監控**所有已安裝的 Formula、Cask、相依套件、CLI 與既有第三方 Tap 的項目。顯示名稱及 Homebrew 可提供的目標版本。保留原有安裝來源、使用者設定及版本鎖定。
- **第一版範圍外**包括非 Homebrew 安裝的軟體、跨套件管理器升級、無人同意就安裝套件、擅自解除鎖定、刪除 Homebrew 管理範圍外的同名 App、代管密碼及自行架設推播伺服器。
- **圖示**採用[第二輪 D](Stein-concepts-02.png)的深綠底、像素啤酒杯與雙上箭頭。[獨立 PNG](Stein-D.png)與[設計紀錄](Icon-design.md)供後續製作使用。
- **名稱與介面**採用 Stein。[Stein](https://www.dictionary.com/browse/stein) 在此取德式啤酒杯之意，與 D 版圖示呼應。所有視窗延續精緻的復古像素風格。沿用第一版山林與小酒廠橫幅，保留拱窗內原版的銅製麥汁煮沸鍋。標題插畫、狀態圖案與按鈕保留像素細節，繁中與英文內文使用清晰的系統字體，版本號以等寬數字對齊。狀態同時使用文字與圖示。參考[視覺設計與概念圖](Stein-interface.md)。

### 2. 監控項目與啟動方式

**監控清單**決定哪些已安裝項目可以觸發檢查和提醒，跨啟動保存。**本次更新清單**只決定這一批要升級什麼。兩個視窗各自提供「全選」「全不選」。在更新清單取消勾選或延後，保留原監控設定。

| 入口 | 視窗與操作 | 確定後的行為 |
| --- | --- | --- |
| 安裝後第一次開啟 | 顯示 Dock 圖示，直接開「監控項目選擇」。從本機列出可監控的 Homebrew 項目。左下「全選」「全不選」，右下「確定」。即使選了零項也可按確定。 | 記錄完整清單與選擇。有勾選時回主畫面，保留 Dock 圖示。零項時顯示「已暫停監控」。 |
| 已設定後手動點選 Launchpad 或 App 圖示 | 顯示 Dock 圖示和主視窗。左下「選擇程式要監控的項目」，右下「檢查更新」。即使 Stein 已在背景執行也使用相同入口。 | 開啟主視窗本身不發動更新查詢。兩個按鈕各自進入下列流程。 |
| 主視窗 → 選擇程式要監控的項目 | 開啟同一個「監控項目選擇」視窗，帶入已儲存的勾選，並更新本機安裝清單。 | 儲存選擇，沿用首次設定的返回流程。確認清單不會啟動前景更新檢查。 |
| 主視窗 → 檢查更新 | 至少監控一項，且 App 管理和背景執行都已允許時才能按下。先處理新安裝項目，再顯示「正在檢查更新」。手動檢查包含監控清單內已延後提醒的項目。 | 有更新就顯示本次可更新清單。成功查完且沒有更新，顯示「沒有需要更新的 App／套件」及右下角「確定」。 |
| 已設定後登入、喚醒或排程到期 | 有監控項目時先核對排程、提醒與重試，僅在到期時查詢。正常登入和喚醒不重跑首次設定。 | 先在前景詢問新安裝項目是否加入監控。之後只在有符合提醒條件的更新時顯示更新清單。 |

#### 首次設定與停查

| 使用者操作 | 這次的結果 | 下次啟動 |
| --- | --- | --- |
| 首次設定未按「確定」就關閉 | 不儲存草稿、不啟動檢查 | 再次顯示「監控項目選擇」 |
| 全不選後按「確定」 | 儲存空清單並說明背景待命，按右下「確定」或關閉視窗後隱藏 Dock 圖示 | 持續停查，不再要求首次設定，直到使用者手動勾選項目並確認 |
| 勾選至少一項並按「確定」 | 完成設定，回主畫面顯示監控數量和兩項權限，等使用者按「檢查更新」 | 沿用已儲存的選擇 |
| 修改已完成的設定時未按「確定」就關閉 | 保留原有監控清單與停查狀態 | 沿用上次已確認的設定 |

**已確認的空清單優先。** 重新啟動、登入、喚醒、排程與舊提醒到期都不能解除停查。停查期間略過自動盤點、新項目詢問、來源刷新、版本檢查、升級及提醒。使用者仍可從 Launchpad 進入主視窗，再開啟選擇頁讀取本機完整清單。主視窗顯示「尚未選擇監控項目」並將「檢查更新」反灰。不能把未執行的檢查顯示為「沒有需要更新的 App／套件」。

#### 每次檢查前先辨識新安裝項目

1. **建立已知清單。** 首次確認時，記住選擇頁列出的全部已安裝項目，包含沒有勾選的項目。後續從選擇頁按「確定」也視為已對該頁所列項目做出選擇。沒有按「確定」就不覆蓋既有選擇。
2. **先比對，再查版本。** 監控已啟用時，每次背景或手動更新檢查前，先讀取本機安裝清單，找出新增的 Formula、Cask 及相依套件。按項目身分比對，即使移除一項又新增一項，總數未變也能辨認。既有項目只改版本時，不重問監控意願。
3. **先詢問。** 若有新項目，Stein 顯示 Dock 圖示並要求切至前景，用實際名稱詢問，例如「是否要監控 XnView MP？」左下「不監控」，右下「監控」。即使尚無更新也必須先詢問。畫面不顯示終端機。
4. **保存每項決定。** 按「監控」即加入長期清單並納入這一輪版本檢查。在「偵測到新安裝的項目」視窗，**按左上角紅色關閉鈕等同按「不監控」**。立即將目前顯示的項目記為已知但未監控，之後不再詢問同一項目。這個決定只適用於目前這一項，使用者仍可在「監控項目選擇」手動勾選。兩種選擇都不會直接安裝更新。
5. **回到原本的流程。** 新項目處理完畢後才刷新來源並查詢監控項目的版本。由背景觸發時關閉詢問視窗、隱藏 Dock 圖示，繼續背景檢查。有符合提醒條件的更新才再顯示更新清單。由手動操作觸發時則留在前景顯示進度及結果。既有延後提醒的時間不會因詢問而重設。

**建議的邊界處理。** 多個新項目共用一個視窗，逐項顯示名稱及進度，例如「第 2 項，共 3 項」。每個決定立即保存，再詢問下一項。若顯示詢問時又發生喚醒或排程事件，沿用目前視窗，不重複彈出。若盤點失敗或資料不完整，保留上次成功的清單與所有決定，避免把既有項目全部當成新安裝。

**清單完整性。** 先列出本機已安裝的全部項目，再以安裝紀錄標示類型及是否為相依套件。分組查詢若少列項目，保留完整清單中的紀錄。無法確認分組時標示「未分類」，不可默默消失。分類與排序不能改動使用者勾選。

**清單分組建議。** 選擇頁可按 Cask、直接安裝的 Formula、相依套件分組，讓使用者在同一份清單中選擇。分組只影響顯示，不推定使用者已同意更新。

**前景視窗與桌面。** 進入前景後，在退回背景前重用同一個 Stein 主視窗。子視窗依序附在主視窗上。點選 Dock 應回到既有視窗，避免移到其他桌面或顯示在所有桌面。退回背景後再次開啟，建立新的主視窗。

**授權視窗。** SteinAskPass 以內嵌的獨立 App 執行。等待授權時有自己的 Dock 圖示和一般視窗，可單獨切換。進度頁指明目前等待的項目，提供「重新顯示授權視窗」。只喚回屬於該次更新、已通過路徑及程序來源檢查的現有程序。禁止經由該按鈕另開授權程序。各項目使用獨立識別碼。視窗關閉、取消或結束授權工具均視為取消，回報狀態後結束工具。不得傳送輸入內容給 Stein 主程式。

**原生授權。** Stein 只對使用者核准的實際升級設定 [SUDO_ASKPASS](https://docs.brew.sh/Manpage#environment)。主程式與 Homebrew 維持一般使用者權限，背景查詢和預覽禁用 sudo。授權工具無法使用時保留單項手動更新指引。

獨立工具應核對呼叫來源與輸出管道，顯示目標套件、遮蔽的密碼欄、「按住顯示」、右下「取消」和「確認」。輸入欄上方固定顯示「使用者取消授權時，Homebrew 可能已經開始移除舊版或安裝相依套件。」工具只透過 sudo 建立的管道傳回密碼，不寫入檔案或日誌。傳送緩衝區用完即清除。主程式只接收狀態。

### 3. 更新與提醒視窗

| 情境 | 可觀察的行為 |
| --- | --- |
| 檢查更新頻率 | 在「Stein → 檢查更新頻率」直接選「每天」（預設）、「每週」或「每月」。僅顯示頻率名稱及勾號。依 Mac 當地時間每天、每週一或每月 1 日上午 10 點檢查。變更時保留已有的提醒與重試。 |
| 語言 | 在「Stein → 語言」直接選 English、繁體中文或「跟隨系統」（預設）。系統首選中文時使用繁體中文，其他語言使用英文。切換時保留目前視窗、勾選項目及未回答的問題。下次啟動的 SteinAskPass 沿用選定語言。 |
| 偏好保存 | 兩項選擇均跨啟動保存。主畫面維持原樣，不另開設定頁面。 |
| 背景 | 在「系統設定」的背景活動清單可辨認 Stein。平時不顯示 Dock 或選單列圖示，不開檢查進度視窗。若沒有新安裝項目待確認，也沒有到期的更新提醒，就保持安靜。 |
| 開機與喚醒 | 每次登入或喚醒先核對已保存的排程。每個日曆日、週（週一起算）或月最多一次例行檢查。錯過多期只補查一次，計入當期。到期提醒與重試仍獨立執行。睡眠中不使用高效小睡，不要求系統喚醒。 |
| 選擇更新 | 有符合提醒條件的更新時顯示 Dock 圖示並要求切到前景。每列顯示名稱與最新版本，可由 Stein 升級的項目提供勾選框。「全選」略過需要手動更新的項目。左下「全選」「全不選」，右下「取消」「更新」。 |
| 「更新」按鈕 | 沒有勾選任何項目時，「更新」立即反灰且不能送出。按「全不選」或手動取消最後一項勾選都適用。重新勾選至少一項才恢復可按。僅取消勾選不會關閉視窗或開啟提醒。 |
| 取消 | 「取消」在零項勾選時仍可按。按「取消」或選擇視窗的紅色關閉鈕會關閉清單，再開提醒視窗。 |
| 提醒 | 使用下拉選單與右下角「確定」。按確定儲存選擇。按紅色關閉鈕一律套用 24 小時，即使下拉選單曾改成別的選項。退回背景，隱藏 Dock 圖示。 |
| 部分更新 | 本批未勾選且未連帶更新的監控項目自動延後 24 小時。 |
| 已監控的必要相依套件 | 若更新 A 必須一併升級已監控的 B，在明細列出「更新 A 將一併升級 B」。即使未單獨勾選 B 也不再詢問相依授權。若升級 B 會影響仍在使用的程式，優先適用下方的共用相依保護規則。 |
| 未監控的必要相依套件 | 升級 A 必須連帶升級未監控的 B 時，先列出 A 與 B 的關係、B 的已裝版本及目標版本。取得明確同意後才可一起升級。同意只限本次，B 維持未監控。拒絕或關閉授權視窗時保留 B，不關閉 A，將 A 及其他必須連帶升級 B 的本批目標列入「下一版本更新時提醒我」。無關項目繼續。 |
| 相依決定順序 | 先找出可能受影響的已安裝項目，排除會干擾本次不準備關閉之程式的升級。剩餘項目共用同一個未監控相依升級時合併詢問。取得所需同意後才要求關閉程式。若版本或相依範圍改變，須重新評估，原同意不涵蓋新增異動。 |
| 正在執行 | 使用者按「更新」後，關閉選擇頁並顯示逐項進度。對仍可更新且正在執行的目標提供「稍後提醒」與「關閉 App」。詢問視窗位於 Stein 其他視窗之上，後出現的在最上層。使用者選擇延後時，撤下尚未送出退出要求的相關詢問視窗，保留無關項目。 |
| 安全關閉 | 「稍後提醒」直接延後 24 小時。「關閉 App」只請求正常退出。先確認仍要升級的目標確實停止，安裝前再次查核。禁止強制結束、代選存檔或捨棄變更。 |
| 更新進度 | 逐項列出進度和結果，區分成功、失敗、延後及維持原版本。所有保留在本批的更新目標經驗證成功前，右下角「確定」維持反灰。成功後按確定回背景。 |
| 更新失敗 | 保留成功結果，列出失敗原因。「確定」維持反灰。「重試失敗項目」只重查失敗目標及其必要相依與執行狀態。「稍後處理」將失敗項目延後 24 小時。兩者均保留其他項目的既有提醒。 |

#### 保護仍在使用的共用相依套件

假設 A 和 B 都使用 F，升級 B 需要變更 F。即使更新清單只勾選 B，仍須查核正在使用 F 的 A。F 已受監控、已獲本次授權或單獨被勾選時，同樣適用。

1. **檢查影響範圍。** 比對本次每個目標實際需要變更的套件，以及執行中程式使用的直接與間接相依套件。檢查範圍包含未勾選、已延後及未受監控的程式。若只共用 F 而本次不會升級、重裝或改動 F，也沒有其他衝突，B 可以繼續。
2. **保護 A 的工作。** 若 A、B 均可更新，使用者正在使用 A 而未勾選它，或勾選後選擇「稍後提醒」，A、B 均延後 24 小時，F 維持原版本。若 A 不在監控清單或無更新，仍要保護 F，但不替 A 新增提醒。此時即使已同意升級 B，也不執行任何會變更 F 的升級。不要求使用者為了更新 B 而關閉已跳過的 A。
3. **重新檢查。** 每次決定、退出結果及實際安裝前，重新評估剩餘項目。若另一項升級會經由間接相依變更 F，亦須延後。保留不影響 A、B、F 的獨立更新。只有能確認安全的項目才交給 Homebrew，避免一批指令連帶改到受保護的套件。

#### 關閉逾時與未儲存文件

- 每個獲准關閉的 App 各自計時。從 Stein 開始處理該 App 的關閉要求起，所有主實例及輔助程式共用 **90 秒**。等待使用者按「關閉 App」的時間不計入。
- 已獲准且收到退出要求的實例若在查核途中失去部分識別資訊，暫停後續關閉及升級，於原期限內最多用 0.5 秒重新查核。只有取得完整且一致的結果才能繼續。發現新實例、程序編號重用、識別資訊衝突或持續無法確認身分時，停止並延後受影響的更新。
- 等待期間顯示剩餘工作類型與時間上限。到期仍未確認退出時，停止等待並將該目標標為關閉逾時。列出可查到的剩餘程序名稱，保留程式與對話框，禁止強制結束或自動回應，不開始該目標的升級。
- 若 A 逾時，仍須保護 F。需要變更 F 的 B 延後 24 小時，A 留在失敗清單。A 之後才退出也不會自動續跑已失敗的升級。選擇「重試失敗項目」時重新查核，不自動重跑 B 或已成功的項目。
- 若 A 已正常退出，接著才因下載或安裝失敗而停止，顯示 Homebrew 對 A 回報的錯誤。Homebrew 自行決定網路逾時和重試，90 秒僅適用於關閉程式。重新核對執行狀態、安裝紀錄及相依計畫。若沒有其他阻擋，B 可繼續升級 F。若 F 已完成升級則驗證結果，避免重複安裝。

#### 多個工作階段與重開

- 單一 App 實例有多個視窗、專案或連線時，關閉前提醒使用者保存工作。由 App 自行還原工作階段。禁止重播命令、啟動參數與連線資訊。
- 同一份 App 的所有主實例合併成一次確認，顯示實例與輔助程式數，逐一要求正常退出。比對 PID、啟動時間、實際路徑和識別碼。出現新主實例時，停止後續關閉要求，延後相關升級 24 小時並保護共用相依套件。已送出的要求無法撤回。
- 先等主程式結束子程序，再核對輔助程式的路徑、簽章與歸屬。名稱只用於辨認候選。若主程式已退出但子程序未結束，列出其名稱和 PID。內嵌輔助程式不單獨重開。每份主程式整批結束後最多重開一次。
- Docker Desktop 在使用者同意後，以經簽章驗證的內建停止工具正常退出。提醒本機容器可能中斷，命令與退出查核共用 90 秒，不強制停止。
- 本批所有更新處理完畢後，僅重開 Stein 要求且確認已退出的 App。成功升級須核對已驗證的安裝、路徑、識別碼與簽章身分。失敗與延後時只允許完整、未改變的原版。已在執行的 App 不再啟動。重開警告與更新失敗分開記錄，禁止因重開失敗重裝成功項目。

#### 各視窗何時退回背景並隱藏 Dock 圖示

| 情境 | 對應視窗 | 退回背景的時機 |
| --- | --- | --- |
| 更新完成 | 「更新進度」視窗 | 本批全部更新驗證成功後，按同一視窗右下角的「確定」。不另開完成視窗。 |
| 前景檢查沒有更新 | 「沒有需要更新的 App／套件」結果視窗 | 按右下角「確定」。背景檢查無更新時不顯示此視窗。 |
| 在選擇頁跳過所有更新 | 「選擇更新」視窗 →「提醒時間」視窗 | 在「選擇更新」按「取消」或紅色關閉鈕後，維持前景並顯示提醒選單。在「提醒時間」按「確定」儲存選擇，或按紅色關閉鈕套用 24 小時後提醒，才退回背景。 |
| 按「更新」後所有項目都已有延後規則，且沒有失敗項目 | 「更新進度」視窗 | 儲存各項提醒後直接退回背景，不再詢問提醒時間。若有關閉逾時等失敗，保留失敗處理視窗。 |

### 4. 提醒規則

| 選項 | 排程 |
| --- | --- |
| 一小時後提醒我 | 自確認時間起算一小時 |
| **今天晚上 (20:00) 提醒我** | Mac 當地時間當天 20:00。到達或超過 20:00 後保留完整文字並反灰。視窗若跨過 20:00 要立即重算。 |
| **24 小時後提醒我** | 預設。自確認起算 24 小時，跨過重開機與睡眠仍保留原截止時間。 |
| 下一版本更新時提醒我 | 記住目前整批監控項目及候選版本。任何一項有後續版本，或有其他已監控項目首次可更新，就重新列出目前所有已監控且可更新的項目。 |

**提醒觸發與清單內容分開判斷。** 同一批候選版本重複查到時維持安靜。單純移除一個項目、清單重新排序、檢查失敗都不構成新版本。取消監控後不再為該項目彈出舊提醒。按「檢查更新」可查看全部已監控的更新。建議只在使用者確認操作時重設提醒，檢查本身不延後原有時間。

**不同原因各自記錄。** 拒絕未監控的必要相依升級時，沿用「下一版本更新時提醒我」的觸發規則，記住當下已監控候選版本。原版本不因經過 24 小時或重新啟動而再次觸發。若 A 有後續版本，或其他已監控項目符合新版本條件，仍顯示完整可更新清單。未監控的 B 自己改版不觸發提醒。下次再選 A 時，若仍需升級未監控的 B，就重新徵求同意。共用相依造成的 24 小時延後與此規則分開儲存，互不覆蓋。

| 操作 | 預期 |
| --- | --- |
| 完整安裝清單有一項未被相依套件篩選列出 | 該項仍可以勾選，分類可由收據補足。變更分組或排序不遺失選取狀態 |
| 新安裝後第一次開啟，勾選 A、B 並確認 | 先出現監控選擇頁，確認後回主畫面。Dock 圖示持續顯示，尚未取得兩項授權時「檢查更新」反灰 |
| 已有監控清單時從 Launchpad 開啟 | 顯示主視窗，不自行啟動檢查。按「檢查更新」才在前景檢查，按結果頁「確定」退回背景 |
| 從主視窗把 A、B 改為只監控 B 並確認 | 回主畫面並顯示監控 1 項。下一次只檢查 B。A 以前的排程或尚未送達的查詢結果不能再觸發提醒 |
| 首次設定未按確定就關閉，之後重新啟動 | 不檢查版本，重新顯示監控選擇頁 |
| 全不選並確認後，重新啟動、登入、喚醒或舊提醒到期 | 背景程式保留，不自動盤點、不彈窗、不呼叫 Homebrew，直到手動調整 |
| 已確認空清單，期間安裝 D，再從主視窗勾選 D 並確認 | 停查期間不詢問。確認後回主畫面，下次檢查時不重複詢問 D |
| 首次只勾選 A，B 已安裝但未勾選 | 重新啟動時不重問 B。B 自身有新版本也不觸發監控詢問 |
| 移除已知項目 X、安裝 D，安裝總數相同 | 版本查詢前先顯示 D 的前景詢問與 Dock 圖示，左下「不監控」、右下「監控」 |
| 背景發現 D，按「不監控」後再次喚醒 | 完成原清單的檢查。未到下次排程時喚醒不會重新查詢，D 不加入監控，下一次不再詢問 |
| 在新安裝項目 D 的詢問視窗按左上角紅色關閉鈕 | 只將 D 記為不監控，不開啟提醒時間視窗。再次檢查或重啟後不重問 D，仍可手動勾選 D |
| 手動檢查發現 D，按「監控」 | 留在前景，這次就查 D。若 D 可更新，列入清單，仍須按「更新」才安裝 |
| A、B、C 等待下一版本時發現新安裝的 D | 先詢問 D。選擇監控且 D 有更新時列 A、B、C、D。若 D 尚無更新，單純加入監控不解除等待 |
| A 必須升級未監控的 B，使用者同意 | 列出 B 的異動後，本次更新 A 和 B。B 的長期監控狀態不變 |
| A 和 C 都需要未監控的 B，E 與 B 無關，使用者拒絕或關閉授權視窗 | B 不變，A、C 不關閉，兩者均套用「下一版本更新時提醒我」，E 可繼續。即使全部都因此略過，也不再詢問提醒時間 |
| 拒絕未監控的 B 後重新開機、經過 24 小時或僅 B 改版 | A 不因此觸發提醒。若 A 或其他已監控項目符合新版本條件，重新列出完整清單。再次選 A 且仍需升級未監控的 B 時要重新授權 |
| 勾選 A，未勾選已監控的 B、C，只有 B 是 A 必須升級的相依套件 | 列出 A 將一併升級 B，不再詢問相依授權。A、B 一起更新，C 延後 24 小時 |
| A 正在使用，未勾選 A，只勾選 B 和獨立的 E。A、B 共用 F，B 需升級 F | 不要求關閉 A，A、B 延後 24 小時，F 不變，E 正常更新 |
| 同時勾選 A、B、E，對使用中的 A 按「稍後提醒」。B 需升級 A 使用的 F | 即使已同意升級 B，仍延後 A、B 24 小時。F 不變，E 繼續，不重問提醒時間 |
| A 正在使用 F，B 透過其他套件間接升級 F，且 F 已受監控或已同意升級 | B 同樣延後 24 小時。任何獨立執行的升級都不得改動 F |
| A 正在使用 F，B 也需要 F，但 B 的更新無須變更 F 或 A | 若其他條件均符合，允許升級 B。單純共用套件不構成延後理由 |
| 按「關閉 App」後 A 等待存檔至逾時，B 必須升級 A 使用的 F，E 獨立 | A 顯示「失敗（關閉逾時）」，無強制結束或代答。B 延後 24 小時，F 保留原版本，E 可完成。「確定」反灰，保留「重試失敗項目」及「稍後處理」 |
| A 在期限後才退出，使用者隨後按「重試失敗項目」 | 遲到的退出事件不會觸發升級。重試時重新評估 A 及必要相依，不自動重跑已延後的 B 或已完成的 E |
| A 正常退出，升級時 Homebrew 回報下載逾時，B 與 F 的來源可用 | 只有 A 列為失敗並顯示 Homebrew 錯誤。B、F 與獨立項目繼續更新。重試只重查 A 所需的變更，B 的既有提醒不順延 |
| A 在送出退出要求後、期限內儲存文件並正常結束 | 確認退出且安裝前重查通過才可升級。若 A 在安裝前重新啟動，不得變更使用中的 F |
| 英文與繁中視窗顯示長套件名、版本及不同更新狀態 | 使用 Stein 名稱與復古像素視覺。標籤、版本及按鈕清楚可讀，成功、失敗及延後都有文字與圖示，停用按鈕清楚可辨 |
| 監控 A、B、C，但未監控的 D 出現新版本 | D 不觸發「下一版本」提醒，也不以獨立更新項目出現在清單 |
| 在「選擇更新」按「全不選」或取消最後一個勾選 | 「更新」立即反灰，按 Return 也不能送出。視窗保留，「取消」仍可用。重新勾選一項後「更新」恢復可按，原監控清單不變 |
| 本批更新全部驗證成功後，在「更新進度」按「確定」 | 直接退回背景、隱藏 Dock 圖示，不再開啟完成視窗 |
| 前景檢查無更新，在結果視窗按「確定」 | 退回背景、隱藏 Dock 圖示。相同結果在背景檢查時不彈窗 |
| 在「選擇更新」按「取消」或紅色關閉鈕，跳過全部 | 完成提醒選擇或關閉提醒視窗後回背景，Dock 圖示消失，原監控清單不變 |
| 需要 sudo 的更新 | 完整封裝可勾選。實際升級需要授權時，由 sudo 開啟獨立視窗。無工具時顯示手動指令 |
| Homebrew 啟動時篩選環境變數 | 實際升級用的授權工具路徑、單次工作階段識別碼、Stein 程序編號、項目名稱和介面語言代碼均須保留。背景檢查與預覽不傳遞這些欄位。 |
| 取消授權 | 24 小時後提醒該項。重新讀取安裝紀錄，已變動的相依套件重新驗證，不承諾回滾 |
| 同時執行兩個相同 App 的實例 | 確認一次，正常結束兩個實例後更新。整批結束後只重開一次 |
| 主程式已關閉但 abc_helper_1.app 拒絕退出 | 標示主程式已退出並列出仍在執行的名稱及 PID。保護受影響的共用套件 |
| 同一 Bundle ID 的多份安裝 | 停止該項更新，保留所有副本並列出路徑 |
| 關閉後更新失敗或被延後 | 驗證原版完整時重開。檔案缺損、簽章或版本改變時保留警告，不執行 |
| A 0.0.3、B 1.0.3、C 2.5 選「下一版本」後重開機，版本未變 | 未到期時不查詢。下次查詢若版本未變，保持安靜 |
| A 升到 0.0.4，B、C 也仍未更新 | 列 A、B、C |
| 另一個已監控項目 D 首次可更新 | 列 A、B、C、D |
| 19:59 打開下拉選單，停留至 20:00 | 保留「今天晚上 (20:00) 提醒我」並反灰。若原本選了這項，建議回到 24 小時預設值，等使用者確認 |
| 先選「一小時後提醒我」再按提醒視窗的紅色關閉鈕 | 套用 24 小時，重開機不重算起點 |
| 錯過週一 10:00，週二 09:00 開機 | 週二補查。下週一 06:30 開機先等待，10:00 才例行檢查 |
| 錯過週一 10:00，直到下週一 06:30 才開機 | 06:30 補查，當天 10:00 略過。下一次是再下一個週一 10:00 |
| 08:00 設 24 小時提醒，翌日 07:50 喚醒且無其他到期項目 | 07:50 不查詢，08:00 到期再評估，保留當天尚未到期的例行檢查 |
| 19:00 選今晚，20:00 睡眠，21:10 才喚醒 | 21:10 補查，有更新才提醒，沒有主動喚醒 |
| 只更新 A，B、C 都不是必要相依項目 | A 驗證成功後移出清單，B、C 在 24 小時後重查 |

### 5. 檢查方式與執行限制

**檢查方式。** [Homebrew 的 Tap 文件](https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap)說明用戶端會在執行 `brew update` 時取得 Tap 異動。官方套件資料也可以透過 [Homebrew API](https://brew.sh/2023/02/16/homebrew-4.0.0/) 提供。沒有找到能訂閱全部已安裝項目的通用推播介面。[GitHub 儲存庫 Webhook](https://docs.github.com/en/webhooks/types-of-webhooks)通常需要管理權限，且一次提交不必然代表本機有適用更新。監控清單非空時，依選定的當地日曆排程檢查，登入與喚醒時僅補查過期排程。手動檢查、到期提醒和失敗後的單次重試獨立處理。從主視窗手動操作時，等使用者按下「檢查更新」才查。若同時觸發，合併成一次查詢。

**取得並判斷版本。** 先讀取已儲存的監控設定。空清單直接結束，不呼叫 Homebrew。非空時先完成本機盤點及新項目詢問。若已無有效目標，同樣停止，不把空參數傳給 Homebrew。有目標才用 [Homebrew CLI](https://docs.brew.sh/Manpage) 刷新來源，搭配[安裝資訊](https://docs.brew.sh/Querying-Brew)與指定目標的 `brew outdated --json=v2` 判斷版本。只對已監控的 Cask 使用必要的 `--greedy` 檢查，只對已監控的 HEAD 安裝查上游提交。Homebrew 共用套件來源資料，刷新來源可能取得整個 Tap 的資訊。以安裝位置、套件種類、Tap 和完整套件名稱識別項目，避免同名混淆。以 Homebrew 的版本判斷為準，保留 build 與修訂版本。檢查階段的 `brew update` 可能更新 Homebrew 本身及執行必要遷移。套件升級使用選定的明確目標，不執行無參數的全量升級。

- [無固定版本的 Cask](https://docs.brew.sh/Cask-Cookbook) 可能要下載檔案比對，增加流量。顯示「最新版本號未提供」，有可靠內容指紋才用於下一版本提醒。遇到無可靠版本或指紋時，建議標明無法判斷，避免反覆彈窗或宣稱已是最新版。
- 套件被鎖定、停用、來源失聯或需要新授權時，保留狀態並解釋原因。CLI 失敗、離線及部分來源失敗不可宣稱「沒有更新」。建議背景採有上限的延遲重試，手動檢查顯示原因。
- 以 [Homebrew 指令手冊](https://docs.brew.sh/Manpage)所列的 `brew upgrade --dry-run` 預覽，利用本機收據追蹤正在執行的項目及其直接與間接相依關係。對 Cask 加查 `brew deps --cask --missing`，比對實際連結，對缺少的 Formula 以 `brew install --dry-run` 查核其他可能異動。驗證通過後才執行指定目標的升級。計畫無法解析或範圍改變就暫停受影響項目。
- 核對 Homebrew、執行中程式與 macOS 登錄的 App 路徑。相同識別碼的不同實體安裝會阻止該項升級，忽略已失效登錄與同一檔案的別名。升級後核對收據、實際路徑及版本，保留使用者設定。

**macOS 行為。** 以原生 Swift、AppKit、SwiftUI 與 [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) 處理背景工作與前景視窗。使用者層級的背景服務會在[登入](https://developer.apple.com/documentation/servicemanagement/smappservice/register%28%29)後運行，系統授權由使用者控制。透過[喚醒事件](https://developer.apple.com/documentation/AppKit/NSWorkspace/didWakeNotification)和持久化提醒處理睡眠或關機錯過的時間。鎖定期間避免顯示視窗。macOS [保留前景焦點決定權](https://developer.apple.com/documentation/appkit/passing-control-from-one-app-to-another-with-cooperative-activation)，無法取得時建議顯示 Dock 圖示並請求注意。

**登入服務驗收。** 手動開啟時驗證內附登入服務檔案。若未註冊或找不到服務，嘗試註冊一次並重新讀取狀態。只有 `requiresApproval` 顯示前往「登入項目」的按鈕。註冊未確認時可重試，檔案不完整時提示重新安裝。輪詢期間只讀取狀態，尊重使用者停用的選擇。

**App 管理與前景操作。** 有監控項目且系統尚未記錄決定時，進入主畫面或可用更新頁時由主程式向 macOS 請求授權，每次執行最多一次。提供「App 管理」設定入口及手動加入說明。每項已允許的權限保留說明與綠燈，隱藏設定按鈕。使用者依 macOS 提示處理重啟，Stein 不另設重啟條件。

**權限狀態驗收。** 前景視窗約每秒讀取登入服務與自身 App 管理狀態，切到系統設定時繼續。一次最多一個唯讀子程序，舊視窗的回覆不得觸發動作。背景待命、隱藏、最小化及睡眠期間停止輪詢。原有背景版本檢查維持獨立排程。按「檢查更新」「更新」「重試失敗項目」時再取得新結果，任一權限未允許或無法確認都不能開始。查詢期間改變勾選、撤銷權限或離開視窗則取消該次操作。已開始的更新批次不因權限燈號變化被強制中斷。

**安全與資源。** [送出結束要求](https://developer.apple.com/documentation/appkit/nsrunningapplication/terminate%28%29)後，以[實際退出狀態](https://developer.apple.com/documentation/appkit/nsrunningapplication/isterminated)確認結果。[儲存文件流程](https://developer.apple.com/documentation/appkit/nsapplication/terminate%28_%3A%29)可能延遲或取消退出。已送出的退出要求由目標程式處理，Stein 逾時只能停止等待。Apple 說明 App Sandbox 內的程式無法用此 API 結束其他 App，目前的本機版本未啟用 App Sandbox。[一般結束通知](https://developer.apple.com/documentation/appkit/nsworkspace/didterminateapplicationnotification)可能漏掉背景 App。遇到無法安全處理的 CLI 工作、服務或不明程序，保留正在使用的相依套件並依第 3 節區分延後與失敗。保留服務原啟動設定，不強制停止工作。套件管理器共用安裝目錄及鎖，寫入操作需協調，獨立查詢可在限制資源下並行。使用真實進度，無可用百分比時顯示階段。預設資料留在本機，更新檢查會聯絡 Homebrew、現有 Tap 和必要的上游來源。無須自建伺服器，本機建置預設採用臨時簽章。

### 6. 實作與驗收順序

1. 先用測試資料及唯讀查詢驗證 Formula、Cask、第三方 Tap、鎖定與特殊版本判定。新增套件不需修改 App。
2. 驗證英語與繁中、首次設定、主動停查、重新啟動、安裝清單比對、新項目詢問與選擇保存、手動入口、前景和背景檢查、Dock 圖示、各視窗關閉鈕的行為與全部提醒案例。測試全程不得開啟終端機視窗。
3. 在隔離環境驗證相依升級授權與拒絕後的提醒、共用相依的兩種延後情境、間接相依、正常退出、存檔逾時、遲到的退出通知、背景服務、部分失敗、重試與升級後核對。
4. 驗證登入、喚醒、睡眠、時區變更、斷網、系統停用背景權限及同時操作 Homebrew。確認正式安裝後可在「系統設定」辨認背景程式，真實套件升級由使用者按下「更新」啟動。

**時間設定**採用 Mac 當地時間，跨時區或夏令時間仍為上午 10 點。每個 App 的正常關閉流程最多等待 90 秒。

---

## English

### First release decision summary

| Topic | Decision and rationale |
| --- | --- |
| Problem and audience | Mac users managing software with Homebrew can miss updates for rarely opened apps. Development tools and libraries may need to stay at specific versions. |
| Core value | Users choose what to monitor over time and what to upgrade in each batch. Stein checks in the background and uses Homebrew for approved upgrades, reducing manual installer downloads. |
| First release scope | Native Traditional Chinese and English windows, initial setup, prompts for new installations, manual and background checks, reminders, dependency details and consent, verified app exit, progress, result verification and retries. |
| Excluded approaches | Unattended bulk upgrades can disrupt development environments. Cross-manager updates, manually overwriting apps with matching names and operating a push service are outside the first release. |
| Constraints and risks | Stein relies on a local Homebrew installation, accessible package sources and macOS background permissions. Check shared dependencies and running software before upgrades. Protect packages in use and defer changes that would affect them. Record a quit timeout as a failure for that target and continue independent updates. |
| Acceptance criteria | Confirming an empty monitoring list suspends checks. An empty update selection cannot be submitted. List required monitored dependencies and obtain consent for unmonitored ones. After success, a foreground check with no updates or skipping all updates, return to the background and hide the Dock icon as specified in section 3. |
| Implementation order | Validate inventory and versions with read-only checks, then windows, reminders and persistence. Test upgrades in isolation before checking login, wake and recovery. |

### 1. Purpose and scope

Stein helps Mac users maintain infrequently opened apps, command-line tools and libraries installed through Homebrew. Checks cover the user’s monitored items while those programs are closed. The user chooses what to install before Stein requests a package upgrade. Tendedero and XnView MP are acceptance cases. The picker reads the full local Homebrew inventory. Only monitored items can independently trigger reminders.

- **Available for monitoring** are all installed formulae, casks, dependencies, CLI tools and items from existing third-party taps. Show names and available target versions. Respect installation sources, settings and pins.
- **Outside the first release** are software installed outside Homebrew, cross-manager upgrades, unattended package installation without user confirmation, removing pins, deleting unrelated app copies, storing passwords and running a custom push server.
- **Artwork** uses [round two, option D](Stein-concepts-02.png), with a dark green tile, pixel-art mug and two upward chevrons. See the [standalone PNG](Stein-D.png) and [design record](Icon-design.md).
- **Name and interface.** [Stein](https://www.dictionary.com/browse/stein) refers to a traditional German beer mug and matches icon D. All windows share a refined retro aesthetic. Keep the original banner with wooded hills, a small brewery and the original copper wort kettles inside its arched windows. Use pixel art in headers, status symbols and button details. Use readable system type for Traditional Chinese and English, tabular digits for versions, and text alongside status icons. See [visual direction and mockups](Stein-interface.md).

### 2. Monitoring and launch behavior

The **monitoring list** controls which installed items can trigger checks and reminders. It persists across launches. The **update selection** controls the current batch only. Each window has its own Select All and Deselect All controls. Deferring or deselecting an update preserves the monitoring choice.

| Entry point | Window and controls | Result |
| --- | --- | --- |
| First launch after installation | Show the Dock icon and open Select Items to Monitor directly. List installed Homebrew items locally. Put Select All and Deselect All at bottom left and OK at bottom right. OK remains available for an empty selection. | Record the displayed inventory and selection. Keep the Dock icon and return home for a nonempty list. Show Monitoring Paused for an empty list. |
| Manual launch from Launchpad or the app icon after setup | Show the Dock icon and a home window. Place Select Items to Monitor at bottom left and Check for Updates at bottom right. Reopening a running background instance has the same effect. | Opening this window alone does not start an update check. The buttons lead to the two actions below. |
| Home → Select Items to Monitor | Open the same picker with saved selections and refresh the local inventory. | Save the list and follow the same flow as the first launch. Confirming the selection does not initiate a foreground update check. |
| Home → Check for Updates | Require a nonempty selection and approval for both App Management and background activity. Resolve any new installations before showing Checking for Updates. Include monitored items even if their reminders were deferred. | Show available updates or, after a successful empty check, “No apps or packages need updating” with OK at bottom right. |
| Login, wake or scheduled event after setup | With a nonempty selection, check in the background only when a routine check, reminder or retry is due. Ordinary login and wake do not repeat onboarding. | Ask about new installations in the foreground first. After that, show the update list only for eligible updates. |

#### Initial setup and persistent suspension

| User action | Current outcome | Next launch |
| --- | --- | --- |
| Close first-run setup without pressing OK | Discard the draft and run no checks | Show Select Items to Monitor again |
| Deselect All and press OK | Save the empty list and explain idle mode. Dismiss with OK at bottom right or close the window to hide the Dock icon. | Stay suspended across launches until the user selects items and presses OK |
| Select at least one item and press OK | Save the list and return home. Show the count and both permission indicators. Wait for Check for Updates. | Reuse the saved selection |
| Close an edit to an existing setup without pressing OK | Keep the previous monitoring list and suspension state | Reuse the last confirmed settings |

**A confirmed empty selection takes precedence.** Relaunch, login, wake, timers and old deadlines cannot resume checks. Skip automatic inventory scans, prompts about new installations, source refreshes, version checks, upgrades and reminders. Launchpad still opens the home window, where the user can access the picker and read the full local inventory. The home window displays “No items selected for monitoring” and disables Check for Updates. Never report an up-to-date result for a check that did not run.

#### Identify new installations before each check

1. **Establish the known inventory.** On first confirmation, remember every installed item shown in the picker, including unchecked entries. Later confirmations also record the choices for every item shown. Closing without OK preserves prior choices.
2. **Compare before checking versions.** While monitoring is enabled, compare the local inventory before every background or manual update check. Include new formulae, casks and dependencies. Compare identities so a removal and addition with the same total count still reveal the new item. A version change alone does not trigger an enrollment prompt.
3. **Ask first.** If an item is new, show the Dock icon, request foreground activation and ask about the item by name, for example “Do you want to monitor XnView MP?” Place Don’t Monitor at bottom left and Monitor at bottom right. Ask even if no update is available yet. Never open a terminal.
4. **Persist each decision.** Monitor adds the item to the ongoing list and the current version check. In the new installation prompt, **clicking the red close button at the top left has the same effect as choosing Don’t Monitor**. Immediately record only the displayed item as known and unmonitored. Do not ask again for that same installation. The user can opt in later through the picker. Neither choice installs an update.
5. **Resume the originating flow.** Resolve new items before refreshing sources and checking monitored versions. For a background trigger, dismiss the prompt, hide the Dock icon and continue silently. Show the update list only for eligible reminders. For a manual trigger, remain in the foreground and show progress and results. Preserve existing deferral deadlines.

**Proposed edge cases.** Use one window for multiple new items, showing one item at a time with progress such as “2 of 3”. Save each decision immediately before asking about the next item. Reuse the active prompt if a wake event or timer fires while it is open. On incomplete or failed inventory reads, retain the last reliable inventory and all choices so existing installations cannot all appear new.

**Inventory completeness.** Start with the full local inventory. Use receipts to classify items by type and dependency status. Retain items omitted by a category filter. Use “Unclassified” if the group cannot be determined. Sorting and grouping must preserve selections.

**Suggested grouping.** Separate casks, requested formulae and dependencies. Grouping affects display only and grants no permission to upgrade.

**Foreground windows and desktops.** Reuse the same main Stein window throughout a foreground session. Attach prompts to it in order. A Dock click should return to the existing window without relocating it or showing it on every desktop. Create a fresh window when entering the foreground after a background transition.

**Authorization window.** Run SteinAskPass as a separate bundled app with its own Dock icon and standard window while waiting. Identify the waiting item in progress and provide “Show Authorization Window”. Verify the path and process ancestry before recalling the helper for the current upgrade. Never launch another prompt from this button. Use a separate identifier for each upgrade. Closing, cancelling or quitting the prompt reports cancellation and exits the helper. Never send input to Stein.

**Native authorization.** Set [SUDO_ASKPASS](https://docs.brew.sh/Manpage#environment) only for actual upgrades approved by the user. Keep Stein and Homebrew unprivileged. Disable sudo for background checks and previews. Retain manual instructions when the tool is unavailable.

The standalone helper verifies its caller and output channel. Display the target, a secure field, Hold to show, and the Cancel and Confirm buttons at bottom right. Show “If you cancel authorization, Homebrew may already have started removing the previous version or installing dependencies.” above the field. Send input directly through the pipe created by sudo. Keep it out of files and logs and wipe the transmission buffer. Only status reaches the app.

### 3. Update and reminder windows

| Situation | Observable behavior |
| --- | --- |
| Update Check Frequency | Select Daily (default), Weekly or Monthly in Stein → Update Check Frequency. Show only names and a checkmark. Check at 10 AM local time every day, every Monday or on the first day of each month. Preserve pending reminders and retries when changing frequency. |
| Language | Select English, 繁體中文 (Traditional Chinese) or Follow System (default) in Stein → Language. Follow System uses Traditional Chinese for Chinese and English for every other primary language. Switching preserves the current window, selection and pending questions. The next SteinAskPass invocation uses the selected language. |
| Saved choices | Persist both choices across launches. Keep the home window unchanged and use the app menu directly without a separate settings window. |
| Background | Stein is identifiable in System Settings under background activity. No persistent Dock or menu bar icon. No routine checking or up-to-date dialog. Remain silent unless there are new items to review or eligible updates. |
| Startup and wake | Read the saved schedule on login and wake. Allow at most one routine check per calendar day, Monday-based week or month. One catch-up covers all missed slots and counts toward the current period. Reminders and retries have their own deadlines. Do not request Power Nap or wake the Mac. |
| Selection | When an update qualifies for a reminder, display the Dock icon and request foreground activation. Show each name and available version. Provide checkboxes for eligible updates. Select All skips manual updates. Put Select All and Deselect All at bottom left, Cancel and Update at bottom right. |
| Update button | Disable Update immediately when no items are checked, whether the user clicks Deselect All or clears the last checkbox. Prevent submission until at least one item is checked again. Clearing the selection alone keeps the window open without showing a reminder. |
| Cancel | Cancel remains available with zero items checked. Cancel and the red window close control both dismiss selection and open the reminder dialog. |
| Reminder | Show a dropdown with OK at bottom right. OK saves the selection. Closing with the red button always uses 24 hours, even if another option was highlighted. Return to the background and hide the Dock icon. |
| Partial upgrades | Defer monitored items left unchecked and unchanged for 24 hours. |
| Required monitored dependencies | If upgrading A requires upgrading monitored B, show “Updating A will also upgrade B” without another dependency prompt, even if B is unchecked. Shared dependency protection takes precedence if changing B would affect running software. |
| Required unmonitored dependencies | When upgrading A requires upgrading unmonitored B, first show why A needs B and list B’s installed and target versions. Upgrade both only after explicit approval for this batch. Keep B unmonitored. Declining or closing the consent dialog leaves B unchanged, keeps A open and assigns “Remind me when a new version is available” to A and any other targets in this batch that require changing B. Independent items continue. |
| Order of decisions | Identify affected installations and exclude upgrades that would interfere with running software outside the intended quit requests. Combine prompts for a shared unmonitored dependency. Request app exit only after securing necessary consent. Reassess changes to versions or dependencies. Earlier consent cannot cover additional changes. |
| Running software | Update closes selection and opens per-item progress. Offer Remind Me Later and Quit App for eligible targets that are still running. Keep prompts above Stein’s other windows, newest on top. If the user defers an item, withdraw any pending prompts to close affected targets and retain unrelated work. |
| Safe exit | Remind Me Later defers for 24 hours. Quit App requests a normal exit only. Verify that the remaining targets have actually stopped and check again before installation. Never force quit or decide whether to save or discard changes. |
| Progress | Show progress and outcomes separately for each item. Distinguish success, failure, deferral and an unchanged version. Keep OK at bottom right disabled until all active targets are verified successful. OK returns to the background. |
| Failure | Keep successful results, show failure reasons and disable OK. Retry Failed Items rechecks only failed targets, their required dependencies and running state. Handle Later defers failed items for 24 hours. Preserve existing reminders for other items in both cases. |

#### Protect shared dependencies in use

Suppose A and B use F, and upgrading B requires changing F. Check whether A is using F even if the user selected only B. Apply this protection even if F is monitored, approved for this batch or explicitly selected.

1. **Check impact.** Compare the changes required for each target with direct and transitive dependencies of running software. Include unchecked, deferred and unmonitored consumers. If B can proceed without upgrading, reinstalling or otherwise changing F and there are no other conflicts, allow it to continue.
2. **Protect ongoing work in A.** When both A and B are upgradable, defer both for 24 hours and keep F unchanged if A is running and unchecked or the user selects Remind Me Later for A. If A is unmonitored or has no update, still protect F without adding a reminder for A. Even if B was approved, withhold every upgrade that would change F. Never request that an excluded A quit just to update B.
3. **Recheck.** Reassess the remaining plan after decisions, after exit results and immediately before installation. Also defer targets whose transitive dependency changes would affect F. Continue independent updates that leave A, B and F unaffected. Only submit targets determined safe to Homebrew, keeping protected packages out of every batch.

#### Quit timeouts and unsaved documents

- Each approved app has one **90-second** deadline shared by all its main instances and helpers. The clock starts when Stein begins handling the quit request. Time spent waiting for approval is excluded.
- If an approved instance loses identity fields after a quit request, pause further quits and upgrades. Allow up to 0.5 seconds within the original deadline for a fresh and complete observation. Continue only after verification. Stop and defer affected updates on a new instance, reused PID, conflicting identity or persistent uncertainty.
- Show the wait and the deadline. If exit remains unconfirmed at the deadline, stop waiting and mark the target as timed out. Name remaining processes where possible. Leave the app and dialogs under user control. Never force quit, answer a dialog or start that upgrade.
- If A times out, keep F protected. Defer B for 24 hours if it requires changing F. Keep A in the failed list. A late exit cannot resume the failed upgrade automatically. Retry Failed Items rechecks the plan without automatically retrying B or successful items.
- If A has quit and its download or installation subsequently fails, display Homebrew’s error for A. Homebrew controls network timeouts and retries. The 90-second limit applies only to quitting. Recheck processes, receipts and the plan. If safe, continue with B and F. If F already changed, verify it before proceeding.

#### Multiple sessions and relaunch

- Warn before quitting a single instance with multiple windows, projects or connections. The app handles restoration. Never replay commands, original arguments or connection details.
- Group the main instances of one installation in one prompt. Count instances and helpers. Request normal exits individually. Compare PID, start time, path and identity. A new main instance stops further quit requests, defers affected upgrades for 24 hours and protects shared dependencies. Requests already sent cannot be withdrawn.
- Let the main app stop its children first. Verify helper paths, signatures and ownership before requesting a normal quit. Use names only for discovery. Report remaining names and PIDs separately when the main app has exited. Reopen each main app at most once after the batch, never individual helpers.
- With approval, stop Docker Desktop using its verified bundled tool. Warn about local container interruption. The command and exit verification share one 90-second deadline without force.
- When the batch ends, only reopen apps Stein requested and confirmed had exited. For upgraded apps, verify the installation, path, identity and signing continuity. After failure or deferral, require an intact unchanged original. Avoid duplicate launches. Separate launch warnings from upgrade failures so completed installations are never repeated for a launch warning.

#### When each window returns Stein to the background and hides the Dock icon

| Situation | Window | Action that returns Stein to the background |
| --- | --- | --- |
| Updates complete | Update progress | After all updates in the batch are verified, click OK at the bottom right of the same window. No separate completion window opens. |
| A foreground check finds no updates | “No apps or packages need updating” result | Click OK at the bottom right. Background checks with no updates never show this window. |
| Skip all updates in selection | Update selection → Reminder | Cancel or the red close button in update selection opens the reminder dialog in the foreground. Stein returns to the background only after OK saves the chosen reminder or the red close button applies the 24-hour default. |
| After clicking Update, all targets have a deferral and none failed | Update progress | Save the individual reminders and return to the background without another reminder dialog. If any target failed, including a quit timeout, keep failure actions available. |

### 4. Reminder rules

| Option | Behavior |
| --- | --- |
| Remind me in 1 hour | One hour after confirmation |
| **Remind me tonight (20:00)** | 20:00 in the Mac’s local time zone. Keep the full label visible but disabled at or after 20:00. Re-evaluate it if the dialog stays open across that time. |
| **Remind me in 24 hours** | Default. Persist the original 24-hour deadline across sleep and restarts. |
| Remind me when a new version is available | Remember the monitored candidates and their target versions as a group. A later version of any member or a newly upgradable monitored item brings back the complete current list of monitored updates. |

**Evaluate the trigger and the visible list separately.** An unchanged candidate set, removing an item, reordering the list or failing to check does not count as a new release. Stop old reminders for items removed from monitoring. Check for Updates can show all monitored updates at any time. Proposed behavior is to change a reminder only on a confirmed action, leaving the deadline unchanged during routine checks.

**Keep reasons separate.** If consent for an unmonitored dependency is declined, apply the existing new-version reminder rule using the monitored candidate versions at that time. A restart or the passage of 24 hours cannot trigger the same release again. A later release of A or another qualifying monitored update brings back the full update list. A new version of unmonitored B alone cannot trigger a reminder. If A is selected again and still requires upgrading unmonitored B, obtain fresh consent. Track shared-dependency deferrals of 24 hours separately so neither reminder overwrites the other.

| Test | Expected behavior |
| --- | --- |
| The dependency filter omits one installed item | Keep it selectable, using its receipt if available. Preserve selections across sorting or regrouping |
| On first launch, select A and B and confirm | Show the picker first, then return home and keep the Dock icon visible. Disable Check for Updates until both permissions are available. |
| Launch from Launchpad with a saved monitoring list | Show the home window and wait. Check for Updates starts a foreground check. OK on the results window returns to the background |
| From home, change A and B to B only and confirm | Return home, display a count of one and check only B on the next scan. Old reminders or late results for A cannot trigger an alert. |
| Close first-run setup without OK, then relaunch | Skip version checks and show the picker again |
| Confirm an empty selection, then relaunch, log in, wake or reach an old deadline | Stay in the background with no automatic inventory reads, prompts or Homebrew calls until a manual change |
| Install D while suspended, then select D from home and press OK | No prompt while suspended. Return home after confirmation and include D on the next check without asking about D again. |
| Select only A at setup while B is already installed | Do not ask about B on relaunch or when only its version changes |
| Remove known X and install D, keeping the inventory count unchanged | Before querying versions, show a foreground prompt for D with a Dock icon, Don’t Monitor at bottom left and Monitor at bottom right |
| A background check discovers D. Choose Don’t Monitor, then wake again | Finish the original check, exclude D and do not prompt again. Waking before the next deadline triggers no query |
| Click the top-left red close button on the new installation prompt for D | Mark only D as unmonitored without opening the reminder dialog. Do not ask about D on later checks or after relaunch. D remains available in the picker |
| A manual check discovers D. Choose Monitor | Keep the foreground window, check D immediately and list it if outdated. Installation still requires Update |
| Detect newly installed D while A, B and C are deferred until the next version | Ask about D first. If accepted and outdated, show A, B, C and D. Adding a current D alone does not end the deferral |
| A needs an upgrade of unmonitored B and the user agrees | Disclose B and upgrade A and B for this batch only. Keep B unmonitored |
| A and C both need unmonitored B, E is independent, and the user declines or closes the consent prompt | Leave B unchanged. Keep A and C open and use the new-version reminder for both. Proceed with E. Even if all items are deferred this way, skip the reminder dialog |
| Restart, wait 24 hours or change only unmonitored B after declining B | A does not trigger a reminder on those grounds. A qualifying release of A or another monitored item restores the full list. Selecting A again requires fresh consent if unmonitored B still needs an upgrade |
| Select A and leave monitored B and C unchecked. Only B must be upgraded for A | Show that updating A will also upgrade B without another dependency prompt. Upgrade A and B together and defer C for 24 hours |
| A is in use. Select only B and independent E. A and B share F and B must upgrade F | Leave A running without asking it to quit, defer A and B for 24 hours, preserve F and upgrade E |
| Select A, B and E, then choose Remind Me Later for running A. B requires upgrading F used by A | Even with B approved, defer both A and B for 24 hours. Preserve F, continue E and skip the reminder dialog |
| A uses F, B would indirectly upgrade F, and F is already monitored or approved | Defer B for 24 hours. No independent upgrade may change F |
| A and B use F but upgrading B would leave both F and A untouched | Allow B if otherwise eligible. Merely sharing a dependency does not require deferral |
| After Quit App, A waits at a save prompt past the deadline. B must upgrade F used by A, and E is independent | Show “Failed (quit timed out)” for A. Never force quit or answer the prompt. Defer B for 24 hours, preserve F and allow E to finish. Disable OK and offer Retry Failed Items and Handle Later |
| A exits late and the user then chooses Retry Failed Items | A late exit cannot trigger installation. Recheck A and its required dependencies on retry without automatically retrying deferred B or completed E |
| A quits normally, then Homebrew times out while downloading A. B and F remain available | Show the error for A alone. Let B, F and independent updates proceed. Retry only changes needed by A and preserve existing reminder deadlines |
| A saves and exits normally after the quit request but before the deadline | Require verified exit and a final preflight before upgrading. If A relaunches before installation, protect F while in use |
| Display long package names, versions and different outcomes in English and Traditional Chinese | Use the Stein name and retro pixel styling. Keep labels, versions and controls legible. Pair success, failure and deferral text with icons and distinguish disabled buttons |
| Monitor A, B and C while unmonitored D gets an update | D cannot trigger a new-version reminder or appear as an independent update |
| Click Deselect All or clear the last checkbox in update selection | Disable Update immediately and prevent submission with Return. Keep the window open and Cancel available. Checking an item enables Update again. Preserve the monitoring list |
| Click OK in update progress after all upgrades in the batch are verified | Return to the background and hide the Dock icon without opening a separate completion window |
| Click OK after a foreground check finds no updates | Return to the background and hide the Dock icon. The same result during a background check opens no window |
| Cancel or close the update selection window and skip all items | After confirming or closing the reminder dialog, return to the background, hide the Dock icon and preserve the monitoring list |
| Upgrade requiring sudo | Keep selectable in a verified bundle. Let sudo open the helper if needed during the upgrade. Offer manual instructions without a usable helper |
| Homebrew filters the environment | The helper path, one-time session ID, Stein process ID, item name and interface language code must reach the helper for approved upgrades. Omit these fields from background checks and previews. |
| Cancel authorization | Defer the item for 24 hours. Read receipts and verify changed dependencies again. Do not promise rollback |
| Two independent instances of one installation | Approve once, close both normally, upgrade and reopen once after the batch |
| The main app exits but abc_helper_1.app refuses | State that the main app exited, list remaining names and PIDs, and protect shared dependencies |
| Multiple installations of one bundle ID | Block the affected upgrade, list the paths and preserve all copies |
| Upgrade fails or gets deferred after quit | Reopen an intact original. Show a warning without launching on missing files, a changed signature or a different version |
| Defer A 0.0.3, B 1.0.3 and C 2.5 until a new version, then restart with no change | Wait until a check is due and stay silent if versions remain unchanged |
| A reaches 0.0.4 and B and C remain outdated | Show A, B and C |
| A separate monitored item D becomes upgradable | Show A, B, C and D |
| Open the dropdown at 19:59 and keep it open until 20:00 | Keep “Remind me tonight (20:00)” visible and disabled. If it was selected, the proposed fallback is the 24-hour default pending confirmation |
| Select one hour and then close the reminder dialog with its red button | Apply 24 hours and preserve the start time across restarts |
| Miss Monday at 10:00 and start on Tuesday at 09:00 | Catch up Tuesday. At 06:30 the following Monday, wait until 10:00 |
| Miss Monday at 10:00 and stay offline until 06:30 the following Monday | Catch up at 06:30, skip 10:00 that day and resume the following Monday at 10:00 |
| Set a 24-hour reminder at 08:00 and wake at 07:50 the next day with nothing else due | Skip the 07:50 query, check at 08:00 and preserve the next routine slot |
| Choose tonight at 19:00, sleep through 20:00 and wake at 21:10 | Catch up at 21:10 and alert only if updates remain, without waking the Mac early |
| Upgrade only A when B and C are unrelated | Remove A upon verification and recheck B and C after 24 hours |

### 5. Scheduling and execution constraints

**Scheduling.** [Homebrew’s tap documentation](https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap) describes client refreshes through `brew update`. Official metadata can also come from the [Homebrew API](https://brew.sh/2023/02/16/homebrew-4.0.0/). No general push subscription covering all installed packages was identified. [GitHub repository webhooks](https://docs.github.com/en/webhooks/types-of-webhooks) normally require administrative rights, and a commit does not imply an applicable upgrade. For a nonempty monitoring list, follow the selected local calendar schedule. At login or wake, catch up only when overdue. The home window waits for Check for Updates. Manual checks, due reminders and a single early retry are independent of the routine limit. Coalesce simultaneous triggers into a single check.

**Inventory and versions.** Read the saved monitoring selection first. If it is empty, skip Homebrew entirely. For a nonempty selection, compare local inventory and resolve new items first. Stop if no eligible targets remain. Never use an empty argument list for a version check. Otherwise use the [Homebrew CLI](https://docs.brew.sh/Manpage) to refresh sources, then [installation data](https://docs.brew.sh/Querying-Brew) and `brew outdated --json=v2` with explicit targets to evaluate versions. Limit `--greedy` checks to monitored casks and upstream HEAD checks to monitored HEAD installations. Refreshing shared metadata can retrieve information for an entire tap. Use the installation prefix, package kind, tap and full package name to disambiguate entries. Preserve revisions and build numbers, and rely on Homebrew’s version decisions. Source refresh can update Homebrew itself and perform migrations. Only request upgrades for explicit targets.

- [Unversioned casks](https://docs.brew.sh/Cask-Cookbook) may require downloading a file for comparison. Label a missing version as “Version unavailable”. Use a reliable content fingerprint when possible. If neither is available, indicate that detection is inconclusive to avoid repeated prompts or a false all-clear.
- Surface pins, disabled packages, unavailable sources and authorization requirements. Offline checks, command failures and partial results must never produce a false all-clear. Use bounded retries for background failures and show reasons during manual checks.
- Use `brew upgrade --dry-run` from the [Homebrew manual](https://docs.brew.sh/Manpage) and traverse local receipts for direct and transitive dependencies of running consumers. For casks, cross-check `brew deps --cask --missing` against linked installations. Preview missing formulae with `brew install --dry-run` to identify potential additional changes. Upgrade explicit targets only after checks. Stop affected plans if scope changes or cannot be parsed.
- Compare the Homebrew paths, running apps and macOS registrations. Distinct installations of one bundle ID block that upgrade. Ignore stale registrations and aliases of the same file. Verify receipt, path and version after upgrading and preserve user settings.

**macOS behavior.** Use native Swift, AppKit, SwiftUI and [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice) for the UI and background work. User-level services run after [login](https://developer.apple.com/documentation/servicemanagement/smappservice/register%28%29) subject to approval. Combine persisted deadlines with [wake events](https://developer.apple.com/documentation/AppKit/NSWorkspace/didWakeNotification) to recover missed work. Avoid displaying over a locked screen. [macOS controls activation](https://developer.apple.com/documentation/appkit/passing-control-from-one-app-to-another-with-cooperative-activation). If focus is unavailable, show the Dock icon and request attention.

**Login service acceptance.** On manual launch, validate the bundled agent files. For an unregistered or missing service, attempt registration once and read back the status. Only `requiresApproval` links to Login Items. Offer a retry if registration is unconfirmed and recommend reinstalling if files are missing. Polling only reads the current status. Respect approval revoked by the user.

**App Management and foreground actions.** With items selected and no decision on record, the main process requests permission from macOS on Home or Available Updates at most once per run. Link to App Management and explain how to add Stein manually. Keep each approved row’s description and green indicator and hide its settings button. The user follows any restart instructions from macOS. Stein adds no restart requirement.

**Permission acceptance.** In a foreground session, check login status and the app’s own App Management status about once a second, including while using System Settings. Run at most one read-only child at a time and discard responses from an earlier window. Pause polling when idle, hidden, minimized or asleep. Scheduled background version checks remain independent. Recheck both permissions on Check for Updates, Update and Retry Failed Items. Missing or unconfirmed access blocks the action. Cancel the click on a selection change, revocation or dismissal during validation. Never interrupt an active upgrade batch solely because an indicator changed.

**Safety and resources.** Check [actual exit](https://developer.apple.com/documentation/appkit/nsrunningapplication/isterminated) after [requesting normal termination](https://developer.apple.com/documentation/appkit/nsrunningapplication/terminate%28%29). [Document saving](https://developer.apple.com/documentation/appkit/nsapplication/terminate%28_%3A%29) can delay or cancel termination. The target controls a pending request. Stein can stop waiting when the deadline expires. Apple documents that sandboxed apps cannot use this API to quit other apps. Local builds run outside App Sandbox. [Ordinary termination notifications](https://developer.apple.com/documentation/appkit/nsworkspace/didterminateapplicationnotification) can omit background apps. For CLI jobs, services or unknown processes that cannot be stopped safely, protect in-use dependencies and distinguish deferrals from failures as in section 3. Let independent targets proceed. Preserve service startup settings. Coordinate writes that share the Homebrew prefix and locks. Bound concurrent independent reads. Show actual phases where percentages are unavailable. Keep state local, with checks contacting Homebrew, existing taps and necessary upstream sources. There is no need for a custom server. Local builds use ad hoc signing by default.

### 6. Implementation and verification order

1. Validate discovery with fixtures and read-only queries, including formulae, casks, third-party taps, pins, unusual versions and newly installed packages.
2. Verify localization, first run, persistent suspension, relaunch, inventory comparison, new-item prompts, saved decisions, the home window, foreground and background checks, Dock transitions, the close button behavior in each window and the reminder test matrix. No terminal window should appear in any flow.
3. In isolation, verify dependency consent and post-refusal reminders, both shared dependency deferrals, transitive dependencies, graceful exit, a timeout at a save prompt, late exit notifications, background services, partial failures, retries and post-upgrade checks.
4. Test login, wake, sleep, time zone changes, connectivity failures, disabled background access and concurrent Homebrew use. Verify the installed app is identifiable in System Settings and only starts package upgrades after the user clicks Update.

**Timing** follows the Mac’s local clock. Routine checks stay at 10 AM through time zone and daylight saving changes. Each app has a single 90-second deadline for normal shutdown.

# Stein · 介面設計與概念圖

## 繁體中文

Stein 以德式啤酒杯為名。橫幅沿用第一版的構圖，左側放置 [D 版啤酒杯與雙上箭頭](BrewBell-D.png)、標題和狀態。中央留出暮色中的山林，右側只留一座小型釀酒廠，配上啤酒花招牌與暖色窗光。兩扇拱窗各有一座矮寬的銅鍋，鍋口升起少量蒸氣。插畫收在金色分隔線上方，保留清楚的閱讀區。

以下兩張圖為 1448 × 1086 的靜態設計稿，使用內建 imagegen 工具製作。圖中的程式、版本、勾選狀態和更新結果都是範例。功能與提醒規則以[需求與驗收規格](BrewBell-requirements.md)為準。

### 可用更新

![可用更新。Tendedero 與 XnView MP 已勾選，wget 與 git 未勾選。](Stein-update-selection.png)

清單以暖象牙色襯托深綠文字，將「目前版本」與「最新版本」對齊。標題下的數字隨勾選狀態變動。左下保留「全選」「全不選」，右下保留「取消」「更新」。勾選數量為零時，「更新」改成停用外觀。

### 更新進度

![繪圖工具 A 關閉逾時。轉檔工具 B 延後，共用套件 F 保留原版本，wget 更新完成。](Stein-update-progress.png)

這個畫面呈現同一批更新的四種結果。紅色叉號指出 A 關閉逾時，時鐘表示 B 延後 24 小時，鎖頭表示 F 維持原版本，綠色勾號表示獨立項目已完成。提示列說明下一步，使用者可先處理儲存對話框，再按「重試失敗項目」。仍有失敗項目時，右下角「確定」保持反灰。

### 各視窗共用的設計原則

- 深松綠窗框、細金色分隔線和琥珀色主要按鈕呼應原圖示。按鈕透過細邊、明暗層次與按壓回饋呈現立體感。
- 插畫與小圖案採用細緻像素風格。套件名稱、版本號、警告、按鈕及中英文內文使用清晰字體。每個狀態都搭配文字，不靠顏色單獨傳達意義。
- 主視窗及清單頁共用山林與小酒廠插畫。保持建築比例小、背景安靜，避免前景人物或設備遮住資訊。小型詢問視窗可縮短插畫區，優先保留完整的提問、項目名稱與選項。窄視窗及長清單優先保留操作區和可捲動內容。
- 視窗保留 macOS 原生控制與鍵盤操作。正式介面的文字、勾選框、按鈕與進度應各自獨立呈現，以支援語言切換、鍵盤焦點及輔助使用。兩張圖只供視覺參考。

---

## English

Stein takes its name from the German beer mug. The original composition places [icon D with its twin upward chevrons](BrewBell-D.png), the title and the status on the left. Wooded hills at dusk leave open space in the center. A small brewery with a hop sign and warm windows sits to the right. A low, wide copper vessel releases a little steam in each arch. The illustration stays above the gold divider so the content remains easy to read.

These two static 1448 × 1086 concept images were created with the built-in imagegen tool. The package names, versions, selections and results are illustrative. See the [requirements and acceptance criteria](BrewBell-requirements.md) for behavior and reminder rules.

### Available updates

[View the update selection concept](Stein-update-selection.png)

A warm ivory panel carries dark green text with aligned current and target versions. The selected count follows the checkboxes. Keep Select All and Deselect All at bottom left, Cancel and Update at bottom right. Show Update as disabled when the count reaches zero.

### Update progress

[View the update progress concept](Stein-update-progress.png)

The screen shows four outcomes in one batch. A red cross marks A’s quit timeout. A clock indicates that B is deferred for 24 hours, a lock shows that F stays at its current version, and a green check identifies a completed independent update. The message explains how to resolve a pending save dialog before choosing Retry Failed Items. Keep OK disabled while failures remain.

### Shared visual principles

- Deep pine frames, fine brass rules and amber primary buttons echo the icon. Subtle bevels and press feedback give controls depth.
- Reserve detailed pixel art for illustrations and symbols. Keep names, versions, warnings, controls and both languages crisp. Pair every status color with text.
- Reuse the hills and brewery in the main and list windows. Keep the building small and the scene quiet. Avoid foreground figures or equipment that might obscure information. Compact dialogs can reduce illustration height to preserve the full question, item and choices. Keep the action area visible and content scrollable in narrow windows and long lists.
- Preserve native macOS window controls and keyboard navigation. Render labels, checkboxes, buttons and progress independently to support localization, focus and accessibility. Both mockups are visual references only.

### Generation prompts

The two final edits below use the original brewery compositions as their targets. The progress edit also uses the revised selection window as its kettle reference. The original composition prompts follow.

#### Final selection window

```text
Use case: precise-object-edit. The supplied FIRST VERSION of the Stein Mac app window is the exact edit target. Deliver a faithful complete 4:3 screenshot. The only editable objects are the two tiny copper shapes seen INSIDE the two adjacent arched ground-floor windows of the little distant brewery in the top right. They occupy about 1% of the image. Change the two silhouettes in those windows to squat, very WIDE copper beer brewing vessels, one short round open mash tun and one low broad brew kettle, softly lit from the side, subtle straight-sided barrel-shaped bodies with open horizontal oval rims, a tiny breath of steam, NO long neck, no column, no pipe or metal tower visible on top of the vessels. The upper portions of the arched windows remain warm glowing empty glass. Keep these vessels small, almost silhouettes within those same window openings. Keep the quiet uncluttered, atmospheric forest landscape and existing little red roof brewery at the SAME small distance and scale, just as supplied. Keep the original thin exterior brick chimney on the roof, subdued smoke, hops sign on the right, dark teal pine hills and all the negative space. Absolutely no people, foreground objects, new ornament, additional buildings or additions to the scene. The artwork must stay entirely above the thin horizontal gold line.
Pixel-perfect preservation outside both little arched windows. No changes to the surrounding image or UI, same margins, size and 4:3 aspect. Preserve the original top-left pixel mug icon including the double mint chevrons. Reproduce exactly “Stein”, “可用更新”, “已選取 2 個項目”. Preserve every character, digit and checkbox, the four rows Tendedero 2.2.0 2.3.0 and XnView MP 1.8.0 1.8.1 checked, wget 1.24.5 1.25.0 and git 2.50.0 2.51.0 unchecked, and all 4 bottom buttons “全選”, “全不選”, “取消”, “更新”. Keep the Mac app window framing, typography and color exactly. Do not crop or zoom.
```

#### Final progress window

```text
Use case: precise-object-edit. Image 1 (Stein 更新進度) is the screenshot to deliver. Keep that exact original 4:3 composition. Image 2 is a detail reference for just TWO tiny copper beer kettles INSIDE the distant brewery's two adjacent ground-floor arched windows. Use those two low, broad, softly lit copper vessels with open rims and slight steam from the reference in the same small arched windows of the first image. The rest of the brewery stays unchanged at the original small size. Keep the same subdued 16-bit pine landscape, chimney and spacious composition, no additions. No tall copper columns or pipes, no people. Change nothing else. Leave the entire UI and original shot exactly as in the FIRST image. Preserve the first image’s original icon and title “Stein”, “更新進度”, “1 個項目更新失敗”, “項目”, “更新狀態”, “繪圖工具 A”, “轉檔工具 B”, “共用套件 F”, “wget”, their original pictograms and status text “失敗（關閉逾時）”, “24 小時後提醒”, “維持原版本”, “更新完成”, warning strip “A 仍在執行，請先儲存檔案再重試。” and footer buttons “重試失敗項目”, “稍後處理”, disabled grey “確定”. Exact margins and labels, no changes to any typography, text, colors, or layout. Do NOT use the selection list or checkboxes from image 2. Deliver the original first screen with the subtle copper kettle detail from the second.
```

#### Original selection composition

```text
Use case: compositing for a high-fidelity ui-mockup.
Image 1 is the original app icon. Preserve the dark forest green tile, amber pixel beer mug, foam, handle and two mint up-chevrons. Place that intact icon as a small 64pt product logo on the left of the header in a beautifully finished Mac utility window. Extend the visual identity to the UI around it.
Make a single straight-on high-resolution screenshot of the desktop app Stein's update picker in Traditional Chinese, landscape 4:3. One full macOS window takes up almost the whole frame, thin dark green-gray matte backdrop, soft contact shadow, fully visible edges and rounded corners, no screen device or perspective. Make a believable usable working utility. A premium, nostalgic, jewel-like late 1990s 16-bit visual direction in a thoughtfully spaced modern Mac app. Clean intentional typography, refined craftsmanship down to every pixel.
Slim integrated deep pine green Mac title bar. Native small red, yellow, green traffic lights at top left in correct order, small centered ivory window title “Stein”. Directly beneath, a shallow full-width scenic header about a fifth of window height. Left side dark evergreen contains the supplied app icon, then the large crisp cream title “可用更新” with smaller light mint caption “已選取 2 個項目” below. Right side of header is a bespoke finely detailed 16-bit pixel landscape vignette of a small old copper-roofed brewery glowing with warm amber windows at blue-green dusk. Pine trees and misty layered green mountains, hops vines, a few pixel stars and wisps from a chimney. Stepped edges, subtle ordered dithering confined to the art. Scenery blends into header and stays well away from any text. Thin warm brass keyline beneath.
Main body deep muted green, inset a single warm oatmeal-ivory table with a subtle bevel and fine ink-green dividers, generous row spacing, all 3 columns aligned, excellent readability. Subdued dark evergreen text. All text typeset perfectly sharp like PingFang TC and SF Pro. A precise tabular monospace face for version numbers. Never pixelate utility text. These are the only table headings from left to right: “項目”     “目前版本”    “最新版本”.
Exactly four rows with one square checkbox and one small finely drawn pixel pictogram each, name to the left, two values in neat right-aligned columns. Row 1 CHECKED mint-green box with visible checkmark, pixel laundry on a clothesline, “Tendedero”    “2.2.0”     “2.3.0”.
Row 2 CHECKED mint-green box with visible checkmark, small pixel framed landscape, “XnView MP”    “1.8.0”    “1.8.1”.
Row 3 UNCHECKED empty box, small pixel brown package, “wget”    “1.24.5”    “1.25.0”.
Row 4 UNCHECKED empty box, small pixel branching twig, “git”    “2.50.0”    “2.51.0”.
Both new version and current version are clearly legible. Pressed-in checkboxes, understated fine separators. Deep pine green footer with EXACTLY four tactile subtly beveled rounded-rect buttons. Two grouped at bottom left reading “全選” and “全不選”, two at bottom right reading “取消” and “更新”. First three are understated lighter pine with fine pale edge and ivory text, primary “更新” is burnished golden amber with dark forest-green text. Optional small double-up-chevron glyph inside the golden button. Make all labels exact, no quote marks. No other buttons or text. No giant logo, no extra headings, no badges, no sidebar, no fake scanlines, no grunge, no outer poster lettering, no terminal, no watermark. The image is the app itself.
```

#### Original progress composition

```text
Use case: precise-object-edit, high-fidelity macOS utility UI mockup.
Input image 1 is the exact approved design reference and edit target. Create a SECOND SCREEN in the very same Stein Mac application by editing the supplied screenshot. Preserve the 4:3 canvas and the entire window frame, native Mac traffic lights, centered Stein title bar, deep green palette, amber beer mug icon with two chevrons, illustrated 16-bit brewery mountain banner, ivory inset panel, original typeface, margins and beveled button style. Keep the same detailed artwork and same scale. Change ONLY the screen contents and controls below the Mac title bar to a finished UPDATE PROGRESS window showing one failed update. All Chinese copy must be precisely spelled in Traditional Chinese, well aligned, printed in crisp modern Mac PingFang TC fonts.
On the illustrated banner, keep the icon and replace the main white title with “更新進度” and pale mint subtitle with “1 個項目更新失敗”. Preserve the right side artwork exactly.
In the ivory inset panel REMOVE ALL CHECKBOXES, old package names, version numbers and old column titles. Use four horizontal rows with hairline dividers and two aligned columns. Small bold deep green column headings “項目” and “更新狀態”. Each row has one small, elegant, distinct pixel art symbol on the left then the exact item name. Status on the right is an understated colored familiar icon and crisp text.
Row 1: pixel palette and brush pictogram then “繪圖工具 A”, at right dark red small circled X “失敗（關閉逾時）”.
Row 2: pixel arrows on a file pictogram then “轉檔工具 B”, at right brown-amber clock “24 小時後提醒”.
Row 3: small pixel shipping box pictogram then “共用套件 F”, at right gray closed lock “維持原版本”.
Row 4: tiny pixel download arrow into tray pictogram then “wget”, at right green circle check “更新完成”.
At bottom of the ivory panel place a warm pale amber narrow inset strip with a tiny amber warning triangle and one line of helpful legible dark text “A 仍在執行，請先儲存檔案再重試。” This message must not cover any row. No further text.
The deep green footer now has exactly THREE buttons, left to right: lower left a burnished golden primary button “重試失敗項目”, next to it an outlined green secondary button “稍後處理”, and at far bottom right a clearly DISABLED muted cool gray low-contrast button reading “確定”. Leave generous blank space separating the left pair and the disabled right button. No other labels. Remove all previous selection buttons. Keep even padding, strong hierarchy, premium finish and the same high readability. No callouts, captions or watermarks outside the UI.
```

# Stein 圖示設計紀錄

## 繁體中文

**採用第二輪 D 版。** 以深綠底襯托琥珀色像素啤酒杯，右上角兩個薄荷綠的向上箭頭表示升級。保留像素階梯與粗線條，方便在 Dock 的小尺寸上辨認。獨立圖示以第二輪 D 版為參考重新輸出，與比較圖中的像素位置可能略有差異。

| 檔案 | 用途 |
| --- | --- |
| [Stein-D.png](Stein-D.png) | 選定的透明背景單圖，1254 × 1254，供後續製作 macOS 圖示 |
| [Stein-concepts-02.png](Stein-concepts-02.png) | A 與 D 的第二輪比較圖，右側為確認的造型參考 |
| [Stein-concepts-01.png](Stein-concepts-01.png) | 第一輪 A、B、C、D 四種方向 |

![選定的 Stein 像素啤酒杯](Stein-D.png)

### SteinAskPass 授權圖示

**選用 [D 版終端機提示符號](SteinAskPass-D.png)。** SteinAskPass 的 Dock 圖示和授權視窗沿用 Stein 的啤酒杯與雙箭頭，右下角加上紫色外框和薄荷綠 `>_` 符號。主程式繼續使用原圖示。封裝時兩者分別產生 `SteinAskPass.icns` 和 `Stein.icns`。

四款候選依序為掛鎖、鑰匙、鎖孔盾牌和終端機提示符號。比較圖下排以 48 pt 顯示，每組左側為 Stein，右側為 SteinAskPass。

![四款授權圖示與 Dock 尺寸比較](SteinAskPass-concepts-01.png)

Stein 取德式啤酒杯之意。視窗如何延續圖示的配色和像素細節，見[介面設計與概念圖](Stein-interface.md)。

使用內建 imagegen 產生概念圖及兩次修訂。第一輪比較寫實、扁平、黏土和像素風。第二輪將 A 的循環符號改成上箭頭，將 D 的星星換成像素雙上箭頭。第三輪取 D 的視覺設計，移除標籤與比較圖背景。英文段落保留實際使用的提示詞。封裝腳本會從 D 版 PNG 建立 macOS 的多尺寸 ICNS 圖示。

---

## English

Stein takes its name from the German beer mug. See [interface design and mockups](Stein-interface.md) for the window palette and pixel details.

**Round two, option D was selected.** A pixel-art amber beer mug sits on a dark green tile with two mint upward chevrons in the top right. Broad steps and high contrast are intended to keep the upgrade mark readable in the Dock. The standalone artwork was regenerated from the approved board and may differ slightly at the pixel level.

| File | Purpose |
| --- | --- |
| [Stein-D.png](Stein-D.png) | Selected standalone 1254 × 1254 RGBA artwork for future macOS icon production |
| [Stein-concepts-02.png](Stein-concepts-02.png) | Second-round comparison of A and D, with the approved reference on the right |
| [Stein-concepts-01.png](Stein-concepts-01.png) | Initial exploration of four directions |

The built-in imagegen tool generated all three images. The packaging script creates a multi-resolution macOS ICNS file from the standalone D artwork.

### SteinAskPass authorization icon

**[Option D, the terminal prompt](SteinAskPass-D.png), was selected.** The SteinAskPass Dock icon and authorization window use the original mug and chevrons with a purple terminal and mint `>_` in the lower right. Packaging creates `SteinAskPass.icns` for the helper and preserves the original `Stein.icns` for the main app.

The [comparison sheet](SteinAskPass-concepts-01.png) shows four lower-right pixel badges, a padlock, key, shield with a keyhole and terminal prompt. In each 48 pt pair, Stein appears on the left and SteinAskPass on the right.

### Round 1 · Concept board

```text
Create one professionally designed, square, 2-by-2 concept comparison sheet for an original Mac desktop update manager. Show FOUR large distinct macOS app icon proposals, each a single clean superellipse tile, precisely centered on a soft pale neutral warm gray studio background with generous even gutters, subtle contact shadows, identical optical scale. A single quiet small graphite sans-serif letter A B C D centered BELOW each respective tile, outside icons, in reading order. No other letters or words. No headings. Art direction: tasteful, modern, iconic, touchable materials, excellent silhouette and clear at 32 pixels, clean and meticulously drawn. These are original icons, do not reproduce the Homebrew logo or any existing brand. Every design unmistakably revolves around a handled frothy amber beer mug.
Top left A: an immaculate silky deep midnight-blue glass tile. A front-facing translucent amber golden glass beer mug with a broad right handle, ivory foam, with a SINGLE chunky ivory clockwise refresh arrow symbol as a bold enamel graphic centered on the liquid on the front of the mug. Elegant and very legible at small scale, nothing outside the vessel.
Top right B: a vivid cobalt-to-azure tile, very refined flat geometric pictogram of a white outlined handled beer mug with minimal gold liquid. A bold white arrow pointing straight up cut through the amber center towards the foam. Strong contrast, almost two-color screen print, no other details.
Bottom left C: a high-key warm ivory tile, tactile sculpted chunky golden beer tankard, playfully rounded soft white foam cap, the thick turquoise-green enameled handle itself curls up into an arrowhead to form a compact update motif on the right. Simplified dimensional clay with soft light. No additional badge.
Bottom right D: an inky forest-green tile with a detailed but chunky, inviting retro pixel-art look, amber pint mug with handle, warm white foam, luminous golden pixel spark in the upper right, confidently stepped silhouettes with a few broad pixel shades, no text on the mug.
Perfectly aligned 2x2 composition, square artboard, every letter centered below its respective icon in its own clear space and visible, no crops. No numbers, no watermark, no Apple logo, no other decoration.
```

### Round 2 · A and D revision

Input image — [first board](Stein-concepts-01.png).

```text
Use the attached concept board as the exact reference for a narrow design revision. Make ONE landscape 2:1 comparison board containing only the TOP LEFT icon A and the BOTTOM RIGHT icon D from the reference, enlarged and set side-by-side, left A, right D. Preserve the existing matching superellipse tile shapes, background, original colors, materials, underlying mug forms and handles, contact shadows, foam shapes, and each icon's distinctive rendering. Two identically sized straight-on square tiles fully in frame with quiet slim warm-white gutters. Put only a small clean graphite letter A centered below the left tile, and D centered below the right tile, outside the tiles, exactly as before. No other text, no heading. No B or C.
A (left): preserve the dark sapphire blue polished 3D tile, transparent glass golden amber beer mug with realistic glossy clear right handle and fluffy ivory foam exactly as in A. REPLACE just the circular redo symbol on the face of the beer with one bold ivory enamel upgrade pictogram: a single straight chunky UPWARD pointing arrow floating above its own slim, straight horizontal ivory BASE BAR, very small clear gap separating arrow from bar, both centered on the amber front of the mug, large at small sizes, subtle embossed lighting like the old ivory enamel. Entire symbol on the golden drink below the foam. No circular arrow, no circle, no recycling, no checkmark.
D (right): preserve the dark forest green tile, EXACT warm golden retro 16-bit pixel-art beer mug with white pixel foam and amber pixel handle on the right. REMOVE the star and ALL sparkles. In the upper right corner within the green tile in place of the star draw a sharply pixelated, unmistakable pair of stacked upward-pointing chevrons like two chunky pixel caret shapes one above the other, the familiar retro game level up glyph. Bright pale mint and emerald rim for high contrast on dark green. Both point straight up, rectilinear pixel stair steps. Large enough to read at Dock size. Leave a clean green gap between this double-chevron and the mug. Keep D STRICTLY pixel art. Do not introduce stars, glitter, crosses, round arrows, numbers or badges. Show exactly these two refinements cleanly and closely matching the submitted assets.
```

### Round 3 · Selected standalone artwork

Input image — [second board](Stein-concepts-02.png). The area outside the tile is transparent.

```text
Use the attached comparison board as the edit source. Extract ONLY icon D, the green tile on the RIGHT. Return a single large square standalone macOS app icon with the outside of its rounded square fully transparent. The approved design must be preserved as faithfully as possible. Reproduce the entire original green rounded square tile, its green gently shaded bevel, the exact familiar amber pixel tankard with cream foam, right-side square loop handle, warm amber stepped highlights, and the same two bright mint GREEN pixelated upward chevrons stacked in the top right. Keep the same scale and placement inside the tile. The beer mug is the hero, sitting slightly left of center with the golden rectangular handle to the right. The two upward chevrons lie entirely inside the top right corner above the handle. Maintain the simple 16-bit chunky, hard square pixel geometry, short shadows and original colors with no added detail. Make it a clean isolated asset, straight-on, centered, tile filling nearly the whole square image with equal very narrow transparent margins on all sides. No letter D, no A, no text of any kind, no blue icon, no light backdrop or outer drop shadow, no stars or glints outside the mug, no curved arrows, no new objects. Only the right icon, intact, with transparency outside its rounded green tile.
```

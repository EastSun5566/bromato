# Bromato · 三波生存

使用 **Godot 4.6.3 stable、GDScript 與 Compatibility renderer** 製作。每局三波，每波 60 秒。前兩波結束可用擊殺賺到的金幣補血或強化。

## 在瀏覽器玩

Web 版沿用同一個 Godot 專案，使用 **WebAssembly、WebGL 2 和單執行緒匯出**。以桌面瀏覽器和鍵盤遊玩。

解壓 `Bromato-Web.zip`，在含有 `index.html` 的目錄執行下方指令，再開啟 [http://localhost:3000](http://localhost:3000)。

```sh
python3 -m http.server 3000 --bind 127.0.0.1
```

遊戲需要透過 HTTP 或 HTTPS 載入。上傳到靜態網站時，將匯出的所有檔案放在同一目錄，並確認伺服器以 `application/wasm` 提供 `.wasm`。單執行緒版可使用一般靜態託管。

## 在 Mac 上玩

### 方式一：Godot 專案（建議）

1. 安裝 Godot **4.6.3 Standard**，不需要 .NET 版。
2. 下載／clone 此專案，或解壓 `Bromato-source.zip`。
3. 在 Godot Project Manager 按 **Import**，選擇 `project.godot`。
4. 按 **F5**（部分 Mac 鍵盤為 Fn+F5），點 **BEGIN RUN**。

### 方式二：macOS 測試包

解壓 `Bromato-macOS.zip`，將 `Bromato.app` 移至自己的 Applications 資料夾後開啟。內含 Intel x86_64 與 Apple Silicon arm64。

本包**未簽章、未公證**，僅供本機原型測試，尚未在實體 Mac 驗證。macOS 可能阻擋啟動；若系統允許，可透過右鍵「打開」或「系統設定 → 隱私權與安全性 → 強制打開」處理此單一 app。Apple Silicon 若因未簽章而無法啟動，可在終端機為這個自己信任的本機測試包加上 ad-hoc 簽章：

```sh
codesign --force --deep --sign - "$HOME/Applications/Bromato.app"
open "$HOME/Applications/Bromato.app"
```

這不等於發行簽章或公證，也不需停用全機 Gatekeeper。若仍無法啟動，先使用方式一並回報錯誤訊息。

## 操作與規則

| 操作／物件 | 行為 |
|---|---|
| WASD／方向鍵 | 移動，斜向不加速，不能離開場地 |
| 自動射擊 | 每 0.5 秒瞄準最近敵人；無敵人時不射擊 |
| 藍色圓形 | 玩家，5 點生命 |
| 紅色圓形 | 追蹤敵人，一發子彈即可擊殺 |
| 敵人接觸 | 扣 1 點生命，之後 0.75 秒無敵並閃爍 |
| Esc | 暫停／恢復；視窗失去焦點時也會暫停 |
| 結算／暫停選單 | 可重新開始，所有戰鬥狀態會重設 |

存活到第三波倒數結束即勝利。敵人每累計 30 秒戰鬥時間提高生成頻率，最多同時 100 名。子彈只命中一名敵人，離場或滿兩秒即清除。致命接觸與本波時間歸零若發生在同一次更新，判定為死亡。

## 經驗與本局升級

擊殺後會在原地掉落 **1 XP** 的綠色菱形。靠近 **80 px** 會啟動吸取，掉落物以 **480 px/s** 追蹤玩家，碰到玩家才獲得 XP。掉落物最多 256 顆。超出時將新增 XP 合併到距離死亡位置最近的掉落物，總 XP 保持不變。

初始等級 1；每級需求依序為 **5、8、11……XP**（`5 + 3 × (目前等級 − 1)`）。升級扣除需求，保留溢出，暫停戰鬥與倒數並顯示三個不同選項。使用**滑鼠點選**或**方向鍵加 Enter** 選一項；Esc 無法略過，沒有重抽。足夠升多級時會連續選擇，中途不恢復戰鬥。

| 能力 | 每次效果 | 最大層數 |
|---|---|---|
| Rapid Fire | 射擊間隔 ×0.85，縮短現有冷卻但不補發 | 6 |
| Split Shot | 每次射擊 +1 顆；雙發 ±8°，三發 −12°／0°／+12° | 2 |
| Fleet Feet | 移速 +基礎值 10%，預設 +26 px/s | 5 |
| Vitality | 最大生命 +1，恢復 1 點生命 | 5 |
| Magnet | 吸取半徑 +30 px | 5 |

卡片顯示能力效果、前後數值與選擇後層數。滿級能力不再出現；剩餘不足三種時只顯示可選能力。全部滿級後 HUD 顯示 MAX，仍可收集掉落物但不再增加 XP 或出現選單。能力僅對本局有效，重玩清空經驗、能力、掉落物與待選選項。

一般暫停與升級選單會凍結掉落物及其吸取。死亡或第三波勝利後直接結算。

## 波次與局間商店

每次擊殺同時獲得 **1 金幣**。前兩波時間到時會清場並回收所有剩餘 XP。如果因此升級，先把能力選完再進商店。清場移除的敵人沒有擊殺或金幣獎勵。

| 商品 | 價格 | 效果 |
|---|---:|---|
| Repair | 6 金幣 | 恢復最多 2 點生命 |
| 能力強化 | 每項 12 金幣 | 進店時隨機抽最多兩種不同的未滿級能力，每項加一層 |

每間商店的每項商品限購一次。購買能力和 XP 升級共用層數上限，角色等級與 XP 維持原值。停用的商品會標明原因，例如滿血、金幣不足或售罄。用滑鼠或方向鍵加 Enter 買東西，或直接選 **Start Next Wave**。Esc 會留在商店。

下一波從場地中央開始，保留生命、能力、XP、金幣與擊殺數。商店與升級選單的停留時間不列入戰鬥時間。重玩從第一波與 0 金幣開始。

## 如何調整

- 開啟 `scenes/main.tscn`，選取根節點：調整單波長度、射擊間隔、敵人生成節奏與上限。
- 開啟玩家／敵人／子彈場景，選取根節點：調整各自速度、玩家生命／無敵時間、子彈存活時間。
- 場地與鏡頭固定為 1280×720，視窗可縮放，非 16:9 視窗使用留邊保持比例。
- UI 使用英文，說明使用繁體中文；目前沒有本地化系統。

`RunProgression` 管理 XP、升級需求、候選能力與層數；主場景將這些層數轉為本局移速、生命與射擊數值，不覆寫場景的基礎設定。經驗為獨立場景。

主場景負責固定時間步進、遊戲狀態、實體生命週期與 UI。玩家／敵人／子彈為獨立場景。碰撞層為 Player=1、Enemies=2、Projectiles=3（位元值 4）。接觸傷害與子彈碰撞由主場景的圓形／掃掠線段運算判定，不依賴延遲物理訊號；敵人不互相推擠。

## 驗證與匯出

在專案根目錄執行（`godot` 需為 4.6.3）：

```sh
godot --headless --editor --path . --import --quit
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --quit-after 120
```

Linux 雲端若預設使用者目錄不可寫，先設定以下目錄；Mac 一般不需要：

```sh
export XDG_DATA_HOME=/workspace/.local/share
export XDG_CONFIG_HOME=/workspace/.config
export XDG_CACHE_HOME=/workspace/.cache
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
```

macOS 匯出使用與引擎相符的 **4.6.3.stable export templates**；可在 Godot 的 **Editor → Manage Export Templates** 安裝。已提供 universal、無簽章的 `macOS` preset：

```sh
mkdir -p builds
godot --headless --path . --export-release macOS builds/Bromato-macOS.zip
```

安裝同版本的官方匯出模板後，也能在專案根目錄重新匯出 Web 版。

```sh
mkdir -p builds/web
godot --headless --path . --export-release Web builds/web/index.html
```

### 部署到 GitHub Pages

在 repo 的 **Settings → Pages → Build and deployment → Source** 選擇 **GitHub Actions**。私人 repo 須使用支援私人 GitHub Pages 來源的方案。

設定完成後，到 **Actions → Deploy Web game to GitHub Pages → Run workflow** 選擇 `main` 執行首次部署。之後每次 push 到 `main`，workflow 會用 Godot 4.6.3 執行測試、匯出 Web 版並部署。遊戲網址會顯示在成功的部署記錄。

有圖形顯示環境時，可選擇執行以下腳本，擷取各階段畫面，並用方向鍵與 Enter 測試選升級、購物和開始下一波。

```sh
godot --path . --script res://tests/visual_smoke.gd
```

截圖預設存至 `builds/screenshots/`，可用 `BROMATO_CAPTURE_DIR` 指定其他目錄。`.godot/`、`builds/`、匯出憑證不納入 Git；場景、腳本與 `.uid` 檔需保留。雲端任務已隔離，沿用現有 checkout 即可，不需另建 worktree。

## Mac 試玩驗收

- 從開始畫面進入，測試 WASD、方向鍵與斜向移動。
- 確認最近目標自動射擊、受傷閃爍、生命與擊殺數更新。
- Esc 暫停後等幾秒，確認倒數與場上物件不動；恢復後繼續。
- 靠近收集 XP，至少升級兩次，測試滑鼠與方向鍵加 Enter 選擇，確認能力生效。
- 升級選單停留幾秒，確認戰鬥、倒數與經驗掉落物都不動；Esc 不會關閉。
- 打完第一、二波，試著買補血或強化，也試一次直接跳過購買。記下進店時的金幣和剩餘生命，以及價格是否影響你的選擇。
- 打完第三波並重玩，確認從第一波、0 金幣、等級 1 與基礎能力開始。
- 改變視窗大小，確認畫面比例、按鈕操作正常。
- 記錄 Mac 型號／晶片、macOS 版本、啟動問題，以及操作與難度感受。

驗證紀錄見 `VALIDATION.md`。

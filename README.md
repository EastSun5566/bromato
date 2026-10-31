# Bromato · First Contact

使用 **Godot 4.6.3 stable / GDScript / Compatibility renderer** 製作的三分鐘生存原型。無外部套件、美術或音效依賴。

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

存活 **3:00** 即勝利。敵人每 30 秒增加生成頻率，最多同時 100 名。子彈只命中一名敵人，離場或滿兩秒即清除。同一個更新內若致命接觸與時間歸零同時發生，判定為死亡。

## 如何調整

- 開啟 `scenes/main.tscn`，選取根節點：調整局長、射擊間隔、敵人生成節奏與上限。
- 開啟玩家／敵人／子彈場景，選取根節點：調整各自速度、玩家生命／無敵時間、子彈存活時間。
- 場地與鏡頭固定為 1280×720，視窗可縮放，非 16:9 視窗使用留邊保持比例。
- UI 使用英文，說明使用繁體中文；目前沒有本地化系統。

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

有圖形顯示環境時，可選擇執行以下腳本，捕捉選單、遊戲、暫停與兩種結算畫面：

```sh
godot --path . --script res://tests/visual_smoke.gd
```

截圖預設存至 `builds/screenshots/`，可用 `BROMATO_CAPTURE_DIR` 指定其他目錄。`.godot/`、`builds/`、匯出憑證不納入 Git；場景、腳本與 `.uid` 檔需保留。雲端任務已隔離，沿用現有 checkout 即可，不需另建 worktree。

## Mac 試玩驗收

- 從開始畫面進入，測試 WASD、方向鍵與斜向移動。
- 確認最近目標自動射擊、受傷閃爍、生命與擊殺數更新。
- Esc 暫停後等幾秒，確認倒數與場上物件不動；恢復後繼續。
- 死亡後重玩；再試著存活三分鐘，勝利後重玩。
- 改變視窗大小，確認畫面比例、按鈕操作正常。
- 記錄 Mac 型號／晶片、macOS 版本、啟動問題，以及操作與難度感受。

驗證證據與限制見 `VALIDATION.md`。目前未含升級、商店、存檔、音效、手把或 Steam 整合。

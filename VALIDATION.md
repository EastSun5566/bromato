# 原型驗證紀錄

## 執行環境

- Godot `4.6.3.stable.official.7d41c59c4`，Linux x86_64。
- GDScript、Compatibility renderer，無第三方套件。
- 圖形檢查使用本機 dummy X display 與 Mesa llvmpipe OpenGL 軟體渲染。

## 已驗證

- Headless editor 匯入與正常啟動：無腳本錯誤。
- `tests/run_tests.gd`：**46 項檢查，0 失敗**，失敗會以非零狀態退出。
- 包含最近目標、無目標不射擊、0.5 秒射擊間隔、斜向速度、場地邊界、追蹤速度、0.75 秒無敵、持續接觸傷害、死亡、勝利、暫停／恢復、失焦暫停及兩種結算後重玩。
- 包含每 30 秒提高生成頻率、邊緣生成、100 名上限、掃掠子彈命中第一名敵人且不貫穿、擊殺數只增加一次、子彈兩秒／離場清除。
- 完整 10,801 個固定時間步進（約 180 秒）：實際執行追蹤、生成、射擊與清理並到達勝利。這個長時間生命週期測試刻意給玩家 200 秒無敵，**不代表真人難度已驗收**；一般受傷與死亡以獨立測試驗證。
- 圖形 smoke test 成功產生開始、戰鬥、暫停、勝利及失敗畫面。結算截圖以腳本切換狀態，僅驗證呈現；勝敗規則另由上述測試驗證。
- macOS release export 成功，ZIP CRC 完整；包含 `.pck` 與 universal Mach-O 的 **x86_64 + arm64** 架構。
- 官方 export template archive 與官方 `SHA512-SUMS.txt` 核對一致，未略過 TLS 或 checksum 驗證。

## 尚待 Mac 本機確認

- 實際執行檔啟動、Gatekeeper／ad-hoc 簽章行為、Mac 鍵盤輸入、視窗縮放及實機效能。
- 由真人分別完成死亡、三分鐘存活與重新開始，評估操作及生成節奏。
- macOS 包未簽章、未公證，並非 Steam 發行版本；未使用 Apple 開發者憑證。

Linux dummy display 不支援 V-Sync 切換，因此圖形檢查有一則對應的 driver warning，不影響上述渲染結果。無音效為原型既定範圍。

重現命令及 Mac 驗收清單見 `README.md`。測試／匯出日誌保存在忽略的 `builds/` 目錄。

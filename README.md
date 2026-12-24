# Escape from WW2 · Alpha 01

雙擊 **Play Escape from WW2.cmd**。啟動檔會用本機 D: 內嘅 Godot 4.7.2，首次匯入可能要等幾秒。如果搬去其他電腦，用 Godot 4.7 匯入 `project.godot` 再按 F5。呢份係可直接跑嘅工程，未打包獨立 EXE。

## 60 秒試玩

1. 游標指住中間紅白靶，按住 Ctrl 蹲低。橙點應該停喺沙包。放開 Ctrl，綠點應該移返去靶面。
2. 左鍵用步槍打低五個靶。第一槍開始計時。試下用五發完成，記錄只計今次遊戲。
3. 按空白鍵挑戰移動靶，撳 2 轉衝鋒槍。試下連射同點射，睇準星擴散同命中率。

| 操作 | 按鍵 |
| --- | --- |
| 移動、蹲低 | WASD、按住 Ctrl |
| 瞄準、射擊、縮放 | 滑鼠移動、左鍵、滾輪 |
| 步槍、衝鋒槍、換彈 | 1、2、R。只限手動裝填，步槍 5 / 30，衝鋒槍 30 / 90 |
| 重置、切換固定靶／移動靶 | T、空白鍵 |
| 暫停或繼續、全螢幕、退出 | Esc 或 F1、F11、Alt + F4 |

![Godot 實機截圖](art/Range.png)

## 美術同範圍

- [士兵及兩把槍](art/soldier.blend) 內有 24 格步行循環。選中 Smg 顯示第二把槍。Godot 嘅 [動作腳本](art_motion.gd) 直接控制模型關節，處理行走、蹲低、後座、換槍同裝填姿勢。
- [27 號輕坦](art/tank.blend) 係靜態掩體。兩個 .blend 同匯出嘅 GLB 都係本作原創，毋須下載第三方資產。遊戲只讀 assets/ 內嘅 GLB。重跑 art/ 內嘅 Blender 4.2 Python 腳本會重新產生同名原檔同模型，手改過嘅原檔應該先用 Git 留底。
- 本版集中試射擊手感，冇音效、可駕駛車輛、敵我 AI、戰役存檔或隨機設施。戰役玩法同未定嘅規則見 [設計方向](design/Direction.md)。

![士兵及槍械造型預覽](art/Soldier.png)

## 驗證

喺工程目錄用 PowerShell 執行。第一次完成匯入之後，可以略過 `--import` 嗰行。

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
& $godot --headless --path . --fixed-fps 60 --script res://tests/range_check.gd
```

檢查輸出尾行應該見到 `RANGE CHECK  44/44  failures []`。要重新擷取 Godot 預覽，用 `--script res://tests/preview.gd` 開啟圖像模式。

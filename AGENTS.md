# Escape from WW2｜AI 接手規則

## 1. 開工必讀（限呢 3 個短檔，< 15 KB）
1. 本檔 `AGENTS.md`
2. [STATUS.md](STATUS.md)（Goal / Todo / Done / 測試指令 / 唔好改走嘅規則）
3. [design/Direction.md](design/Direction.md)（長期已拍板玩法）

核對 `git status -sb` 同 `git log -3 --oneline`（Git 根目錄即本層 `escape-from-ww-2`，分支 `main`，未設遠端）。**冷資料按需先讀**：`README.md`（操作索引）、`design/WeaponStudy.md`（武器詳細研究）、`archive/DONE_HISTORY.md`（舊版本與開源素材評估）。

## 2. 派工與風格規矩
- **Agent HUD 派工必開**：透過 Agent HUD 開新工作階段或派工時，必須啟用 **`@Ponytail`、`$i-have-adhd`、`$caveman`**（極簡最少改動、分步直給結論、去廢話）。
- **直接喺現有 Git 工程改動**，保留未提交改動、分段測試同 commit；唔複製工程、唔打 ZIP、唔 push。
- **只留現用嘅程式**：改玩法時一併刪走失效嘅分支、設定、介面同過期測試，更新操作文件。舊做法留喺 Git，有實際需要先加返。
- **文件硬上限**：每輪交接只需更新 [STATUS.md](STATUS.md)（**嚴格保持 ≤ 150 行**，只留最近 2 個版本，舊紀錄剪入 [archive/DONE_HISTORY.md](archive/DONE_HISTORY.md)）；只有改操作鍵先改 `README.md`，只有改長期規則先改 `design/Direction.md`。
- **交付語言**：繁體廣東話，附實測結果、未驗證項目、主要風險；改到可玩版時附 `Play Escape from WW2.cmd` 連結。用戶指定只讀時唔改檔。

## 3. Godot Skills（按今輪改動檢查本機或讀原文）
來源：[GodotPrompter `d791c0e`](https://github.com/jame581/GodotPrompter/tree/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills)（本機已裝 physics / input / ai-navigation / hud / responsive-ui / godot-code-review，缺檔按需線上讀）：
- 射擊／遮擋／傷害：`physics-system`、`component-system`
- 按鍵／鏡頭／視野：`input-handling`、`camera-system`
- AI 警戒／尋路／狀態：`ai-navigation`、`state-machine`
- 姿勢／HUD／收尾：`animation-system`、`hud-system`、`responsive-ui`、`godot-code-review`

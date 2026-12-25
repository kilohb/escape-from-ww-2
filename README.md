# Escape from WW2

**可玩版本：Alpha 01.4（`628e23a`）　·　進度與待辦請睇 [STATUS.md](STATUS.md)**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[Goal / Todo / Done](STATUS.md)　·　[AI 接手規則](AGENTS.md)　·　[玩法規則](design/Direction.md)　·　[武器研究](design/WeaponStudy.md)　·　[歷史存檔](archive/DONE_HISTORY.md)

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript）。現版為 72 × 72 米實戰訓練與鋼靶場。

## 快速啟動

雙擊 [Play Escape from WW2.cmd](Play%20Escape%20from%20WW2.cmd)（預設用 D 槽 Godot 4.7.2；搬機時用 Godot 4.7 匯入 `project.godot` 按 F5）。

## 操作表

| 按鍵 | 功能 |
| --- | --- |
| `WASD` / `Shift` / `Ctrl` / `X` | 跑 / 按住慢行 / 按住蹲低（可望過近矮欄）/ 切換持槍匍匐 |
| `Space` | 實戰訓練雙向翻欄（0.9s）；靶場切換固定／移動靶 |
| `1` / `2` / `4`（或 `F5`） / `5` | Kar 98k / MP 40 / 狙擊版 / 輕機槍原型 |
| 左鍵 / `R` | 開火 / 手動換彈（空匣唔自動換） |
| 滑鼠貼邊 | Alpha 01.4.1 固定畫闊 32m，貼邊推鏡辨敵至 45m。滾輪同 F7 停用，右鍵預留指揮。 |
| 狙擊槍停穩 0.70s ＋ 滑鼠貼邊 | 畫面平滑拉闊至最多 36m，辨敵至 80m。移動即恢復 45m 視野，畫幅自動收返。 |
| `3` / `Q` / `V` | 副手（急救包群救 / 手榴彈 / 閃光彈）/ 輪換副手 / 近戰（背後無聲擊殺） |
| `F2` / `F4` / `F6` / `F8` | 切換靶場與訓練 / 長短靶 / 顯示頭身判定 / 切換無 HP（預設）↔ 原版 HP |
| `B` / `F3` / `T` / `F1` | 換護甲 0–2 / 換難度 / 重開 / 暫停與鳴謝（按 `C`） |

## 模組索引

| 範圍 | 主要檔案 | 對應測試 |
| --- | --- | --- |
| 武器數值與射擊 | [weapon_data.gd](weapon_data.gd)、[range.gd](range.gd) | `weapon_check.gd`、`ttfh_check.gd`、`aim_probe.gd` |
| 實戰、視野、護甲與救援 | [field.gd](field.gd)、[field_unit.gd](field_unit.gd)、[sight.gdshader](sight.gdshader) | `field_check.gd`、`view_check.gd`、`cone_check.gd`、`no_hp_check.gd` |
| 動作、翻欄、裝備與音效 | [art_motion.gd](art_motion.gd)、[field_gear.gd](field_gear.gd)、[field_throw.gd](field_throw.gd)、[weapon_audio.gd](weapon_audio.gd) | `pose_check.gd`、`movement_check.gd`、`vault_check.gd`、`feedback_check.gd` |
| 地形、靶場與 HUD | [scenery.gd](scenery.gd)、[range_props.gd](range_props.gd)、[hud.gd](hud.gd) | `range_check.gd`、`observation_check.gd` |

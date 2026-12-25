# Escape from WW2

**可玩版本 Alpha 02A　·　進度與待辦請睇 [STATUS.md](STATUS.md)**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[Goal / Todo / Done](STATUS.md)　·　[AI 接手規則](AGENTS.md)　·　[玩法規則](design/Direction.md)　·　[武器研究](design/WeaponStudy.md)　·　[歷史存檔](archive/DONE_HISTORY.md)

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript）。開場係實戰訓練，另有鋼靶場同波蘭一村 5v5。

## 快速啟動

雙擊 [Play Escape from WW2.cmd](Play%20Escape%20from%20WW2.cmd)（預設用 D 槽 Godot 4.7.2；搬機時用 Godot 4.7 匯入 `project.godot` 按 F5）。

### 波蘭一村 5v5

1. 按 `F9` 觀戰。綠隊由左面進攻，橙隊由右面防守。上方顯示兩邊可戰鬥人數同剩餘秒數。
2. 按 `Tab` 重開落場，接手一名綠隊步兵。用 WASD 沿兩條村路其中一條推進。企定、重傷或者陣亡，其他人會繼續打。
3. 90 秒內喺中央虛線圈（半徑 4 米）保持可戰鬥人數佔優 3 秒就突破。打和或落後會重計。攻方失去戰力或超時就由守方勝出。
4. 按 `T` 重開同一模式，`Tab` 重開切換觀戰／落場，`F9` 返實戰訓練。村戰固定無 HP，訓練場嘅難度、護甲同靶場切換鍵停用。

## 操作表

| 按鍵 | 功能 |
| --- | --- |
| `WASD` / `Shift` / `Ctrl` / `X` | 跑 / 按住慢行 / 按住蹲低（可望過近矮欄）/ 切換持槍匍匐 |
| `Space` | 實戰訓練同村戰雙向翻越低掩體（0.9 秒），靶場切換固定／移動靶 |
| `1` / `2` / `4`（或 `F5`） / `5` | Kar 98k / MP 40 / 狙擊版 / 輕機槍原型 |
| 左鍵 / `R` | 開火 / 手動換彈（空匣唔自動換） |
| 普通槍 | 畫闊固定 45 米，鏡頭跟人，滑鼠貼邊唔推鏡。辨敵上限 45 米，部分目標會喺畫外。滾輪同 F7 停用。 |
| 狙擊槍停穩 0.70 秒 ＋ 滑鼠貼邊 | 畫闊維持 45 米，鏡頭平滑推前，辨敵至 80 米。移動或換普通槍即歸位。 |
| `3` / `Q` / `V` | 副手（急救包群救 / 手榴彈 / 閃光彈）/ 輪換副手 / 近戰（背後無聲擊殺） |
| `F2` / `F4` / `F6` / `F8` | 切換靶場與訓練 / 長短靶 / 顯示頭身判定 / 切換無 HP（預設）↔ 原版 HP |
| `B` / `F3` / `T` / `F1` | 換護甲 0–2 / 換難度 / 重開 / 暫停與鳴謝（按 `C`） |

## 自動對戰

喺 `project.godot` 所在目錄開 PowerShell。每兩場用同一個戰鬥 seed 互換攻守，建議跑偶數場。

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd -- --brain_a=astra --brain_b=astra --matches=24 --seed=1939 --csv=res://.godot/arena.csv
```

新增 `ai/brain_neon.gd` 或 `ai/brain_deepseek.gd`，繼承 [brain_base.gd](ai/brain_base.gd)，實作 `func decide(state: Dictionary) -> Dictionary`。有檔案之後將參數改成 `--brain_a=neon` 或 `--brain_b=deepseek`。每隊每場各自開一個實例，每 0.2 秒收到唯讀戰況，以士兵 ID 回傳 `move_target`、`stance`、`fire_target`、`order`。共用戰鬥層會再核對射手視線同彈道。

CSV 嘅 A／B 跟大腦，`attacker` 先係當場攻方。首戰計第一槍，冇開火留空。陣亡同倒地分開計。奉命移動但連續 2 秒位移不足 0.35 米算一次卡路。相同 seed 嘅實時避讓同戰果仍可能有差異。[24 場自戰明細](design/arena-alpha-02a.csv)

## 模組索引

| 範圍 | 主要檔案 | 對應測試 |
| --- | --- | --- |
| 武器數值與射擊 | [weapon_data.gd](weapon_data.gd)、[range.gd](range.gd) | `weapon_check.gd`、`ttfh_check.gd`、`aim_probe.gd` |
| 實戰、視野、護甲與救援 | [field.gd](field.gd)、[field_unit.gd](field_unit.gd)、[sight.gdshader](sight.gdshader) | `field_check.gd`、`view_check.gd`、`cone_check.gd`、`no_hp_check.gd` |
| 動作、翻欄、裝備與音效 | [art_motion.gd](art_motion.gd)、[field_gear.gd](field_gear.gd)、[field_throw.gd](field_throw.gd)、[weapon_audio.gd](weapon_audio.gd) | `pose_check.gd`、`movement_check.gd`、`vault_check.gd`、`feedback_check.gd` |
| 地形、靶場與 HUD | [scenery.gd](scenery.gd)、[range_props.gd](range_props.gd)、[hud.gd](hud.gd) | `range_check.gd`、`observation_check.gd` |
| 村戰同導航 | [village.tscn](village.tscn)、[village_map.gd](ai/village_map.gd)、[navigation.gd](ai/navigation.gd) | `navigation_check.gd`、`village_check.gd` |
| 小隊決策同交火 | [brain_astra.gd](ai/brain_astra.gd)、[battle.gd](ai/battle.gd)、[fighter.gd](ai/fighter.gd) | `brain_check.gd`、`battle_check.gd`、[ai_arena.gd](tests/ai_arena.gd) |

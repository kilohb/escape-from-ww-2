# Escape from WW2

**可玩版本 Alpha 02A.3　·　進度與待辦請睇 [STATUS.md](STATUS.md)**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[Goal / Todo / Done](STATUS.md)　·　[AI 接手規則](AGENTS.md)　·　[玩法規則](design/Direction.md)　·　[武器研究](design/WeaponStudy.md)　·　[歷史存檔](archive/DONE_HISTORY.md)

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript）。開場係實戰訓練，另有鋼靶場同波蘭一村攻防。

## 快速啟動

雙擊 [Play Escape from WW2.cmd](Play%20Escape%20from%20WW2.cmd)（預設用 D 槽 Godot 4.7.2；搬機時用 Godot 4.7 匯入 `project.godot` 按 F5）。

### 波蘭一村（預設 5v5）

1. 按 `F9` 觀戰。綠隊由西面田邊入村，橙隊已佔住井邊同院牆。按 `F10` 換去舊對稱擂台，再按一次返新村。每次換圖由觀戰重開。
2. 按 `Tab` 重開落場，接手綠隊指揮官。用 WASD 沿南面彎路入村，或者由北面農院窄門繞入。指揮官存活時，隊員中近彈累積嘅壓制減少 30%。玩家企定、重傷或者陣亡，其他人會繼續打。
3. 90 秒內喺據點虛線圈（半徑 4 米）保持可戰鬥人數連續佔優 **15 秒**就突破。打和或落後會重計。攻方失去戰力或超時就由守方勝出。
4. 按 `T` 重開同一模式，`Tab` 重開切換觀戰／落場，`F9` 返實戰訓練。全遊戲無 HP，頭盔同背心分開計。村戰停用訓練難度、護甲同靶場切換鍵。

## 操作表

| 按鍵 | 功能 |
| --- | --- |
| `WASD` / `Shift` / `Ctrl` / `X` | 跑 / 按住慢行 / 按住蹲低（可望過近矮欄）/ 切換持槍匍匐 |
| `Space` | 實戰訓練同村戰雙向翻越低掩體（0.9 秒），靶場切換固定／移動靶 |
| `1` / `2` / `4`（或 `F5`） / `5` | Kar 98k / MP 40 / 狙擊版 / 輕機槍原型 |
| 左鍵 / `R` | 開火 / 手動換彈（空匣唔自動換） |
| 普通槍 | 45 米畫闊，角色鎖正中，貼邊都唔推鏡。辨敵上限 45 米，部分目標會喺畫外。滾輪同 F7 停用。 |
| 狙擊槍停穩 0.70 秒 ＋ 滑鼠貼邊 | 由畫面中心去邊緣最後 10% 先滑鏡，最快 16 米／秒，辨敵至 80 米。離邊或移動就滑返，換普通槍即置中。 |
| 輕機槍 | 按 `X` 趴低，或靠近沙包、矮牆等低掩體約 1.2 米內先可開火。60 發，壓制加倍。 |
| `3` / `Q` / `V` | 副手（急救包群救 / 手榴彈 / 閃光彈）/ 輪換副手 / 近戰（背後無聲擊殺） |
| `F2` / `F4` / `F6` | 切換靶場與訓練 / 長短靶 / 顯示頭身判定 |
| `B` / `F3` / `T` / `F1` | 換護甲 0–2 / 換難度 / 重開 / 暫停與鳴謝（按 `C`） |

村戰攻方每人兩粒破片彈，守方一粒。用 `Q` 換到手榴彈，左鍵擲出，最遠 16 米。落點 4 米內有友軍會禁投。首次觸地起計 1.2 秒，期間彈兩下。2 米內穿一級甲，外圈至 3.5 米重傷兼壓制滿，實牆擋爆風。冇紅圈提示。閃光彈觸地即爆。

## 自動對戰

喺 `project.godot` 所在目錄開 PowerShell。每兩場用同一個戰鬥 seed 互換攻守，建議跑偶數場。

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd -- --map=village --brain_a=astra --brain_b=deepseek --attack=6 --defend=5 --matches=24 --seed=1939 --csv=res://.godot/arena.csv
```

`--map=village` 係預設新村，`--map=mirror` 係舊擂台。每隊可設 1–12 人，攻守互換時人數跟角色。加 `--attack_commander=1 --defend_commander=3` 可改指揮官配槍（0 步槍、1 MP 40、2 狙擊、3 LMG）。直接觀戰用 `& '.\Play Escape from WW2.cmd' res://village.tscn -- --attack=6 --defend=5`。

新增 `ai/brain_neon.gd`，繼承 [brain_base.gd](ai/brain_base.gd)，實作 `func decide(state: Dictionary) -> Dictionary`。改用 `--brain_a=neon` 或 `--brain_b=neon`。每隊每場一個實例，每 0.2 秒收唯讀戰況。遍歷 `state.squad`，隊內用 `slot`，按全場唯一 `id` 回傳 `move_target`、`stance`、`fire_target`、`order`、`throw_target`、`peek`，可用 `delay` 延遲開火最多 0.2 秒。`safe_covers` 係蹲低時擋到已知威脅嘅掩體點，`last_seen_age` 同每人 `suppressed_age` 以秒計。AI 投彈冷卻 6 秒。戰鬥層會再核對射手視線、彈道同友軍位置。

CSV 嘅 A／B 跟大腦，`attacker` 先係當場攻方。首戰計第一槍，冇開火留空。陣亡同倒地分開計。`throws` 計投彈，`peek_shots` 計探頭射出嘅子彈。奉命移動但連續 2 秒位移不足 0.35 米算一次卡路。相同 seed 嘅實時避讓同戰果仍可能有差異。兩張圖嘅對戰數據見 [STATUS](STATUS.md)。

## 模組索引

| 範圍 | 主要檔案 | 對應測試 |
| --- | --- | --- |
| 武器數值與射擊 | [weapon_data.gd](weapon_data.gd)、[range.gd](range.gd) | `weapon_check.gd`、`ttfh_check.gd`、`aim_probe.gd` |
| 實戰、視野、護甲與救援 | [field.gd](field.gd)、[field_unit.gd](field_unit.gd)、[sight.gdshader](sight.gdshader) | `field_check.gd`、`view_check.gd`、`cone_check.gd`、`no_hp_check.gd` |
| 動作、翻欄、裝備與音效 | [art_motion.gd](art_motion.gd)、[field_gear.gd](field_gear.gd)、[field_throw.gd](field_throw.gd)、[weapon_audio.gd](weapon_audio.gd) | `pose_check.gd`、`movement_check.gd`、`vault_check.gd`、`feedback_check.gd` |
| 地形、靶場與 HUD | [scenery.gd](scenery.gd)、[range_props.gd](range_props.gd)、[hud.gd](hud.gd) | `range_check.gd`、`observation_check.gd` |
| 村戰同導航 | [village.tscn](village.tscn)、[village_map.gd](ai/village_map.gd)、[mirror_map.gd](ai/mirror_map.gd)、[navigation.gd](ai/navigation.gd) | `navigation_check.gd`、`village_check.gd` |
| 小隊決策同交火 | [brain_astra.gd](ai/brain_astra.gd)、[battle.gd](ai/battle.gd)、[fighter.gd](ai/fighter.gd) | `brain_check.gd`、`battle_check.gd`、`tactics_check.gd`、`throw_check.gd`、[ai_arena.gd](tests/ai_arena.gd) |

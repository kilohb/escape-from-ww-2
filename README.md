# Escape from WW2

**可玩版本 Alpha 02G.3　·　進度與待辦請睇 [STATUS.md](STATUS.md)**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[Goal / Todo / Done](STATUS.md)　·　[AI 接手規則](AGENTS.md)　·　[玩法規則](design/Direction.md)　·　[武器研究](design/WeaponStudy.md)　·　[歷史存檔](archive/DONE_HISTORY.md)

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript）。開場係實戰訓練，另有鋼靶場同波蘭大村攻防。

## 快速啟動

雙擊 [Play Escape from WW2.cmd](Play%20Escape%20from%20WW2.cmd)（預設用 D 槽 Godot 4.7.2；搬機時用 Godot 4.7 匯入 `project.godot` 按 F5）。

### 波蘭大村（預設 Astra 對 Astra，5v5）

1. 按 `F9` 觀戰。左上角點地圖切換波蘭大村／對稱擂台。大村可揀隨機、西路、北路、南路或雙路夾擊（西＋北）。
2. 點中央計分牌下排，切換攻守大腦、人數（5v5、6v5、8v5、10v5），或按 ⇄ 對調。每次修改即時開新局，選擇保留到離開遊戲。
3. 右上角點「攻方落場」或「守方落場」，接手該隊指揮官。友軍綠色，敵軍橙紅色。點「觀戰」可再揀陣營。`Tab` 預設落攻方，之後沿用上次選擇。落場或觀戰都會開新局。`T` 重開，`F10` 換圖，`F9` 返回。
4. 120 秒內攻方要喺井邊虛線圈（半徑 4 米）連續佔優 **15 秒**。人數打和或落後會重計。攻方失去戰力或超時就守方勝。玩家企定、倒地或陣亡，其他人會繼續打。

指揮官預設用 G43，兵種圖示有金點。單斜線係步槍、雙斜線半自動、三點衝鋒槍、扇形霰彈、十字準星狙擊、橫槓箭嘴機槍、短槓圓點手槍。

**村戰高位**　教堂西面木塔高 3.8 米，梯喺南面。行近梯腳或塔頂開口，按住 `Space` 上落，放手會停喺較近一端。廣場東面廢墟高 1.6 米，行近南面缺口撳一下 `Space` 爬上或跳落。攀爬時收槍，仍會中彈。兩處矮牆都可以架槍，露頭亦會畀人打中。守軍狙擊哨喺塔頂三處輪流觀察。廢墟機槍手聽到警報後按來火方向轉牆，收架、轉位同再架槍合共約 2.9 秒。

Astra 守軍有瞭望哨、巡邏兵同駐軍。每人有 150° 視野，連續望到同一敵人 1 秒或向佢開槍先共享敵人位置。守軍受壓、中槍或傷亡會即時拉警報，報告來火方向或傷亡位置。背後無聲擊殺例外。低掩體後探頭會保持外露，可以趁佢換彈或受壓低頭推進。指揮官存活時，隊員近彈壓制累積減少 30%。

## 操作表

| 按鍵 | 功能 |
| --- | --- |
| `WASD` / `Shift` / `Ctrl` / `X` | 跑 / 按住慢行 / 按住蹲低（可望過近矮欄）/ 企定切換匍匐，移動中按一下向前飛撲 |
| `Space` | 實戰訓練同村戰雙向翻越低掩體（0.9 秒），靶場切換固定／移動靶 |
| `1` 至 `7` | Kar 98k / G43 / MP 40 / M1897 / Kar 98k 狙擊版（亦可按 `F5`）/ MG 34 / P08 |
| 左鍵 / `R` | 開火 / 手動換彈（空匣唔自動換） |
| 普通槍 | 畫闊 45 米。鏡頭跟滑鼠方向平滑前移，最多 11 米。辨敵由角色起計 38 米，部分目標仍會喺畫外。滾輪同 F7 停用。 |
| `5` 狙擊槍 | 停穩 0.65 秒，游標移到中心至邊緣最後 8%，每秒推鏡 18 米，最遠辨敵 80 米。推過半米就可以拉返游標瞄準，鏡頭留喺原位。移動、換槍或拎副手先滑返。 |
| `4` M1897 | 7 發裝，每槍 7 粒彈丸，分開計彈道、命中同壓制。準星估算整發至少一粒命中嘅機會，實際要睇散佈同遮擋。適合 10 米內近戰，最遠 16 米。 |
| `6` MG 34 | 空地企定按住左鍵，自動趴低，0.50 秒後開火。放手 0.35 秒起身，按 `WASD` 即起身。按 `X` 可以保持趴低，再按一次起身。靠近低掩體約 1.2 米內可直接架槍。50 發，壓制加倍。 |
| `E` / `Q` / `V` | 收放副手（急救包群救 / 手榴彈 / 煙霧彈）/ 輪換副手 / 近戰（背後無聲擊殺） |
| `F2` / `F4` / `F6` | 切換靶場與訓練 / 長短靶 / 顯示頭身判定 |
| `B` / `F3` / `T` / `F1` | 換護甲 0–2 / 換難度 / 重開 / 暫停與鳴謝（按 `C`） |

**飛撲**　地面移速超過 2.2 米／秒時撳 `X`，沿移動方向撲 2.2 米，撞牆就停。0.35 秒落地，收勢 0.25 秒，期間唔可以開火或起身。之後保持趴低，再撳 `X` 起身。飛撲冷卻 1.8 秒。

**村戰重傷**　靠近低掩體時，護甲旁會亮起「掩體」。無甲軀幹中普通槍有 50% 機會重傷。倒地會自動呼救，畫面提示火線暴露、隊友趕到或施救進度。用 `WASD` 爬到掩體後，停低等隊友用急救包救你。AI 傷兵會搵附近擋到來火嘅位置，救援兵去同一處蹲低施救。30 秒內冇人救就會失救。

村戰攻方每人兩粒破片彈，守方一粒。用 `Q` 換到手榴彈，左鍵擲出，最遠 16 米。落點 4 米內有友軍會禁投，垂直相隔超過 3.5 米除外。首次觸地起計 1.2 秒，期間彈兩下。企立或蹲低時，2 米內穿一級甲，外圈至 3.5 米重傷兼壓制滿。趴低或飛撲時，距離 1.8–3.5 米改為暈 0.8 秒兼壓制滿。實牆擋爆風。禁投時預覽線轉紅。破片彈同閃光彈落地會微閃同叮一聲。

攻方頭三個位同機槍手各有一粒煙霧彈（玩家落場佔指揮官一席）。最遠 18 米，落地 1 秒後遮蔽半徑 4.5 米，維持 11 秒。煙幕後方會變灰，雙方都睇唔穿，盲射命中率乘 0.25。

攻方 AI 分左右兩翼同後方火力組。頭三個位嘅 AI 各有一粒閃光彈，最遠 13.5 米，落地 0.5 秒後爆，範圍 4.1 米。AI 暈眩 2.5 秒，玩家 1.5 秒。玩家喺 2.5–4.1 米外圈趴低或飛撲只暈 0.75 秒。閃光彈同破片彈各自冷卻 6 秒。兩張圖嘅 AI 會分段開火，命中率乘 0.50，射向掩體後或跑緊嘅人會再降低。玩家沿用原本槍械數值。

## 自動對戰

喺 `project.godot` 所在目錄開 PowerShell。每兩場用同一個戰鬥 seed 互換攻守，建議跑偶數場。

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd -- --map=village --approach=random --brain_a=astra --brain_b=neon --attack=6 --defend=5 --matches=2 --seed=1939 --csv=res://.godot/arena.csv
```

`--map=village` 係預設新村，`--approach=random|west|north|south|split` 揀進攻路線，隨機路線跟每對換邊場次嘅種子。`--map=mirror` 係舊擂台，會忽略路線。每隊可設 1–12 人，攻守互換時人數跟角色。加 `--attack_commander=6 --defend_commander=4` 可改指揮官配槍（編號 0–6 對應按鍵 1–7，例子係攻方 P08、守方狙擊）。直接觀戰用 `& '.\Play Escape from WW2.cmd' res://village.tscn -- --attack=6 --defend=5`。

現有 `astra` 同 `neon`。新增 `ai/brain_NAME.gd` 繼承 [brain_base.gd](ai/brain_base.gd)，實作 `func decide(state: Dictionary) -> Dictionary` 就會出現喺選單。每隊每場一個實例，每 0.2 秒收唯讀戰況。按士兵全場 `id` 回傳意圖，`smoke_target`、`flash_target`、`throw_target` 三揀一，`peek` 維持探頭。用 `Guns.GUNS[u.weapon].role` 分兵種。村戰守方 `is_lookout` 優先派狙擊手，冇就派指揮官。`move_target` 保留 `lookout_pos` 或 `ruin_pos` 嘅高度，士兵會自行上落。兩邊每人都用自己嘅 `contacts`，通報後先有全隊 `enemies`。戰鬥層會再核對射手視線同彈道。

CSV 嘅 A／B 跟大腦，`attacker` 先係當場攻方。首戰計第一槍，冇開火留空。陣亡同倒地分開計。`approach` 記實際路線，`alarm` 記守軍有冇拉警報，`dives` 計 AI 飛撲次數，`throws` 計破片彈，`smokes` 計煙霧彈，`flashes` 計閃光彈，`peek_shots` 計探頭開火次數（霰彈一槍計一次）。奉命移動但連續 2 秒位移不足 0.35 米算一次卡路。相同 seed 嘅實時避讓同戰果仍可能有差異。最近驗收數據見 [STATUS](STATUS.md)。

## 模組索引

| 範圍 | 主要檔案 | 對應測試 |
| --- | --- | --- |
| 武器數值與射擊 | [weapon_data.gd](weapon_data.gd)、[range.gd](range.gd) | `weapon_check.gd`、`ttfh_check.gd`、`aim_probe.gd` |
| 實戰、視野、護甲與救援 | [field.gd](field.gd)、[field_unit.gd](field_unit.gd)、[sight.gdshader](sight.gdshader) | `field_check.gd`、`view_check.gd`、`cone_check.gd`、`no_hp_check.gd` |
| 動作、翻欄、裝備與音效 | [art_motion.gd](art_motion.gd)、[field_climb.gd](field_climb.gd)、[field_gear.gd](field_gear.gd)、[field_throw.gd](field_throw.gd)、[weapon_audio.gd](weapon_audio.gd) | `pose_check.gd`、`movement_check.gd`、`vault_check.gd`、`feedback_check.gd` |
| 地形、靶場與 HUD | [scenery.gd](scenery.gd)、[range_props.gd](range_props.gd)、[hud.gd](hud.gd) | `range_check.gd`、`observation_check.gd` |
| 村戰同導航 | [village.tscn](village.tscn)、[village_map.gd](ai/village_map.gd)、[mirror_map.gd](ai/mirror_map.gd)、[navigation.gd](ai/navigation.gd) | `navigation_check.gd`、`village_check.gd`、`verticality_check.gd` |
| 小隊決策同交火 | [brain_astra.gd](ai/brain_astra.gd)、[brain_neon.gd](ai/brain_neon.gd)、[battle.gd](ai/battle.gd)、[fighter.gd](ai/fighter.gd) | `brain_check.gd`、`battle_check.gd`、`tactics_check.gd`、`garrison_check.gd`、`throw_check.gd`、[ai_arena.gd](tests/ai_arena.gd) |

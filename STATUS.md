# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-25 更新　·　可玩版本 Alpha 02A（`2dfe581`）　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考 RWR＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**　Alpha 02A 波蘭一村 5v5。按 `F9` 觀戰或返回訓練，`Tab` 重開切換觀戰／進攻，`T` 原模式重開。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

### Next（Alpha 02｜波蘭一村爭奪戰）
- [ ] **02A+**　等 Neon 同 DeepSeek 各自補 `ai/brain_neon.gd`、`ai/brain_deepseek.gd` 後同 Astra 兩兩互換攻守。比較突破率、首戰時間、傷亡同卡路。
- [ ] **02B 奪點**（圈內人數優勢 60s 奪點）→ **02C 前線重生與勝負**。

### Later（Alpha 03+）
- [ ] **03A 背囊負重**（GLoot）→ **03B 軍箱與屍體搜刮** → **03C 共用倉庫、撤離、賣貨與 Loot Box** → 載具與設施。

---

## DONE（只留最近 2 個版本）

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 02A**<br>`f79b18f`、`1f650fd`、`2dfe581` | [村戰](village.tscn)、實地烘焙導航、共用頭身／無 HP／裝甲、四槍、2 米近彈壓制、救援、[Astra](ai/brain_astra.gd) 同 [CSV 對戰](tests/ai_arena.gd)。 | 無畫面 **977/977**、4 份 probe 零失敗。RTX 4080 Laptop D3D12 1366×768、1680×720 各 **435/435**，兩個場景各啟動 100 幀無錯。 |
| **Alpha 01.4.2**<br>`89218b1` | 固定 45 米畫闊，停用滾輪同 F7。Kar 98k／MP 40／LMG 鎖人，辨敵上限 45 米，包括畫外。狙擊槍停穩 0.70 秒、滑鼠進入外圍 15% 先推鏡，最遠 80 米，移動或換普通槍即歸位。 | 已驗 42 幀回穩、四向貼邊、斜向 80 米、遮擋、切槍同移動。MP 40 原版 HP 模式按已辨認目標距離計遠距散布。槍表沿用 [01.4.1](archive/DONE_HISTORY.md)。 |

**驗收**　單兵繞屋偏移 2.50 米。1v1 自主互射。4 人過 2 米窄門後分散，最小間距 0.88 米。5v5 玩家企定或倒地仍推進、交火同救人。用內建 `NavigationAgent3D` 避讓同分開站位，冇匯入外部插件。倒地停避讓，受命移動 2 秒位移不足 0.35 米計一次卡路。

**02A 臨時勝負**　攻方限 90 秒，中央半徑 4 米圈內可戰鬥人數連續佔優 3 秒即突破。攻方全失戰力或超時守方贏。02B 正式 60 秒奪點另做。

**[Astra 自戰 24 場](design/arena-alpha-02a.csv)**　seed 1939–1950 每組換邊。A 勝 14、B 勝 10。攻方突破 14/24（58.3%），平均第一槍 0.20 秒、每場 4.92 人陣亡（倒地另計）、救起共 46 人次、卡路 0 次。兩邊每場都有開火。首戰較早，同 seed 戰果可變，未證明平衡。另用被動測試腦驗過 90 秒超時同攻守互換。

**[大腦介面](ai/brain_base.gd)**　每隊每場一個實例。每 0.2 秒 `func decide(state: Dictionary) -> Dictionary`。唯讀戰況只提供己方、視線內敵人、最後目擊位置、掩體、目標同時間。按己方 ID 回傳 `move_target`、`stance`、`fire_target`、`order`。開火前再查士兵視線同槍口。見 [接入方法](README.md#自動對戰)。

---

## 唔好當成 Bug 改走

- 急救包一包同時救起範圍內所有無牆阻隔傷兵（包括敵軍，救敵軍會反擊且無獎）。
- 擊殺 EXP 只喺玩家造成死亡時派一次；重傷零分，失救可結算，獲救清除歸屬。
- 空匣按 R 手動換彈，唔自動換彈；`1/2/4/5` 係槍、`3` 副手、`V` 近戰唔佔格、背後無聲擊殺。
- HUD 精簡、唔顯示未接通嘅假數據；瞄準線低透明度深灰、開火收起、唔用顏色預告爆頭。

## 重跑全部檢查（PowerShell，於 `project.godot` 目錄）

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
foreach ($t in 'range_check','field_check','pose_check','observation_check','view_check','cone_check','vault_check','movement_check','no_hp_check','trial_check','weapon_check','ttfh_check','aim_probe','accuracy_probe','figure_probe','crawl_probe','navigation_check','battle_check','brain_check','village_check') {
    & $godot --headless --path . --fixed-fps 60 --script "res://tests/$t.gd" --quit-after 3200
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot --headless --path . --max-fps 120 --script res://tests/feedback_check.gd --quit-after 2200
if ($LASTEXITCODE -ne 0) { throw "feedback_check failed" }
& $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd -- --brain_a=astra --brain_b=astra --matches=24 --seed=1939 --csv=res://.godot/arena.csv
if ($LASTEXITCODE -ne 0) { throw "arena failed" }

foreach ($res in '1366x768','1680x720') {
    $gpu = '--path','.','--windowed','--resolution',$res,'--position','10000,10000','--rendering-driver','d3d12','--audio-driver','Dummy','--fixed-fps','60'
    foreach ($t in 'view_check','observation_check','cone_check','movement_check','trial_check','vault_check','weapon_check','navigation_check','battle_check','brain_check','village_check') {
        & $godot @gpu --script "res://tests/$t.gd" --quit-after 3200
        if ($LASTEXITCODE -ne 0) { throw "$res $t failed" }
    }
    & $godot @gpu --quit-after 100
    if ($LASTEXITCODE -ne 0) { throw "$res startup failed" }
    & $godot @gpu res://village.tscn --quit-after 100
    if ($LASTEXITCODE -ne 0) { throw "$res village startup failed" }
}
```

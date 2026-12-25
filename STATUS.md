# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-25 更新　·　Alpha 02A.3（`23fde75`）　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[AI 研究](design/AiStudy.md)　·　[槍械對齊](design/WeaponAlignment.md)　·　[資源短名單](design/Assets.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考版＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**　`F9` 進出村戰，`F10` 換圖重開觀戰，`Tab` 切換觀戰／進攻指揮官，`T` 同模式重開。預設 5v5，每隊 1–12 人。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

### Next（Alpha 02｜波蘭一村爭奪戰）
- [ ] **Neon 接手**　用 [介面](ai/brain_base.gd) 寫 `brain_neon.gd`，保持 [DeepSeek](ai/brain_deepseek.gd) 相容。三方兩兩換邊，每張圖獨立比較。DeepSeek 繼承 Astra，修改父類會影響兩邊。
- [ ] **試玩**　比較由田邊入村同舊擂台。睇守軍火力、攻方搶位同院牆塞路，保留已佔村嘅防守優勢。
- [ ] **02B 奪點**（圈內人數優勢 60s 奪點）→ **02C 前線重生與勝負**。

### Later（Alpha 03+）
- [ ] **03A 背囊負重**（GLoot）→ **03B 軍箱與屍體搜刮** → **03C 共用倉庫、撤離、賣貨與 Loot Box** → 載具與設施。

---

## DONE（只留最近 2 個版本）

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 02A.3**<br>`14c2584`、`f7116f0`、`cf53483`、`ccb02dd`、`cb1ce19`、`23fde75` | 四槍姿勢／移速、近彈方向、情報時效、背風掩體、反應時間同兩張地圖。退役 F8 舊 HP，刪除數值傷害、分支、顯示同舊測試，舊版留喺 Git。 | 無畫面 **1466/1466**、4 份 probe 零失敗。RTX 4080 Laptop D3D12 1366×768、1680×720 各 **783/783**，兩個場景各啟動 100 幀。 |
| **Alpha 02A.2**<br>`0f77e83`、`5974c7c`、`d7c1ea9`、`3ecb23e`、`a1cb274`、`b0169f1` | 普通槍置中，延伸視距停穩後外圍 10% 最快 16 米／秒。輕機槍需趴低或架槍，壓制加倍。破片彈彈跳、掩體探頭、指揮官、動態人數同 64×34 米村圖。 | 無畫面 **1163/1163**、4 份 probe 零失敗。RTX 4080 Laptop D3D12 1366×768、1680×720 各 **618/618**，訓練同村戰各啟動 100 幀無錯。[LMG 20 米趴射平均首中 1.034 秒](design/ttfh-alpha-02a2.csv)。 |

**村戰**　[新村](ai/village_map.gd) 72×40 米，西面田野同農院通往井邊，5 間村屋、14 個掩體候選位。守軍開局已駐守據點。舊 [擂台](ai/mirror_map.gd) 64×34 米，48 個候選位。兩圖共用導航、戰鬥同計分。90 秒內攻方喺半徑 4 米圈內連續佔優 15 秒即突破，打和或落後歸零。攻方失去戰力或超時就守方勝。

**實測**　單兵繞屋偏移 3.20 米，4 人過 2 米窄門最小間距 0.87 米，全速接近首見 3.40 秒。驗過 1v1、玩家企定、倒地獲救後繼續交火同 F10 來回換圖。未有人手試玩。

**武器**　[TTFH](design/ttfh-alpha-02a3.csv) 每項 10,000 次。LMG 20 米趴低同架槍首發命中率同為 16%，回穩後平均 0.534 秒首中。連回穩分別 1.034／1.284 秒。狙擊槍 5／10 米命中率 55%／65%，射擊間隔 0.95 秒。

**[Astra](ai/brain_astra.gd)**　每兵初見反應 0.25–0.55 秒，交火中轉目標唔重置，失去接觸超過 1.6 秒先重新計。MP 40 留位 0.5–1.5 秒後繞側，步槍 3–5 秒，狙擊 6–10 秒，LMG 優先架槍。最後 30 秒留人掩護，兩人佔住據點後附近隊友守住外圍。

**[大腦介面](ai/brain_base.gd)**　每隊每場一個實例。每 0.2 秒 `func decide(state: Dictionary) -> Dictionary` 收唯讀快照。保留 `covers`、`last_seen`，加 `last_seen_age`（敵軍 id → 秒）、`safe_covers: Array[Vector3]`（蹲低可擋住已知威脅，近期情報 3 秒）。每位隊員加 `suppressed_from: Vector3`、`suppressed_age: float`（未受近彈為 ZERO／INF）、`motion`、`heat`。

按士兵全場 `id` 回傳 `move_target`、`stance`、`fire_target`、`order`、`throw_target`、`peek`。可用 `delay` 推遲開火最多 0.2 秒。只可向自己望到嘅敵人開火，戰鬥層再驗視線同彈道。見 [接入方法](README.md#自動對戰)。

**Astra 對 DeepSeek**　每列 24 場，seed 1939–1950 每對互換攻守。首槍同陣亡係場均，救起、投彈、探頭發數、卡路係總數。受命移動 2 秒位移不足 0.35 米計一次卡路。同 seed 實時避讓仍可有差異。

| 地圖／編制 | Astra／DeepSeek 勝 | 攻方突破 | 首槍秒 | 陣亡 | 救起 | 投彈 | 探頭 | 卡路 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| [新村 5v5](design/arena-02a3-village-astra-deepseek-5v5.csv) | 12／12 | 0/24 | 7.23 | 5.50 | 36 | 11 | 182 | 0 |
| [新村 6v5](design/arena-02a3-village-astra-deepseek-6v5.csv) | 14／10 | 10/24 | 7.13 | 5.71 | 33 | 21 | 176 | 6 |
| [擂台 5v5](design/arena-02a3-mirror-astra-deepseek-5v5.csv) | 18／6 | 6/24 | 7.26 | 4.04 | 29 | 67 | 163 | 4 |
| [擂台 6v5](design/arena-02a3-mirror-astra-deepseek-6v5.csv) | 22／2 | 12/24 | 6.97 | 5.04 | 25 | 119 | 216 | 9 |

**限制**　新村 5v5 兩隊每場都開火，守方全勝。6v5 有 4 場卡路，seed 1948 嘅 DeepSeek 攻方有一場零開火。舊擂台 5v5／6v5 分別有 8／6 場一邊零開火。Astra 新村自戰 5v5 突破 1/24、卡路 0 次，6v5 突破 15/24、卡路 13 次。樣本只反映呢版地圖同 AI。

---

## 唔好當成 Bug 改走

- 急救包一包同時救起範圍內所有無牆阻隔傷兵（包括敵軍，救敵軍會反擊且無獎）。
- 擊殺 EXP 只喺玩家造成死亡時派一次；重傷零分，失救可結算，獲救清除歸屬。
- 空匣按 R 手動換彈，唔自動換彈；`1/2/4/5` 係槍、`3` 副手、`V` 近戰唔佔格、背後無聲擊殺。
- HUD 精簡、唔顯示未接通嘅假數據；瞄準線低透明度深灰、開火收起、唔用顏色預告爆頭。

## 重跑全部檢查（PowerShell，於 `project.godot` 目錄）

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
foreach ($t in 'range_check','field_check','pose_check','observation_check','view_check','cone_check','vault_check','movement_check','no_hp_check','trial_check','weapon_check','ttfh_check','aim_probe','accuracy_probe','figure_probe','crawl_probe','navigation_check','battle_check','brain_check','village_check','throw_check','tactics_check') {
    & $godot --headless --path . --fixed-fps 60 --script "res://tests/$t.gd" --quit-after 3200
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot --headless --path . --max-fps 120 --script res://tests/feedback_check.gd --quit-after 2200
if ($LASTEXITCODE -ne 0) { throw "feedback_check failed" }
foreach ($n in 5,6) {
    & $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd -- --brain_a=astra --brain_b=astra --attack=$n --defend=5 --matches=24 --seed=1939 "--csv=res://.godot/arena-${n}v5.csv"
    if ($LASTEXITCODE -ne 0) { throw "arena failed" }
    foreach ($map in 'village','mirror') {
        & $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd -- --map=$map --brain_a=astra --brain_b=deepseek --attack=$n --defend=5 --matches=24 --seed=1939 "--csv=res://.godot/${map}-astra-deepseek-${n}v5.csv"
        if ($LASTEXITCODE -ne 0) { throw "comparison failed" }
    }
}

foreach ($res in '1366x768','1680x720') {
    $gpu = '--path','.','--windowed','--resolution',$res,'--position','10000,10000','--rendering-driver','d3d12','--audio-driver','Dummy','--fixed-fps','60'
    foreach ($t in 'view_check','observation_check','cone_check','movement_check','trial_check','vault_check','weapon_check','navigation_check','battle_check','brain_check','village_check','throw_check','tactics_check') {
        & $godot @gpu --script "res://tests/$t.gd" --quit-after 3200
        if ($LASTEXITCODE -ne 0) { throw "$res $t failed" }
    }
    & $godot @gpu --quit-after 100
    if ($LASTEXITCODE -ne 0) { throw "$res startup failed" }
    & $godot @gpu res://village.tscn --quit-after 100
    if ($LASTEXITCODE -ne 0) { throw "$res village startup failed" }
}
```

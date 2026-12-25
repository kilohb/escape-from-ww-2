# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-25 更新　·　Alpha 02A.2（`8bfc054`）＋ RWR 研究／DeepSeek 候選腦　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[RWR AI 研究](design/RwrAIStudy.md)　·　[RWR 槍械對齊](design/RwrParityPlan.md)　·　[RWR 資源短名單](design/RwrAssets.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考 RWR＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**　Alpha 02A.2 波蘭一村，預設 5v5，每隊 1–12 人。按 `F9` 觀戰或返回訓練，`Tab` 重開切換觀戰／進攻指揮官，`T` 原模式重開。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

### Next（Alpha 02｜波蘭一村爭奪戰）
- [x] **02A+ DeepSeek 候選腦**　[`brain_deepseek.gd`](ai/brain_deepseek.gd)（64 行；Astra 之上加反應延遲、壓制找 cover、last_seen 側移）。對 Astra 24 場：5v5 **14/24**、6v5 **11/24**；卡路 5v5 0、6v5 1（基準 3、6）。詳見 [RWR AI 研究](design/RwrAIStudy.md)、[5v5 CSV](design/arena-deepseek-5v5.csv)、[6v5 CSV](design/arena-deepseek-6v5.csv)。
- [ ] **02A+ 修正**　6v5 守方 3/12 弱、全體攻方突破 70.8%<基準 79.2%；最後 30 秒 urgent 仍成隊衝；`_shelter` 未驗 LOS。等 Neon 補 `brain_neon.gd` 再兩兩互換攻守。
- [ ] **02A+ RWR 對齊**　先去 [RWR 資源短名單](design/RwrAssets.md) 換 4 槍聲＋HUD icon（零 logic）；再跟 [槍械對齊](design/RwrParityPlan.md) 做 LMG 架槍 prone 準度、stance 比例、Scope 身份。Astra／Neon 用 parity matrix，唔好一次過搬 engine。**WW2 槍／載具 wiki＋本地 stats 已整理到 resources `wiki\`（56-agent QA；202 個 wiki 武器 row）**。
- [ ] **02B 奪點**（圈內人數優勢 60s 奪點）→ **02C 前線重生與勝負**。

### Later（Alpha 03+）
- [ ] **03A 背囊負重**（GLoot）→ **03B 軍箱與屍體搜刮** → **03C 共用倉庫、撤離、賣貨與 Loot Box** → 載具與設施。

---

## DONE（只留最近 2 個版本）

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 02A.2**<br>`0f77e83`、`5974c7c`、`d7c1ea9`、`3ecb23e`、`a1cb274`、`b0169f1` | 普通槍置中，延伸視距停穩後外圍 10% 最快 16 米／秒。輕機槍需趴低或架槍，壓制加倍。破片彈彈跳、掩體探頭、指揮官、動態人數同 64×34 米村圖。 | 無畫面 **1163/1163**、4 份 probe 零失敗。RTX 4080 Laptop D3D12 1366×768、1680×720 各 **618/618**，訓練同村戰各啟動 100 幀無錯。[LMG 20 米趴射平均首中 1.034 秒](design/ttfh-alpha-02a2.csv)。 |
| **Alpha 02A**<br>`f79b18f`、`1f650fd`、`2dfe581` | [村戰](village.tscn)、實地烘焙導航、共用頭身／無 HP／裝甲、四槍、2 米近彈壓制、救援、[Astra](ai/brain_astra.gd) 同 [CSV 對戰](tests/ai_arena.gd)。 | 無畫面 **977/977**、4 份 probe 零失敗。RTX 4080 Laptop D3D12 1366×768、1680×720 各 **435/435**，兩個場景各啟動 100 幀無錯。 |

**驗收**　單兵繞屋偏移 6.40 米，4 人過 2 米窄門最小間距 0.87 米，兩路全速首見 4.65 秒。1v1 自主互射。5v5、改指揮官配槍嘅 6v5 玩家企定或倒地仍推進、交火同救人。另跑 7v5 換邊同 1v12 被動測試腦互換攻守，驗過 90 秒超時。48 個掩體位，AI 每次探頭起身 0.28–0.38 秒、短射、縮低 0.22–0.32 秒，頭身判定同步。

**02A.2 勝負**　攻方限 90 秒，中央半徑 4 米圈內可戰鬥人數連續佔優 15 秒即突破。打和或落後歸零，攻方全失戰力或超時守方贏。指揮官存活減 30% 近彈壓制。攻方每人 2 粒破片彈、守方 1 粒，AI 冷卻 6 秒。首觸地後 1.2 秒爆，落點 4 米內有友軍禁投。

**Astra 自戰**　seed 1939–1950 互換攻守，48 場雙方都有開火，首槍均為 6.20 秒（[舊版](design/arena-alpha-02a.csv) 0.20 秒）。倒地另計。受命移動 2 秒位移不足 0.35 米計一次卡路。仍有局部擠塞，同 seed 戰果可變，未證明平衡。

| 編制 | A／B 勝 | 攻方突破 | 場均陣亡 | 救起 | 投彈 | 探頭發數 | 卡路 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [5v5](design/arena-alpha-02a2-5v5.csv) | 10／14 | 10/24（41.7%） | 5.08 | 48 | 125 | 159 | 3 |
| [6v5](design/arena-alpha-02a2-6v5.csv) | 11／13 | 19/24（79.2%） | 5.88 | 55 | 136 | 232 | 6 |

**[大腦介面](ai/brain_base.gd)**　每隊每場一個實例。每 0.2 秒 `func decide(state: Dictionary) -> Dictionary`。唯讀 `squad` 按 `slot` 排列，0 係指揮官，`live_grenades` 由觸地至引爆提供爆點。按士兵全場 `id` 回傳 `move_target`、`stance`、`fire_target`、`order`、`throw_target`、`peek`。開火前再查個人視線同槍口。見 [接入方法](README.md#自動對戰)。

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

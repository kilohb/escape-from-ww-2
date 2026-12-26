# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-26 更新　·　Alpha 02E 高低差同警戒（基線 `2211e8c`，未提交）　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[AI 研究](design/AiStudy.md)　·　[槍械對齊](design/WeaponAlignment.md)　·　[資源短名單](design/Assets.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考版＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**　`F9` 觀戰，左上揀地圖同進攻路線，中間揀雙方大腦、互換攻守同人數，右上落場、重開或返回。預設 Astra 對 Astra 5v5，每隊支援 1–12 人。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

### Next（Alpha 02E）
- [ ] **Neon 覆核**　先做 Post-Astra 平衡審計，對照攻守差距、近彈反應、側襲同守哨交火。截圖見 `.godot/verticality.png`、`village-watch-1366.png`、`village-play-1366.png`。
- [ ] **試玩**　繞去哨兵背後，對比靜默接近、開火同警報後反應。從地下向兩個平台投彈，再上塔試離靶向下射擊。
- [ ] **後續**　前線重生與勝負。

### Later（Alpha 03+）
- [ ] **03A 背囊負重**（GLoot）→ **03B 軍箱與屍體搜刮** → **03C 共用倉庫、撤離、賣貨與 Loot Box** → 載具與設施。

---

## DONE（只留最近 2 個版本）

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 02E**（未提交） | 修正高位投彈、向下瞄準、梯上受傷。兩隊共用 150° 視野、通報延遲、聽聲同側襲反應。 | 無畫面 21 組 **2748/2748**，另 4 組 probe 零失敗、6v5 夾擊 115/115。D3D12 1366×768 六組 **1120/1120**，包括村戰 116/116、高低差 40/40，兩場景各啟動 100 幀。未有人手試玩。 |
| **Alpha 02D Sprint 2**（`2211e8c`） | 木塔、廢墟、玩家同 AI 攀爬、七槍平衡、機槍壓制同霰彈近戰。 | 無畫面 21 組 **2703/2703** 同 4 組 probe 零失敗，另驗 6v5 夾擊 115/115。D3D12 1366×768 六組 **1092/1092**，兩場景各啟動 100 幀。村戰 114/114、實機 116/116。未有人手試玩。 |

**[武器](weapon_data.gd)**　`1–7` 揀 Kar 98k、G43、MP 40、M1897、Kar 狙擊版、MG 34、P08。Kar 無甲身體即死，G43 連點會積熱。M1897 裝 7 發，每發 7 粒，0.075 弧度全錐角。準星同 [TTFH](tests/ttfh_check.gd) 按整發至少命中一次估算，未扣散佈。實測瞄準軀幹每組 512 槍，一槍即死率（無甲／一級甲）10 米 96.7%／93.6%，20 米 39.6%／22.1%。同發可補殺，保留射前已有嘅倒地保護。

**MG 34**　50 發，趴低或架槍先可射，兩者回穩同為 0.50 秒。停步至首次命中 10／15／20 米平均 0.603／0.633／0.674 秒，見 `.godot/ttfh-alpha-02d.csv`。已架槍連射追瞄一級甲軀幹，每距離 2,000 次，計埋倒地保護，10／15 米開火至死亡平均 0.767／0.835 秒（10.59／11.43 發），未計遮擋。兩個大腦嘅機槍手喺 35 米內交火唔會因停留期滿起身直衝。同一目標每秒點射約 0.8 秒，換目標先重新瞄準。霰彈兵 12 米內先開火。

**鏡頭同槍火**　普通槍置中。狙擊槍停穩 0.65 秒，游標超過中心到邊緣 92% 時以 18 米／秒推鏡，超過半米離邊鎖定，維持 80 米辨敵。移動、換槍、拎副手回中。槍焰 45 毫秒，幼彈道 50 毫秒，連射每第四發偏暖。

**[新村](ai/village_map.gd)**　西路經農院、北路經白樺林、南路經風車麥田，夾擊走西＋北。隨機跟對戰種子。井邊半徑 4 米內攻方連續佔優 15 秒就突破，平手或落後歸零，90 秒超時或攻方失去戰力由守方勝出。[對稱擂台](ai/mirror_map.gd) 保持 64×34 米，忽略路線，唔啟用瞭望警報。

**[高位](field_climb.gd)**　教堂旁木塔高 3.8 米，南面按住 Space 上落，放手去較近一端。東面廢墟高 1.6 米，南面輕按 Space 攀上或跳落。攀爬收槍，受傷中斷跌返地面。高位離靶瞄向地面。玩家同 AI 可投上平台，破片彈喺平台原地彈兩下，爆風同壓制計三維距離。平台矮牆可架槍，雙向射線受實體遮擋。兩處各有單一入口，地面導航到梯腳，玩家同 AI 共用攀爬，平台內直行。

**戰鬥**　低掩體探頭後持續外露，換彈、壓制達 0.65 或明令蹲低隱蔽先縮低。攻方頭三人各一粒煙霧彈，射程 18 米。落地 1 秒後遮蔽半徑 4.5 米，維持 11 秒，最後 2 秒淡出。遮斷雙方視線，盲射命中率乘 0.25。副手用 `Q` 循環急救包、手榴彈、煙霧彈。

**[大腦介面](ai/brain_base.gd)**　每 0.2 秒呼叫 `func decide(state: Dictionary) -> Dictionary`。唯讀快照加 `attack_axis`、`lookout_pos`、`ruin_pos`、`patrol_points`、`alarm`、`alarm_pos`、`alarm_age`、`smokes`。每兵加 `is_lookout`、`smokes`、`smoke_cd`、`reloading`、個人 `attack_axis`、`facing`、`contacts`、`heard_from`、`heard_age`。可回傳 `smoke_target` 同 `watch_target`，詳見[接入方法](README.md#自動對戰)。

**[Astra](ai/brain_astra.gd) 同 [Neon](ai/brain_neon.gd)**　兩隊各兵只向親眼見到嘅敵人開火或投破片彈。前方 150°，3.8 米內可察覺身後，近彈後兩秒放寬到 6 米。開警報後仍保留個人目擊。單兵連續望住同一敵人 1 秒，或向佢開火先共享位置同更新 `last_seen`。斷視線、倒地或死就中斷。守方按首個通報方向戒備。

**聽聲同反應**　22 米內聽到槍聲、未見敵先蹲低望約 1 秒，最多派最近一名機動兵探查。連射唔會無限重置。新目標偏離面向超過 60° 要等 0.45–0.80 秒。塔上外露守兵辨敵 60 米，守軍按崗位向外望。Astra 投煙遮自己條路，留另一側掩護。

**6v5 快測**　Astra 對 Neon，seed 1939–1941 換邊。村戰 2–4，攻守各贏 3 場，平均首槍 2.11 秒。西路守方兩勝，北路攻方兩勝，南路各一。北路第 3 場卡路 2 次，第 4 場最快 1.28 秒開火。對稱擂台 2–4，突破 5/6，平均首槍 5.12 秒，卡路 1 次。12 場雙方都有開火。樣本細，實時避讓會令戰果浮動。

---

## 唔好當成 Bug 改走

- 急救包一包同時救起範圍內所有無牆阻隔傷兵（包括敵軍，救敵軍會反擊且無獎）。
- 擊殺 EXP 只喺玩家造成死亡時派一次；重傷零分，失救可結算，獲救清除歸屬。
- 空匣按 R 手動換彈，唔自動換彈；`1–7` 係槍、`E` 收放副手、`V` 近戰唔佔格、背後無聲擊殺。
- HUD 精簡、唔顯示未接通嘅假數據；瞄準線低透明度深灰、開火收起、唔用顏色預告爆頭。

## 重跑全部檢查（PowerShell，於 `project.godot` 目錄）

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
foreach ($t in 'range_check','field_check','pose_check','observation_check','view_check','cone_check','vault_check','movement_check','no_hp_check','trial_check','weapon_check','ttfh_check','aim_probe','accuracy_probe','figure_probe','crawl_probe','navigation_check','battle_check','brain_check','village_check','throw_check','tactics_check','garrison_check','verticality_check') {
    & $godot --headless --path . --fixed-fps 60 --script "res://tests/$t.gd" --quit-after 6000
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot --headless --path . --max-fps 120 --script res://tests/feedback_check.gd --quit-after 2200
if ($LASTEXITCODE -ne 0) { throw "feedback_check failed" }
& $godot --headless --path . --fixed-fps 60 --script res://tests/village_check.gd --quit-after 6000 '--' --attack=6 --defend=5 --approach=split --attack_commander=6 --defend_commander=4
if ($LASTEXITCODE -ne 0) { throw "split formation failed" }
foreach ($map in 'village','mirror') {
    & $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd '--' "--map=$map" --approach=random --brain_a=astra --brain_b=neon --attack=6 --defend=5 --matches=6 --seed=1939 "--csv=res://.godot/02e-final-$map-astra-neon.csv"
    if ($LASTEXITCODE -ne 0) { throw "arena failed" }
}
$gpu = '--path','.','--windowed','--resolution','1366x768','--position','10000,10000','--rendering-driver','d3d12','--audio-driver','Dummy','--fixed-fps','60'
foreach ($t in 'verticality_check','village_check','weapon_check','garrison_check','pose_check','battle_check') {
    & $godot @gpu --script "res://tests/$t.gd" --quit-after 6000
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot @gpu --quit-after 100
if ($LASTEXITCODE -ne 0) { throw "training startup failed" }
& $godot @gpu res://village.tscn --quit-after 100
if ($LASTEXITCODE -ne 0) { throw "village startup failed" }
```

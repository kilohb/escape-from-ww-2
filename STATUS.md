# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-26 更新　·　Alpha 02G.1 交火節奏、守位同傷兵救援（基線 `57bc3ff`，未提交）　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[AI 研究](design/AiStudy.md)　·　[槍械對齊](design/WeaponAlignment.md)　·　[資源短名單](design/Assets.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考版＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**　`F9` 觀戰，左上揀地圖同進攻路線，中間揀雙方大腦、互換攻守同人數，右上落場、重開或返回。預設 Astra 對 Astra 5v5，每隊支援 1–12 人。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

### Next（Alpha 02G.1）
- [ ] **Neon 覆核**　先審計村戰 6／8／10 人進攻同對稱圖守方優勢，掩體倍率維持 0.45。睇 `.godot/village-watch-1366.png`、`village-aid-1366.png` 同 `verticality.png`。
- [ ] **試玩**　F9 觀戰，輪流揀西、北、南路，睇哨兵開場蹲低、攻兵換位同投閃光彈。落場重傷時用 WASD 爬返掩體，停低睇隊友施救。
- [ ] **後續**　前線重生與勝負。

### Later（Alpha 03+）
- [ ] **03A 背囊負重**（GLoot）→ **03B 軍箱與屍體搜刮** → **03C 共用倉庫、撤離、賣貨與 Loot Box** → 載具與設施。

---

## DONE（只留最近 2 個版本）

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 02G.1**（未提交） | AI 分段開火、掩體同跑動折減、互射重傷、兩分鐘限時、開局駐塔同廢墟、南北路外移、西路補兩棵樹、獨立閃光彈冷卻、兩腦分守掩體、傷兵循來火方向揀掩體、救援隊友蹲低警戒。 | 無畫面 21 組 **3161/3161**，4 組 probe 零失敗，另驗 6v5 夾擊 120/120（曾一次攻方未開火，原測試連跑 5 次全過）。D3D12 1366×768 六組 **1156/1156**，包括村戰 121/121、高低差 40/40，兩場景各啟動 100 幀。未有人手試玩。 |
| **Alpha 02F**（`57bc3ff`） | MG 34 自動趴射、AI 命中折減、兩翼夾擊、支援組、受壓保命同閃光彈。修正聽聲優先次序、高台友軍判定同哨兵掃視。 | 無畫面 21 組 **2969/2969**，另 4 組 probe 零失敗、6v5 夾擊 116/116。D3D12 1366×768 六組 **1141/1141**，包括村戰 117/117、高低差 40/40，兩場景各啟動 100 幀。未有人手試玩。 |

**[武器](weapon_data.gd)**　`1–7` 揀 Kar 98k、G43、MP 40、M1897、Kar 狙擊版、MG 34、P08。Kar 無甲身體即死，G43 連點會積熱。M1897 裝 7 發，每發 7 粒，0.075 弧度全錐角。準星同 [TTFH](tests/ttfh_check.gd) 按整發至少命中一次估算，未扣散佈。實測瞄準軀幹每組 512 槍，一槍即死率（無甲／一級甲）10 米 96.7%／93.6%，20 米 39.6%／22.1%。同發可補殺，保留射前已有嘅倒地保護。

**MG 34**　50 發。空地企定按住左鍵自動趴低，0.50 秒後開火。放手 0.35 秒或移動起身，按 X 手動趴低就會保持。靠低掩體直接架射。停步至首次命中 10／15／20 米平均 0.603／0.633／0.674 秒，見 `.godot/ttfh-alpha-02d.csv`。已架槍連射追瞄一級甲軀幹，每距離 2,000 次，計埋倒地保護，10／15 米開火至死亡平均 0.767／0.835 秒（10.59／11.43 發），未計遮擋。兩個大腦嘅機槍手喺 35 米內交火唔會因停留期滿起身直衝。每輪點射約 0.8 秒，換目標重新瞄準。霰彈兵 12 米內先開火。

**鏡頭同槍火**　普通槍置中。狙擊槍停穩 0.65 秒，游標超過中心到邊緣 92% 時以 18 米／秒推鏡，超過半米離邊鎖定，維持 80 米辨敵。移動、換槍、拎副手回中。槍焰 45 毫秒，幼彈道 50 毫秒，連射每第四發偏暖。

**[新村](ai/village_map.gd)**　村圖 96×94 米。西路距井 45.5 米，北、南路各 44 米，樹林遮擋開局視線。夾擊走西＋北。隨機跟對戰種子。井邊半徑 4 米內攻方連續佔優 15 秒就突破，平手或落後歸零，120 秒超時或攻方失去戰力由守方勝出。[對稱擂台](ai/mirror_map.gd) 保持 64×34 米，忽略路線，唔啟用瞭望警報。

**[高位](field_climb.gd)**　狙擊哨開局蹲喺塔頂約 1.5 秒，機槍手喺廢墟架槍。教堂旁木塔高 3.8 米，南面按住 Space 上落，放手去較近一端。東面廢墟高 1.6 米，南面輕按 Space 攀上或跳落。攀爬收槍，受傷中斷跌返地面。高位離靶瞄向地面。玩家同 AI 可投上平台，破片彈喺平台原地彈兩下，爆風同壓制計三維距離。平台矮牆可架槍，雙向射線受實體遮擋。兩處各有單一入口，地面導航到梯腳，玩家同 AI 共用攀爬，平台內直行。

**重傷救援**　重傷自動呼救。玩家用 WASD 爬，停低先派人。兩圖 AI 傷兵會揀實際路程 8 米內、擋到最近來火嘅掩體，以每秒 1.15 米爬去會合，唔會爬梯。已安全、搵唔到掩體或卡住就原地等。會合點仍暴露喺最近 3 秒嘅火線會暫緩派人。玩家射傷 AI 亦會記低來火方向。隊友距離會合點不足 1.2 米就蹲低警戒還火，傷兵到齊轉為施救 1.5 秒，原有一包群救規則不變。

**戰鬥**　低掩體探頭後持續外露，換彈、壓制達 0.65 或明令蹲低隱蔽先縮低。攻方頭三個位同機槍手各一粒煙霧彈，射程 18 米。落地 1 秒後遮蔽半徑 4.5 米，維持 11 秒，最後 2 秒淡出。遮斷雙方視線，盲射命中率乘 0.25。副手用 `Q` 循環急救包、手榴彈、煙霧彈。

**[大腦介面](ai/brain_base.gd)**　每 0.2 秒呼叫 `func decide(state: Dictionary) -> Dictionary`。唯讀快照加 `attack_axis`、`lookout_pos`、`ruin_pos`、`patrol_points`、`alarm`、`alarm_pos`、`alarm_age`、`smokes`。敵人目擊紀錄有 `suppression`。每兵加 `casualty_age`（倒地或死亡起計，救起重設為 INF）、`aid_pos`（救援會合點，暫緩派人時為 `null`）、`flashes`、`flash_cd`、`is_lookout`、`smokes`、`smoke_cd`、`reloading`、個人 `attack_axis`、`facing`、`contacts`、`heard_from`、`heard_age`。可回傳 `watch_target` 同一個投擲位置（`flash_target`、`throw_target` 或 `smoke_target`），詳見[接入方法](README.md#自動對戰)。

**[Astra](ai/brain_astra.gd) 同 [Neon](ai/brain_neon.gd)**　兩隊各兵只向親眼見到嘅敵人開火或投破片彈。前方 150°，3.8 米內可察覺身後，近彈後兩秒放寬到 6 米。開警報後仍保留個人目擊。單兵連續望住同一敵人 1 秒，或向佢開火先共享位置同更新 `last_seen`。斷視線、倒地或死就中斷。守方按首個通報方向戒備。

**聽聲同反應**　22 米內聽到槍聲、未見敵先蹲低望約 1 秒，最多派最近一名機動兵探查。連射唔會無限重置。新目標偏離面向超過 60° 要等 0.45–0.80 秒。塔上外露守兵辨敵 60 米，守軍按崗位向外望。警報後哨兵繼續掃視。受壓、突破中或攻方餘下不足 28 秒時唔會停步聽聲。

**分隊**　兩腦按每兵進攻方向分左右翼，外側 9–12 米，內側 5–6 米，村戰機槍同狙擊喺約 18.5 米支援。攻兵壓制達 0.35、1.2 秒內有近彈或 10 米內隊友喺過去 3 秒倒下，優先搵安全掩體，空地趴低。前排接近據點時，冇射線嘅支援兵會換位。接敵後輪流掩護同蹲行，附近有傷兵時最多掩護 8 秒，最後 28 秒例外。煙幕遮住進攻路線、守兵受壓或暈眩就趁機突破。最後 28 秒，攻兵受壓低於 0.65 仍可推進，空匣機槍手唔會繼續趴守。對稱圖守軍到指定掩體先駐守，攻方支援兵喺距中心約 11 米嘅屋角掩護兩翼。

**AI 交火**　兩圖 AI 命中率乘 0.50。對方靠掩體或只露頭再乘 0.45（一次），跑速超過 2.5 米／秒再乘 0.72。AI 互射無甲軀幹普通命中有 55% 重傷，玩家攻守維持 30%。栓動、狙擊同霰彈每槍後觀察約 0.9–1.5 秒，半自動每輪 2–3 槍，衝鋒槍同機槍每輪約 0.45／0.8 秒，停約 0.8–1.3 秒。停火期間繼續探頭。

**投擲**　攻方頭三位 AI 各一粒閃光彈，最遠 13.5 米，觸地即爆、4.1 米內暈 2.5 秒。與破片彈各自冷卻 6 秒，近戰優先閃光，亦可投向不足 2.5 秒嘅目擊位置。友軍 4.1 米內禁投閃光彈，倒地友軍按 2.5 米計。同隊破片彈投擲指令相隔至少 2.2 秒，禁投距離 4 米，垂直相隔超過 3.5 米除外。

**換邊快測**　Astra 對 Neon，seed 1939–1941，每組 6 場，村戰西、北、南路各換邊一次。時長同首槍按 CSV 計秒，其餘次數係各組總和。

| 地圖 | 時長中位 | 突破率 | 平均首槍 | 卡路 | 閃光 | 救援 | Astra–Neon |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 對稱圖 5v5 | 21.90 | 0/6（0%） | 5.64 | 2 | 10 | 6 | 3–3 |
| 村戰 6v5 | 50.36 | 2/6（33.3%） | 5.16 | 3 | 8 | 12 | 3–3 |
| 村戰 8v5 | 44.68 | 5/6（83.3%） | 5.20 | 5 | 4 | 8 | 2–4 |
| 村戰 10v5 | 47.87 | 3/6（50%） | 5.09 | 8 | 5 | 12 | 2–4 |

**覆核重點**　對稱圖卡路由 11 減至 2，兩次都屬攻方，守方全勝。村戰 8v5 北路第 4 場守方未開火，3 死 2 重傷，未拉警報。10v5 卡路最多。每組只得 6 場，實時避讓會令同一 seed 嘅結果有差異。

**加測**　村戰 5v5，seed 1939–1947 共 18 場，Astra 7–11 Neon。中位 43.16 秒，首槍平均 5.12 秒，突破 4/18，卡路 3、閃光 17、救援 24。連同上表 42 場都喺 120 秒前完場。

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
foreach ($attack in 5,6,8,10) {
    $map = if ($attack -eq 5) { 'mirror' } else { 'village' }
    & $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd '--' "--map=$map" --approach=random --brain_a=astra --brain_b=neon "--attack=$attack" --defend=5 --matches=6 --seed=1939 "--csv=res://.godot/02g1-$map-${attack}v5.csv"
    if ($LASTEXITCODE -ne 0) { throw "arena failed" }
}
& $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd '--' --map=village --approach=random --brain_a=astra --brain_b=neon --attack=5 --defend=5 --matches=18 --seed=1939 --csv=res://.godot/02g-1-retest-village-astra-neon.csv
if ($LASTEXITCODE -ne 0) { throw "5v5 village failed" }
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

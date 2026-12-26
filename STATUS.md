# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-26 更新　·　Alpha 02C Sprint 1（基線 `c4e39b7`，未提交）　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[AI 研究](design/AiStudy.md)　·　[槍械對齊](design/WeaponAlignment.md)　·　[資源短名單](design/Assets.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考版＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**　`F9` 觀戰，左上揀地圖同進攻路線，中間揀雙方大腦、互換攻守同人數，右上落場、重開或返回。預設 Astra 對 Astra 5v5，每隊支援 1–12 人。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

### Next（Alpha 02C）
- [ ] **Neon 審閱**　睇 `.godot/village-watch-1366.png`、`village-play-1366.png`、`village-fire-1366.png`、`shotgun.png`。未提交。
- [ ] **試玩**　用 `5` 推鏡後拉返游標試瞄 40／55 米。試近距霰彈壓制、密集兵種圖示、兩圖交火同卡路。
- [ ] **後續**　前線重生與勝負。

### Later（Alpha 03+）
- [ ] **03A 背囊負重**（GLoot）→ **03B 軍箱與屍體搜刮** → **03C 共用倉庫、撤離、賣貨與 Loot Box** → 載具與設施。

---

## DONE（只留最近 2 個版本）

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 02C Sprint 1** | 七槍、E 副手、狙擊鎖鏡、槍焰幼彈道、兵種圖示、Astra 同 Neon 按兵種分工。 | 無畫面 20 組 **2553/2553**，另 4 份 probe 零失敗。D3D12 1366×768 八組 **1226/1226**，訓練同村戰各啟動 100 幀。村戰無畫面 114/114、D3D12 116/116，另驗 6v5 夾擊自訂指揮官配槍 115/115。未有人手試玩。 |
| **Alpha 02B**（`9bb92fb`、`c4e39b7`） | 可點擊觀戰介面、煙霧彈、持續探頭、96×72 米大村、多路進攻、哨兵同巡邏。保留 Astra 同 Neon。 | 無畫面 1862/1862、4 份 probe 零失敗、D3D12 789/789。 |

**[武器](weapon_data.gd)**　`1–7` 揀 Kar 98k、G43、MP 40、M1897、Kar 狙擊版、MG 34、P08。MG 34 趴低或架低牆先可射。M1897 每發五粒，0.085 弧度全錐角，各自判定命中、遮擋同壓制。姿勢倍率暫同 P08，新槍沿用現有音效。[首次命中測試](tests/ttfh_check.gd) 輸出 `.godot/ttfh-alpha-02c.csv`，霰彈按五粒全對準估算，實戰會散開。

**鏡頭同槍火**　普通槍置中。狙擊槍停穩 0.70 秒，游標超過中心到邊緣 92% 時以 18 米／秒推鏡，超過半米離邊鎖定，維持 80 米辨敵。移動、換槍、拎副手回中。槍焰 45 毫秒，幼彈道 50 毫秒，連射每第四發偏暖。

**[新村](ai/village_map.gd)**　西路經農院、北路經白樺林、南路經風車麥田，夾擊走西＋北。隨機跟對戰種子。井邊半徑 4 米內攻方連續佔優 15 秒就突破，平手或落後歸零，90 秒超時或攻方失去戰力由守方勝出。[對稱擂台](ai/mirror_map.gd) 保持 64×34 米，忽略路線，唔啟用瞭望警報。

**瞭望台**　教堂旁木台高 1.35 米。導航沿用平面，人物、命中判定同視線跟梯級高度，木梯同欄杆唔擋彈。驗過上落台、巡邏點、草垛翻越同架槍。今輪窄門測試最小間距 0.88 米。西路全速直跑首次見敵 4.90 秒，實戰因走線同兵種而異。

**戰鬥**　低掩體探頭後持續外露，換彈、壓制達 0.65 或明令蹲低隱蔽先縮低。攻方頭三人各一粒煙霧彈，射程 18 米。落地 1 秒後遮蔽半徑 4.5 米，維持 11 秒，最後 2 秒淡出。遮斷雙方視線，盲射命中率乘 0.25。副手用 `Q` 循環急救包、手榴彈、煙霧彈。

**[大腦介面](ai/brain_base.gd)**　每 0.2 秒呼叫 `func decide(state: Dictionary) -> Dictionary`。唯讀快照加 `attack_axis`、`lookout_pos`、`patrol_points`、`alarm`、`alarm_pos`、`alarm_age`、`smokes`。每兵加 `is_lookout`、`smokes`、`smoke_cd`、`reloading`、個人 `attack_axis`、`contacts`、`heard_from`、`heard_age`。可回傳 `smoke_target` 同 `watch_target`，詳見[接入方法](README.md#自動對戰)。

**[Astra](ai/brain_astra.gd)**　未接敵先結伴前進，有近期敵情先交替推進。進攻分批投煙，守方一人瞭望、一至兩人巡邏，其餘分區駐防。守方優先派狙擊手上台，冇就派指揮官。瞭望台外露守兵辨敵 60 米。通報前用個人目擊同 12 米內槍聲。每個目擊者獨立傳訊 1 秒，中途倒地或陣亡就取消。通報傳目擊時位置，唔會隔牆追蹤。只讀共用 `enemies` 嘅舊腦要等警報。

**6v5 快測**　Astra 對 Neon，seed 1939–1941 換邊。村戰 3–3，進攻突破 4/6，平均首槍 2.90 秒，卡路 2 次。對稱擂台 2–4，進攻突破 5/6，平均首槍 5.12 秒，卡路 1 次。改為接敵前同行後，12 場雙方都有開火。北路兩場 1.67 秒就交火，節奏待試。樣本細，實時避讓會影響戰果。

---

## 唔好當成 Bug 改走

- 急救包一包同時救起範圍內所有無牆阻隔傷兵（包括敵軍，救敵軍會反擊且無獎）。
- 擊殺 EXP 只喺玩家造成死亡時派一次；重傷零分，失救可結算，獲救清除歸屬。
- 空匣按 R 手動換彈，唔自動換彈；`1–7` 係槍、`E` 收放副手、`V` 近戰唔佔格、背後無聲擊殺。
- HUD 精簡、唔顯示未接通嘅假數據；瞄準線低透明度深灰、開火收起、唔用顏色預告爆頭。

## 重跑全部檢查（PowerShell，於 `project.godot` 目錄）

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
foreach ($t in 'range_check','field_check','pose_check','observation_check','view_check','cone_check','vault_check','movement_check','no_hp_check','trial_check','weapon_check','ttfh_check','aim_probe','accuracy_probe','figure_probe','crawl_probe','navigation_check','battle_check','brain_check','village_check','throw_check','tactics_check','garrison_check') {
    & $godot --headless --path . --fixed-fps 60 --script "res://tests/$t.gd" --quit-after 6000
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot --headless --path . --max-fps 120 --script res://tests/feedback_check.gd --quit-after 2200
if ($LASTEXITCODE -ne 0) { throw "feedback_check failed" }
foreach ($map in 'village','mirror') {
    & $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd '--' "--map=$map" --approach=random --brain_a=astra --brain_b=neon --attack=6 --defend=5 --matches=6 --seed=1939 "--csv=res://.godot/02c-final-$map-astra-neon.csv"
    if ($LASTEXITCODE -ne 0) { throw "arena failed" }
}
$gpu = '--path','.','--windowed','--resolution','1366x768','--position','10000,10000','--rendering-driver','d3d12','--audio-driver','Dummy','--fixed-fps','60'
foreach ($t in 'village_check','weapon_check','trial_check','view_check','observation_check','cone_check','pose_check','battle_check') {
    & $godot @gpu --script "res://tests/$t.gd" --quit-after 6000
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot @gpu --quit-after 100
if ($LASTEXITCODE -ne 0) { throw "training startup failed" }
& $godot @gpu res://village.tscn --quit-after 100
if ($LASTEXITCODE -ne 0) { throw "village startup failed" }
```

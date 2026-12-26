# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-26 更新　·　Alpha 02B（基線 `aa411e0`，未提交）　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[AI 研究](design/AiStudy.md)　·　[槍械對齊](design/WeaponAlignment.md)　·　[資源短名單](design/Assets.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考版＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**　`F9` 觀戰，左上揀地圖同進攻路線，中間揀雙方大腦、互換攻守同人數，右上落場、重開或返回。預設 Astra 對 Astra 5v5，每隊支援 1–12 人。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

### Next（Alpha 02｜波蘭大村）
- [ ] **Neon 審閱**　睇 `.godot/village-watch-1366.png`、`village-play-1366.png`、`village-result-1366.png` 同 `field-smoke-1366.png`。待審核後先提交同開 DeepSeek 第二輪。
- [ ] **試玩**　比較四路首戰時機、煙幕、瞭望哨反應、零開火同卡路。保留已佔村嘅防守優勢。
- [ ] **02C**　前線重生與勝負。

### Later（Alpha 03+）
- [ ] **03A 背囊負重**（GLoot）→ **03B 軍箱與屍體搜刮** → **03C 共用倉庫、撤離、賣貨與 Loot Box** → 載具與設施。

---

## DONE（只留最近 2 個版本）

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 02B**（未提交） | 可點擊觀戰介面、煙霧彈、持續探頭、96×72 米大村、多路進攻、哨兵同巡邏。 | 無畫面 20 組 **1862/1862**，另 4 份 probe 零失敗。D3D12 1366×768 七組 **789/789**，訓練同村戰各啟動 100 幀。村戰無畫面 106/106、D3D12 108/108，另驗 6v5 夾擊 106/106。未有人手試玩。 |
| **Alpha 02A.4**（`aa411e0`） | 六個大腦、觀戰選隊同人數。舊單一 DeepSeek 已退役。 | 六個大腦今輪喺兩圖互換攻守均正常結束。 |

**[新村](ai/village_map.gd)**　西路經農院、北路經白樺林、南路經風車麥田，夾擊走西＋北。隨機跟對戰種子。井邊半徑 4 米內攻方連續佔優 15 秒就突破，平手或落後歸零，90 秒超時或攻方失去戰力由守方勝出。[對稱擂台](ai/mirror_map.gd) 保持 64×34 米，忽略路線，唔啟用瞭望警報。

**瞭望台**　教堂旁木台高 1.35 米。導航沿用平面，人物、命中判定同視線跟梯級高度，木梯同欄杆唔擋彈。驗過上落台、巡邏點、草垛翻越同架槍。窄門最小間距 0.87 米。西路全速直跑首次見敵 4.90 秒，實戰因走線同兵種而異。

**戰鬥**　低掩體探頭後持續外露，換彈、壓制達 0.65 或明令蹲低隱蔽先縮低。攻方頭三人各一粒煙霧彈，射程 18 米。落地 1 秒後遮蔽半徑 4.5 米，維持 11 秒，最後 2 秒淡出。遮斷雙方視線，盲射命中率乘 0.25。副手用 `Q` 循環急救包、手榴彈、煙霧彈。

**[大腦介面](ai/brain_base.gd)**　每 0.2 秒呼叫 `func decide(state: Dictionary) -> Dictionary`。唯讀快照加 `attack_axis`、`lookout_pos`、`patrol_points`、`alarm`、`alarm_pos`、`alarm_age`、`smokes`。每兵加 `smokes`、`smoke_cd`、`reloading`、個人 `attack_axis`、`contacts`、`heard_from`、`heard_age`。可回傳 `smoke_target` 同 `watch_target`，詳見[接入方法](README.md#自動對戰)。

**[Astra](ai/brain_astra.gd)**　進攻分批投煙，守方一人瞭望、一至兩人巡邏，其餘分區駐防。瞭望台外露守兵辨敵 60 米。通報前用個人目擊同 12 米內槍聲。每個目擊者獨立傳訊 1 秒，中途倒地或陣亡就取消。通報傳目擊時位置，唔會隔牆追蹤。只讀共用 `enemies` 嘅舊腦要等警報。

**6v5 快測**　seed 1939、隨機抽中西路。Astra 對 Neon 0–2，攻方突破 1/2，首槍平均 6.48 秒，合計投煙 2 次、破片彈 7 次、探頭開火 25 發、卡路 0 次。CSV 在 `.godot/02b-check-village-astra-neon.csv`。兩場只驗功能。

**風險**　六腦兩圖 12 場換邊合計 6 次卡路（新村 2、擂台 4）。新村每場雙方有開火，擂台 Astra 進攻、ds_max 防守各一場零開火。另跑 Astra 四路自戰各一場，全有投煙，北路最快 2.07 秒開火，卡路 2 次。實時避讓會影響戰果。

---

## 唔好當成 Bug 改走

- 急救包一包同時救起範圍內所有無牆阻隔傷兵（包括敵軍，救敵軍會反擊且無獎）。
- 擊殺 EXP 只喺玩家造成死亡時派一次；重傷零分，失救可結算，獲救清除歸屬。
- 空匣按 R 手動換彈，唔自動換彈；`1/2/4/5` 係槍、`3` 副手、`V` 近戰唔佔格、背後無聲擊殺。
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
    foreach ($pair in 'astra neon','ds_none ds_low','ds_high ds_max') {
        $a,$b = $pair.Split(' ')
        & $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd '--' "--map=$map" --approach=random "--brain_a=$a" "--brain_b=$b" --attack=6 --defend=5 --matches=2 --seed=1939 "--csv=res://.godot/02b-check-$map-$a-$b.csv"
        if ($LASTEXITCODE -ne 0) { throw "arena failed" }
    }
}
$gpu = '--path','.','--windowed','--resolution','1366x768','--position','10000,10000','--rendering-driver','d3d12','--audio-driver','Dummy','--fixed-fps','60'
foreach ($t in 'village_check','garrison_check','tactics_check','navigation_check','field_check','throw_check','battle_check') {
    & $godot @gpu --script "res://tests/$t.gd" --quit-after 6000
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot @gpu --quit-after 100
if ($LASTEXITCODE -ne 0) { throw "training startup failed" }
& $godot @gpu res://village.tscn --quit-after 100
if ($LASTEXITCODE -ne 0) { throw "village startup failed" }
```

# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-25 更新　·　可玩版本：Alpha 01.4（`628e23a`）　·　硬上限：150 行內（舊版本移入 [archive/DONE_HISTORY.md](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考 RWR＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**：收尾 Alpha 01.4 手感修正（MP 40 近距強化＋鎖死預設畫幅），隨即啟動 **Alpha 02A（波蘭一村 5v5 AI 自主交火）**。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

### Now（派工中 · Alpha 01.4.1 收尾）
- [ ] **強化 MP 40 貼臉手感**：`weapon_data.gd` 改 `5m: 68% / 10m: 45% / 20m: 12% / 30m: 2%`、`armor_power = 1.0`、減輕連射熱度上限（`0.35` 取代 `0.68`），確保 10m 內穩定擊殺且 20m 外仍弱於步槍。
- [ ] **鎖死預設畫幅（約 30–32 米）**：停用滾輪自由縮放與 F7 切換；平時固定預設畫幅＋溫和貼邊推鏡（45m 上限）；僅狙擊槍／望遠鏡企定回穩後平滑拉闊延伸至 80m。

### Next（Alpha 02｜波蘭一村爭奪戰）
- [ ] **02A 兩隊步兵 AI**：先做乾淨嘅共用身體＋`ai_brain` 決策介面；用 Godot `NavigationAgent3D`＋`rts_formation.gd` 驗收「1 兵繞牆 → 1v1 互射 → 4 人過門散開 → 5v5 一村（小隊 `ATTACK/DEFEND/AMBUSH`＋單兵 `MOVE/COVER/ENGAGE/RESCUE`＋壓制值）」。玩家企定或倒地，雙方仍自主推進交火。
- [ ] **02A+（可選半日驗證）**：02A 穩定後，用 `ai_brain` 介面跑一次限時 3 模型戰術大腦對戰（限時進攻破防），吸收最佳推進邏輯。
- [ ] **02B 奪點**（圈內人數優勢 60s 奪點）→ **02C 前線重生與勝負**。

### Later（Alpha 03+）
- [ ] **03A 背囊負重**（GLoot）→ **03B 軍箱與屍體搜刮** → **03C 共用倉庫、撤離、賣貨與 Loot Box** → 載具與設施。

---

## DONE（只留最近 2 個版本）

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 01.4**<br>`899863e` → `628e23a` → `2d66bb7` | [weapon_data.gd](weapon_data.gd) 四槍共用表（1 栓動 / 2 MP 40 / 4 狙擊 / 5 LMG）；固定 45m 普通辨敵＋滑鼠貼邊自動推鏡（解放右鍵、刪圓鏡模糊）；狙擊停穩 0.70s 延伸 80m/60°；預設無 HP（無 5% 保底、無甲身體 30% 重傷 / 70% 即死、F8 切原版 HP）。 | 無畫面 **848/848**、4 份 probe 0 失敗、D3D12 兩畫幅各 **311/311**、啟動 100 幀無錯。實測 [TTFH CSV](design/ttfh-alpha-01.4.csv)。<br>**待改**：MP 40 近距過弱、需停用滾輪縮放、趴射 LMG 20m (`0.581s`) 略強。 |
| **Alpha 01.3**<br>`80de64a` → `bfbb716` | B 身形、72×72m 訓練場、3.8m 近身圈＋120° 視野、農舍屋後陰影、高草叢、Shift 慢行 / Ctrl 蹲 / X 持槍匍匐 / Space 雙向翻欄、8 段 CC0 音效。 | **691/691** 通過；細節已歸檔至 [DONE_HISTORY.md](archive/DONE_HISTORY.md)。 |

---

## 唔好當成 Bug 改走

- 急救包一包同時救起範圍內所有無牆阻隔傷兵（包括敵軍，救敵軍會反擊且無獎）。
- 擊殺 EXP 只喺玩家造成死亡時派一次；重傷零分，失救可結算，獲救清除歸屬。
- 空匣按 R 手動換彈，唔自動換彈；`1/2/4/5` 係槍、`3` 副手、`V` 近戰唔佔格、背後無聲擊殺。
- HUD 精簡、唔顯示未接通嘅假數據；瞄準線低透明度深灰、開火收起、唔用顏色預告爆頭。

## 重跑全部檢查（PowerShell，於 `project.godot` 目錄）

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
foreach ($t in 'range_check','field_check','pose_check','observation_check','view_check','cone_check','vault_check','movement_check','no_hp_check','trial_check','weapon_check','ttfh_check','aim_probe','accuracy_probe','figure_probe','crawl_probe') {
    & $godot --headless --path . --fixed-fps 60 --script "res://tests/$t.gd" --quit-after 3200
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot --headless --path . --max-fps 120 --script res://tests/feedback_check.gd --quit-after 2200
if ($LASTEXITCODE -ne 0) { throw "feedback_check failed" }
```

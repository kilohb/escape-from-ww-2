# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-25 更新　·　可玩版本 Alpha 01.4.1（`ffc0cb3`）　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[長期玩法規則](design/Direction.md)　·　[武器研究與 TTFH](design/WeaponStudy.md)　·　[AI 接手規則](AGENTS.md)

---

## GOAL（大方向與當前階段）

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考 RWR＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **目前階段**　Alpha 01.4.1 已完成。Alpha 02A 一村 AI 未開工。畫幅、按鍵同 MP 40 數值以本頁為準。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。

---

## TODO（優先順序）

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
| **Alpha 01.4.1**<br>`9d70a88`、`ffc0cb3` | MP 40 貼身連射、拆甲加強。兩個場地固定畫闊 32m，停用滾輪縮放同 F7。普通推鏡辨敵至 45m，狙擊槍停穩 0.70s 再望遠時平滑拉闊至最多 36m，辨敵至 80m。郁動第一幀即恢復 45m，畫幅平滑收返。 | 無畫面 **878/878**、4 份 probe 零失敗。D3D12 實機 1366×768 同 1680×720 各 **336/336**，各啟動 100 幀無錯。驗過四向 45m、65m 同斜向 80m，守住邊位冇漂移，指針回中冇卡邊。 |
| **Alpha 01.4**<br>`899863e`、`628e23a`、`2d66bb7` | [四槍共用表](weapon_data.gd)、貼邊推鏡、普通 45m／120°、狙擊 80m／60°。預設無 HP，無甲中身 30% 重傷、70% 即死。F8 切原版 HP。 | 無畫面 **848/848**、4 份 probe 零失敗。兩款解像度 D3D12 各 **311/311**。 |

**畫面取捨**　32m 畫闊下，推鏡望 45m 敵人時本體會出畫。用戶要求刪除左下角角色狀態小窗，遊戲只保留原有畫外方向箭嘴。

**MP 40**　5／10／20／30／45m 冷槍命中率為 68／45／12／2／0%。`armor_power = 1.0`，命中背心扣一層。一級甲中身先倒地。只有 MP 40 熱度懲罰上限改為 35%，其他槍維持 68%。趴射 LMG 20m 仍然偏快（0.5812s）。

[停步至首次命中平均秒數](design/ttfh-alpha-01.4.csv)（普通難度、瞄正、含回穩、未計護甲，每格 10,000 次，seed 1939）

| 槍械 | 5m | 10m | 20m | 30m |
| --- | ---: | ---: | ---: | ---: |
| MP 40 舊版 | 0.2967 | 0.4897 | 2.4338 | 12.2384 |
| MP 40 現版 | 0.1973 | 0.2749 | 1.0854 | 9.0565 |
| Kar 98k 兩版相同 | 0.5155 | 0.5627 | 0.8070 | 1.3680 |

**移動連射模擬**　無 HP，套用移動懲罰，每組 1,000 次。20 發內擊殺率（無甲／一級甲）8m 為 99.4%／98.1%，10m 為 98.2%／95.7%。假設全程對準身體，計倒地後補槍，未計真人追瞄偏差。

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

foreach ($res in '1366x768','1680x720') {
    $gpu = '--path','.','--windowed','--resolution',$res,'--position','10000,10000','--rendering-driver','d3d12','--audio-driver','Dummy','--fixed-fps','60'
    foreach ($t in 'view_check','observation_check','cone_check','movement_check','trial_check','vault_check','weapon_check') {
        & $godot @gpu --script "res://tests/$t.gd" --quit-after 3200
        if ($LASTEXITCODE -ne 0) { throw "$res $t failed" }
    }
    & $godot @gpu --quit-after 100
    if ($LASTEXITCODE -ne 0) { throw "$res startup failed" }
}
```

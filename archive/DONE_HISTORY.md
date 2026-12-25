# Escape from WW2｜歷史交付、舊測試與開源評估存檔

> **按需閱讀**　歷史交付紀錄、舊版數據與開源資源評估。最新進度見 [STATUS.md](../STATUS.md)。

## Alpha 02A

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 02A**<br>`f79b18f`、`1f650fd`、`2dfe581` | [村戰](../village.tscn)、實地烘焙導航、共用頭身／無 HP／裝甲、四槍、2 米近彈壓制、救援、[Astra](../ai/brain_astra.gd) 同 [CSV 對戰](../tests/ai_arena.gd)。 | 無畫面 **977/977**、4 份 probe 零失敗。RTX 4080 Laptop D3D12 1366×768、1680×720 各 **435/435**，兩個場景各啟動 100 幀無錯。 |

**02A.2 DeepSeek 候選腦**　[`brain_deepseek.gd`](../ai/brain_deepseek.gd)（64 行；Astra 之上加反應延遲、壓制找 cover、last_seen 側移）。對 Astra 24 場：5v5 **14/24**、6v5 **11/24**；卡路 5v5 0、6v5 1（基準 3、6）。詳見 [AI 研究](../design/AiStudy.md)、[5v5 CSV](../design/arena-deepseek-5v5.csv)、[6v5 CSV](../design/arena-deepseek-6v5.csv)。

## Alpha 01.4 至 01.4.2

| 版本 / Commit | 已交付 | 驗證結果與已知限制 |
| --- | --- | --- |
| **Alpha 01.4.2**<br>`89218b1` | 固定 45 米畫闊，停用滾輪同 F7。Kar 98k／MP 40／LMG 鎖人，辨敵上限 45 米，包括畫外。狙擊槍停穩 0.70 秒、滑鼠進入外圍 15% 先推鏡，最遠 80 米，移動或換普通槍即歸位。 | 已驗 42 幀回穩、四向貼邊、斜向 80 米、遮擋、切槍同移動。MP 40 原版 HP 模式按已辨認目標距離計遠距散布。槍表沿用 01.4.1。 |
| **Alpha 01.4.1**<br>`9d70a88`、`ffc0cb3` | MP 40 貼身連射、拆甲加強。兩個場地固定畫闊 32m，停用滾輪縮放同 F7。普通推鏡辨敵至 45m，狙擊槍停穩 0.70s 再望遠時平滑拉闊至最多 36m，辨敵至 80m。郁動第一幀即恢復 45m，畫幅平滑收返。 | 無畫面 **878/878**、4 份 probe 零失敗。D3D12 實機 1366×768 同 1680×720 各 **336/336**，各啟動 100 幀無錯。驗過四向 45m、65m 同斜向 80m，守住邊位冇漂移，指針回中冇卡邊。 |
| **Alpha 01.4**<br>`899863e`、`628e23a`、`2d66bb7` | [四槍共用表](../weapon_data.gd)、貼邊推鏡、普通 45m／120°、狙擊 80m／60°。預設無 HP，無甲中身 30% 重傷、70% 即死。F8 切原版 HP。 | 無畫面 **848/848**、4 份 probe 零失敗。兩款解像度 D3D12 各 **311/311**。 |

**畫面取捨**　32m 畫闊下，推鏡望 45m 敵人時本體會出畫。用戶要求刪除左下角角色狀態小窗，遊戲只保留原有畫外方向箭嘴。

**MP 40**　5／10／20／30／45m 冷槍命中率為 68／45／12／2／0%。`armor_power = 1.0`，命中背心扣一層。一級甲中身先倒地。只有 MP 40 熱度懲罰上限改為 35%，其他槍維持 68%。趴射 LMG 20m 仍然偏快（0.5812s）。

[停步至首次命中平均秒數](../design/ttfh-alpha-01.4.csv)（普通難度、瞄正、含回穩、未計護甲，每格 10,000 次，seed 1939）

| 槍械 | 5m | 10m | 20m | 30m |
| --- | ---: | ---: | ---: | ---: |
| MP 40 舊版 | 0.2967 | 0.4897 | 2.4338 | 12.2384 |
| MP 40 現版 | 0.1973 | 0.2749 | 1.0854 | 9.0565 |
| Kar 98k 兩版相同 | 0.5155 | 0.5627 | 0.8070 | 1.3680 |

**移動連射模擬**　無 HP，套用移動懲罰，每組 1,000 次。20 發內擊殺率（無甲／一級甲）8m 為 99.4%／98.1%，10m 為 98.2%／95.7%。假設全程對準身體，計倒地後補槍，未計真人追瞄偏差。

## 歷史版本（Alpha 01 → 01.3）

| 版本及 Git | 已做到 |
| --- | --- |
| Alpha 01 · `40dc0fd` | 原創低多邊形士兵、兩把槍、靜態坦克、斜俯視、半牆、五個固定／移動靶 |
| 手動換彈 · `9a5ac3a` | 彈匣同後備彈，打空唔自動換彈，轉槍唔扣後備彈 |
| Alpha 01.2 · `8a0bd9b` | 精簡 HUD、固定哨兵、頭身判定、護甲、爬行、群體救援、V 近戰、投擲、三種難度 |
| 身形與準度研究 · `077973d` → `e5ad837` → `119ca31` | 舊準度 CSV、B 身形（頭 88% / 身闊 93%）選擇、參考版整理 |
| Alpha 01.3 · `80de64a` → `bfbb716` | 72 × 72 米訓練區、八向深度瞄準、3.8 米近身圈＋120° 視野、農舍屋後陰影、高草叢、Shift 慢行、Ctrl 蹲、X 持槍匍匐、Space 0.9 秒雙向翻欄、8 段 Freesound CC0 音效、F8 無 HP 試玩（691/691 通過） |

### 匍匐與守衛試射（Alpha 01.3–01.4）
- 8 米空地種子 1939 每組 1,000 發：原版 HP 正面企/趴 `531 / 180`、側面 `526 / 377`；無 HP 正面及側面企/趴 `846 / 637`（正面趴中頭 76 發）。3 米貼面原版 HP 趴低中頭風險上升（419/596）。

---

## 開源素材與工具評估（2026-12-24 核對，未下載／實測）

> 採用前必核授權（CC0 免署名；CC BY 4.0 需署名連來源；CC BY-NC 限非商用），實測 Godot 4.7.2 匯入與 Windows 匯出；未通過則沿用現有模型。

### 02A 首選候選
- **場景（輕改）**：[gravyassets · PSX WW2](https://gravyassets.itch.io/psx-ww2)（337 件，`PSX_WW2_GLB.zip`，無碰撞形狀）。先挑少量村屋、矮牆、沙包按 4m 格砌一條兩路村街＋窄門，按 `scenery.gd` 補碰撞、`vault_fence` 同屋後陰影。自訂授權容許商用，禁原樣轉售分發。
- **隊形（直接試用）**：[Godot RTS Advanced Lite](https://github.com/openclawaimac/godot-rts-advanced-lite)（MIT，`86629ae`，已核對 4.7.2）**只借 `rts_formation.gd`** 做四人過門後 `box`/`line` 散開唔疊位；`rts_separation.gd` 只參考停低讓路。唔搬佢嘅格仔 A* 同移動系統。
- **尋路（直接試用）**：Godot 內建 `NavigationAgent3D` ＋ 避讓（翻欄參考 `NavigationLink3D`）。

### 03 及後續候選
- **03A 背囊（直接試用）**：[GLoot v3.0.2](https://github.com/peter-kish/gloot/releases/tag/v3.0.2)（WeightConstraint、堆疊、序列化）。
- **03B 掉落表（輕改）**：[The Fog `loot_table.gd`](https://github.com/furmonenko/the-fog/blob/main/scripts/loot/loot_table.gd)（MIT，只抽按箱種抽物邏輯）。
- **後續工業場景**：Kenney City Kit Industrial（25 件 CC0）、Big Fat Caracal 工業道具（32 件 CC0）、heyheythere 工廠免費樣本（CC BY 4.0）。
- **暫緩**：`LimboAI`（v1.8.1，02A 先用簡單 GDScript 狀態機）、`Godot RL Agents`（實驗性 ONNX）、`Newc42` 德軍坦克、`Gobkit` 軍人、Kenney UI/Icons。
- **已使用素材**：8 段 Freesound CC0 音效（見 `assets/sfx/CREDITS.txt`）。

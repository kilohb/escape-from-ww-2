# Escape from WW2｜歷史交付、舊測試與開源評估存檔

> **按需閱讀**：此檔存放 Alpha 01–01.3 歷史交付紀錄、舊版數據與開源資源評估。最新進度見 [STATUS.md](../STATUS.md)。

## 歷史版本（Alpha 01 → 01.3）

| 版本及 Git | 已做到 |
| --- | --- |
| Alpha 01 · `40dc0fd` | 原創低多邊形士兵、兩把槍、靜態坦克、斜俯視、半牆、五個固定／移動靶 |
| 手動換彈 · `9a5ac3a` | 彈匣同後備彈，打空唔自動換彈，轉槍唔扣後備彈 |
| Alpha 01.2 · `8a0bd9b` | 精簡 HUD、固定哨兵、頭身判定、護甲、爬行、群體救援、V 近戰、投擲、三種難度 |
| 身形與準度研究 · `077973d` → `e5ad837` → `119ca31` | 舊準度 CSV、B 身形（頭 88% / 身闊 93%）選擇、RWR 參考整理 |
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

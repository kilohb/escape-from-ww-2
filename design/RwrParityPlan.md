# RWR 槍械對齊方案（給玩家、Astra、Neon）

2026-12-25　·　[STATUS](../STATUS.md)　·　[RWR AI 研究](RwrAIStudy.md)　·　[WeaponData](../weapon_data.gd)

## TL;DR

**現時 4 槍設定，以我們自己隻遊戲嚟講 OK；以「RWR 複製品」嚟講唔 OK。**
它係一套自洽嘅「四角色」設定（步槍、衝鋒、慢狙、輕機），唔係 RWR 嗰套槍械模型。
你話 RWR-like 唔使 copy-paste，所以下面用「**保留我們四槍／hitscan／
無 HP／45 米視野，抄 RWR 嘅規律同比例**」做原則；建議改做 **RWR-aligned v1**，
只加三樣最抵玩嘅資料層／少量 code，約半日。可直接借嘅 asset 清單見
[RwrAssets.md](RwrAssets.md)。

RWR 嘅 `.weapon`／`.ai` 原檔已經在機（`media/packages/ww2_base/`），可以當**數值來源**，
唔使重新發明。**100% 跟足**技術上要換射擊模型、加投射物／後座、重做內容；唔係改幾個
常數咁簡單。

## 現時四槍：似／唔似 RWR

| 槍 | RWR 真實欄位（ww2_base） | 我們現值（`weapon_data.gd`） | 判斷 |
|---|---|---|---|
| Kar 98k | 本地 `retrigger_time=-1` 用 bolt cycle 動畫 **end 0.60s**；wiki 2023 表寫 **57 RPM≈1.05s**（同本地動畫唔一致）。準度係 stance×`accuracy_factor`，唔係命中%；本地 stance .89／.97（wiki .865／.915） | rate **0.65s**、accuracy [85,80,62,42,18,0]、motion_loss .60 | **OK**。跑動／站立比 .35/.89=.39，對我們 motion_loss .60 幾乎啱數 |
| MP 40 | cycle **0.095s**、32 發；跑動／站立 .55/.85=.65 | rate .10s、30 發、motion_loss **.25**（剩 75%） | **大致 OK、偏闊**。節奏對；我們移射懲罰輕過 RWR（RWR 移射剩 65%） |
| Scoped Kar98k | **同 K98 同一 `bolt cycle` 動畫 0.60s**（wiki 兩把都寫 57 RPM）；`accuracy_factor .99`，stance .95／1.0／1.1（高過普通 K98）；`kill_probability 2.0` vs K98 1.125；`commonness .02` vs .2、price 15 vs 2、XP 2000 | rate **1.25s**（慢 2.08×）、5m／10m 只有 **30／45**，普通 K98 係 85／80 | **最大偏差**。RWR 係「同栓速、更準、更稀有嘅高級步槍」；我們做咗「慢重狙」 |
| LMG 原型 | RWR 冇單一 LMG：MG42 .0525s/50、MG34 .0775s/50、Johnson .095s/20、M1919 .1s/100；MG42 只可 prone／over_wall，兩者 accuracy 1.25（=最高） | .095s/60；needs_support；prone_accuracy [26…]、正常 [16…]；但 **braced 用正常 curve，唔用 prone curve** | **節奏似 Johnson／M1919，唔似 MG42**；叫「原型」OK。**架槍冇 prone 準度**係最大戰術漏洞 |

### 其他真正差異（唔好亂抄）

- **Range 唔可以直接對**。RWR 係 `projectile_speed × kill_decay_start/end_time` 嘅殺傷帶：
  K98 ≈ 81m、Scoped ≈ 99.4m（wiki max 100m）、MP40 ≈ 50m、MG42 ≈ 80m。
  我們 max_range 係 52／85／30／55m；MG42 剛好=衰減起點，MP40 在帶中間，K98／狙短
  一截。我們村圖 64×34m，**建議保留現值並標明 “map scale”，唔係造假**。
- **Wiki 有版本差**：2023 年嘅 WW2 wiki 武器表同本地 2026 config 唔完全一致（例：M1 Garand
  EDELWEISS 343／PACIFIC 300 RPM；本地 retrigger .2＝300 RPM；K98 stance .865/.915 vs .89/.97）。
  Wiki 表＋本地現行表已經整理到 `avaliable resources from user\wiki\`；設計以本地 config 為準，
  wiki 只係對照。56-agent QA 詳見 `wiki\QA.md`。
- **Hitscan vs projectile**：RWR `projectile_speed` 91–140 m/s；我們即時 raycast。
  加飛行時間會改埋瞄準、掩體、AI 預判，唔係小改。
- **命中率 vs spread**：RWR 嘅 `accuracy_factor .89`、stance 0.89 唔等於 89% hit；
  佢有 `spread_range`、`sustained_fire_grow_step`、`sustained_fire_diminish_rate`、
  `stance_accuracy_rate`、後座動畫。我們係每槍抽一個 chance（`chance()`）＋熱度平方，
  **所以只可抄「 stance 之間嘅比例」同方向，唔可以抄絕對值當 hit%。**
- **Reload**：RWR 由 reload 動畫長度／速度推（`soldier_animations.xml`），唔係 weapon
  數值；我們 1.6／1.8／2.2／3.6s 大致合理，暫唔優先改。

## 最抵做：RWR-aligned v1（推薦，唔換 engine）

**目的**：令「姿勢、移動、架槍」＝真係影響命中，令 AI 找 cover 有意義；唔新增槍、
唔改 no-HP。全部改動都經同一個 `WeaponData.chance()`，玩家同 AI 同步受惠。

| 次序 | 改乜 | 點解／RWR 依據 | 大約 code | 成本 |
|---|---|---|---|---:|
| **1** | **LMG braced／over_wall 用 `prone_accuracy`** | MG42 over_wall=prone=1.25；我們現時 braced 用 [16…] 正常 curve，比 prone [26…] 低 38–55%，架槍等於冇準度獎勵 | `weapon_data.gd` chance 加 `supported`；`battle.gd:235` 傳 `u.braced`；`field.gd:381` 玩家已算 `braced`（`:525`） | 極低（~5 行） |
| **2** | **每槍 stance multiplier**，取代「玩家 crouch 一律 ×1.05、AI 冇」 | RWR 比例：K98 立 1.00／蹲 1.09／趴 1.12／wall 1.12；Scope 1.00／1.05／1.16／1.16；MP 1.00／1.04／0.97／1.04；MG42 只 prone/wall 同級。我們趴低只有 LMG 有 curve，sniper 趴低零獎勵 | `GUNS` 每把加 `stance`（或 `crouch_accuracy`、`wall_accuracy`）；`chance(slot, distance, prone, motion, heat, stance="standing", braced=false)`；改 2 個 call site：`field.gd:381-387`、`ai/battle.gd:235`；`tests/ttfh_check.gd` 要重產 anchor | 中（~20–35 行＋重跑 TTFH） |
| **3** | **決定 Scoped 身份**：A）RWR 式：rate 由 1.25→**0.65**（同普通 K98 同栓速），近距 accuracy 升到 ≥ K98，80m scope 保留；或 B）保留慢重狙但改 rate **0.85**、close **65／70**，削走最誇張嗰截 | RWR scope 係高 tier 升級，靠稀有／價錢平衡，唔係靠慢 2× | 只改 `GUNS[2]` 兩三欄＋重跑 arena | 低代碼、中平衡風險 |
| **4**（可選） | 加 `speed`：Kar .95、MP .97、Scope .95、LMG .85 | RWR speed modifier −.05..−.15；我們而家只有 LMG .82，其他 1.0 | **已支援**：`range.gd:485`、`ai/fighter.gd:97` 都會讀 `gun.speed`，純 data | 極低 |
| 5（可選） | 區分 running／walking；sniper scope aim time | RWR 有 running vs walking 分開；我們只有單一 motion 0..1 | 要新增 input state | 中，唔急 |

**做完 1–3 已經係 80% RWR 味道**：四把槍保持原角色，但 crouch／prone／wall／跑動有明顯
分別；LMG 架槍係真選擇；scope 唔再係一個「為平衡硬砍」嘅異類。**第 4 可順手做；5 可唔做。**

### 如果真係要「100% 跟 RWR」

要做而唔止上述四項：

1. **投射物**：`projectile_speed`、飛行時間、遠距衰減；`field.gd`/`battle.gd` 由即時 raycast
   改 delayed hit／projectile pool；AI 要預判移動。
2. **Spread／後座模型**：`spread_range`、`accuracy_factor`、`sustained_fire_grow_step`、
   `sustained_fire_diminish_rate`、`stance_accuracy_rate`；取代我們單次 chance＋heat²。
3. **完整 stance 狀態機**：running／walking／crouch moving／prone moving／over wall 的
   過渡、`can_shoot_standing`、`can_shoot_crouching`、`reload_one_at_a_time`。
4. **裝備系統**：RWR 30+ 把二戰槍、class／rarity／price／encumbrance／capacity；
   我哋得四把、無經濟。要「全套」就係 content + 經濟，不只 code。
5. **AI 對齊**：RWR `.ai` 的 accuracy gate、perception／squad authority（見 RwrAIStudy）。
6. **殺傷模型**：`kill_probability`×decay、armor、projectile class；我們 damage／armor_power
   和無 HP 不同。要做就唔好再叫「同一個 setting」。

**成本**：大約 1 日以上全職 code + 重做 TTFH、arena、AI 基準；會令現有 no-HP／fixed 45m
體驗走樣。建議留作 **RWR mode**，唔好當 default。

## Doc 點設計，先可以令 game 長期更似 RWR

用 **一張 source-linked parity matrix** 做唯一入口（可以放 `design/RwrParity.md`，本檔就係
初版）。唔好寫「希望更像 RWR」散文；每行要有得驗。

欄位建議：`ID｜系統｜RWR 來源（file+field）｜RWR 值｜我們現況（code）｜決定｜
實作 owner｜驗收（test/CSV）`。
決定只准四種：**COPY**（數值／比例相同）、**ADAPT**（同方向、因模型不同而調）、
**DIFF**（刻意唔同）、**SKIP**（唔做）。本檔啲 rows 可直接變成表。

**每條 rule 跟一個 acceptance**：
- COPY：`tests/ttfh_check.gd` 或新 `tests/weapon_parity_check.gd` assert 欄位（如「LMG braced
  用 prone curve」、「每把 stance multiplier 存在」）；數據係 single source `weapon_data.gd`。
- ADAPT：前後 TTFH（`design/ttfh-...csv`）＋ arena 5v5/6v5；唔好只改數字。
- 人手試：站／蹲／趴同一距離、移動→停、LMG 站 vs 架 vs 趴、Scope 近身／中距；寫結果。

**三條防漂移規則**
1. **Doc 唔好 copy 成另一套數值表**；數值以 `weapon_data.gd` 為準，doc 只記「RWR 來源→我們
   目標→為何 ADAPT」。
2. **每次只改一個 dimension**（例：先 LMG support，再 stance，再 scope）；每次重跑 TTFH＋
   24 場，否則你唔知係邊個改動令平衡變。
3. **寫明 non-goals**：四槍、hitscan、no-HP、45m 固定鏡、地圖比例。咁「似 RWR」有界，
   唔會無限追 30 把槍。

## 給 Astra / Neon 的三句 brief

- **Astra**：`WeaponData.chance()` 加 optional stance／supported 參數；玩家 `field.gd:381`
  同 AI `battle.gd:235` 都要傳；LMG `braced` 要食 `prone_accuracy`；保持 `state` 唔變，
  `ttfh_check` anchors 同步重產。
- **Neon**：先把上述 1–3 寫成 parity matrix 嘅 `COPY/ADAPT/DIFF`；RWR 值由機入面
  `media/packages/ww2_base/weapons` 直接引，唔好靠記憶；範圍用 decay band，唔好用單一
  terminal range。
- **共同**：先做 LMG support（最高 value、最低 risk）；scope 另開 experiment；用戶要
  「最少 code、最多有趣決策」，唔好加新槍或新系統先。

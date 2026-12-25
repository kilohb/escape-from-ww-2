# RunningWithRifles AI 逆向研究

2026-12-25　·　[STATUS](../STATUS.md)　·　[候選腦](../ai/brain_deepseek.gd)

**對象** RunningWithRifles，Steam build `27653927`；`rwr_game.exe` SHA-256
`59a2f97705aa2eb3965be117cef0d5348fe353bb7bc4293a604094c055e099e4`。WW2 模式由
`ww2_base` 套件生效（`ww2_combined/package_config.xml:74`）。

**證據等級**　`.ai`／`faction XML` 行號係原文；`rwr_game.exe` 嘅 RTTI、log string、
常量及 Ghidra 51xx–60xx 函數係靜態逆向；引擎未開源，cover 評分及 squad authority
公式仍有未知。**可以抄嘅係規則同數值設計，唔係 C++ 原始碼。**

RWR 唔係 GOAP、utility scoring 或 neural net，而係 **C++ 階層狀態機（FighterAi）＋
週期 polling ＋ 隨機 gate ＋ steering**。RTTI 有 `AttackingAndDefending`、`Fighting`、
`TakingCover`、`UsingCover`、`LeavingCover`、`Shooting`、`Shielding`、`Guarding`、
`Following`、`Healing`、`ExecutingObjective` 等一班細 state；移動用 `MoveTarget`、
`Separation`、`CollisionAvoidance`、`TrenchLineSteering`，另有更高層 `CommanderAi`。
冇 `morale`／`panic` 引擎值；WW2  infantry 冇「恐懼值」。

## 最值得抄嘅 5 條

### 1. 只有衝鋒職先肯衝；唔係全隊共用一個「士氣」

- `ww2_base/factions/default.ai:112` `willingness_to_charge=0`。Panzergrenadier 普通兵
  只加 `0.13`（`default_pzg.ai:4-5`）；Assault 用 `banzai.ai:43` 係 `1.0`；Flamethrower
  都係 `1.0`（`flamethrower_operator.ai:55`）。Sniper、Sentry、Tank hunter 都係 0。
- Cover 留幾耐同樣按職：default **4–7 秒**（`default.ai:105-106`），sniper **8–12**
  （`sniper.ai:23-24`），assault **0–0.1**（`banzai.ai:36-37`），flamethrower **0**
  （`flamethrower_operator.ai:50-51`）。
- `force_as_leader=1` 係 sniper、tankhunter、sentry、flamethrower、nco 等 specialist
  （`sniper.ai:4`、`tankhunter.ai:4`、`sentry.ai:4`、`flamethrower_operator.ai:4`、
  `nco.ai:4`）；`lonewolf=1` 只在 sniper（`sniper.ai:17`）。Squad 會按 authority 分合，
  唔係永遠一隻一體化 blob：max authority `.3`、defending offset `.2`、margin `.07`
  （`default.ai:27-32`）；assault 家庭近乎唔肯合隊（`banzai.ai:10-15`）。

### 2. 反應、感知、開火都有獨立時鐘；唔可以每 0.2 秒全隊同步反應

- 日間反應 **0.3–0.6 秒**，夜晚 **0.8–1.1 秒**（`default.ai:82-85`）。
- Polling：enemy monitor **0.8s**、teammate **1.5s**、choose enemy **1.0s**、alert
  **1.5s**、team **3.0s**、cover recheck **1.5s**（`default.ai:7-18`）。
- 引擎內有 `being_shot_at_unalerted_detection_delay`（hidden default **0.2s**）及
  `being_shot_at_unalerted_suppressed_detection_delay`（**0.4s**）；`agent.ai:29-30` 等
  可以調到 2.0s。係「未 alert 但食彈」嘅獨立延遲。
- 點射 rhythm：`burst_time .45 ±.15`、`wait_time 1.2 ±.6`、`longer_burst_time 2.5
  ±.5`（`default.ai:65-72`）；assault 嘅 wait 係 `.5 ±.4`（`banzai.ai:22-23`）。
  Sniper 要 `shooting_accuracy_ratio_requirement .95`，tankhunter `.92` 先開火
  （`sniper.ai:12`、`tankhunter.ai:12`）——打唔中嘅機會太高會忍住。
- **`fire_open_min_time=12` 唔係「等 12 秒才開槍」**，註解講係打完後仍維持 combat
  mode 嘅 linger（`ww2_undead/…/ww2_undead_zombie_shambler.ai:104`）；`fighting_time_
  fire_not_open=2.0` 係 short alert consideration。

### 3. 壓制＝入 cover state，唔係一條反向血條

- 引擎決策分支有 `enemy not seen, taking suppressed fire`、`leader, enemy not seen,
  taking suppressed fire`；見到敵人係另一 branch。`TakingCover/UsingCover/
  LeavingCover` 係 state，`recheck_cover_over_shootability_time=3.0`、
  `cover_status_recheck_time=1.5`、`leaving_cover_separation=4.0`（`default.ai:17,88,95`）
  會重新驗 cover 有冇遮住槍線。
- 手榴彈：`dive_from_grenade_probability` default **.5**（`default.ai:108`）＋
  `TakingCoverFromExplosion`／`GoingProneDiving` state；assault、sniper、sentry 設 0
  （`banzai.ai:39`、`sniper.ai:26`、`sentry.ai:13`），tankhunter、flamethrower 設 1。
  Sniper 仲要 `ai_stand_manually_to_shoot_over_wall=1`（`sniper.ai:11`）。
- **”安全面”唔在 `.ai` 度**：XML 只有距離／時間旋鈕，真正揀左右邊由引擎世界幾何計；
  未 reconstruct 到實際公式，唔好當 RWR 有個現成 `safe_side` 值可以抄。
- `prefer_roofs_probability=.85`，assault 只 `.2`（`banzai.ai:8`）；`shooting_expose_
  time`、`ai_stand_manually…` 都係角色差別。

### 4. 巡邏／guarding 係「有機會做」＋定時，唔係個個無限守

- Default `willingness_to_guard=.5`、`active_guarding_probability=.5`（`default.ai:43,86`）；
  `guard_steps=2`、leader margin **15m**、step **30m**、wait **5–15s**（`:60-64`）。
  Sentry／tankhunter 兩項都 1；assault、banzai、flamethrower、nco 嘅 willingness 0。
- Alarm 會擴散：leader sight **35m**、member **30m**（`:22-23`），team monitor
  **1.5s**；`fighting_approach_alarm_spread_max_range=30`（`:50`）、`leading_inspect_
  alarm_spread_out_distance=25`、`…min_distance=40`（`:44-45`）。
- **RWR 冇叫 `patrol` 嘅 AI parameter**。`Guarding` 係 leader 周圍挑 guard point；
  路線上嘅大方向由 `CommanderAi`／script `soldier_objective` 下令。Fighter 只係
  `WaitingForTime` → `Guarding` → `Following`／`Fighting` 咁切 state。
- 跟隊距離 hidden defaults：join **50**、following target **6**、slowdown **8**、
  separation **7**；WW2 可見 `global_separation_radius_factor=1.5`（`:25`）。

### 5. 手榴彈、間距、槍口分批都係有條件嘅例外，唔係預設動作

- 手榴彈：**13–25m**、throw interval **1–2 秒**、monitor **15m**、hold **.5s**、
  最少敵人 hidden default **2**、over-obstacle offset **-0.5～3.5**
  （`default.ai:21,55-58,104,117-118`）。Assault 嘅間隔、Sniper 唔掟等都按 role。
- 交戰間距：default **7m**、boosted **3m**（`default.ai:51-52`）；sniper 兩個都
  **15m**（`sniper.ai:20-21`），因為佢唔應該跟步槍壓上。`fighting_against_vehicle_
  separation=7`、move radius 30（`default.ai:80-81`）都係另一套距離。
- Vehicle burst 同步兵唔同：`in_vehicle_burst_time .45 ±.15`（`default.ai:69-70`），
  `shooting_against_vehicle_burst_time=.5`（`:75`）；坐車有自己 `FightingInVehicle`／
  `SupportingInVehicle` state，唔應該共用地面 shoot logic。

## 兵種速查（WW2 base）

| 兵 | AI / 重點 | 衝、cover、反應差別 |
|---|---|---|
| Regular | `default.ai`；PZG 用 `default_pzg.ai` | charge 0／0.13；cover 4–7s；guard .5；fires min 12 linger |
| Assault | `banzai.ai`（唔係 `assault_trooper.ai`） | charge **1**；cover **0–0.1s**；dive 0；wait .5±.4；guard 0 |
| Veteran/elite | `elite.ai` | 只係 accuracy +.03、uses_vehicles 1；**冇新 cover 戰術** |
| Sniper | `sniper.ai` | force leader+lonewolf；分距 15m；cover 8–12s；accuracy gate .95；唔上車 |
| Sentry | `sentry.ai` | guard 1／active 1；burst 1.8±.2；唔衝、唔 dive、唔上車 |
| Tank hunter | `tankhunter.ai` | guard 1；dive 1；accuracy gate .92；sight 45；唔上車 |
| Flamethrower | `flamethrower_operator.ai` | charge 1；cover 0；sight 21.5；burst1.5；dive1；唔上車 |
| NCO/officer | `nco.ai`／`officer.ai` | force leader；NCO strike cool 15s（default35）；officer sight45 / grenade30 |

Faction XML 用 `spawn_score` 揀兵種：regular 1.0、assault 大約 .05–.10、sniper .01–.015、
tankhunter .0075–.023、flamethrower .0135–.025。WW2 冇自己 squad_config，沿用
`vanilla/factions/default.squad_config:2-15` 嘅 10 格（slot2 係 medikit）。

## Vehicle／driver 額外發現

- **入口 gate**：`uses_vehicles`（WW2 明確 1：veteran、nco、nachtjager；assault、
  sniper、sentry、tankhunter、flamethrower 等明寫 0），以及 `.vehicle` 嘅
  `allow_ai_to_use="0"`（ww2_base 153 個中有 28 個）同座位容量、fill fraction。
  Driver 通常係 leader／veteran，唔係全隊任意一個。
- **狀態**：`EnteringVehicle → Driving/DrivingForward → WaitingForTeamInVehicle →
  GettingOutOfStuckDriving → SupportingInVehicle/FightingInVehicle` 各有 timer 同退出。
- **每 frame driver**：不是車每格重 plan。佢有 enemy scan interval
  (`CHECK_ENEMIES_WHILE_DRIVING_TIME`／`…TURNMODE_TIME`，唔等於 `check_vehicles_
  interval`）；見敵 log `driver sees an enemy - direction target is set`，無敵就
  `driver sees no enemy - considering to move`，搵最近 alarm 點（10m 內放棄），
  `ai_driver_turns_to_target=1` 嘅車（SdKfz251、StuG III、M3 halftrack、Willys 等 10 架）
  會車頭跟 gunner 目標。
- **避人**：專有 `about to drive over a friendly` flag，有 5 秒 cooldown；唔只靠撞。
- **路徑**：cached path 用累積距離 **22m** lookahead，2D cross-product 決定轉向；
  dwell timer 1.5 秒會清 path/repath；到 alarm 點 10m 內算到。`vehicle_target_aim_time=1s`
  係 gunner 搵 target 嘅 retry interval（唔係「瞄 1 秒」）。
- **卡車**：`GettingOutOfStuckDriving` 硬寫 3 秒／log `Uh, I can't drive this thing`；
  角色 `vehicle_stuck_short_time` WW2 5 秒（`default.ai:3`；vanilla 10 秒）。
  `time_to_live_unsteerable`、`min_health_to_steer` 亦控制棄車。
- **落車**：passenger `SupportingInVehicle` 會係 leader 死／自己變 leader／leader 已
  唔在車／squad split 失去角色時即刻 jump，而唔係等目的地。Gunner 自有 no-enemy
  timer。冇獨立 convoy manager；convoys 係 leader-follow 嘅 emergent 行為。

## 本作 Astra 點解機械（現行 `ai/brain_astra.gd`）

1. `decide()` 每 0.2 秒全隊同一 moment plan；完全冇 per-unit reaction timer／記憶。
   `urgent = state.remaining < 30` 之後 cover、overwatch、救援全部讓路，最後 30 秒
   成隊一齊衝圈（`:13,39-56`）。
2. 壓制門檻係 **suppression ≥ .45**（`:44`），之後 `_cover()` 只揀最近的未 reserve
   掩體（`:119-128`），唔知掩體遮唔遮到敵人／邊個方向安全。
3. `_suppress()` 只係「射線離身 2m 內加 0.34」（`battle.gd:291-300`），冇
   `suppressed_from`、冇 event age；`field_unit.gd:97` 每秒衰減 0.24。單發普通槍
   命中指揮官保護下只有 .238，一發子彈唔會令佢避；要兩發先過 .45。
4. 唯一讀 bullet 壓制嘅係 threshold 同「轉去最近 cover」；冇 delayed reaction、
   冇 cover dwell、冇 peek→rise→burst→duck 之外嘅 state 記憶（peek 只係 LMG braced）。
5. `last_seen` 只係 id→位置，冇 timestamp/age；`_overwatch` 只係 `(slot + time/
   1.6)%2`，唔係 reaction 或 contact driven。

## 本作缺嘅關鍵 state（下一步應補 `brain_base.gd`／`battle.gd`）

- **`last_suppressed_at` + `suppressed_from: Vector3`（或 near-miss 清單）**：現在
  只有 suppression float；冇 event age 就做唔到 RWR 式 0.2/0.4s 延遲，亦唔知向邊
  個方向避。
- **cover quality**：`state.covers` 現在只有 `Vector3`。要 `blocks_enemy_ids`／
  `exposed_to`／`height`／`occupant`（或用 `_clear()` 計 cover→enemy 的 LOS），
  否則「真正背風面掩體」只可以靠「離敵人遠啲」近似。
- **`last_seen` 時間戳／confidence**：現在得位置，冇得 expiry、不過期 stale target
  會變 forever memory；`state.enemies` 亦冇 `is_leader`、兵種、壓制狀態。
- **per-unit role / order metadata**：現在只有 weapon＋slot；`is_commander` 只話
  係玩家，指揮官配槍可以係 0–3。冇 `role` 欄，想分工要由 weapon 猜。
- **patrol／guard post**：地圖只有 objective、covers；冇 per-squad patrol/guard point、
  alarm point、或 path reachability。Vehicle 更加未有 road graph／seat role data。

## 武器數值對照（RWR 4 類 vs `weapon_data.gd`）

> 兩邊唔同一 damage／accuracy model：RWR `kill_probability` 唔係 HP damage，
> `accuracy_factor` 唔係我們嘅 hit %，只可比方向同相對比例。RWR reload 係由
> `soldier_animations.xml` 的 `end/speed` 推，唔係 weapon 欄位。

- **Scoped Kar98k 最誇張**：我們 `rate 1.25s`（`weapon_data.gd:26`）對 RWR bolt
  cycle **≈0.60s**（`kar98k_s.weapon` 同 `kar98k.weapon:24-25,31-32`）慢 2.08×；5m
  命中率我們 **30%**（步兵 K98 85%）、10m 45%（步兵80%），RWR scope 保持 near-rifle
  accuracy；值得先救 close-range hit（`weapon_data.gd:30`）。
- **Movement penalty 缺三把**：RWR 步槍 −.10、SMG −.05、sniper −.10、MG42 −.15；
  我們步槍／SMG／sniper 冇 `speed`（即 1.0），LMG .82 反而比 RWR .85 重。可先加
  `"speed": .90/.95/.90`，LMG 改 .85。
- **LMG 身份要先定**：任 MG42 對照 → 我們 .095s/60 發 vs RWR .0525s/50 發；我們持續
  火力長 2.17×。RWR 慢 LMG（M1919 .1/100、MG34 .0775/50）就合理，所以要寫明 identity。
- **Prone / support**：我們只有 LMG 有 `prone_accuracy`；K98/sniper prone 冇提升、
  MP40 prone 冇降、supported LMG 準度仍比 prone 低 38–55%。RWR MG42 prone=over_wall
  =1.25；K98/狙 prone 高過 standing、MP prone 略低（`kar98k.weapon:27-28`,
  `mp40.weapon:26,31`, `mg42.weapon:23-24`）。值得補 stance curve。
- **Range**：現時 max_range 比 RWR projectile decay terminal 短 14.5–40.1%（K98 52 vs
  81m、MP40 30 vs 50m、LMG 55 vs 80m、sniper 85 vs 99.4m）；若我們特登壓縮地圖距離，
  就寫清楚，唔好直接抄 RWR 米數。
- 順手：RWR K98 reload≈2.0s vs 我們1.6s、MP40≈2.0s vs1.8s；MG42 3.5 vs3.6 已近。
  Scoped RWR 會有逐發 reload；現時 2.2s full mag 對 partial reload 係另一節奏。

## 已落地：`ai/brain_deepseek.gd` 候選腦（64 行）

- 繼承 Astra，用 `super.decide(state)` 保留原本 overwatch、squad plan 同 cover
  fallback；新增 **READY_DELAY `[.34, 0, .55, .42]s`**（移動完要定神先開火；SMG 可
  moving fire）、**壓制轉場**（≥.45；試過 6 人隊 .30，最後統一 .45 令 6v5 卡路由
  9 跌到 1；不覆蓋 grenade dodge／medic）、
  **`_shelter` 用 threat 距離差揀較背風嘅 cover**、**SMG 由 last_seen 繞側一次**、
  pinned 已到 cover 就 crouch（未 braced 的 LMG 改 prone）、braced 會 peek。
- Auto review 捉到再修正：移動判定由 .224 改為同 nav 一致嘅 **0.42m**，否則停留
  在 .224–.42m 嘅非 SMG 會永遠當「移動中」而唔開火；`_shelter` 即使已經到 cover
  都會明確 `move_target=pos` 叫佢停；移動時清 `peek`；`_flank_spot` 只對 20m 內
  `last_seen` 有效，壓制中唔會搶 cover 指令。
- **未補 state**：`_shelter` 仍然只係「遠離 threat 啲」，唔係用 LOS proof 的 cover
  quality；`last_seen` 仍然冇 age；`urgent` 30 秒衝圈仍然繼承。
- 額外 smoke：1v1（2 場）同 12v12（2 場）exit 0；1v1 50%、12v12 0/2（DeepSeek
  兩場都輸）、12v12 卡路 2 次，因此 12 人隊仍需處理。

### 24 場換邊驗收（seed 1939 起；`deepseek` 係 team A）

| 指標 | 5v5 | 6v5 | 02A.2 Astra 自戰對照（5v5／6v5） |
|---|---:|---:|---:|
| DeepSeek 勝 | **14/24**（58.3%） | **11/24**（45.8%） | 02A.2 A 隊 10/24／11/24 |
| DeepSeek 做攻方勝／突破 | 6/12 | 8/12 | 全體攻方突破 10/24／19/24 |
| DeepSeek 做守方勝 | 8/12 | 3/12 | 全體守方勝 14/24／5/24 |
| 全體攻方突破 | 10/24（41.7%） | 17/24（70.8%） | 10/24（41.7%）／19/24（79.2%） |
| 卡路（總／DeepSeek／Astra） | **0**／0／0 | **1**／1／0 | 3／1／2 與 6／4／2 |
| 場均陣亡 | 5.25 | 6.04 | 5.08／5.88 |
| 場均時間 | 21.1s | 27.2s | 21.1s／27.5s |
| 場均投彈／探頭發數 | 5.6／8.5 | 6.1／9.1 | 5.2／6.6 與 5.7／9.7 |
| 第一槍（平均） | 6.40s | 6.25s | 6.20／6.20s |

兩個 arena 指令 exit 0、CSV 各 24 場，log 冇 SCRIPT ERROR；結果 CSV：
[5v5](arena-deepseek-5v5.csv)、[6v5](arena-deepseek-6v5.csv)。

**判斷**：5v5 候選腦 **14–10 贏 Astra**（攻 6/12、守 8/12）；6v5 **11–13 僅負**
（攻 8/12、守 3/12，守方仍弱）。卡路 5v5 由基準 3 減到 **0**；6v5 由 6 減到 **1**；
48 場合計 **1 vs 9**，新腦自己 1 次 vs 02A.2 A 隊 5 次。Zero syntax／crash 通過；
「更似真兵」只算部分——有 reaction delay、risk-based cover 同側移，但 `_shelter`
未驗 LOS，最後 30 秒 `urgent` 大多數仍全隊衝。同 seed 重跑戰果可變（README:50）。

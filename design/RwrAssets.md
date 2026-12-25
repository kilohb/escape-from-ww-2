# RWR 可以直接借去 Godot 嘅資源

2026-12-25　·　[STATUS](../STATUS.md)　·　[RWR 槍械對齊](RwrParityPlan.md)

目標係「Godot 版、感覺似 RWR」，唔係搬引擎、亦唔係 copy-paste。以下全部由本機安裝
`D:\SteamLibrary\steamapps\common\RunningWithRifles\media\packages\` 實際點過。
已 copy 到 `D:\App\AI stuff\escape from ww2\avaliable resources from user\`，入口見該處
`README.md`。WW2 槍械／載具 wiki 表＋本地現行 stats（202 個 wiki 武器 row、334 個 local
武器、22 個 wiki 載具、128 個 local 載具）另存該處 `wiki\README.md`；有 56-agent QA。

## 一句結論

**最抵借（幾乎零 code）＝ WAV 音效／音樂、HUD PNG、`.weapon` `.ai` 數值；
其次＝ 武器 voxel XML（要幾十行 importer）；最後才係 vehicle `.mesh`、soldier 動畫、整張 map。**
現時 `assets/sfx` 得 8 個細 WAV、冇 music；RWR 嘅音效係最快令隻 game「即刻似」嘅資源。

## 機入面有咩

| 類別 | 實際內容 | 格式／可用性 | 建議 |
|---|---|---|---|
| **音效** | `ww2_base/sounds` **463 個 WAV、280MB**（250 mono44.1k、165 mono48k、47 stereo44.1k、1 stereo96k） | WAV PCM；Godot 直接 import，幾乎零改 | **最先借**。選 10–20 個，唔使搬全部 |
| **音樂／cue** | `ww2_base/sounds/mus_*` 共 **25 個、約 15.8 分鐘**：3 首 boss battle（Bastogne 115s、Sealion 158s、Varsity 164s）、8 首 victory（30–54s）、call-in cue（8–18s）、death cue 2.5s | WAV stereo44.1；Godot 直接播 | 借 1 首 menu／1 首 battle／1 個 victory cue 已經好夠 |
| **HUD 圖** | `ww2_base/textures/hud_*.png` **339 個**（例如 `hud_kar98k.png` 65×270 RGBA、`hud_kar98k_sniper.png`、`hud_mp40.png`、`hud_mg42_50rnd_drum.png`） | PNG RGBA；Godot `Texture2D` 直接用 | 借 4 把槍嘅 HUD 圖，唔使自己畫 silhouette |
| **槍械 model** | `ww2_base/models/weapon_*.xml` **162 個、4.1MB**；每把 300–700 個 `<voxel>`（K98 306、ZF39 scope 360、MG42 734） | **Voxel XML**，每個 voxel 有 x/y/z/rgb；唔係 Ogre mesh | 寫幾十行 GDScript／Python 轉成 Godot `ArrayMesh`；先試 4 把 |
| **士兵 model** | `ww2_base/models/soldier_*.xml` **218 個、57.9MB**；一個約 4,060 voxels／17 groups；動畫在 `soldier_animations.xml` 4.4MB | Voxel＋骨架 group＋動畫；不是 drop-in | 之後想換血才算；暫時保留我們 `assets/soldier.glb` |
| **載具／場景 mesh** | `ww2_base/models/*.mesh` **411 個 Ogre MeshSerializer v1.30 binary**（Panzer IV、StuG III、Sherman、halftrack、truck、barn 等零件）＋ PNG texture；`ww2_base/vehicles` 157 files、`.vehicle` configs | **Godot 唔識讀 .mesh**；要經 Blender Ogre importer／轉 glTF／寫 parser | 只轉一兩架做 static cover／tank，唔好一次過轉 |
| **地圖** | `vanilla/maps/map1` 等：heightmap、grass/dirt/asphalt PNG、objects.svg、build scripts；`ww2_combined/maps/edelweiss10` 係 WW2 圖 | RWR 自家 map pipeline；同我們 64×34m 程式生成村圖唔同 | 最多借地面 texture／單件 props；唔好搬整張圖 |
| **設定 data** | `ww2_base/weapons` **435 files**（`.weapon`、`.projectile` 等）；全 install 共 874 `.weapon`、619 `.projectile`、503 `.vehicle`、62 `.ai`、369 `.as` | XML／plaintext script；**最值錢係規則同數值** | 已經用喺 [RwrAIStudy](RwrAIStudy.md) 同 [RwrParityPlan](RwrParityPlan.md) |
| **其他 DLC／包** | `edelweiss` 706MB、`pacific` 255MB、`ww2_undead` 286MB、`vanilla` 969MB；各有額外音效／模型 | 同 ww2_base 同格式 | 玩完主線想加太平洋／雪地素材先算 |

> RWR 原始碼只到 `.as` scripts／設定；FighterAi、cover、driver 等 **C++ 冇源碼**，所以
> 「借 code」＝借邏輯／數值，唔係 copy C++。我們已經用 Ghidra 拆過 AI（見 RwrAIStudy）。

## 最快見效嘅借法（建議次序）

### 1）槍聲＋音樂：今晚就可以換

直接 copy 呢幾個（保留原檔名都得）：

- 四槍：`weapon_rifle_kar98k.wav`（1.98s）、`weapon_smg_mp40.wav`（0.76s）、
  `weapon_mg_mg42.wav`（1.26s）；scoped K98 用返 `weapon_rifle_kar98k.wav` 或試
  `weapon_mg_mg34.wav`；RWR 冇 `weapon_mg_m1919.wav`，M1919 可用 `mg_03_m1919.wav`。
- 中彈／倒地：`body_hit_explosive_ammo.wav`、`generic_death_01.wav`；
  拔栓／reload 可用 `weapon_rifle_kar98k.wav` tail 或 `rifle_02_m1_garand_ping.wav`。
- 載具：`tank_idling_loop_1.wav`、`tank_rev_panzer_idle1.wav`、
  `tank_rev_panzer_low_speed1.wav`、`tank_cannon.wav`（2.02s）。
- 天氣：`ambient_lightrain.wav`（39s stereo）、`ambient_thunder.wav`（110s）。
- 音樂：`mus_boss_battle_bastogne.wav`（115s）、`mus_victory_end_of_war_allied.wav`／
  `...axis.wav`（51s）。`pacific/sounds/soundtrack1.wav`（31MB）同
  `vanilla/sounds/soundtrack1.wav`（25MB）可以試做 theme，但先聽一次。
  `mus_cue_call_in_wh_infantry.wav`（9.6s）可以當增援 cue。

**Godot 做法**：copy 去 `assets/sfx/rwr/`（或 `assets/music/`）→ 自動 import；
  `AudioStreamPlayer` 播。我們現時 `assets/sfx` 係 Freesound 轉 44.1k mono WAV，RWR 大部分
都係 mono44.1，直接可用。想檔案細啲先用 ffmpeg 轉 OGG；唔急。
**工作**：改 `range.gd`/`ai/fighter.gd` 載入路徑或者 `AudioStreamPlayer` 指派；幾乎冇新 logic。

### 2）HUD 槍圖：copy PNG 即用

`hud_kar98k.png`、`hud_kar98k_sniper.png`、`hud_mp40.png`、
`hud_mg42_50rnd_drum.png` → copy 去 `art/` 或 `assets/ui/`，用 `TextureRect`／
`AtlasTexture` 顯示在武器欄。注意張圖係直長（高 176–270px），可能要裁透明邊。
**零 code**，只改 UI 路徑；我們 HUD 而家主要出字，加 icon 對辨識好有幫助。

### 3）RWR 武器 voxel → Godot（可選但抵）

我們四把對應 RWR 檔：`weapon_kar98k.xml`、`weapon_mp40_smg.xml`、
`weapon_kar98k_zf39.xml`、`weapon_mg42.xml`。
每把得 300–700 voxel；寫個 tool 讀 `<voxel x y z r g b a>` 同 `<group>`，
每個 voxel 起一個 cube（或 `MultiMeshInstance3D`），頂點色直接畫；加個 scale／pivot 校正。
**預計** 30–60 行 parser＋少量手動測試，先做一把 K98 對比我們現有槍模型。
好處：4 把槍風格即刻同 RWR 接近；壞處：voxel 風格同我們的平滑 soldier.glb 未必夾，
而且我們手／槍 bind point 要調。**先做一把 screenshot A/B，靚才做其餘三把。**

### 4）Vehicle `.mesh`：有價值但唔係 drop-in

`panzer_iv_chassis.mesh`、`panzer_iv_turret.mesh`、`panzer_iv_cannon.mesh`、
`stug_iii_*`、`sherman*`、`m3_chassis*`、`allied_truck.mesh` 係 Ogre binary。
我們 `assets/tank.glb` 得 1.25MB，可以繼續用；想換 RWR 坦克先轉其中一組
（chassis+turret+cannon）。要 Blender Ogre importer 或自行 parse；
scale／軸／material path 要手動修。**等有真 vehicle 玩法先轉**。
`ww2_base/vehicles/*.vehicle`（157 個）就係現成嘅 speed／seat／weapon 配對參考。

### 5）Voxel 士兵／整張地圖：最後才考慮

- 士兵 218 個 XML、4k voxel、17 個 group；`soldier_animations.xml` 4.4MB。
  要重建骨架 group、animation、武器 hand offset；成本高。現有 `soldier.glb` 已經
  有自己的低多邊形風格同 RWR 動作（vault／prone／down），先唔好換。
- Map：RWR 地圖係 heightmap＋多張 alpha/terrain PNG＋SVG 物件／build 腳本。
  我們村圖用 Godot 自家 `village_map.gd`（64×34m，48 cover），搬圖會打爛 navigation／
  cover 數據。最多借 `grass.png`／`dirt.png` 做地面色，或者拎單件 barn／truck 做 cover。

## 如果要「RWR 感覺」：同槍械對齊一齊做

1. **先換聲＋icon**：即時提升最大、零新邏輯。四槍用 RWR 同名槍聲已經夠似。
2. **再改 `RwrParityPlan` 三樣**：LMG 架槍用 prone 準度、每槍 stance 比例、scoped
   K98 身份（RWR 式同栓速、較準）→ 令 cover／移動／架槍有真實回報。
3. **KV 或 RWR 射擊數值**：`.weapon` 做「target」；我們 hit model 唔同，只抄比率／
   節奏，唔好直接 copy accuracy .89 做 89%。
4. **車輛**：等有 drive state 先轉 1 架 mesh；`.vehicle` 數值可以照 RwrAIStudy 借。
5. **唔好開新武器坑**：現時四槍＋RWR 聲＋RWR HUD 已經好有味道；加 874 把槍只會
   變 content 工程。真要加，揀 1 把半自動（M1 Garand）同 1 把手槍先。

**最平嘅「似 RWR」清單**：4 個 RWR 槍聲 + 4 個 HUD icon + victory cue；再加 LMG
support 準度修正。呢三步已令 player 感覺同 AI cover 行為一致，成本最低。

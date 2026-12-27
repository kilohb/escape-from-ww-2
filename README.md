# Escape from WW2

**可玩版本 Alpha 0.2　·　進度與待辦請睇 [STATUS.md](STATUS.md)**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[Goal / Todo / Done](STATUS.md)　·　[AI 接手規則](AGENTS.md)　·　[玩法規則](design/Direction.md)　·　[武器研究](design/WeaponStudy.md)　·　[歷史存檔](archive/DONE_HISTORY.md)

單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript）。試玩版直接開波蘭大村，開發版另有實戰訓練同鋼靶場。

**[潮門海關 5v5](campaign/Play%20Tidegate%205v5.cmd)**　獨立開發版。開局可觀戰，按住 G 看長短路及轉點通道。Z 進攻 A 軍港，C 進攻 B 水閘，進攻中可隨時改叫另一點。撳「加入守方」可以守點。每邊五人，落場會接替一名隊員。攻方兩分鐘內喺任一圈連續 15 秒人數佔優即勝，平手會清零，中街唔計分。Tab 切換觀戰並重開，T 重開本模式。P 自由探圖，點左上角地名去現場，G 收起小地圖。雙梯台按 Space 扶梯，W 上、S 落，放手停低。接近排水渠會自動揭頂。

**[戰役地圖預覽](campaign/Play%20Campaign%20Preview.cmd)**　開發版獨立場景。Tab 開關地圖桌，點地名飛去現場，F 落腳或返回高空。WASD 移動，右鍵拖曳轉視角，Home 重設。左下角顯示游標地面相對高度，C 開關坡面等高紋。實走按住 Ctrl 蹲低，行近車廂、矮牆或壕沿按 Space 攀上。車頂冇欄可直接行落去，亦可按 Space 攀住邊沿落地。外梯按 Space 扶梯，按住 W 上爬、S 落梯，放手停留，中途可反向。高台邊按 Space 跳落，跌落超過 2.5 m 會短暫倒地。E 爆破、R 佔領、T 處理情報。

**挪威湖心島**　地圖桌揀 1940 挪威。撳湖邊藍色波紋，再撳 F，沿救生圈旁邊落水，向北游到瞭望塔。亦可以從西灣沉船出發，或者撳東面橋頭由木橋過去。靠岸自動轉返步行，入到塔下先可以撳 R 模擬佔領。

## 試玩版

1. 解壓後開 Windows 嘅 `.exe` 或 macOS 嘅 `EscapeFromWW2.app`。撳「進入戰場設定」、`Space` 或 `Esc` 關閉指南。
2. 左上揀地圖、人數同路線。可以留低觀戰，或者喺下方七把槍揀一把，再撳「攻方落場」或「守方落場」。
3. 主槍預設 Kar 98k，落場後鎖定。想換槍撳「觀戰」再揀。`E` 收放副手，`Q` 輪換急救包、破片、閃光、煙霧。
4. `?` 或 `F1` 睇指南，`Esc` 暫停、重開、返回觀戰設定或離開，`M` 開關配樂。試玩版停用 `1–7`、`F2–F10` 同開發工具。

## 本機開發版

雙擊 [Play Escape from WW2.cmd](Play%20Escape%20from%20WW2.cmd)（預設用 D 槽 Godot 4.7.2；搬機時用 Godot 4.7 匯入 `project.godot` 按 F5）。

本機試玩模式用 `& '.\Play Escape from WW2.cmd' -- --demo`。以下操作表包括開發版專用快捷鍵。

### 波蘭大村（預設 5v5）

1. 按 `F9` 觀戰。左上角點地圖切換波蘭大村／對稱擂台。大村可揀隨機、西路、北路、南路或雙路夾擊（西＋北）。
2. 點左上角人數或按 `=`，循環切換 5v5、6v5、8v5、10v5。每次修改即時開新局，選擇保留到離開遊戲。
3. 右上角點「攻方落場」或「守方落場」，接手該隊指揮官。友軍綠色，敵軍橙紅色。點「觀戰」可再揀陣營。`Tab` 預設落攻方，之後沿用上次選擇。落場或觀戰都會開新局。`T` 重開，`F10` 換圖，`F9` 返回。
4. 120 秒內攻方要喺井邊虛線圈（半徑 4 米）連續佔優 **15 秒**。人數打和或落後會重計。攻方失去戰力或超時就守方勝。玩家企定、倒地或陣亡，其他人會繼續打。

指揮官預設用 G43，兵種圖示有金點。單斜線係步槍、雙斜線半自動、三點衝鋒槍、扇形霰彈、十字準星狙擊、橫槓箭嘴機槍、短槓圓點手槍。

**村戰高位**　教堂西面木塔高 3.8 米，梯喺南面。行近梯腳或塔頂開口，按住 `Space` 上落，放手會停喺較近一端。廣場東面廢墟高 1.6 米，行近南面缺口撳一下 `Space` 爬上或跳落。攀爬時收槍，仍會中彈。兩處矮牆都可以架槍，露頭亦會畀人打中。守軍狙擊哨喺塔頂三處輪流觀察。廢墟機槍手聽到警報後按來火方向轉牆，收架、轉位同再架槍合共約 2.9 秒。

守軍有瞭望哨、巡邏兵同駐軍。每人有 150° 視野，連續望到同一敵人 1 秒或向佢開槍先共享敵人位置。守軍受壓、中槍或傷亡會即時拉警報，報告來火方向或傷亡位置。背後無聲擊殺例外。低掩體後探頭會保持外露，可以趁佢換彈或受壓低頭推進。指揮官存活時，隊員近彈壓制累積減少 30%。

## 操作表

| 按鍵 | 功能 |
| --- | --- |
| `WASD` / `Shift` / `Ctrl` / `X` | 跑 / 按住靜步 / 按住蹲低 / 跑步撳一下飛撲，企定、靜步或蹲行時切換匍匐 |
| `Space` | 實戰訓練同村戰雙向翻越低掩體（0.9 秒）。士兵同屍體唔阻落腳，牆同木箱仍會擋路。靶場切換固定／移動靶 |
| `1` 至 `7` | Kar 98k / G43 / MP 40 / M1897 / Kar 98k 狙擊版（亦可按 `F5`）/ MG 34 / P08 |
| 左鍵 / `R` | 開火 / 手動換彈（空匣唔自動換） |
| 普通槍 | 畫闊 45 米。滑鼠貼邊時，左右同對角望到約 33 米，上下預留介面空間，16:9 約 30 米。辨敵由角色起計 38 米，部分目標仍會喺畫外。滾輪同 F7 停用。 |
| `5` 狙擊槍 | 停穩 0.65 秒，向外推滑鼠慢慢移鏡，愈近邊愈快。拉返中央 65% 停鏡瞄準。推過龍就移到反方向外圈慢慢退。最遠辨敵 80 米，WASD 快速收鏡。 |
| `M` | 開關配樂，保留槍聲同提示音。F1 暫停時仍可試聽同切換，換圖或重開會沿用。 |
| `4` M1897 | 7 發裝，每槍 7 粒彈丸，分開計彈道、命中同壓制。準星估算整發至少一粒命中嘅機會，實際要睇散佈同遮擋。適合 10 米內近戰，最遠 16 米。 |
| `6` MG 34 | 空地企定按住左鍵，自動趴低，0.50 秒後開火。放手 0.35 秒起身，按 `WASD` 即起身。按 `X` 可以保持趴低，再按一次起身。靠近低掩體約 1.2 米內可直接架槍。50 發，壓制加倍。 |
| `E` / `Q` / `V` | 收放副手（急救包群救 / 手榴彈 / 閃光彈 / 煙霧彈）/ 輪換副手 / 近戰（背後無聲擊殺） |
| `F2` / `F4` / `F6` | 切換靶場與訓練 / 長短靶 / 顯示頭身判定 |
| `B` / `F3` / `T` / `F1` | 換護甲 0–2 / 換難度 / 重開 / 暫停與鳴謝（按 `C`） |

**瞄 40–55 米**　例如向上望，將滑鼠推去畫面上方，見到目標入咗中間就拉返去瞄。過咗位，拉去畫面下方慢慢退。唔使貼邊或者郁個兵。

**移動**　基本速度每秒跑 5.4 米、靜步 3.1 米、蹲行 2.3 米、匍匐 1.15 米。持槍會按槍重減速。重傷爬行固定每秒 1.15 米。

**飛撲**　地面跑速超過 3 米／秒，而且冇按住 `Ctrl` 或 `Shift` 時撳 `X`，沿移動方向撲 2.2 米，撞牆就停。0.35 秒落地，收勢 0.25 秒，期間唔可以開火或起身。之後保持趴低，再撳 `X` 起身。飛撲冷卻 1.8 秒。

**村戰警示彈**　每名普通敵兵首次向你開火起計 1.5 秒內，距離超過 22 米嘅子彈會擦身壓制。移開滑鼠唔會重設時限。狙擊手、塔上射手同近距離敵兵照常有殺傷力。沙包同矮欄唔遮人，但仍然擋子彈。爆炸時頭或身露出都可能中招。

**村戰重傷**　靠近低掩體時，護甲旁會亮起「掩體」。無甲軀幹中普通槍有 50% 機會重傷。倒地會自動呼救，畫面提示火線暴露、隊友趕到或施救進度。用 `WASD` 爬到掩體後，停低等隊友用急救包救你。AI 傷兵會搵附近擋到來火嘅位置，救援兵去同一處蹲低施救。30 秒內冇人救就會失救。

**開發版投擲**　訓練同村戰均有急救包 3 個，破片、閃光、煙霧各 2 粒。由急救包按兩次 `Q` 揀閃光彈。左鍵可以掟到自己腳邊或隊友旁，只有用完或冷卻時預覽線先轉紅。破片同閃光會波及自己同友軍，實牆遮住頭同身就安全。已發佈嘅 `v0.2-alpha` 仍有友軍禁投限制。

村戰攻方 AI 各有兩粒破片彈，守方一粒。AI 會避開友軍，破片禁投距離 4 米（垂直相隔超過 3.5 米除外），閃光 4.1 米（倒地友軍 2.5 米）。破片彈最遠 16 米。首次觸地起計 1.2 秒，期間彈兩下。企立或蹲低時，2 米內穿一級甲，外圈至 3.5 米重傷兼壓制滿。趴低或飛撲時，距離 1.8–3.5 米改為暈 0.8 秒兼壓制滿。實牆擋爆風。破片彈同閃光彈落地會微閃同叮一聲。

攻方 AI 頭三個位同機槍手各有一粒煙霧彈。最遠 18 米，落地 1 秒後遮蔽半徑 4.5 米，維持 11 秒。煙幕後方有深炭灰陰影，雙方都睇唔穿，盲射命中率乘 0.25。

攻方 AI 分左右兩翼同後方火力組。頭三個位嘅 AI 各有一粒閃光彈，最遠 13.5 米，落地 0.5 秒後爆，範圍 4.1 米。AI 暈眩 2.5 秒，玩家 1.5 秒。玩家喺 2.5–4.1 米外圈趴低或飛撲只暈 0.75 秒。AI 閃光彈同破片彈各自冷卻 6 秒。每粒落地時，4.7 米內嘅 AI 有 30% 會喺 0.25–0.40 秒察覺，45% 要 0.65–0.90 秒，25% 完全唔察覺。兩張圖嘅 AI 會分段開火，命中率乘 0.50，射向掩體後或移速超過每秒 3.5 米嘅人會再降低。玩家沿用原本槍械數值。

## 自動對戰

喺 `project.godot` 所在目錄開 PowerShell。雙方使用同一套 AI，每場種子加一。

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd -- --map=village --approach=random --attack=6 --defend=5 --matches=2 --seed=1939 --csv=res://.godot/arena.csv
```

`--map=village` 係預設新村，`--approach=random|west|north|south|split` 揀進攻路線，隨機路線跟每場種子。`--map=mirror` 係舊擂台，會忽略路線。每隊可設 1–12 人。加 `--attack_commander=6 --defend_commander=4` 可改指揮官配槍（編號 0–6 對應按鍵 1–7，例子係攻方 P08、守方狙擊）。直接觀戰用 `& '.\Play Escape from WW2.cmd' res://village.tscn -- --attack=6 --defend=5`。

[統一 AI](ai/brain.gd) 每隊每場一個實例，每 0.2 秒收唯讀戰況。按士兵全場 `id` 回傳意圖，`smoke_target`、`flash_target`、`throw_target` 三揀一，`peek` 維持探頭。用 `Guns.GUNS[u.weapon].role` 分兵種。村戰守方 `is_lookout` 優先派狙擊手，冇就派指揮官。`move_target` 保留 `lookout_pos` 或 `ruin_pos` 嘅高度，士兵會自行上落。每個士兵只用自己嘅 `live_grenades` 同 `contacts`，通報後先有全隊 `enemies`。戰鬥層會再核對射手視線同彈道。

CSV 欄名 `_a` 代表攻方、`_b` 代表守方，`winner` 記低 `attack` 或 `defend`。首戰計第一槍，冇開火留空。陣亡同倒地分開計。`approach` 記實際路線，`alarm` 記守軍有冇拉警報，`dives` 計 AI 飛撲次數，`throws` 計破片彈，`smokes` 計煙霧彈，`flashes` 計閃光彈，`peek_shots` 計探頭開火次數（霰彈一槍計一次）。奉命移動但連續 2 秒位移不足 0.35 米算一次卡路。相同 seed 嘅實時避讓同戰果仍可能有差異。最近驗收數據見 [STATUS](STATUS.md)。

## 模組索引

| 範圍 | 主要檔案 | 對應測試 |
| --- | --- | --- |
| 武器數值與射擊 | [weapon_data.gd](weapon_data.gd)、[range.gd](range.gd) | `weapon_check.gd`、`ttfh_check.gd`、`aim_probe.gd` |
| 實戰、視野、護甲與救援 | [field.gd](field.gd)、[field_unit.gd](field_unit.gd)、[sight.gdshader](sight.gdshader) | `field_check.gd`、`view_check.gd`、`cone_check.gd`、`no_hp_check.gd` |
| 動作、翻欄、裝備與音效 | [art_motion.gd](art_motion.gd)、[field_climb.gd](field_climb.gd)、[field_gear.gd](field_gear.gd)、[field_throw.gd](field_throw.gd)、[weapon_audio.gd](weapon_audio.gd) | `pose_check.gd`、`movement_check.gd`、`vault_check.gd`、`feedback_check.gd` |
| 地形、靶場與 HUD | [scenery.gd](scenery.gd)、[range_props.gd](range_props.gd)、[hud.gd](hud.gd) | `range_check.gd`、`observation_check.gd`、`demo_check.gd` |
| 村戰同導航 | [village.tscn](village.tscn)、[village_map.gd](ai/village_map.gd)、[mirror_map.gd](ai/mirror_map.gd)、[navigation.gd](ai/navigation.gd) | `navigation_check.gd`、`village_check.gd`、`verticality_check.gd` |
| 小隊決策同交火 | [brain.gd](ai/brain.gd)、[brain_base.gd](ai/brain_base.gd)、[battle.gd](ai/battle.gd)、[fighter.gd](ai/fighter.gd) | `brain_check.gd`、`battle_check.gd`、`tactics_check.gd`、`garrison_check.gd`、`throw_check.gd`、[ai_arena.gd](tests/ai_arena.gd) |

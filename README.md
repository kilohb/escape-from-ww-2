# Escape from WW2

**2026-12-25 更新　·　可玩 Alpha 01.3（`bfbb716`）　·　先討論固定視距同槍械平衡　·　02A 仲未開工**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[進度、測試同交接 SOP](PROGRESS.md)　·　[武器、視野同準度研究](design/WeaponStudy.md)　·　[戰役方向](design/Direction.md)

單機二戰陸戰遊戲。玩家用斜俯視角親自射擊、救人、爭奪村莊，由新兵升到指揮部隊。現版係實戰訓練同鋼靶，戰役升級同村莊爭奪仲未開工。

**開場先試**　腳邊有青色細圈嗰個就係你。用 WASD 跑、按住 Shift 慢行。行近前面沙包按住 Ctrl 蹲低，可以望過去。放開 Ctrl，按 **X** 趴低，用 WASD [爬行](art/Crawl.png)，再按 X 起身。見到 [Space](art/Peek.png) 就可以試[雙手撐欄](art/Vault.png)。

**睇視野**　身邊 3.8 米一圈，圈外向前 120°。去右上方紅頂農舍，對照[正面被遮住](art/HouseShadow.png)同[轉過屋角](art/HouseSide.png)。滾輪拉到最遠，唔按右鍵都可[望到前面 30 米](art/Forward120.png)。按 F8 會重開實戰訓練，切換原版 HP／無 HP。

F7 依次揀 [A 原有](art/ViewA.jpg) → [B 較闊](art/ViewB.jpg) → [C 最闊](art/ViewC.jpg)，同角色身形、120° 視野係三樣獨立設定。F5 裝鏡後按住右鍵搜尋[北面草叢](art/Scoped.png)。[試聽靶場音效](art/RangeAudio.wav)。

## 新接手先睇呢一頁

**[工作報告同每輪交接 SOP](PROGRESS.md)**　Git 根目錄係 `D:\App\AI stuff\escape from ww2\escape-from-ww-2`，同 `project.godot` 同層。上層資料夾冇 Git，Windows 會隱藏 `.git`。本機分支 `main`，未設定遠端。`alpha-01.3` 標籤係較早版本，直接喺現有分支接手。

| 狀態 | 接手要知道嘅事 |
| --- | --- |
| 今輪只討論 | [普通視距試選 40／45／50 米](design/WeaponStudy.md#固定視距同槍械分工)。揀定後普通槍共用，縮放唔加視距。未揀、未實裝。先比較槍械喺巷戰同開闊地嘅表現，再做 02A AI。 |
| 最近可玩更新 | 3.8 米近身圈內可見側後方，圈外保留 120° 扇形，前方冇固定距離截線。八間農舍背面隨玩家位置變暗，實牆仍擋視線。青色腳圈只用嚟認人。 |
| 步法同掩體 | Shift 慢行，Ctrl 蹲低，X 切換持槍匍匐。趴低後頭身同槍口一齊降低，依然可以射擊。守衛較難打中你，近距離正面露頭仍危險。Space 用 0.9 秒雙手撐欄、側身收腿，落地拎返原裝備。 |
| 翻越同開槍 | 玩家可雙向[翻過](art/Vault.png)低木欄、沙包、矮牆。蹲低可望過附近一段，槍口仍受阻。角色旁黑底白字 Space。較暗嘅瞄線、[飛行彈頭](art/Bullet.png)、射後槍口同準星上彈，空匣時[準星旁提示 R](art/Reload.png)。 |
| F8 無 HP 試玩 | [每發獨立判定](PROGRESS.md#命中率同無血量試法)。命中無防具部位即死，一級背心重傷，二級擋三發身體命中、第四發重傷。頭盔分開。預設仍用原版 HP。戰役新兵只帶基本逐發步槍，衝鋒槍後期先取得，訓練繼續有兩槍。 |
| 之前已交付 | **01 → 01.2** 有固定同移動鋼靶、兩把槍、R 手動換彈、護甲、重傷爬行、救援、近戰、投擲同三種難度。 |
| 01.3 基礎 | **01.3** 換咗 [B 身形](art/FigureStudy.png)，頭部 88%、身闊 93%。修正橫向射擊，步槍逐發，衝鋒槍可連射。加移動散射、射擊減速、停步回穩、右鍵前移同遮蔽敵人。訓練區擴至 [72 × 72 米](art/TrainingGround.png)，加四名哨兵。另有一個 30 米露天目標。 |
| 01.3 操作 | **右鍵** 按住推前鏡頭，放開收返。**F4** 切到 10／15／20／25／35 米鋼靶，再按返短靶。**F5** 切到第一格，加裝或拆走 [瞄準鏡](art/Scoped.png)。**F6** 實戰訓練顯示 [頭身判定](art/Hitboxes.png)。 |
| 01.3 手感修正版 | **F7** 實戰訓練喺 16:9 畫面由橫跨 29 米拉闊到 35 或 42 米，角色睇落約細 17% 或 31%。三款都用 B 身形、同一張地圖同命中範圍，唔增加偵測距離。重開演練保留選擇，重新開遊戲由 A 開始。長期預設待試玩。 |
| 射擊手感 | 開狙擊鏡 0.55 秒、收鏡 0.25 秒，鏡外壓暗模糊，保留餘光。短曳光、撞擊碎屑、鋼靶火花。加 8 段 [CC0 音效](assets/sfx/CREDITS.txt)，空匣再扣先響。F1 暫停後按 C 睇鳴謝。The Fog 只作設計參考。 |
| 驗證同限制 | [11 套檢查](PROGRESS.md) **691/691**，124 組舊準度結果一致。另試 32 組站立／匍匐對照。[8 米測試](PROGRESS.md#匍匐同守衛命中)兩種模式命中都下降。真人走位、密集火力同近距離爆頭平衡未驗。小物件未畫獨立視野陰影。 |
| 之後 02A | 沿用 Godot 4.7.2、GDScript、3D 正交斜俯視。先試單兵平地繞障，再由一對 AI 擴到玩家加 4 友軍對 5 敵軍。玩家唔郁或倒地，雙方依然要推進交火。哨兵目前只喺 13 米內對玩家還火。[AI 翻欄](PROGRESS.md#翻欄同壕溝) 未做。02B 奪點，02C 重生同勝負。 |
| [候選資源](PROGRESS.md#開源資源取捨) | 02A 候選先揀 PSX WW2 嘅村屋試碰撞同遮蔽，再試 RTS Advanced Lite 嘅四人過門後散開。作者頁現列 337 件，PSX 要自己加碰撞。Lite 只借隊形。兩者都未下載、匯入或實測。 |
| [現成工具取捨](PROGRESS.md#開源資源取捨) | 02A 先用 Godot 尋路，決策有需要再試 LimboAI。03A 優先試 GLoot 負重同轉移，03B 評估抽取 The Fog 掉落表，箱同屍體共用搜刮，03C 共用倉庫、撤離同返基地賣貨。Quiver 只參考。之前核對過上游文件同部分源碼，未安裝、匯出或實測插件。 |
| 已定方向，未實作 | 三組陣營新兵各一支基本步槍，其他步槍喺總部買。高階迫擊炮要企定架設、炮彈計負重。戰役、倉庫、軍階、小隊換裝、載具同支援未做。抽箱同機器學習對手可選。 |

**接手第一步**　喺有 `project.godot` 嘅目錄核對 Git。睇 [今輪計劃同已知問題](PROGRESS.md)，再按下面搵檔案。可玩版之後嘅測試、預覽同文件提交唔代表玩法已更新。

| 想接手邊部分 | 從呢度開始 |
| --- | --- |
| 瞄準、移動、開槍 | [range.gd](range.gd) 嘅 `_aim_at_cursor()`、`shot_trace()` 同 `fire()` → [八向準度](tests/aim_probe.gd) 同 [守衛準度](tests/accuracy_probe.gd) |
| B 身形、護甲、重傷 | [動作](art_motion.gd)、[裝備](field_gear.gd)、[頭身判定](field_unit.gd) → [比例預覽](tests/figure_study.gd) 同 [姿勢測試](tests/pose_check.gd) |
| 視野、鏡頭、遠靶 | [遮蔽](sight.gdshader)、[視線判斷](field.gd)、[鏡頭](range.gd) → [操作同觀察測試](tests/observation_check.gd) |
| F7、瞄準鏡、槍聲 | [三檔測試](tests/view_check.gd)、[鏡片](scope.gdshader)、[音效播放](weapon_audio.gd) → [混音同曳光測試](tests/feedback_check.gd) |
| 跑、行、蹲、爬 | [動作同姿勢](art_motion.gd)、[守衛](field.gd)、[頭身判定](field_unit.gd) → [操作測試](tests/movement_check.gd) 同 [命中對照](tests/crawl_probe.gd) |
| 視野、掩體、兩款傷害 | [視角測試](tests/cone_check.gd)、[翻越](tests/vault_check.gd)、[護甲同救援](tests/no_hp_check.gd)、[命中、後座力同提示](tests/trial_check.gd) |
| AI、救援、投擲、HUD | [實戰訓練](field.gd)、[投擲](field_throw.gd)、[HUD](hud.gd) → [實戰測試](tests/field_check.gd) |
| 地形、鋼靶 | [場景](scenery.gd)、[鋼靶](range_props.gd) → [靶場測試](tests/range_check.gd) |

**保留嘅玩法**　空匣按 R 先換彈。一次急救可以救多人，包括敵人。擊倒冇擊殺 EXP，死亡只計一次。HUD 只顯示有用途嘅資料。其餘細節見下方演練規則。

## AI 接手必讀

1. **每次先讀本 README**，再睇 [工作報告](PROGRESS.md) 頂部、交接 SOP 同 [AGENTS.md](AGENTS.md)。核對 `git status -sb` 同 `git log -3 --oneline`，分清實作同提案。
2. **按今輪任務檢查 skills**。先查自己工具嘅 skill 清單或本機目錄。Codex 可查 `$HOME/.codex/skills/<名稱>/SKILL.md`。有就讀本機檔，缺少就撳下表對應連結，直接讀固定版本嘅 SKILL.md 同需要嘅 references。毋須先安裝。
3. **直接喺現有 Git 工程做**，保留其他人未提交嘅改動，分段測試同提交。預設唔另開版本資料夾、唔打 ZIP。
4. **每輪同步更新本頁頂部同 [PROGRESS.md](PROGRESS.md)**，包括討論定案嘅一輪。寫明可玩版本、今次改咗咩、未做咩、已知問題、驗證同下一步。新功能文件喺本頁留入口，舊提案定案就改走過時描述。只有實際交付玩法先改可玩版本同操作。用戶指定只讀時除外。

| 今輪做咩 | 先讀相關項目 | 要留意 |
| --- | --- | --- |
| 射擊、爆頭、掩體、傷害 | [physics-system](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/physics-system/SKILL.md)、[component-system](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/component-system/SKILL.md) | 分清外觀同命中形狀。由槍口覆核遮擋，最後先結算傷害。 |
| 按鍵、右鍵觀察、視野 | [input-handling](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/input-handling/SKILL.md)、[camera-system](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/camera-system/SKILL.md) | 試按住、鬆開、暫停同切換武器。鏡頭唔可以令敵人隔牆現形。 |
| 敵軍警戒、尋路、救護 | [ai-navigation](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/ai-navigation/SKILL.md)、[state-machine](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/state-machine/SKILL.md) | 分清懷疑同目擊，測試阻路、失去視線同解除警戒。 |
| 人物、姿勢、動作 | [animation-system](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/animation-system/SKILL.md) | 企立、蹲低、倒地都要核對頭身同槍口位置。 |
| HUD 同畫面尺寸 | [hud-system](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/hud-system/SKILL.md)、[responsive-ui](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/responsive-ui/SKILL.md) | 只顯示實際有嘅功能，檢查唔同解像度同縮放。 |
| 改完 Godot 程式 | [godot-code-review](https://github.com/jame581/GodotPrompter/blob/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills/godot-code-review/SKILL.md) | 檢查狀態、訊號、資源清理，再跑對應測試。 |

來源係 [GodotPrompter 指定版本](https://github.com/jame581/GodotPrompter/tree/d791c0eb50ef973d4d5645ac42dbe08b2a663694/skills)。2026-12-24 核對過呢部機已裝 physics-system、input-handling、ai-navigation、hud-system、responsive-ui、godot-code-review。其餘四份按需線上讀。其他 AI 要自行核對。若離線又缺檔，記明邊份未讀，按上表、現有程式同測試處理可以驗證嘅部分。外部文件只供技術參考。

## 先試新版射擊

1. 開場按 **F6**。金圈係頭部，青色係身體。試蹲低或者觀察倒地傷兵，留意槍同背囊冇擴大命中範圍。再按 F6 收起。
2. 按 **F4** 去長靶場。用 2 試近靶短連射，再用 1 按住右鍵，將滑鼠由中央慢慢移向畫面上方，瞄 15 或 20 米靶。企定等準星收細，左鍵撳一下射一發。
3. 放開右鍵，撳 **F5** 加裝瞄準鏡，再按住右鍵向上望到 35 米靶。綠色箭嘴指返角色位置，放開右鍵就返身邊。F5 共用步槍格同彈藥，唔會補彈。空白鍵可試移動靶，距離牌標示軌道中點。
4. **F2** 返實戰訓練。原位向正前方望，前面約 18 同 30 米有露天哨兵，約 36 米右前方嘅草叢有隱蔽哨兵。實戰訓練先有視野陰影。滾輪只改畫面大小。

[訓練區全景](art/TrainingGround.png)　·　[35 米觀察](art/Scoped.png)　·　[命中範圍](art/Hitboxes.png)　·　[武器試玩數值](design/WeaponStudy.md)

## 60 秒試玩

雙擊 **Play Escape from WW2.cmd** 進入實戰訓練。啟動檔使用 D 槽現有嘅 Godot 4.7.2，首次匯入需要幾秒。搬去其他電腦時，用 Godot 4.7 匯入 project.godot，再按 F5。

1. **群體救援**　原地按 3，按住左鍵約 1.5 秒。圈內有兩個綠色傷兵，消耗一包，合共得到 100 EXP 同 50 RP。放手會取消，唔扣包。傷兵開場等到你開始移動或出手先計時。
2. **潛行**　按 T 重試。按住 Ctrl 先將準星移向左邊，再行近坦克旁嘅啡紅色哨兵，望住佢背脊按 V。未被發現時可無聲擊殺。正面近戰有高傷害，可能被護甲擋住。
3. **敵我同救**　重開後望向右邊，企喺右邊綠十字同橙十字中間，再用急救包。提示會講有冇敵軍。敵兵獲救後立即反擊，友軍先有獎勵。
4. **試頭盔**　步槍瞄準右上方敵兵個頭，佢會重傷倒地。擊倒當刻冇擊殺 EXP，沙包亦可能擋住你下一槍。你可以移到側面，或者等傷兵失救。左上方敵兵戴二級頭盔，第一發只會暈眩。
5. **鋼靶**　按 F2 返靶場，空白鍵轉移動靶，五靶計時由第一槍開始。

![3.8 米近身圈同 120° 前方視野](art/Forward120.png)

## 控制

| 按鍵 | 操作 |
| --- | --- |
| WASD、Shift、滾輪 | 預設跑步，按住 Shift 慢行，滾輪縮放 |
| Ctrl、X | 按住 Ctrl 蹲低。X 切換匍匐，趴低時按 Ctrl 轉蹲姿。重傷由救援規則接管，X 唔會救起自己。 |
| 1、2、左鍵 | Kar 98k 逐發射擊、MP 40 長按連射 |
| 按住右鍵 | 向準星方向望遠，放開回到角色。準星旁顯示估計平面距離 |
| F4、F5、F6 | 長短靶場切換並重開、步槍裝拆瞄準鏡、實戰訓練顯示或隱藏命中範圍 |
| F7 | 依次試 A／B／C 視角，滾輪可再微調。換靶場或按 T 會回到所選視角 |
| F8 | 只限實戰訓練。原版 HP ↔ 無 HP，會重開。按 T 或轉靶場返回時保留，重開遊戲回原版 |
| R | 手動換彈。空匣再扣一下先響。有後備彈會喺準星旁提示 R，冇就顯示「無彈」。轉槍取消裝填 |
| 3、Q | 裝備目前副手、輪換急救包／手榴彈／閃光彈。按 1 或 2 轉返槍 |
| 副手左鍵 | 急救包按住用，投擲物點一下。細圈顯示預計落點，小心自己都會中招 |
| V | 向準星方向近戰，唔需要切走主武器 |
| B、F3 | 切換護甲 0／1／2，或者簡單／普通／困難。兩者都會重開演練 |
| T、F2、空白鍵 | 重開、切換實戰訓練／靶場、實戰訓練翻越／靶場切換固定靶同移動靶 |
| Esc 或 F1、F11、Alt + F4 | 暫停及說明（暫停時按 C 睇鳴謝或返回）、全螢幕、退出 |

![群體救援](art/Rescue.png)

## 演練規則

- 擊殺由你造成死亡嘅敵兵先派 100 EXP，包括你打至重傷再失救。敵兵獲救就清除上次重傷歸屬。原本已倒地嘅敵兵自然失救唔計。每位獲救友軍另派 50 EXP 同 25 RP。每輪重新計分。
- 急救包以玩家為中心，同時救起範圍內無障礙物阻隔嘅傷兵。投擲物沿拋物線飛行，地形會影響落點。閃光彈造成暫時暈眩。近戰唔會引發槍聲警戒，哨兵仍然睇得到你。
- **原版 HP**　初始配一級防具。按 B 可試二級同無甲。頭盔、防彈衣分開計，二級盔首次爆頭暈眩約兩秒，一級盔中頭倒地。玩家重傷後可用 WASD 爬行，30 秒內爬近白盔救護兵，路線暢通佢就會過嚟救你。救起後回復 60 生命，護甲不會自動修復。
- **F8 無 HP**　兩邊都唔扣生命值。救起唔補裝。防彈衣只保護身體，頭部由頭盔獨立保護。按 B 切換防具。普通難度、企定、右鍵瞄正、每發回穩，基本步槍 10 米試 80%、20 米試 50%，距離、移動同連射會影響結果。
- 簡單難度原版玩家承受 60% 數值傷害，槍械散射較細。困難難度守衛判斷同開火較快，瞄準誤差較小。防具觸發嘅重傷同暈眩按裝備處理。F8 改用命中機率調難度。以上數值全屬試玩設定。

## 範圍及驗證

演練使用固定崗位嘅敵軍、供救援嘅友軍同短距離自動救護。現有槍械同鋼靶音效。未有腳步、爆炸、戰場環境音、戰役存檔、自由配槍、完整背囊、據點、無線電支援或可駕駛車輛。參閱 [戰役方向](design/Direction.md)。

原創模型見 [士兵](art/soldier.blend) 同 [坦克](art/tank.blend)。[動作](art_motion.gd) 及 [裝備](field_gear.gd) 喺 Godot 即時驅動 GLB。制服換色依賴而家嘅頂點顏色。重跑 art 內 Blender 腳本前要保存手動改過嘅同名模型。

用 PowerShell 喺工程目錄執行，首次匯入後可略過第二行。

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
& $godot --headless --path . --fixed-fps 60 --script res://tests/range_check.gd
& $godot --headless --path . --fixed-fps 60 --script res://tests/field_check.gd
```

全部檢查、準度數據同預期結果見 [工作報告](PROGRESS.md)。用圖像模式跑 tests/field_preview.gd 同 tests/preview.gd 可重新擷取演練及靶場畫面。

# Escape from WW2

**2026-12-24 更新　·　可玩 Alpha 01.2（`8a0bd9b`）　·　Alpha 01.3 討論中，未改玩法**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[進度、測試同交接 SOP](PROGRESS.md)　·　[武器、視野同準度研究](design/WeaponStudy.md)　·　[戰役方向](design/Direction.md)

單機二戰陸戰遊戲。玩家用斜俯視角親自射擊、救人、爭奪村莊，由新兵升到指揮部隊。現階段先打磨兩把槍，下一個大目標係波蘭一村爭奪戰。

## 新接手先睇呢一頁

| 狀態 | 接手要知道嘅事 |
| --- | --- |
| 已經玩到 | **Alpha 01** 有士兵、半牆、兩把槍、固定同移動鋼靶。之後加手動換彈。**01.2** 加實戰訓練、頭身判定、護甲、重傷爬行、救援、近戰、投擲同三種難度。坦克係掩體，敵軍係固定哨兵。 |
| 今輪定咗，未入遊戲 | 揀 [B 身形](art/FigureStudy.png)（頭部 88%、身闊 93%），同意 [右鍵望遠、兩側收窄](art/SightStudy.png) 嘅方向。戰役三個陣營各有一把新兵步槍，其他步槍喺總部買。輕迫擊炮屬高階，企定架設，炮彈佔負重。**現版仍用 A，訓練照有兩把槍同一級防具，未有右鍵觀察。** |
| 今輪發現 | 用 B 做 [四方向獨立測試](design/aim-depth-study.csv)。8 米企定瞄頭，原算法步槍向上中 100%，向右中 49.8%。只改測試瞄點深度後四向都中 100%。固定位置套用全速散射仍中 99.7–99.8%，要再試實際移動。 |
| 下一步建議 | **01.3** 先修瞄準深度、落實 B 同核對掩體，再試步槍停步點射、衝鋒槍移射同右鍵視野。首項驗收係 8 米瞄頭四向差距 ≤10 個百分點，另測偏瞄、瞄身同半牆。 |
| 仲未做 | **02** 先做一村雙方 AI 自主交火、奪點、重生同勝負。之後先擴戰役、存檔、商店、負重、共用倉庫、軍階、小隊、載具同支援。抽箱、機器學習對手屬可選。 |

**本輪只更新交接文件同試算數據。** 重跑現版靶場 44/44、實戰 47/47，兩份舊數據共 68 組全部吻合。B 嘅 64 組試算未驗證實際走射同掩體。

**接手第一步**　喺有 `project.godot` 嘅目錄核對 Git。睇 [今輪計劃同已知問題](PROGRESS.md)，再按下面搵檔案。可玩版之後嘅測試、預覽同文件提交唔代表玩法已更新。

| 想接手邊部分 | 從呢度開始 |
| --- | --- |
| 瞄準、移動、開槍 | [range.gd](range.gd) 嘅 `_aim_at_cursor()`、`shot_trace()` 同 `fire()` → [準度測試](tests/accuracy_probe.gd) → [深度比較同限制](design/WeaponStudy.md) |
| B 身形、護甲、重傷 | [動作](art_motion.gd)、[裝備](field_gear.gd)、[頭身判定](field_unit.gd) → [比例預覽](tests/figure_study.gd) 同 [頭部測試](tests/figure_probe.gd) |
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

## 60 秒試玩

雙擊 **Play Escape from WW2.cmd** 進入實戰訓練。啟動檔使用 D 槽現有嘅 Godot 4.7.2，首次匯入需要幾秒。搬去其他電腦時，用 Godot 4.7 匯入 project.godot，再按 F5。

1. **群體救援**　原地按 3，按住左鍵約 1.5 秒。圈內有兩個綠色傷兵，消耗一包，合共得到 100 EXP 同 50 RP。放手會取消，唔扣包。傷兵開場等到你開始移動或出手先計時。
2. **潛行**　按 T 重試。按住 Ctrl 向左行近坦克旁嘅啡紅色哨兵，望住佢背脊按 V。未被發現時可無聲擊殺。正面近戰有高傷害，可能被護甲擋住。
3. **敵我同救**　重開後企喺右邊綠十字同橙十字中間，再用急救包。提示會講有冇敵軍。敵兵獲救後立即反擊，友軍先有獎勵。
4. **試頭盔**　步槍瞄準右上方敵兵個頭，佢會重傷倒地。擊倒當刻冇擊殺 EXP，沙包亦可能擋住你下一槍。你可以移到側面，或者等傷兵失救。左上方敵兵戴二級頭盔，第一發只會暈眩。
5. **鋼靶**　按 F2 返靶場，空白鍵轉移動靶，五靶計時由第一槍開始。

![實戰訓練](art/Field.png)

## 控制

| 按鍵 | 操作 |
| --- | --- |
| WASD、Ctrl、滾輪 | 移動、按住蹲低、縮放 |
| 1、2、左鍵 | Kar 98k 步槍、MP 40 衝鋒槍、射擊 |
| R | 手動換彈，打空唔會自動裝填。轉槍會取消裝填 |
| 3、Q | 裝備目前副手、輪換急救包／手榴彈／閃光彈。按 1 或 2 轉返槍 |
| 副手左鍵 | 急救包按住用，投擲物點一下。細圈顯示預計落點，小心自己都會中招 |
| V | 向準星方向近戰，唔需要切走主武器 |
| B、F3 | 切換護甲 0／1／2，或者簡單／普通／困難。兩者都會重開演練 |
| T、F2、空白鍵 | 重開、切換實戰訓練／靶場、切換固定靶／移動靶 |
| Esc 或 F1、F11、Alt + F4 | 暫停及說明、全螢幕、退出 |

![群體救援](art/Rescue.png)

## 演練規則

- 擊殺由你造成死亡嘅敵兵先派 100 EXP，包括你打至重傷再失救。敵兵獲救就清除上次重傷歸屬。原本已倒地嘅敵兵自然失救唔計。每位獲救友軍另派 50 EXP 同 25 RP。每輪重新計分。
- 急救包以玩家為中心，同時救起範圍內無障礙物阻隔嘅傷兵。投擲物沿拋物線飛行，地形會影響落點。閃光彈造成暫時暈眩。近戰唔會引發槍聲警戒，哨兵仍然睇得到你。
- 初始配一級防具。按 B 可試二級同無甲。頭盔、防彈衣分開計，二級盔首次爆頭暈眩約兩秒，一級盔中頭倒地。玩家重傷後可用 WASD 爬行，30 秒內爬近白盔救護兵，路線暢通佢就會過嚟救你。救起後回復 60 生命，護甲不會自動修復。
- 簡單難度玩家承受 60% 數值傷害，槍械散射較細。困難難度守衛判斷同開火較快，瞄準誤差較小。防具觸發嘅重傷同暈眩按裝備處理。以上數值全屬試玩設定。

## 範圍及驗證

演練使用固定崗位嘅敵軍、供救援嘅友軍同短距離自動救護。暫未有音效、戰役存檔、自由配槍、完整背囊、據點、無線電支援或可駕駛車輛。參閱 [戰役方向](design/Direction.md)。

原創模型見 [士兵](art/soldier.blend) 同 [坦克](art/tank.blend)。[動作](art_motion.gd) 及 [裝備](field_gear.gd) 喺 Godot 即時驅動 GLB。制服換色依賴而家嘅頂點顏色。重跑 art 內 Blender 腳本前要保存手動改過嘅同名模型。

用 PowerShell 喺工程目錄執行，首次匯入後可略過第二行。

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
& $godot --headless --path . --fixed-fps 60 --script res://tests/range_check.gd
& $godot --headless --path . --fixed-fps 60 --script res://tests/field_check.gd
```

各測試尾行應有 failures []。用圖像模式跑 tests/field_preview.gd 同 tests/preview.gd 可重新擷取演練及靶場畫面。

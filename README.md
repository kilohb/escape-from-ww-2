# Escape from WW2 · Alpha 01.2

[工作報告同 AI 交接 SOP](PROGRESS.md)　·　[角色、武器及視野提案](design/WeaponStudy.md)　·　[戰役玩法方向](design/Direction.md)

雙擊 **Play Escape from WW2.cmd** 進入實戰訓練。啟動檔使用 D 槽現有嘅 Godot 4.7.2，首次匯入需要幾秒。搬去其他電腦時，用 Godot 4.7 匯入 project.godot，再按 F5。

## AI 接手必讀

1. **每次先讀本 README**，再睇 [工作報告](PROGRESS.md) 頂部、交接 SOP 同 [AGENTS.md](AGENTS.md)。核對 `git status -sb` 同 `git log -3 --oneline`，分清實作同提案。
2. **按今輪任務檢查 skills**。先查自己工具嘅 skill 清單或本機目錄。Codex 可查 `$HOME/.codex/skills/<名稱>/SKILL.md`。有就讀本機檔，缺少就撳下表對應連結，直接讀固定版本嘅 SKILL.md 同需要嘅 references。毋須先安裝。
3. **直接喺現有 Git 工程做**，保留其他人未提交嘅改動，分段測試同提交。預設唔另開版本資料夾、唔打 ZIP。每輪更新同一份 PROGRESS.md，交低驗證結果同下一步。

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

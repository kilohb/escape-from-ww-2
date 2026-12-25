# Escape from WW2｜進度、計劃同交接

**2026-12-25 更新　·　可玩 Alpha 01.3（`bfbb716`）　·　固定視距同槍械平衡討論中。02A 未開工。**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[接手必讀及 skills](README.md)　·　[角色、武器及視野比較](design/WeaponStudy.md)　·　[玩法決定](design/Direction.md)

## 30 秒睇進度

| 你想知 | 目前情況 |
| --- | --- |
| 玩到邊？ | [啟動](Play%20Escape%20from%20WW2.cmd) 入實戰訓練，12 名 NPC，兩把槍同可裝拆瞄準鏡。F4 轉去長靶。保留 72 × 72 米場地。 |
| 今輪做咗咩？ | 核對 `range.gd` 鏡頭同 58 米射線、`field.gd` 無 HP 命中判定。整理[三個視距方案同武器比較方法](design/WeaponStudy.md#固定視距同槍械分工)。只改文件，未改玩法或重跑遊戲測試。 |
| 最近可玩更新 | [3.8 米近身圓圈＋前方 120°](art/Forward120.png)、[屋後陰影](art/HouseShadow.png)、玩家青色腳圈、[雙手撐欄](art/Vault.png)、按住 Shift 慢行、X [持槍匍匐](art/Crawl.png)。F1 有新操作。 |
| 已驗證 | **691/691**。鋼靶 44、實戰 47、姿勢 290、觀察 86、畫幅 55、聲畫 39、翻越 35、無 HP 26、試射 21、視野 24、步法 24。124 組舊準度同原有兩份 CSV 逐行一致。另做 [32 組守衛試射](#匍匐同守衛命中)。 |
| 仲有咩未驗？ | 趴低減少中彈，原版 HP 貼面迎敵仍然容易中頭。要真人試走位、槍口高度、翻欄節奏同兩套傷害。高草只做一處。敵人仍係固定哨兵，13 米外唔還火。未有 AI 翻欄、木欄穿透、樓層、獨立望遠鏡、商店或戰役存檔。 |
| 其他資料 | [素材同工具評估](#開源資源取捨)已整合 PSX WW2 同 RTS Advanced Lite。核對過上游同現有工程，未下載、匯入或實測新候選。 |
| 下一步 | 先比較 40／45／50 米同三種配槍，等玩家揀定方向。之後 **02A** 一兵繞牆 → 兩兵自主交火 → 四友軍過窄門後散開 → 一村 5 對 5。02B 奪點、02C 前線重生。保留 F8 同原有訓練。 |

Git 已核對，Windows 隱藏 `.git`，上層 `escape from ww2` 冇 Git。內層用 `main`，未設定遠端。舊標籤 `alpha-01.3` 指向 `7144979`，唔包含後續試玩改動。

## 已交付

| 版本及 Git | 已做到 | 可以點驗證 |
| --- | --- | --- |
| Alpha 01 · `40dc0fd` | 原創低多邊形士兵、兩把槍、靜態坦克、斜俯視、半牆、五個固定／移動靶 | 現版按 F2 去靶場，Ctrl 蹲低、空白鍵換靶。 |
| 手動換彈 · `9a5ac3a` | 兩把槍各有彈匣同後備彈，打空唔會自動換彈 | 打空再扣扳機，按 R 先換彈。中途轉槍唔扣後備彈。 |
| Alpha 01.2 · `8a0bd9b` | 精簡 HUD、灰色瞄準線、固定哨兵、頭身判定、護甲、爬行、救援、V 近戰、投擲、三種難度 | 開場按 3 再長按左鍵，一包救兩個友軍。T 重試，行到左邊哨兵背後按 V。 |
| 準度量度 · `077973d` | [測試程式](tests/accuracy_probe.gd) 同 [原始數據](design/accuracy-alpha-01.2.csv) | 用下方命令重跑。舊 ZIP 只包含當時工程。 |
| 身形及視野研究 · `e5ad837` | 兩張 Godot 渲染圖同 [12 組結果](design/figure-study.csv)，當時遊戲係 A。 | [重現方法同討論](design/WeaponStudy.md)。設計資料夾已用 .gdignore 排除，避免 Godot 將測試 CSV 匯入成翻譯檔。 |
| 武器、視野同 AI 討論 · `119ca31` | 整理 RWR 開發者紀錄同 Neon 意見，補齊其他 AI 缺少 skills 時嘅閱讀入口。 | 參閱 [技術參考](README.md) 同 [武器研究](design/WeaponStudy.md)。之後嘅定案以首頁為準。 |
| Alpha 01.3 · `80de64a` → `99f0c7d` → `394758d` | B 身形、72 米見方訓練區、右鍵前移、八向瞄準、F4 長靶、F5 裝鏡、F6 命中範圍。 | [操作同檔案](README.md) · [全景](art/TrainingGround.png) · [判定](art/Hitboxes.png) · [望遠](art/Scoped.png) |
| 01.3 手感修正版 · `713fa73` | 三檔視角、平滑圓鏡、短曳光、槍械同鋼靶音效、鳴謝 | F7 試畫幅，再按 F4、F5、右鍵試遠靶。按 2 長射至清匣，放手再撳聽空匣聲，按 R 換彈。[靶場錄音](art/RangeAudio.wav) |
| 01.3 試玩版 · `71455da` | 120° 視野、草叢、Space、彈頭同回彈、黑底白字提示、F8 兩套傷害 | [睇遠處](art/Forward120.png) · [蹲低](art/Peek.png) · [翻越](art/Vault.png) · [射擊](art/Bullet.png) · [鏡內 R](art/Reload.png) |
| 01.3 動作同遮蔽 · `bfbb716` | 3.8 米近身圈、農舍遮蔽、青色腳圈、跑行蹲爬、雙手撐欄 | [屋前](art/HouseShadow.png) · [屋側](art/HouseSide.png) · [匍匐](art/Crawl.png) · [翻欄六格](art/Vault.png) |

## Alpha 01.3 驗收

| 項目 | 結果同證據 |
| --- | --- |
| [瞄準](tests/aim_probe.gd) | 舊版 8 米步槍向上中頭 100%，向右 49.9%。改為沿鏡頭射線調整命中部位深度，保留游標偏移同槍管遮擋。[新版八方向](design/aim-alpha-01.3.csv) 瞄正頭 100%，瞄身零爆頭，偏瞄 41.2–43.5%。冇方向加成。 |
| [身形](tests/pose_check.gd) | 獨立頭球、身體膠囊，行路碰撞另計。驗過三款防具、兩把槍、企、蹲、暈、倒、起身，頭上邊界同槍口唔算身體。新算法下 A 同 B 向上／右偏瞄合計分別 1,143 及 849 次中頭，各 2,000 發。 |
| [槍械](design/WeaponStudy.md) | 10 米瞄正頭套用 4.55 米／秒散射，MP 40 中頭 69.1%，步槍 10.8%。企定瞄正頭開鏡，20 米普通步槍中頭 69%，35 米瞄準鏡中頭 77.2%。全速測試固定位置，只輸入移速。實際按右鍵會減速，結果唔代表真人移射。 |
| [實機操作](tests/observation_check.gd) | Godot 4.7.2，無畫面及 D3D12 1366 × 768、1680 × 720 均通過 86 項。包括固定游標無持續漂移、兩側轉向、放手、轉槍、暫停、倒地、前人擋彈、農舍遮擋、隱藏敵人唔出預覽提示、五個長靶可瞄、35 米實彈、雙方移動時預覽追靶。 |
| [F7 視角](tests/view_check.gd) | 無畫面同 D3D12 1366 × 768 各 55/55。同一出生點實測角色畫面比例 100%、82.86%、69.05%。對照士兵座標、頭球半徑、近處同約 35 米零散射頭部命中、鏡內畫幅、偵測距離、換場同重開。士兵待機會呼吸，固定位置要核對腳下座標。 |
| [音效同曳光](tests/feedback_check.gd) | 即時跑 Godot 混音，39/39。步槍、拉栓、換彈、鋼靶、空匣再撳、切槍取消、暫停、9 發 MP 40 出 3 條短尾、隱藏敵兵最後 2 米來彈提示。6 米左側槍聲左右峰值約 0.325／0.163，轉去右邊開鏡後對調，12 米右聲道降至 0.123。呢輪最高 0.502，未削波。 |
| [視野對照](tests/cone_check.gd) | 無畫面 24/24。D3D12 1366 × 768、1680 × 720 各 25/25。側後 3.75 米見人、3.85 米唔見，近身隔屋角仍遮擋。圈外 59° 見、65° 轉身先見，冇右鍵仍望到 30 米。對照[同一間屋前面](art/HouseShadow.png)同[繞到側邊](art/HouseSide.png)，同一地點畫面亮度約 0.30 → 0.69，哨兵先隱藏再出現。 |
| [跑行蹲爬](tests/movement_check.gd) | 無畫面及 D3D12 各 24/24。Shift、Ctrl、X 轉姿勢，雙膝交替，按 X 後放開方向鍵仍可持槍射擊。石牆阻擋、轉蹲觀察、翻越接管、重傷同重開。最初角色試行時會畀哨兵打傷，步法測試移到空巷，受擊另測。 |
| [雙向翻越](tests/vault_check.gd) | 無畫面 35/35，D3D12 36/36。測掌心落點、槍同手榴彈收起再還原、蹲低、沙包、斜木欄、矮石牆、回程、落地掟手榴彈再翻返、落腳有人、空中重傷、連按、暫停、實牆同邊界。 |
| [無 HP](tests/no_hp_check.gd) 同 [試射](tests/trial_check.gd) | 26/26 同 21/21。切換、雙方盔甲、失救計分、救起兩個友軍、護甲唔重生、舊版傷害還原。另驗 10／20 米各千發、當發命中後回彈、普通同鏡內空匣提示。D3D12 1366 × 768 重跑試射通過。 |
| [守衛](design/accuracy-alpha-01.3.csv) | 每秒 60 幀，警戒後首槍簡單／普通／困難各 109／78／54 幀。普通難度約 0.45 秒後蹲低，成功避過首槍。8 米向上測試三種難度，守衛每千發中人 330／545／768，其中中頭 104／128／103。原版 HP 保留原本 AI 誤差同反應時間。 |

舊版準度量度每組 1,000 發，命中按碰撞計算，未計護甲、死亡或閃避。守衛每槍有 12% 機會揀頭瞄準，散射後實際命中部位會變。三種難度中頭率未必順序增加。比較用 [舊版記錄](design/accuracy-alpha-01.2.csv) 同 [上輪獨立試算](design/aim-depth-study.csv)。視線受阻同隱蔽會遮住敵人，純準度測試用可見替身。實機試過一邊行一邊追移動靶，未量度真人命中率。

## 已知限制同待辦

| 項目 | 目前限制 | 下一個驗收方法 |
| --- | --- | --- |
| 步兵 AI | 哨兵企定只打玩家。友軍救起後企定。警戒以後未會失去目標或解除警戒。 | 玩家唔開槍，雙方仍會行去據點、選敵同交火。敵人躲埋後要失去視線，唔可以隔牆追蹤。 |
| 救護兵 | 只會喺 6 米內、直路暢通時接近玩家，未識繞牆或救其他 AI。 | 用一幅牆同兩個傷兵試繞路，確保唔會穿牆救人或卡死。 |
| 重傷 | [field_unit.gd](field_unit.gd) 嘅 `can_down` 第一次倒地後關閉，救起後冇重設。之後身體受致命傷會直接死。 | 呢條規則未定案。比較「一命一次」同「救起可再倒地」，記錄有冇無限救援或原地即死。 |
| 成長 | 訓練用一級防具，EXP、RP 同物資會隨重開清零。未有戰役經濟或存檔。 | 去到戰役先用無甲新兵開局，試一輪佔點、死亡、重生、消費同讀檔。 |

## 下一步計劃

**採用方向**　沿用 Godot 4.7.2、GDScript、3D 正交斜俯視、現有角色、射擊、命中、傷害、倒地、救援同死亡規則。2D 草案只參考操作感。先驗證一村戰鬥，再試搜刮循環。下列版本仍係計劃，候選插件未安裝或實測。

### 射擊同掩體討論

**01.3 已實裝，仍需真人試玩**

- **視野**　保留前方 120°，左右各 60°，前方冇固定距離截斷，射線最遠仍然 58 米。恢復舊版半徑 3.8 米嘅全方向近身觀察。青色小圈只標玩家位置。八間農舍按牆身碰撞尺寸同旋轉方向投下視野陰影，玩家繞過屋角就移開。圈內外都要有實際視線先見敵人。小物件照擋射線，未逐件畫盲區。北邊約 36 米高草叢會隱藏敵人，12 米內或瞄準鏡對正先見。
- **繪圖**　[地形](scenery.gd) 建屋時記錄位置同朝向。[視野著色器](sight.gdshader) 用場景深度還原落點，避免將屋頂當地面。方法見 [Godot 深度紋理說明](https://docs.godotengine.org/en/stable/tutorials/shaders/advanced_postprocessing.html)。目前只處理訓練區八幢實心屋。導入新屋時要對齊實牆、門洞同視野，唔好用實心矩形包住可通行嘅屋。
- **畫幅**　F7 依次選 A／B／C。16:9 下實戰訓練橫跨 29／35／42 米，滾輪可拉至 88 米。改畫幅唔改 B 身形、地圖邊界同角度。T、F2、F4 保留所選檔，重新開遊戲由 A 開始。
- **鏡頭**　普通槍推鏡 0.40 秒，瞄準鏡 0.55 秒，收鏡 0.25 秒。鏡外壓暗模糊保留餘光。兩把普通槍都可以用右鍵望遠。30 米同一個露天敵兵，原版 HP、企定按右鍵瞄身，以相同亂數種子試 1,000 次首發，1366 × 768 步槍中 574 次、MP 40 中 73 次，無畫面測試 577／73。量度只計射線命中，唔等於連射擊殺率。
- **開火**　略降曝光、收淡瞄線，槍口閃光時收線。射線即時判定，其後手臂同準星上彈再回穩。槍口前超過約一米先畫深邊金色彈頭，飛 90–180 毫秒。MP 40 每發有彈頭，每三發有短尾。隱藏射手只露最後最多兩米。空匣時黑底白字 R 跟準星，冇後備彈顯示「無彈」。R 手動裝填，唔會自動換彈。
- **聲音**　[音效](weapon_audio.gd) 用 Freesound 公開 CC0 樣本剪輯，按聽感配搭，部分錄自其他槍款。[來源、作者同處理](assets/sfx/CREDITS.txt) 逐件列明。[試聽](art/RangeAudio.wav) 約 9 秒，先步槍打鋼靶、拉栓、裝填，之後連射、空匣、換匣，最後左右兩邊敵軍示範。錄自遊戲混音，未測實際揚聲器。聲音跟角色位置，AI 警戒仍用原有規則。

### 匍匐同守衛命中

**操作**　WASD 預設跑 4.55 米／秒，按住 Shift 慢行 2.55，按住 Ctrl 蹲行 2.1。X 切換趴低，移動 1.05 米／秒，放手仍然伏地。趴低仍可瞄準、開槍、換彈。槍口降到 0.41 米。按 Ctrl 可由趴低轉蹲姿望過近欄，趴低唔會自動探頭。重傷仍用原本救援規則。

**試玩數值**　完全趴低先縮細玩家頭部命中半徑（0.3036 → 0.22 米），起身還原。原版 HP 守衛瞄準誤差乘 1.35。F8 在同一次抽取前將守衛命中機率乘 0.75。兩者都要先過實際遮擋。守衛未警戒時，蹲低同伏地共用 4 米發現距離。

[守衛試射](tests/crawl_probe.gd) 用普通難度、同一空地、種子 1939。每組 1,000 發，共 3、5、8、12 米 × 正面／側面 × 兩種模式 × 企立／趴低。計命中次數，唔計護甲同生還率。

| 8 米中彈 | 企立 | 趴低 |
| --- | --- | --- |
| 原版 HP 正面 | 531 | 180 |
| 原版 HP 側面 | 526 | 377 |
| F8 正面及側面各自 | 878 | 660 |

第一輪 F8 正面趴低會畀頭盔遮晒心口，8 米 660 發命中全部中頭。守衛瞄身改瞄外露一側，再按真實射線判定，重測 660 發入面 79 發中頭。**限制**　原版 HP 正面貼近到 3 米，趴低中 596 發、其中 419 發中頭，企立中 1,000 發、其中 127 發中頭。貼面趴低可能更危險。未測真人移動、交叉火力或其他種子。

### 命中率同無血量試法

**F8 已實裝，長期用邊套未定。** 實戰訓練預設原版 HP，按 F8 重開切換。T、B、F3 同切到靶場再返嚟保留選擇，重新開遊戲回原版。兩種模式都可以試兩把槍。戰役新兵只得一支基本步槍，衝鋒槍後期取得，未實作軍階或商店。

- **命中**　[試玩版](field.gd) 先查射線。瞄空唔吸向人，遇牆先擋。瞄正人先獨立抽一次，成功按原部位判定，失手向側邊飛，仍可能打中其他物件。唔再疊原版隨機散射。普通難度、企定右鍵、每發回穩，基本步槍 10 米 80%、20 米 50%。同一種子各試 1,000 發，中 818、511，逐發符合預期。移動、姿勢、連射、武器、距離同難度會改機率。
- **平衡**　如果每發條件一樣，50% 平均兩發首次命中，兩發內中至少一次有 75%。想平均三至四發先中，可喺指定距離試約 25–33%。80% 每發獨立，五發內至少一次命中係 99.968%。高級步槍 60／70% 同升級彈匣只係提案。

| F8 命中部位 | 無對應防具 | 一級 | 二級 |
| --- | --- | --- | --- |
| 身體 | 死亡 | 破甲重傷 | 擋三次後剩一級，第四次重傷 |
| 頭部 | 死亡 | 破盔重傷 | 第一次暈約兩秒，第二次重傷 |

- 救援唔補裝，保留群救、重傷短暫保護同死亡計分。正面近戰同手榴彈爆炸暫按一次身體命中，無聲擊殺照舊。簡單難度 F8 調準度，無甲仍可一發陣亡。等 02A 自主交火後，用同一村落、出生點同種子換邊比較首人倒下時間、掩體同救援使用率、MP 40 有冇過強。
- **仍未驗證**　訓練用固定哨兵，遠處可安全試槍。單次首發試算未涵蓋真人連射、多人互射或戰役難度。

**地形上限提案**　先平地。石屎永久擋直射，爆炸唔破牆。[場內木欄](scenery.gd) 外觀有罅，碰撞係整塊 1.12 米低欄。先試行路仍然擋人，射擊按木條同空隙判定，撞木出碎屑。真穿板可另試，唔同時疊第二次人物命中率。玩家同 AI 共用遮擋規則。

平地穩定後先加一個斜坡上一樓露天平台，底下封實，唔做多層室內。依家 [玩家](range.gd) 同 [救護兵](field.gd) 移動時鎖回地面，[投擲](field_throw.gd) 亦假設平地。要驗上落、上下互射、半牆、投擲、救援同 AI 繞路。高地優勢先靠視線，唔額外加命中率。

**留到後面**　瞄準鏡暫時係訓練用嘅步槍配件，兩種模式共用彈藥。戰役商店、三組陣營起步裝備、彈藥重量同迫擊炮仍未做。等 AI 識離開危險區同有背囊，再試一人一炮能否企定隔牆清晒三個守衛。三層裝備係 [提案](design/WeaponStudy.md)，價格、容量同解鎖軍階仍未定。

### Alpha 02｜波蘭一村爭奪戰

| 次序 | 最小玩法 | 玩到點先算完成 |
| --- | --- | --- |
| 02A　兩隊步兵 | 一條村、兩條路、兩個出生區。先試單兵 3D 繞障、一對 AI 自主交火，再試四人過門。最後用簡單 GDScript 狀態機試玩家加 4 友軍對 5 敵軍。兩邊共用選敵、視線、命中判定同尋路。 | 玩家唔郁唔開槍，雙方都要推進、發現對方、交火同搵掩體。交換出生點再試。遮擋後唔穿牆追蹤或射擊，塞路要識轉路。記低首次交火時間、停滯位置同復原情況。 |
| 02B　奪點 | 圈內可戰鬥人數多嗰方推進，打和暫停，重傷唔計。先試 60 秒。HUD 只見村名、進度同優勢方向。 | 測進攻、防守、打和、倒地後反轉同奪回。唔公開敵我人數，結算一次獎勵。 |
| 02C　重生同勝負 | 佔領後開前線重生，失守後撤回基地。先用一局可以判勝負嘅短戰鬥。 | 雙方都可反攻，玩家死後有位安全重返戰線。記錄勝負、首戰時間、重生即死同 AI 停滯。 |

**02A 接手位**　[實戰訓練](field.gd) 嘅 `advance()` 等玩家有動作先開始，`act()` 要玩家仍可戰鬥先叫守衛射擊，`_guard()` 只瞄玩家。新戰鬥要獨立開始，玩家倒地或陣亡後其他士兵繼續打。原本教學仍要留時間畀玩家睇操作。先用一堵牆、一個繞路位同一對士兵驗證，再擴到兩隊。F8 嘅 trial_shot() 目前分玩家同守衛兩條路徑，計算起點同陣營碰撞要擴展到 AI 互射。

#### 翻欄同壕溝

**玩家已交付，AI 未做。** 實戰訓練向前行到出生點沙包，或去右邊短木欄，企定望向低欄或者朝住佢行。1.25 米內角色腳邊出現 Space，蹲低都可以翻。落腳受阻會有提示。[翻越約 0.9 秒](art/Vault.png)。收起武器或手上道具，雙手撐欄、側身收腿、落地恢復裝備。翻越期間可中彈，唔可開槍、近戰、掟彈或救人。矮石牆都得，高牆同地圖邊界唔得。鋼靶場 Space 保留換靶。蹲低可以望過 2.6 米內一段低掩體，射擊、投擲、救援同守衛視線仍用實際阻擋。

**02A 待試**　先用一名 AI 繞牆，再用 [NavigationLink3D](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationlinks.html) 比較繞路同翻越。試兩兵迎面翻、落腳受阻、翻到一半倒地。AI 掟彈再翻返同真正壕溝地形可後做。

### Alpha 03｜背囊、搜刮同撤離

| 次序 | 最小玩法 | 玩到點先算完成 |
| --- | --- | --- |
| 03A　背囊同負重 | 先試單一重量上限。每個背囊、補給箱、屍體各有獨立 Inventory，全部用同一份物品定義同轉移規則。彈量、兩個槍位同副手限制由本作管理。 | 測剛好滿、超重、拆疊同取消。放唔落時原物仍在原處，反覆轉移後總數、剩彈同已裝備件數都對得返。 |
| 03B　箱同屍體 | 補給箱喺同一場戰役只生成一次內容。敵我士兵真正死亡先開放搜刮。屍體用獨立 `Area3D` 互動，箱同屍體用同一個搜刮畫面。 | 倒地同救起都唔掉裝。失救或直接死亡只掉一次。重開介面唔會重新抽物品，拎空後仍然空。連續點擊、開關畫面或按住左鍵唔會複製物品或誤射。 |
| 03C　共用倉庫同撤離 | 大本營同偏離熱戰區嘅儲藏點連到同一份玩家倉庫。試就近存貨、帶貨撤離、返基地賣貨。存讀檔、撤離結算同售價由本作管理。 | A 點存、B 點取，兩邊數量一致。途中陣亡只掉隨身裝備，已存物資保留。存貨同撤離唔加 RP，喺基地出售先扣貨同派錢一次。重開同一存檔唔刷新箱、屍體或已賣物品。 |

**03B 接手位**　[field_unit.gd](field_unit.gd) 嘅 `_die()` 會發出 `died`，而 `down()` 唔會。[field.gd](field.gd) 嘅 `_spawn()` 已接駁 NPC 死亡訊號。掉裝同 `_on_death()` 嘅計分條件分開。友軍陣亡、敵兵畀 AI 擊殺都可以有戰利品，只有玩家造成嘅敵軍死亡先派擊殺 EXP。玩家自己喺 `setup()` 建立，做死亡掉裝時亦要覆核呢條路徑。

### 開源資源取捨

**2026-12-24 只做評估。** 已核對作者頁、發佈資料、Lite 四份腳本同本作程式。新候選未下載、匯入或實測。「可直接試用」指可獨立做小測。採用前核對包內授權，試 Godot 4.7.2 匯入同 Windows 匯出。未通過就沿用現有模型同簡單地形，唔阻住 02A。

#### 02A 首選一　波蘭村場景

[gravyassets · PSX WW2](https://gravyassets.itch.io/psx-ww2) **要輕改**。作者 12 月 23 日更新為 **337 件**（134 建築組件、173 道具、30 載具）。揀單一 `PSX_WW2_GLB.zip`。207 件同 Part 1／2 係舊資料，舊外觀另放 `PSX_WW2_Legacy_Look.zip`。作者用 Godot 4.8 檢查，模型冇碰撞形狀。

1. **先試一條街。** 從諾曼第套件揀適合波蘭嘅村屋、矮牆、沙包，按 4 米格砌出兩條路同一道窄門。用現有 B 身形、F7 三檔睇比例、屋頂遮人同敵我辨識，先統一材質，略過 PS1 畫面特效。完好／殘破牆先揀現成版本，暫緩動態破壞。
2. **再驗遮擋同通行。** 按 [scenery.gd](scenery.gd) 加簡單碰撞。可翻矮欄沿用獨立 `StaticBody3D`、`vault_fence` 群組同首個子節點嘅盒形碰撞，對齊欄面。測雙向 Space、蹲低可望過近欄、槍口仍受阻、高牆擋視線。實牆同門洞逐段核對屋後陰影，再烘導航網格，確認兩路都行得通。
3. **暫緩設施同載具。** 後期先挑指揮站、電台、雷達、防空炮、醫療站、軍箱、反坦克炮同迫擊炮，另接偵察、支援同互動。載具先驗一架裝甲車或坦克。新版每架一檔，活動件係獨立子節點，名稱加咗型號前綴。按實際節點逐個驗車輪、炮塔同炮管轉軸。

作者披露 AI 輔助製圖。自訂授權容許個人及商業遊戲內使用，毋須署名，禁止原樣轉售或再分發模型、貼圖。修改前再讀壓縮包條款，記錄作者同出處，原檔唔放公開倉庫或獨立素材包。

#### 02A 首選二　過門後散開

[Godot RTS Advanced Lite](https://github.com/openclawaimac/godot-rts-advanced-lite) 係 typed GDScript 範本。[Asset Library 0.3.0](https://godotengine.org/asset-library/asset/5562) 列 4.7，作者稱測過 4.7.2。以下核對 [main 版本 86629ae](https://github.com/openclawaimac/godot-rts-advanced-lite/tree/86629ae87139cb60afa1c5b2edb13a4211dec3e5/addons/rts_advanced)。採用程式要保留 Huginhelm 版權同 [MIT 全文](https://github.com/openclawaimac/godot-rts-advanced-lite/blob/main/LICENSE)。完整 AI 對手同迷霧屬付費 Pro。

| 取捨 | 資源 | 用途、限制同驗收 |
| --- | --- | --- |
| 可直接試用 | Godot [NavigationAgent3D](https://docs.godotengine.org/en/stable/classes/class_navigationagent3d.html) | 導航網格負責尋路，開啟避讓，由現有角色移動。先一兵繞牆，再試兩兵迎面過門。唔並行 Lite 嘅格仔 A* 同移動系統。 |
| 只參考 | [官方 4.2 範例](https://godotengine.org/asset-library/asset/2743) · [NavigationLink3D](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationlinks.html) | 參考路線設定。連線只規劃路徑，翻欄要接角色動作，落腳受阻要等或繞路。 |
| 可直接試用 | [rts_formation.gd](https://github.com/openclawaimac/godot-rts-advanced-lite/blob/main/addons/rts_advanced/rts_formation.gd) | `box` 同 `line` 產生 XZ 站位，`line` 係橫排。四友軍過門後先散開。先篩可達位置，再由 `assign` 按輸入順序揀最近空位。冇位回傳 `-1` 要等或重排。測四人唔疊位、唔穿牆，再換邊試 5v5。 |
| 暫緩 | [rts_teams.gd](https://github.com/openclawaimac/godot-rts-advanced-lite/blob/main/addons/rts_advanced/rts_teams.gd) | 兩軍先沿用現有判斷。加中立方先試整數隊號，未知隊伍配對預設敵對。將 `player`、`ally`、`medic` 映到同一方，驗證唔會互相選敵。 |
| 只參考 | [rts_separation.gd](https://github.com/openclawaimac/godot-rts-advanced-lite/blob/main/addons/rts_advanced/rts_separation.gd) | 依賴 `RTSUnit`，直接改位置，兩兵同時移動會略過分離。只借停低讓路嘅做法，驗證塞門後能自行恢復。 |
| 只參考 | [rts_resource_node.gd](https://github.com/openclawaimac/godot-rts-advanced-lite/blob/main/addons/rts_advanced/rts_resource_node.gd) | 要先設定 `owner_team`，再經 `RTSEconomy` 定時派收入。後期工廠可試轉手後停派畀舊主。02B 仍按可戰鬥人數倒數，佔領只獎一次。 |

#### 後續場景同角色候選

| 取捨 | 來源 | 最小驗收 |
| --- | --- | --- |
| 可直接試用 | [Kenney City Kit Industrial](https://kenney.nl/assets/city-kit-industrial) · [Eclair GLB](https://eclair-assets.itch.io/industrial-city-glb-pack-25-free-cc0-3d-models) | 工廠倉庫首選 Kenney 25 件 CC0。Eclair 係同一套嘅非官方整理版。揀一幢驗門闊、通路同年代感。 |
| 可直接試用 | [Big Fat Caracal 工業道具](https://bigfatcaracal.itch.io/psx-industrial-props-vol-1) | 32 件 CC0 GLB。先試油桶、軍箱或急救包，避開現代設備。遠鏡要分得清可搜刮物同裝飾。 |
| 要輕改 | [heyheythere 工廠免費樣本](https://heyheythere.itch.io/low-poly-industrial-facility) | 免費 16 件，7 件可互動。先試發電機、電箱或門嘅動作同碰撞同步。按 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 署名、連來源及授權、註明修改。完整版另計。 |
| 暫緩 | [Newc42 德軍坦克](https://newc-42.itch.io/german-low-poly-wwii-tanks) | 三款 CC0，作者列 Blender、FBX、Unity 包。需要替代車款先試轉 GLB，核對炮塔、炮管同車輪拆件轉軸。 |
| 暫緩 | [Gobkit 軍人 Vol.4](https://gobkit.itch.io/gobkit-free-character-pack-vol-4) | 八款 CC0 GLB，有共用骨架同動畫。保留本作士兵。缺動作先對照制服年代、持槍姿勢同頭身命中形狀。 |

逐件記錄來源同授權。[CC0](https://creativecommons.org/publicdomain/zero/1.0/) 可免署名。[CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) 限非商業用途，另須署名、連結授權同標明修改。唔將免費下載一律當 CC0。

#### 決策、背囊同其他工具

| 取捨 | 資源 | 用途同採用條件 |
| --- | --- | --- |
| 暫緩，02A | [LimboAI](https://github.com/limbonaut/limboai) · [v1.8.1 GDExtension](https://github.com/limbonaut/limboai/releases/tag/v1.8.1) | 推進、發現、交火、搵掩體先用簡單 GDScript。決策難追蹤先對照行為樹。固定村、兵力、出生點同種子，比較交火、卡路、每幀耗時同修改決策嘅工作量。沿用本作視線、選敵、命中同救援。 |
| 可直接試用，03A | [GLoot](https://github.com/peter-kish/gloot) · [v3.0.2](https://github.com/peter-kish/gloot/releases/tag/v3.0.2) | 用一個背囊同一個箱試 WeightConstraint、堆疊同兩欄 CtrlInventory。[原有 add_item](https://github.com/peter-kish/gloot/blob/v3.0.2/addons/gloot/core/inventory.gd) 先查目的地容量，成功先從來源移除。先試整疊轉移，唔自行預扣。再測拆疊、剩彈、[序列化](https://github.com/peter-kish/gloot/blob/v3.0.2/docs/inventory.md) 同還原。格仔旋轉暫緩。 |
| 要輕改，03B | [The Fog](https://github.com/furmonenko/the-fog) · [掉落表](https://github.com/furmonenko/the-fog/blob/main/scripts/loot/loot_table.gd) | 只評估按箱種、區域抽物品 ID 同數量，換成本作資料後只生成一次，交畀同一套庫存。屍體用實際隨身裝備。唔引入第二套 InventoryGrid、2D 互動、全域依賴或受限制內容。若沿用程式碼，按 [LICENSE](https://github.com/furmonenko/the-fog/blob/main/LICENSE) 保留適用 MIT 聲明。 |
| 只參考 | [Quiver](https://github.com/quiver-dev/top-down-shooter-core) | 只參考俯視操作手感，沿用本作 3D 射擊。 |
| 暫緩 | [Godot RL Agents](https://github.com/edbeeching/godot_rl_agents) | 後期先考慮機器學習。作者標示 ONNX 載入屬實驗功能，先核對 .NET 依賴、離線匯出同相同場景下嘅效能。 |
| 暫緩 | Kenney [Game Icons](https://kenney.nl/assets/game-icons) 同 [UI Pack](https://kenney.nl/assets/ui-pack) | 有具體介面需要先選，試細尺寸辨識。OpenGameArt 同 Freesound 逐件核對 CC0。 |

**01.3 已用**　八段 [Freesound CC0 音效](assets/sfx/CREDITS.txt)。暫停按 C 列出作者同 The Fog 設計參考，未引入 The Fog 程式或美術。

### 戰役大方向

| 優先度 | 範圍 | 點解排喺呢度 |
| --- | --- | --- |
| 核心，未開工 | 波蘭約五個據點、雙方增援、前線重生、勝負、存讀檔 | 一村跑得順先擴大，再測 1–3 小時戰役。 |
| 核心，未開工 | 背囊負重、死亡掉裝、共用倉庫、返基地出售換裝、軍階、自由配槍、匿名小隊換裝 | 三組新兵各一款基本步槍，其他步槍喺總部買。帶多啲迫擊炮彈會減少可以帶走嘅戰利品。 |
| 已定方向，後做 | 車輛徵用、搶車、扳手維修、步坦協同、同時指揮多架坦克 | 先用一架裝甲車試通行，再擴到坦克。現有坦克只係掩體。 |
| 已定方向，後做 | 偵察設施、電台支援、空襲、炮擊、空降兵、裝備及戰場環境音 | 實際有支援可用先顯示 H 同可用數量。設施重建時間、位置同獎勵仲要試。基本槍聲已交付。 |
| 可選，唔阻開發 | 免費抽箱、更多國家地圖、指揮官誤判、Astra 或機器學習對手 | 先證明基本戰鬥好玩。新兵個人成長要留，隊員履歷、永久生涯同器官損傷暫時唔做。 |

## 唔好當成 Bug 改走

- 玩家可以一包同時救起附近幾個傷兵，包括敵軍。救起敵軍要提示風險，佢會即刻反擊。只按友軍人數發救援 EXP 同 RP。
- 擊殺 EXP 只喺玩家造成敵軍死亡時派一次。重傷零分，失救可以結算，獲救會清除舊歸屬。
- 空匣要按 R，唔自動換彈。1、2 係槍，3 係副手，V 近戰唔佔格。背後未被發現可以無聲擊殺。
- 常駐 HUD 要一眼掃完。瞄準線用低透明度深灰色，開火瞬間收起，唔用顏色提前揭露爆頭。坦克、無線電、隨隊數字未接通前唔顯示假資料。

## 每輪交接 SOP

1. **開工前**　每輪先讀 [README](README.md)，按任務檢查本機 skills，缺少就用表內連結讀原文。再睇本報告、[玩法決定](design/Direction.md)、`git status -sb` 同 `git log -3 --oneline`。分清最新可玩版、工作中改動同提案。用戶最新決定優先。
2. **揀今輪目標**　寫低玩家可以驗證嘅一件事、會點樣失敗、要保留嘅行為。只討論時分開記低提案同實作。
3. **驗證**　跑相關測試。改槍要比較同一批場景，改 HUD 或動作要睇實機，改玩法要記一次失敗情況。未跑、失敗、未決都照寫。
4. **同步更新 README 同本檔**　每輪包括設計討論都要改兩份文件頂部嘅日期、現況、今次成果、未完成、限制同下一步。新 chat 單睇 README 應該知道點接手。新功能文件加入口，完成項目移入已交付，原位修訂路線圖。決定更新 Direction 同相關提案，舊細節用 Git 追溯。用戶明確要求只讀時除外。
5. **交接**　列明執行過嘅檢查、證據位置、仲未做到嘅事同下一個驗收目標。直接改現有 Godot 工程，用 Git 分段記錄。新版交付先更新可玩版本同啟動連結，預設唔另打 ZIP。提案唔等於發版。

### 重跑檢查

喺有 `project.godot` 嘅目錄用 PowerShell 執行。首次匯入後可略過第二行。詳細操作見 [README](README.md)。

```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
foreach ($test in 'range_check','field_check','pose_check','observation_check','view_check','cone_check','vault_check','movement_check','no_hp_check','trial_check','aim_probe','accuracy_probe','figure_probe','crawl_probe') {
    & $godot --headless --path . --fixed-fps 60 --script "res://tests/$test.gd" --quit-after 3200
    if ($LASTEXITCODE -ne 0) { throw "$test failed" }
}
# 聲音要用實際時間，唔好加 --fixed-fps。
& $godot --headless --path . --max-fps 120 --script res://tests/feedback_check.gd --quit-after 2200
if ($LASTEXITCODE -ne 0) { throw "feedback_check failed" }
```

重影三款視角用 `& $godot --path . --windowed --resolution 1366x768 --fixed-fps 60 --script res://tests/view_check.gd`，會覆寫 art/ViewA.jpg、ViewB.jpg、ViewC.jpg。改用 observation_check.gd、trial_check.gd、cone_check.gd、vault_check.gd、movement_check.gd 會將鏡頭、提示同角度測試圖存入 .godot。呢幾個圖像測試視窗會忽略外來滑鼠移動同失焦，正常遊戲仍然失焦暫停。

`failures=0` 代表準度測試有產生有效樣本。另比對 CSV 嘅 `contacts`（所有命中）同 `heads`（當中頭部命中），再判斷手感。改參數後保留舊版數據方便比較。

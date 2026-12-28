# Escape from WW2｜STATUS（Goal · Todo · Done）

**2026-12-28 更新　·　[v0.2-alpha](https://github.com/kilohb/escape-from-ww-2/releases/tag/v0.2-alpha) 已發佈（`cc2acb1`）。`main` 已合併 Track A（P0+P1 武器／4 格甲／5 Augment／火瓶／CS2 炸煙）＋Track B（四圖入口／134 工事）　·　硬上限 150 行（[舊版本](archive/DONE_HISTORY.md)）**

[啟動遊戲](Play%20Escape%20from%20WW2.cmd)　·　[操作與快速上手](README.md)　·　[武器階級](design/WeaponTiers.md)　·　[裝備與搜刮](design/LoadoutAndLoot.md)　·　[戰役地圖](design/CampaignMaps.md)　·　[AI 研究](design/AiStudy.md)　·　[資源短名單](design/Assets.md)　·　[AI 接手規則](AGENTS.md)

## GOAL（大方向與當前階段）
單機二戰斜俯視 3D 陸戰（Godot 4.7.2 / GDScript，參考版＋Tarkov＋Battlefield）：玩家由無甲新兵打起，歷經 1–3 小時村莊爭奪、搜刮撤離、買裝升級到指揮小隊與坦克。

- **試玩版**　兩個匯出包帶 `release_demo`，本機用 `-- --demo`。直接進入波蘭大村觀戰。每次啟動先顯示指南，撳「進入戰場設定」、Space 或 Esc 關閉。左上揀地圖、人數同路線，底部揀主槍，右上揀攻方或守方。落場鎖定一把槍，返回觀戰可再揀，重開同換圖保留選擇。`?`／F1 重開指南，Esc 暫停、重開、返回設定、開關音樂或離開。
- **開發版**　正常啟動實戰訓練，F2 靶場，F9 村戰，F10 換圖，1–7 換槍。兩版都可用 Tab 接手指揮官，預設攻方，再落場沿用上次選擇。兩隊共用同一套 AI，預設 5v5，每隊支援 1–12 人。
- **三大陣營**：Axis / Allies / Comintern（基礎槍陣營專屬，稀有槍靠 Loot Box 抽中解鎖，簡化 5 種通用彈藥）。
## TODO（優先順序 · 詳見 [CampaignSkirmish §6](design/CampaignSkirmish.md)）
- [ ] **03B-5 進行中**　頭盔耐久彈孔及 8 首 CC-BY 試聽 BGM 由 Track 1 處理。
- [ ] **全圖大戰役擴展**：挪威／史太林格勒 50–100 人跨區調度、戰略設施（防空／干擾／榴彈炮／工廠）實戰聯動、右鍵小隊陣型指揮。
- [ ] **經濟與載具**：共用基地倉庫（Stash）、商店買賣、撤離結算、Loot Box 抽獎、實戰載具（裝甲車／坦克／海軍艦艇）與 AI 游泳。
## DONE
- **[03C.2 Track 2](design/CampaignSkirmish.md)**　[波蘭 10v10](.godot/skirmish-table.png)　Z 攻、C 守、Tab 觀戰、F8 返回。觀戰 1 [石橋](.godot/skirmish-zone-bridge.png) 65×42 m，2 [古鎮](.godot/skirmish-zone-town.png) 94×116 m。45 分換旗，90 鎖定。E 接手[MG](.godot/skirmish-mg_nest.png)（玩家 45 m、AI 36 m）或迫擊炮。貼邊推鏡 22–75 m，逐發裝填 3.5 秒。友軍報點 2 秒內瞄近 3 m [已校射](.godot/skirmish-mortar-calibrated.png)，5 秒後移除。38 m 外冇新鮮報點[盲射散佈加倍](.godot/skirmish-mortar-blind.png)，開炮暴露方向 4 秒。完整屋頂擋炮。[落彈前 1.6 秒預警](.godot/skirmish-mortar_pit.png)，每兵每彈快／慢／不及反應 25／40／35%。增援由安全後方或總部出發，敵佔、進度變動、交火後 10 秒封點。
- **[Alpha 03B-2 P0+P1](design/WeaponTiers.md)**　雙主槍（1s 切槍）、一次性反坦（`faust`/`at3_disp`）、4 格重甲 H＋現代甲 X、5 路線 16 Augment＋Tactical T3 背囊補格、P1 新槍與圖示、火瓶、CS2 破片炸煙＋修 >8 煙。無畫面 `loadout 272/272`、`p1 83/83`、`weapon 175/175`、`throw 78/78`、`battle 118/118`、`village 140/140 ×3`、`demo 82/82`。
- **[03C 預備 Track B](design/CampaignMaps.md) §8**　四圖共用地圖桌，潮門 F8 返回。三圖 `emplacements` 共 134 座，66 重機槍＋22 迫擊炮可按 E 試瞄，40 碉堡槍口＋6 設施炮供串接。`zone_combat_data` 有 21 區、27 佔點、63 入口、30 條雙向陸路。改地形後用 `campaign_zone_check.gd -- --bake` 重建 `maps/routes/`。密封碉堡用後方操作位（`remote`），火箭炮共用 `howitzer` 類別，另標 `variant=rockets`。
- **潮門海關 5v5**　第四格開發圖 88 × 60 m。[實機路線](.godot/quay/routes.png)　G 查路，Z 叫 A 軍港，C 叫 B 水閘，任一圈連續佔優 15 秒勝。P 探圖試雙梯台及單層切頂暗渠。攻方指揮官出生至 A 長／短 80.9／70.7 m，B 長／短 74.1／70.4 m。守方兩點各兩人，中路一人機動。無畫面 131/131，D3D12 1366×768 目檢。兩場指定主攻由攻方勝出，仍待真人平衡試玩。單機，AI 行地面。
### [戰役預覽](campaign/Play%20Campaign%20Preview.cmd) · [規格 §6–8](design/CampaignMaps.md)
- Tab 開關地圖桌，點地名、路段、下水點或橋頭飛覽。F 切換實走，右拖轉視角，Home 重設，C 顯示或隱藏每 2 m 坡紋。游標讀高差或湖水深度，地圖桌按角色現時高度量度。Ctrl 蹲低，E 爆破，R 接管，T 賣情報或突襲。
- [三區哨位實機片](.godot/lofts/walkthrough.mp4) · [23 組同位置前後對照及兩層實走](.godot/lofts/index.html) · [上輪圖輯](.godot/terraces/index.html)。地圖桌點棕色雙層樓形，鏡頭會對準兩梯，按 F 落地。23 座樓上層離地 6.12–7.46 m。46 把梯有 28 把移到東西側，16 座上下梯轉向。兩級主掩體各守不同方向，46 處由梯口行到掩體再折返。未試射或驗證實戰勝率。
- **波蘭**　6 座，[穀斗農舍](.godot/lofts/po1.jpg)、[西站信號樓](.godot/lofts/po2-angle.jpg)、木場、觀測堡、宿舍及變電房。白樺塔同信號樓距離約 38 m，信號樓改守東、南。最高 34.3 m，最近淨距 62.13 m。車站至白樺前哨實走 80.91 m／14.98 秒。
- **挪威**　6 座，[林場木倉](.godot/lofts/no1-angle.jpg)、[鹽倉吊機](.godot/lofts/no3.jpg)、濱海觀測堡及卸礦房。調車場南面留空畀車頂反制。湖心島可行東橋或[泅渡](.godot/lake/crossing.mp4)，水深 1.05 m 自動游水，速度 2 m/s。最高 101.2 m，最近淨距 58.65 m。漁村至淺灣 67.23 m／12.45 秒。
- **史太林格勒**　11 座，[斷磚窯](.godot/lofts/lookout.jpg)、電報站、[配電架](.godot/lofts/st10-angle.jpg)、吊貨倉等。南環糧站及百貨後巷堡將主要掩體轉離北側，降低同附近高樓一齊守住內街嘅優勢。[蘇軍旗幟](.godot/depots/flag-front.jpg)。最高 58.8 m，最近淨距 59.07 m。噴泉至防空台 66.51 m／12.32 秒。
- 647 幢沿街建築及殘樓、73 組街廓、92 個凹入門廊、125 段戰壕、71 個彈坑、199 個首級平台另加 23 個上層平台。18 間單層室內只留正門，[主廳同側廳一齊切頂](.godot/lines/melt-2.jpg)。218 段主路中央 6.4 m 及轉角已驗淨空。深河海面禁行，艦艇靜態。戰役實戰只開放波蘭兩點，未接游泳 AI、駕駛、炸橋或存檔。
- [上落車近鏡](.godot/campaign-tram.mp4)　電車頂高 3.2 m，貨卡頂高 3.4 m。Space 扣頂撐上，冇欄可直接行落車或按 Space 攀住邊沿落地。磚牆、管道同吊架遮住嘅天台邊要移開先可以跳。外梯按 Space 扶梯，W 上 S 落，放手停住。高台邊按 Space 跳落，先揀下層，有空位亦可落街，落差逾 2.5 m 最多倒地 3.5 秒。
- 03C.2 驗收　20 人自戰 60 秒，AI P95／P99 毫秒　[無畫面](.godot/skirmish-headless-perf.txt) 1.527／2.147（275/275），[D3D12 Forward+](.godot/skirmish-Windows-perf.txt) 1.895／2.590（290/290，1366×768，測試限 30 FPS，物理 60 Hz）。首槍 2.45／3.35 秒，石橋 57.80／57.82 分。橋頭 MG 上架但未發射，迫擊炮 5 發。雙方命中 18／1，未驗全局平衡。無穿地、深水或 8 秒卡路。兩模式四圖 51、隔離 3、demo 82／85，無畫面預覽 663、班令 54、避炮 15。兩次 D3D12 複驗遇 0x887A0005，限幀重跑通過，正常幀率穩定性待查。

| 03A-R 舊版地圖 | JSON＋驗證 / 建圖 ms | 世界節點 / MultiMesh 實例 | Draw Calls 中位 高空 / 地面 | FPS 高空 / 地面 | 烘焙 ms 全圖 / 128 m |
| --- | ---: | ---: | ---: | ---: | ---: |
| 波蘭 650×500 | 1.82 / 1095.41 | 1,199 / 198,982 | 1102 / 231 | 154.40 / 348.48 | 838.31 / 79.28 |
| 挪威 960×800 | 2.34 / 2239.45 | 1,878 / 214,314 | 1415 / 204 | 147.42 / 396.08 | 1450.32 / 55.05 |
| 史太林格勒 1000×800 | 4.59 / 1802.40 | 2,242 / 218,099 | 1556 / 223 | 193.16 / 363.30 | 1291.31 / 54.10 |

[03A-R 舊版三圖基準](.godot/campaign-perf-lofts.txt)　RTX 4080 Laptop、i9-13900HX，D3D12 1366×768 關垂直同步，預熱 1 秒再量 4 秒。測前未見其他 Godot 視窗。浮水 355.85、游水 349.75 FPS。[上輪游水](.godot/campaign-perf-terraces.txt) 337.45，短測有波動。Track B [導航](.godot/campaign-nav.txt) 591 段通過，含工事座位或天台梯腳。並行驗證時全圖單次最慢 21.68 ms，跨區距離已預算，毋須逐幀全圖查路。未驗低階機或實戰負載。

### Alpha 02
- **開發版自由投擲**（`4ce8594`）　玩家可近投，AI 照避友軍。修正訓練場救護兵重傷後仍可救人。22 組無畫面 **3361/3361**、D3D12 **3383/3383**，另驗預覽色 **10/10**、夾擊 **141/141**、4 組抽樣各 1,000 次零失敗，村戰 12 場完成。
- **Alpha 0.2**（`cc2acb1`）含 02G.6（`7e53d8e`）統一 AI、閃光彈同兩首原創配樂。發佈試玩指南、七槍選擇、鎖槍、暫停選單、Win64 同 macOS Universal。無畫面 3354/3354，D3D12 3376/3376，訓練、村戰、試玩各啟動 100 幀。
- **試玩驗證**　`demo_check.gd` 無畫面 81/81，D3D12 84/84。另驗 10v5 南路 1280×720 同北路 1536×864，出生位無遮擋。開發版 D3D12 `weapon_check` 首輪由狙擊換彈起多項失敗（66/108），原碼連跑三次均 114/114，原因未重現。
- **匯出驗證**　`.godot/release/` 內 Win64 39.27 MiB、macOS 60.94 MiB。兩包各 95 項資源，有 `release_demo`，CRC 通過，無測試或文件。Windows 單檔 EXE 解壓後用 D3D12 啟動 180 幀退出 0，另截開場畫面確認直接進入指南。macOS `EscapeFromWW2.app`（`com.kilohb.escapefromww2`）已驗 arm64、x86_64、執行權限同 ad-hoc 簽署段，未經 Apple 公證或實機驗證。

**[武器](weapon_data.gd)**　`1–7` 揀 Kar 98k、G43、MP 40、M1897、Kar 狙擊版、MG 34、P08。Kar 無甲身體即死，G43 連點會積熱。M1897 裝 7 發，每發 7 粒，0.16 弧度全錐角，射程 16 米。準星同 [TTFH](tests/ttfh_check.gd) 按整發至少命中一次估算，未扣散佈。實測瞄準軀幹每組 512 槍，一槍即死率（無甲／一級甲）5 米 100%／98.6%，10 米 74.6%／66.0%，12 米 63.5%／37.9%，16 米 26.6%／10.7%，20 米兩者 0%。同發可補殺，保留射前已有嘅倒地保護。

**七槍核對**　本機 RWR 二戰表七把彈匣一致，G43、MP 40 射擊間隔一致，MG 34、P08 相差約 3%。兩款 Kar 同 M12 嘅射擊間隔欄係 -1，無法由該欄直接核對。M12 原始衰減起點 13.5 米，取其近戰比例，M1897 按本作尺度截止。今輪只調兩把步槍。企射 20／30／45 米基準命中率 Kar 98k 為 72／60／36%，G43 為 60／44／22%。30 米停步至首次命中平均 0.845／0.713 秒。

**MG 34**　50 發。空地企定按住左鍵自動趴低，0.50 秒後開火。放手 0.35 秒或移動起身，按 X 手動趴低就會保持。靠低掩體直接架射。停步至首次命中 10／15／20 米平均 0.603／0.633／0.674 秒，見 `.godot/ttfh-alpha-02g4.csv`。已架槍連射追瞄一級甲軀幹，每距離 2,000 次，計埋倒地保護，10／15 米開火至死亡平均 0.767／0.835 秒（10.59／11.43 發），未計遮擋。機槍手喺 35 米內交火唔會因停留期滿起身直衝。每輪點射約 0.8 秒，換目標重新瞄準。霰彈兵 12 米內先開火。

**鏡頭同槍火**　畫闊 45 米，普通槍按游標方向補足至 33 米半徑。16:9 左右推 10.5 米，對角約 5.4 米，正上同正下推約 13.5 米，預留介面空間。每幀按插值後嘅角色位置跟鏡，0.2 秒推到目標偏移約 89%，開槍當幀鎖定。普通玩家同 AI 由角色起計辨敵 38 米，畫外仍可能受火。狙擊回穩 0.65 秒後，游標超過中心至邊緣距離嘅 65% 開始推鏡，75% 時約 4.4 米／秒，到邊最多 22 米／秒。拉回中央停鏡，向反方向外圈拉就退鏡。維持 80 米辨敵。已測推過龍再微退，同一畫面瞄 40、55、40 米。按住 WASD 或拎副手 0.15 秒收回約 91%，換槍恢復普通前瞻。槍焰 45 毫秒，幼彈道 50 毫秒，連射每第四發偏暖。

**退出覆核**　D3D12 首次 `view_check` 146/146 後關窗曾遇 Godot signal 11，連續重跑三次均 146/146、退出碼 0。未能重現，出包前再留意關窗。

**[聲音](weapon_audio.gd)**　兩首 OpenAI Sound 原創管弦樂，22,050 Hz、PCM16 單聲道，共 1,858,648 bytes。開局、靶場同觀戰用 23.99 秒循環（−10.11 dBFS RMS，增益 0 dB）。訓練開始行動或村戰落場轉 18.15 秒戰鬥曲（−10.13 dBFS RMS，增益 −3 dB）。0.7 秒交叉淡入淡出。M 只切配樂，換圖保留，F1 暫停仍會播。槍聲音高浮動 ±5%，腳步跟動作，投擲物按位置發聲，警報、救援同結算有提示音。

**音量驗收**　400 Hz 高通後開局約 −12.4 dBFS、戰鬥 −16.2 dBFS。Master 加峰值限制，戰鬥曲同兩把槍、兩次爆炸同播，最高 0.9661。兩環境 `feedback_check` 各 84/84。WASAPI 實測開場、開槍換曲同暫停，未改 Windows 音量。

**[視野](sight.gdshader)**　世界高度 1.8–2.8 米逐漸減淡陰影，最多減 85%，高樹同塔頂亦受影響。D3D12 取樣屋頂保留日照亮度 99.7%，屋後地面同煙幕後約 70%。敵人顯隱規則不變。

**[新村](ai/village_map.gd)**　村圖 96×94 米。西路距井 45.5 米，北、南路各 44 米，樹林遮擋開局視線。夾擊走西＋北。隨機跟對戰種子。井邊半徑 4 米內攻方連續佔優 15 秒就突破，平手或落後歸零，120 秒超時或攻方失去戰力由守方勝出。[對稱擂台](ai/mirror_map.gd) 保持 64×34 米，忽略路線，唔啟用瞭望警報。

**移動同飛撲**　玩家同 AI 基本跑速 5.4 米／秒，蹲行 2.3，趴行 1.15，持槍按槍重減速。玩家按住 Shift 靜步 3.1。地面移速超過 3 米／秒，冇按住 Shift 或 Ctrl 時撳 X，沿移動方向撲 2.2 米，撞牆受阻。0.35 秒落地，收勢 0.25 秒後保持趴低，冷卻 1.8 秒。企定、靜步或蹲行時按 X 切換匍匐。每粒破片或閃光落地時，4.7 米內每個 AI 獨立抽籤。30% 喺 0.25–0.40 秒後察覺，45% 喺 0.65–0.90 秒後察覺，25% 唔會察覺。只有察覺後先會飛撲或閃避，爆炸時撤銷通知。3,000 次抽樣分別 901、1,341、758 次。

**[高位](field_climb.gd)**　狙擊哨開局蹲喺塔頂約 1.5 秒，之後每 4.2 秒喺西、西北、西南三處換位。廢墟機槍手平時守西牆，有警報按來火方向轉去北窗或南牆，收架、蹲行、再架槍合共約 2.9 秒。教堂旁木塔高 3.8 米，南面按住 Space 上落，放手去較近一端。東面廢墟高 1.6 米，南面輕按 Space 攀上或跳落。攀爬收槍，受傷中斷跌返地面。高位離靶瞄向地面。玩家同 AI 可投上平台，破片彈喺平台原地彈兩下，爆風同壓制計三維距離。翻欄同攀爬只檢查第 1 層靜態障礙，活人、傷兵同屍體唔阻落腳。平台矮牆可架槍，雙向射線受實體遮擋。兩處各有單一入口，地面導航到梯腳，玩家同 AI 共用攀爬，平台內直行。

**重傷救援**　靠低掩體時 HUD 亮起「掩體」。重傷自動呼救，顯示爬行、火線暴露、隊友趕到或急救進度。玩家用 WASD 爬，停低先派人。兩圖 AI 傷兵會揀實際路程 8 米內、擋到最近來火嘅掩體，以每秒 1.15 米爬去會合，唔會爬梯。已安全、搵唔到掩體或卡住就原地等。會合點仍暴露喺最近 3 秒嘅火線會暫緩派人。傷兵提示按實際遮擋判斷，過咗 3 秒仍然識別實牆。玩家射傷 AI 亦會記低來火方向。隊友距離會合點不足 1.2 米就蹲低警戒還火，傷兵到齊轉為施救 1.5 秒，原有一包群救規則不變。

**戰鬥**　玩家同 AI 望得過沙包同矮欄。實牆、大樹、煙幕、訓練場 12 米外高草照遮人，狙擊望遠可辨草叢。子彈同救援仍受矮欄遮擋，爆炸會分開檢查頭同身，頭身射線都被擋時 AI 唔開火。低掩體探頭後持續外露，換彈、壓制達 0.65 或明令蹲低隱蔽先縮低。攻方頭三個位同機槍手各一粒煙霧彈，射程 18 米。落地 1 秒後遮蔽半徑 4.5 米，維持 11 秒，最後 2 秒淡出。遮斷雙方視線，盲射命中率乘 0.25。視野外同煙幕後方用深炭灰陰影，最多顯示 8 個煙幕投影。玩家用 `Q` 循環急救包、手榴彈、閃光彈同煙霧彈，訓練同村戰攻守兩邊均帶 3／2／2／2。

未架牆機槍手嘅個人目擊會標記 `contacts[].blocked`。趴射高度睇唔通頭身兩條射線，AI 會另揀目標或者轉位。修正西路機槍手隔牆空等後，原有村戰檢查連跑 5 次全過。

**[大腦介面](ai/brain_base.gd)**　每 0.2 秒呼叫 `func decide(state: Dictionary) -> Dictionary`。唯讀快照加 `attack_axis`、`lookout_pos`、`ruin_pos`、`patrol_points`、`alarm`、`alarm_pos`、`alarm_age`、`smokes`。敵人目擊紀錄有 `suppression`。每兵有獨立 `live_grenades`、`casualty_age`（倒地或死亡起計，救起重設為 INF）、`aid_pos`（救援會合點，暫緩派人時為 `null`）、`flashes`、`flash_cd`、`is_lookout`、`smokes`、`smoke_cd`、`reloading`、個人 `attack_axis`、`facing`、`contacts`、`heard_from`、`heard_age`。可回傳 `watch_target` 同一個投擲位置（`flash_target`、`throw_target` 或 `smoke_target`），詳見[自動對戰](README.md#自動對戰)。

**[統一 AI](ai/brain.gd)**　守軍照常巡邏，警報後分區駐守。優先瞄準據點附近目標，搵安全掩體，受壓時爬離火線，按距離派人救援，尾段保留機槍掩護。兩隊各兵只向親眼見到嘅敵人開火或投破片彈。前方 150°，3.8 米內可察覺身後，近彈後兩秒放寬到 6 米。開警報後仍保留個人目擊。單兵連續望住同一敵人 1 秒，或向佢開火先共享位置同更新 `last_seen`。斷視線、倒地或死就中斷。村戰守軍受壓、中槍、倒地或陣亡即拉警報，背後無聲擊殺例外。已知來火就報來源，否則報傷亡位置，唔會跳過共享目標嘅視線規則。

**聽聲同反應**　22 米內聽到槍聲、未見敵先蹲低望約 1 秒，最多派最近一名機動兵探查。連射唔會無限重置。新目標偏離面向超過 60° 要等 0.45–0.80 秒。塔上外露守兵辨敵 60 米，守軍按崗位向外望。哨兵見敵或拉警報轉向目標，警報滿 8 秒冇接觸就恢復巡步。受壓、突破中或攻方餘下不足 28 秒時唔會停步聽聲。

**分隊**　按每兵進攻方向分左右翼，外側 9–12 米，內側 5–6 米，村戰機槍同狙擊喺約 18.5 米支援。攻兵壓制達 0.35、1.2 秒內有近彈或 10 米內隊友喺過去 3 秒倒下，優先搵安全掩體，空地趴低。前排接近據點時，冇射線嘅支援兵會換位。西路支援組分守 (-18.5, 2.5) 同 (-18.5, 7.5)，避開樹幹。接敵後輪流掩護同蹲行，附近有傷兵時最多掩護 8 秒，最後 28 秒例外。煙幕遮住進攻路線、守兵受壓或暈眩就趁機突破。最後 28 秒，攻兵受壓低於 0.65 仍可推進，空匣機槍手唔會繼續趴守。對稱圖守軍到指定掩體先駐守，攻方支援兵喺距中心約 11 米嘅屋角掩護兩翼。

**AI 交火**　兩圖每名普通敵兵首次向玩家開火起計 1.5 秒，距離超過 22 米嘅射擊只會擦身壓制。斷視線唔會重設，狙擊手同塔上射手豁免。兩圖 AI 命中率乘 0.50。對方靠掩體或只露頭再乘 0.45（一次），跑速超過 3.5 米／秒再乘 0.72。AI 互射無甲軀幹普通命中有 55% 重傷，玩家受擊 50%，玩家打 AI 維持 30%。栓動、狙擊同霰彈每槍後觀察約 0.9–1.5 秒，半自動每輪 2–3 槍，衝鋒槍同機槍每輪約 0.45／0.8 秒，停約 0.8–1.3 秒。停火期間繼續探頭。

**投擲**　閃光由落點上方 0.55 米、破片由爆心向頭同身檢查，任何一條射線暢通就會生效。實牆完全遮擋就安全。攻方頭三位 AI 各一粒閃光彈，最遠 13.5 米，落地 0.5 秒後爆，4.1 米內 AI 暈 2.5 秒，玩家暈 1.5 秒。玩家喺 2.5–4.1 米趴低或飛撲只暈 0.75 秒。破片彈 1.2 秒引爆，距離 1.8–3.5 米趴低或飛撲改為暈 0.8 秒兼滿壓制。兩種彈落地都有微閃同金屬聲。AI 閃光彈同破片彈各自冷卻 6 秒，近戰優先閃光，亦可投向不足 2.5 秒嘅目擊位置。AI 喺友軍 4.1 米內禁投閃光彈，倒地友軍按 2.5 米計。同隊破片彈投擲指令相隔至少 2.2 秒，禁投距離 4 米，垂直相隔超過 3.5 米除外。

**村戰自戰（Alpha 0.2）**　同一套 AI，兩隊各有獨立記憶。每組 6 場，種子 1939–1944，西、北、南、夾擊、西、西。CSV 見 `.godot/step2-village-6v5.csv` 同 `.godot/step2-village-8v5.csv`，欄名尾碼 a 為攻方、b 為守方。

| 攻守 | 中位時長 | 平均首槍 | 突破 | 警報 | 飛撲 | 卡路 | 破片 | 閃光 | 救援 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 6v5 | 30.86 秒 | 4.49 秒 | 2/6 | 6/6 | 14 | 1 | 15 | 5 | 6 |
| 8v5 | 51.58 秒 | 4.33 秒 | 4/6 | 6/6 | 21 | 4 | 28 | 11 | 12 |

12 場雙方都有開火，冇超時。6v5 低過 45–75 秒目標，8v5 達標。5 次卡路全屬攻方（收到移動指令後 2 秒未行出 0.35 米）。每組得 6 場，西路佔一半，未足以判斷整體勝率。

## 唔好當成 Bug 改走
- 玩家可以向腳邊同隊友旁投擲。只喺用完或冷卻時預覽線轉紅。自己同隊友照受爆風、閃光影響。AI 保留 `safe_throw()`。
- 急救包一包同時救起範圍內所有無牆阻隔傷兵（包括敵軍，救敵軍會反擊且無獎）。
- 擊殺 EXP 只喺玩家造成死亡時派一次；重傷零分，失救可結算，獲救清除歸屬。
- 空匣按 R 手動換彈，唔自動換彈；開發版 `1–7` 係槍，試玩版落場鎖槍。`E` 收放副手、`V` 近戰唔佔格、背後無聲擊殺。
- HUD 精簡、唔顯示未接通嘅假數據；瞄準線低透明度深灰、開火收起、唔用顏色預告爆頭。

## 重跑全部檢查（PowerShell，於 `project.godot` 目錄）
```powershell
$godot = 'D:\App\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --import
if ($LASTEXITCODE -ne 0) { throw "import failed" }
foreach ($t in 'range_check','field_check','pose_check','observation_check','view_check','cone_check','vault_check','movement_check','no_hp_check','trial_check','weapon_check','ttfh_check','aim_probe','accuracy_probe','figure_probe','crawl_probe','navigation_check','battle_check','brain_check','village_check','throw_check','tactics_check','garrison_check','verticality_check') {
    & $godot --headless --path . --fixed-fps 60 --script "res://tests/$t.gd" --quit-after 6000
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
& $godot --headless --path . --max-fps 120 --script res://tests/feedback_check.gd --quit-after 3000
if ($LASTEXITCODE -ne 0) { throw "feedback_check failed" }
& $godot --headless --path . --fixed-fps 60 --script res://tests/village_check.gd --quit-after 6000 '--' --attack=6 --defend=5 --approach=split --attack_commander=6 --defend_commander=4
if ($LASTEXITCODE -ne 0) { throw "split formation failed" }
foreach ($attack in 6,8) {
    & $godot --headless --path . --fixed-fps 60 --script res://tests/ai_arena.gd '--' --map=village --approach=random "--attack=$attack" --defend=5 --matches=6 --seed=1939 "--csv=res://.godot/step2-village-${attack}v5.csv"
    if ($LASTEXITCODE -ne 0) { throw "arena failed" }
}
$gpu = '--path','.','--windowed','--resolution','1366x768','--position','10000,10000','--rendering-driver','d3d12','--audio-driver','Dummy','--fixed-fps','60'
& $godot --headless --path . --script res://tests/campaign_nav_check.gd; if ($LASTEXITCODE) { throw "campaign nav" }
& $godot @gpu --script res://tests/campaign_capture.gd --quit-after 3000; if ($LASTEXITCODE) { throw "capture" }
foreach ($map in "poland_1939","norway_1940","stalingrad_1942") { & $godot @gpu --script res://tests/campaign_capture.gd --quit-after 4000 '--' --walk --one $map; if ($LASTEXITCODE) { throw "patrol $map" } }
& $godot @gpu --disable-vsync --script res://tests/campaign_skirmish_check.gd '--' --capture; if ($LASTEXITCODE) { throw "skirmish" }
$render = $gpu[0..10]; & $godot @render --disable-vsync --script res://tests/campaign_perf.gd; if ($LASTEXITCODE) { throw "performance" }
foreach ($t in 'verticality_check','village_check','weapon_check','garrison_check','pose_check','battle_check','movement_check','throw_check','cone_check','view_check','observation_check','vault_check','tactics_check','field_check','brain_check','range_check','no_hp_check','trial_check','ttfh_check','navigation_check') {
    & $godot @gpu --script "res://tests/$t.gd" --quit-after 6000
    if ($LASTEXITCODE -ne 0) { throw "$t failed" }
}
foreach ($t in "map","facility","road","walk","preview","quay","hub","emplacement","zone","skirmish") { & $godot --headless --path . --fixed-fps 60 --script "res://tests/campaign_${t}_check.gd" --quit-after 60000; if ($LASTEXITCODE) { throw "campaign $t" } }
foreach ($mode in 'headless','gpu') {
    $options = if ($mode -eq 'gpu') { $gpu } else { '--headless','--path','.','--fixed-fps','60' }
    foreach ($t in 'hub','quay','skirmish') { & $godot @options --script "res://tests/campaign_${t}_check.gd" '--' --demo; if ($LASTEXITCODE) { throw "$mode $t demo" } }
    & $godot @options --script res://tests/demo_check.gd --quit-after 6000 '--' --demo
    if ($LASTEXITCODE -ne 0) { throw "$mode demo failed" }
}
$audio = $gpu[0..10] # Real-time mixer without --fixed-fps
& $godot @audio --max-fps 120 --script res://tests/feedback_check.gd --quit-after 3000
if ($LASTEXITCODE -ne 0) { throw "D3D12 feedback_check failed" }
& $godot @gpu --quit-after 100
if ($LASTEXITCODE -ne 0) { throw "training startup failed" }
& $godot @gpu res://village.tscn --quit-after 100
if ($LASTEXITCODE -ne 0) { throw "village startup failed" }
& $godot @gpu --quit-after 100 '--' --demo
if ($LASTEXITCODE -ne 0) { throw "demo startup failed" }
New-Item -ItemType Directory -Force .godot/release | Out-Null
foreach ($platform in 'Windows Desktop','macOS') {
    & $godot --headless --path . --export-release $platform
    if ($LASTEXITCODE -ne 0) { throw "$platform export failed" }
}
```

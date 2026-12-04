# ATA 32 Landing Gear — 実装ノート

GAP ID の接頭辞：`GEAR`。2026-10-23 作成。コードは `overhaul` ブランチ（041c9ffa）時点。

## 1. 概要

- 対象：脚の上げ下げ（通常・代替）、空地判定（PSEU と air/ground relay）、車輪とブレーキ（normal / alternate / accumulator、antiskid、torque limiter、パーキングブレーキ）、autobrake、前輪・胴体脚ステアリング、BTMS（ブレーキ温度）、TPIS（タイヤ空気圧）、脚位置表示・GEAR synoptic・EICAS メッセージ、脚に関わる configuration warning の入力。ブレーキ源の油圧の値（系統圧、accumulator 計）は ATA 29 ノート（HYD-09・HYD-10・HYD-12）と重なる。ここでは制御則と X-Plane への出し方を扱う。
- 資料（PDF ページ）：
  - ATA29_32 32-00（p.147–290。本文 p.150–156・166–170・190・222–228・230–288、図 p.225・279・281）、32-09（p.291–342。本文 p.292–340、図 p.297・299・301・303・321・323・335・337・341）、32-40（p.343–380。p.344–376、図 p.371・377）、32-41（p.381–442。p.382–436、図 p.393・421・427・439・441）、32-42 brake control（p.443–496。p.444–494、図 p.459・481）、32-42 autobrake（p.497–564。p.498–562、図 p.499・503・517–531・561・563）、32-50（p.565–634。p.566–632、図 p.583・623・633）、32-61（p.635–674。p.636–672、図 p.663・673）。
  - FCOM 14.10–14.30（p.1499–1522。p.1505・1508・1509・1522 は画像で確認）。関連：15.20.11–12（p.1557–1558）、15.30.1（p.1603）、NP.21.18–19・22・35–36・43・53–54・56（p.112–113・116・129–130・137・147–148・150）、PI.12.8（p.282、ブレーキ冷却表）、PI.18.8（p.320）、10.10.82（p.1044）、Bulletin TB1-27（p.67–68）。FCTM p.78（2.6）・p.93（3.5）。
- 型式差：FCOM の 109・405 は P&W、570 は GE（FCOM p.5 (0.1.1)）。脚の論理に型式差は無く、違うのは表示と配置だけ。autobrake セレクタは 109/405 が aisle stand、570 が機長パネル（FCOM p.1502 (14.10.4)）。GEAR synoptic は 109 がタイヤ圧つき、405 は TILT/ANTISKID/LIMITER の disabled message つき、570 はどちらも無い（FCOM p.1507–1510 (14.10.9–12)）。>TIRE PRESSURE は 109 だけ（FCOM p.1522 (14.30.2)）。今の 3D（autobrake ノブは pedestal）と synoptic（タイヤ圧あり）は 109 に合う。RR は `資料に記載なし`。
- 資料の食い違いと採用：
  - ground mode の式：図（ATA29_32 p.323）は「傾き・ダウンロック」と「油圧低＋前脚圧縮」だけ。本文（p.322）は wing gear 非傾斜に「系統 4 圧 HI」、body gear に「系統 1 圧 HI」を足す。両方を満たす式（§4.1）を採る（`推定`）。
  - PSEU primary の電源は 28V DC battery bus（p.297・335 図）と APU battery bus（p.583 図）。GND SAFETY RLY は 28V DC bus 1（p.297 図）と bus 3（p.335 図）。どちらも `要確認`。
  - autobrake と系統 4 喪失：FCOM は「normal brake 圧を失うと disarm」（p.1516 (14.20.6)）。E&M は「arm 後の系統 4 喪失ではセレクタは trip しない（disabled、AUTOBRAKES advisory）」（p.518・530 (32-42)）、適用中は「control pressure low かつ減速不足」で disarm（p.523 図）。§4.8 で両立させた。
  - 胴体脚ステアリングの IRU 速度：disarm 40 kt（本文 p.622）と、arm < 40 kt・disarm > 50 kt（図 p.623、p.630）。図のヒステリシスを採る。
  - TIRE PRESSURE：E&M 本文は caution とも advisory とも書く（p.376）。FCOM（p.1522）と E&M 図（p.377）の advisory を採る。表示範囲は FCOM 0–400 psi（p.1516）、E&M 0–300 psi（p.374）。

## 2. 構成

### 2.1 脚とドア
- 前脚 1（2 輪、操向、ブレーキ無し）、胴体脚 2（4 輪トラック、操向）、翼脚 2（4 輪トラック、非操向）。主脚トラックは空中で油圧で傾き、格納には傾きとセンタリングが要る（FCOM p.1511 (14.20.1)）。
- 作動油圧：前脚・胴体脚は系統 1、翼脚は系統 4（FCOM p.1511）。選択弁は翼脚用（系統 4）と胴体・前脚用（系統 1）の 2 個で、レバーからケーブルで動く（ATA29_32 p.224–228 (32-00)）。
- トラック傾き：胴体は系統 1 を 2000 psi に減圧したアクチュエータ（+15°〜−25°）、着地で 2500 psi を超えた分を逃がす（p.156）。翼脚は系統 4（+51.7°〜−24°）で、油圧を失っても傾きを保つ機械式ロックがある（p.166–170）。
- ドア：油圧の wheel well door は移行中だけ開く。strut door はリンクで脚と連動（p.190）。前脚は油圧 2・機械 2、胴体は油圧 1・機械 2、翼脚は油圧 1・機械 1（FCOM p.1512 (14.20.2)）。

### 2.2 レバーモジュール（center panel）
- レバー UP / OFF / DN。プレートは 270K-.82M（上げ下げ）、320K-.82M（下げたまま）（FCOM p.1499 (14.10.1)）。コードの Vlo 270・Vle 320 と一致（`B747.60.xt.fltInst02.lua:2923-2932`）。
- LOCK OVRD スイッチ（押している間ロックを外す）。ロックソレノイド M926 は 28V DC bus 2（F24）。PSEU の LG LVR UNLK が R391 を付勢し、ソレノイドに通電してロック解除（ATA29_32 p.225 図）。無電源ではロック側と `推定`（同図）。
- レバーの DN / not DN マイクロスイッチ 2 個 → PSEU（GEAR DISAGREE）、BSCU（脚上げ時の antiskid 抑止、hydroplane 有効化）（p.452 (32-42)、p.663 図）。
- ALTN GEAR EXTEND スイッチ：NOSE/BODY（S1867）と WING（FCOM p.1499–1500）。

### 2.3 PSEU と air/ground relay（32-09）
- PSEU（E1-3）に primary と alternate の 2 つの landing gear subsystem。電源は別々（primary：battery bus F22、alternate：28V DC bus 2 F23）で、片方を失ってももう片方は動く（ATA29_32 p.316、p.297・301・335 図）。
- センサー（各位置に pri/alt 1 個ずつ）：主脚 up/down lock、前脚 up と lock link、ドア、主脚トラック傾き（左右の翼・胴体）、前脚 strut 圧縮。スイッチ入力：レバー 2、胴体脚ステアリングアクチュエータのロックスイッチ 8、HYDIM 1・4 の低圧（p.319、p.321 図）。
- 出力：discrete（ALL GR DN、NG NOT DN/LKD、LG LVR UNLK、AIR MODE、GND MODE、NG COMPRESSED、AUTO SPLR ENABLE）と EIU へのデータバス 2 本（p.320、p.321 図）。
- master relay：primary は AIR 側 R952・R910、GND 側 R778・R7073。alternate は AIR 側 R1128、GND 側 R988。system relay は P414・P415（p.297・301・335 図）。

### 2.4 ブレーキ・BSCU・BTMS・TPIS
- 主脚 16 輪にカーボンブレーキ、前輪は無し（FCOM p.1513 (14.20.3)）。
- 油圧源：normal＝系統 4、alternate＝系統 1、次に 2、最後に accumulator。圧力作動弁で自動選択（ATA29_32 p.388–390 (32-41)、FCOM p.1514 (14.20.4)、p.1519 図）。
- ペダル → ケーブル → 各翼脚 wheel well の metering valve module（normal 弁と alternate 弁）→ normal antiskid module（1 輪ずつ）または alternate antiskid module（同じ車軸の 2 輪ずつ）→ shuttle valve → ブレーキ（p.384・398–400・448、p.441 図）。
- brake accumulator：200 in³、窒素 750 psi、系統 4 で充圧。トランスミッタ（28V AC）→ 機長パネルの BRAKE ACCUMULATOR 計（p.408–410）。
- パーキングブレーキ弁：モーター駆動、28V DC battery bus（PARK BRAKE L18）、レバースイッチ S313（p.416–421、p.421 図）。
- BSCU（E9）：wheel card 8 枚、autobrake card、torque limiter card 4 枚、BITE card 2 枚。antiskid の電源は 28V DC bus 1（wheel 1/3・14/16）、bus 2（2/4・13/15）、bus 3（5/7・10/12）、bus 4（6/8・9/11）、BITE は bus 4 と bus 2（p.456–459、p.459 図）。
- autobrake：セレクタモジュール（スプリング＋磁気ラッチ）、BSCU の autobrake card、autobrake pressure control module（右翼脚 wheel well。ソレノイド遮断弁と制御弁を直列、各 1000±100 psi の圧力スイッチ）、左右の autobrake shuttle valve（metering 側に 750±50 psi スイッチ）、ペダル位置スイッチ（全行程 17° のうち 12° で作動）（p.500–516）。
- BTMS：熱電対 16、補償器 4、BTMU（E6、28V DC bus 2）→ EIU（p.422–428、p.427 図）。
- TPIS（109）：トランスデューサ 18、WIU、TPMU（E1-2、28V DC bus 4、地上は ground handling bus）。WIU 出力 50–100 kHz が 0–300 psi、精度 ±4 psi（100–200 psi）（p.358–374）。

### 2.5 ステアリング
- 前輪：系統 1 の「脚 DOWN 圧」で動く（ATA29_32 p.566 (32-50)）。tiller（各席、±70°、tiller 150° 回転で最大）と rudder pedal（±7°）。tiller がペダルに優先（FCOM p.1500 (14.10.2)、p.1513 (14.20.3)、ATA29_32 p.570–572）。ペダル操向は前脚が圧縮されると 2 個の電動アクチュエータでつながる（PSEU → R853 primary／R854 alternate squat relay、アクチュエータ電源 28V DC bus 2 G25 / bus 3 G26）（p.578–582、p.583 図）。
- 胴体脚：ECU（115V AC bus 2）、arming は BSCU の条件で R7500・R7501（28V DC bus 1）、前輪 20° スイッチ S808、左右の油圧制御モジュール（ソレノイド弁、1000 psi 圧力スイッチ、サーボ弁）、各脚 2 本のアクチュエータ（引き込み位置でロック、ロックスイッチ pri/alt）（p.602–620、p.623 図）。

## 3. 操作と表示

### 3.1 操作（FCOM p.1499–1503 (14.10.1–5)）
- 脚レバー：UP＝上げ、OFF＝脚の油圧を抜く、DN＝下げ。地上では OFF → UP をロックで阻止（FCOM p.1512）。
- ALTN GEAR EXTEND NOSE/BODY・WING：押すとそれぞれ代替系で下げる。
- tiller：±70°、ペダル操向に優先。位置指示あり。rudder pedal：全踏みで前輪 ±7°、胴体脚ステアリングは動かさない。上部を踏むとブレーキ。
- AUTOBRAKES：RTO / OFF / DISARM / 1 / 2 / 3 / 4 / MAX AUTO。OFF＝停止とリセット。DISARM＝autobrake を外し圧を抜く。1–MAX AUTO＝着地で減速率に応じて作動。RTO＝85 kt 超でスラストレバーをアイドルにすると最大圧（FCOM p.1502–1503）。
- パーキングブレーキレバー：両ペダルを踏んで引くと設定、両ペダルを踏むと解除（FCOM p.1503、p.1516 (14.20.6)）。
- 機長パネル：BRAKE SOURCE 灯（琥珀、系統 4・1・2 すべて低圧）、BRAKE ACCUMULATOR PRESSURE 計（0–4 ×1000 psi）（FCOM p.1503–1504）。
- 手順での使い方：Preflight で レバー DN・ALTN スイッチ off（FCOM p.112 (NP.21.18)）、AUTOBRAKES RTO（p.113・116）。離陸は正の上昇率で UP、格納後 OFF（p.129–130 (NP.21.35–36)）。降下で autobrake を設定（p.137 (NP.21.43)）、着地後 autobrake の作動確認（p.148 (NP.21.54)）、駐機前に OFF とパーキングブレーキ・PARK BRAKE SET の確認（p.150 (NP.21.56)）。

### 3.2 EICAS の脚位置表示（FCOM p.1505–1506 (14.10.7–8)、ATA29_32 p.658–660 (32-61)）
- 通常：DOWN（緑）＝全脚ダウンロック。斜線（白）＝移行中。UP（白）＝全脚アップロック、10 秒で消える。空箱（白）＝全位置指示が故障。
- 展開形（脚ごとに DN 緑 / 斜線 / UP 白）：GEAR DISAGREE が出たとき、または ALTN スイッチが押されているとき（p.660）。故障形は琥珀の X。
- 各脚の up/down は pri か alt のどちらかが up/down なら成立（p.658）。

### 3.3 GEAR synoptic（FCOM p.1507–1510、ATA29_32 p.668–670）
- ブレーキ温度：車輪記号の中に 0–9。白が通常、琥珀が高温（level 5 以上）。
- ドア状態：CLOSED（白）／斜線の箱（開または移行中）／空箱（指示故障）。
- タイヤ圧（109）：車輪の横に psi。白が通常、琥珀が異常（高すぎ・低すぎ）。
- 405 だけ：TILT（琥珀）、ANTISKID・LIMITER（白または琥珀）の disabled message。表示が 1 面だけのときは compacted のブレーキ温度。

### 3.4 EICAS メッセージ
| メッセージ | レベル | 条件 | 典拠 |
|---|---|---|---|
| >CONFIG GEAR | Warning（siren） | 空中で、どれかの脚がダウンロックでなく、かつ（いずれかのスラストレバーが閉で RA < 800 ft、または flaps 25 以上）。前者はレバーを進めるか脚が下がるまで、後者はフラップが着陸の範囲にある間、脚が下がるか GND PROX GEAR OVRD を押すまで残る（2026-11-13 から：§15） | FCOM p.1557–1558 (15.20.11–12)、p.1603、ATA31 p.212 |
| >CONFIG GEAR CTR | Warning（siren） | 地上、V1 未満、FUEL CONTROL 3 個以上 RUN、エンジン 2 か 3 が離陸推力域で、胴体脚がセンターでない | FCOM p.1557、p.1603 |
| >CONFIG PARK BRK | Warning（siren） | 同じ条件でパーキングブレーキ設定 | FCOM p.1557、p.1603 |
| GEAR DISAGREE | Caution（beeper） | 脚位置がレバーと合わない（通常の移行時間後）。内部は同じ脚について pri と alt の両方が disagree で 30 s（status は 60 s） | FCOM p.1522、ATA29_32 p.662・673 |
| GEAR TILT | Caution（beeper） | 主脚トラックが傾ききっていない。内部は pri・alt の両方が「どれかの脚が非傾斜」かつ両方が air mode で 15 s（status 60 s）。系統 1 か 4 が無圧なら抑止 | FCOM p.1522、ATA29_32 p.336・337 図・341 |
| >BRAKE SOURCE | Caution（beeper） | 系統 1・2・4 のブレーキ圧がすべて低（2 個の圧力スイッチを直列） | FCOM p.1521、ATA29_32 p.392 |
| GEAR DOOR | Advisory | 移行時間後もドアが閉じない。内部は pri・alt 両方で 30 s（status 60 s）。代替下げ選択中は抑止 | FCOM p.1522、ATA29_32 p.664・673 |
| AIR/GND SYSTEM | Advisory | 空地判定が air 側で故障 | FCOM p.1521 |
| ANTISKID | Advisory | 使用中の antiskid 系（normal か alternate）の故障。ANTISKID OFF で抑止 | FCOM p.1521、ATA29_32 p.480・561 |
| ANTISKID OFF | Advisory | 全輪の antiskid 電源断、またはレバー解除なのにパーキング弁が開ききらない、または BSCU 電源断 | FCOM p.1521、ATA29_32 p.480・561 |
| AUTOBRAKES | Advisory | disarm または不作動、セレクタ OFF なのに armed（遮断弁下流が高圧）、85 kt 超で RTO を始めたのに作動しない（E&M：故障あり、または手動で override） | FCOM p.1521、ATA29_32 p.511・530 |
| >BODY GEAR STRG | Advisory | 指令していないのにアクチュエータ unlock、または加圧 | FCOM p.1521、ATA29_32 p.626・633 |
| BRAKE LIMITER | Advisory | 1 トラックで 2 輪以上の torque limiter 故障、レバー解除でパーキング弁が開ききらない、BSCU 電源断 | FCOM p.1521、ATA29_32 p.550・561 |
| BRAKE TEMP | Advisory | いずれかのブレーキが 5 以上。4 まで冷えると消える | FCOM p.1521、p.320 (PI.18.8) |
| >TIRE PRESSURE（109） | Advisory | タイヤ圧が範囲外（§4.11） | FCOM p.1522、ATA29_32 p.376 |
| AUTOBRAKES 1/2/3/4、MAX、RTO | Memo | そのレベルが選ばれている（E&M：セレクタがラッチ＝armed） | FCOM p.1522、ATA29_32 p.530・563 |
| PARK BRAKE SET | Memo | レバー SET かつパーキング弁閉 | FCOM p.1522、ATA29_32 p.420 |

- Status だけのもの（E&M）：GEAR MONITOR、A/G DISAGREE・NOSE A/G DISAGREE（pri/alt 不一致 10 s）、BRAKE TEMP SYS、PARK BRK VALVE、BODY GR STRG SYS、PEDAL STEERING、TIRE PRESS SYS（ATA29_32 p.338・341・376・439・630・633・666・673）。

## 4. 内部ロジック

### 4.1 空地判定（PSEU、ATA29_32 p.304–338 (32-09)）
- センサーの向き：トラックが傾く（strut が伸びる）とターゲットが近づく＝傾き。前脚圧縮センサーは strut が伸びると近づき、8 in を超えて縮むと離れる（p.306–310・574）。胴体脚はダウンロックしていないと「非傾斜」と見なさない（p.334）。
- 各 subsystem（pri・alt が独立に）の式（p.322 本文、p.323 図）：
  - `AIR = (LWG傾 ∧ LBG傾) ∨ (RWG傾 ∧ RBG傾)`
  - `GND = [(LWG非傾 ∧ H4hi) ∨ (LBG_DN ∧ LBG非傾 ∧ H1hi)] ∧ [(RWG非傾 ∧ H4hi) ∨ (RBG_DN ∧ RBG非傾 ∧ H1hi)] ∨ [(H1low ∨ H4low) ∧ NG圧縮]`
  - 油圧・ダウンロックの条件を除けば `GND = ¬AIR`。つまり air になるのは片側の翼脚と胴体脚がそろって傾いたとき、ground は左右それぞれで翼脚か胴体脚の少なくとも 1 本に荷重がかかって傾きが戻ったとき。片側の主脚だけ接地した状態は air のまま。
  - 油圧が低いとトラックが傾けられないので、前脚圧縮で ground を補う（`推定`、式から）。
- relay：AIR 出力が AIR 側 master relay、GND 出力が GND 側 master relay を付勢し、各 system relay は「air で付勢」か「ground で付勢」に分かれる（p.296–303）。
- 前脚圧縮（NG COMPRESSED）は主脚の空地とは別の出力。rudder pedal steering の接続、takeoff warning、stall warning に使う（p.310・312・320、FCOM p.1511）。
- タイマー：BSCU の胴体脚ステアリング入力は air → ground に 10 s 遅れ（p.623 図）。GEAR TILT 15 s、A/G DISAGREE 10 s（p.336–338）。power-up test は ground（前脚圧縮かつ全主脚非傾斜）でだけ（p.325）。
- 使う系統（relay 表は「TYPICAL」、全部ではない）（p.299・303 図）：

| 利用系統 | relay（系・付勢する状態） |
|---|---|
| 電源：GCU 1–4、APU GEN 1/2、BCU 1/2、GND HANDLING 1 | R121・R183・R226・R227（ALT・GND）、R228（PRI・AIR）、R229・R230（ALT・AIR）、R7321（PRI・AIR）・R983（PRI・GND）、R284（ALT・AIR） |
| エンジン：flight/ground idle、EEC control、逆推力 | R228・R628（PRI・AIR）、R768・R769（PRI・GND）、R637・R733（ALT・AIR）、R770・R777・R226（ALT・GND）、R7363・R7364（PRI・GND：TR 1・4）、R7365・R7366（ALT・GND：TR 2・3） |
| autobrake | R628（PRI・AIR）、R230（ALT・AIR）。BSCU は pri/alt の空地を直接も受ける（§4.8・4.9） |
| 油圧 HYDIM | R768・R769（PRI・GND）、R770・R183（ALT・GND） |
| 燃料：FQIS 1/2、FUEL SYS MGMT、FSMC | R768・R769（PRI・GND）、R628（PRI・AIR）、R637（ALT・AIR） |
| 空調・与圧：PTC A/B、CPCS A/B、ASCTU、zone temp、ECS、E/E cooling | R7330・R7331（PRI・GND）、R7334・R7335・R7333（ALT・GND） |
| AFDS、air data computer、FCU/SRM/YDM、pitot-static | R7332・R330・R627（PRI・GND）、R7335・R770・R777・R7334（ALT・GND） |
| 防氷：wing anti-ice、ice detection、window heat、CAPT/F/O heater | R227・R226（ALT・GND）、R985（ALT・AIR） |
| FMC L/R、radio nav、ATC、IRU on DC | R121・R183（ALT・GND）、R628（PRI・AIR）・R768・R769（PRI・GND）、R777（ALT・GND）、R733（ALT・AIR） |
| 灯火 runway/taxi、ドア（flight lock、upper deck、nose cargo）、APU（inlet door、remote、fire warn）、DFDAC、voice recorder、tire pressure、その他客室 | R7333、R627・R983・R226、R263（PRI・AIR）、R330、R121、R284、R262・R229・R230・R637・R7321 |

- PSEU の他の discrete：ALL GR DN → MAWEA（CONFIG GEAR）、NG NOT DN/LKD → ILS アンテナ切替、LG LVR UNLK → レバーロック、AUTO SPLR ENABLE（傾き・胴体脚 DN・HYDIM 1/4 圧）→ 自動スピードブレーキの地上動作、胴体脚ステアリングのロックスイッチ → MAWEA（CONFIG GEAR CTR）（p.320）。

### 4.2 レバーロック（FCOM p.1512、ATA29_32 p.224–225）
- `unlock = 全主脚 4 本が傾き ∧ 胴体脚ステアリングのアクチュエータ 8 本がロック`（pri か alt のどちらかで成立、ダイオード OR）。地上（非傾斜）ではロックし、OFF → UP を阻止。DN → OFF は可。LOCK OVRD でいつでも外せる。

### 4.3 上げ下げの順序
- UP：ドアが開き、自動ブレーキ（de-spin）、脚が上がりアップロック、ドアが閉じる。前脚は機械的に上でロック。EICAS は斜線 → UP 10 s → 消灯（FCOM p.1512 (14.20.2)、ATA29_32 p.222）。
- de-spin：レバー UP で系統 4 が de-spin アクチュエータを押し、系統 1 の減圧した圧をブレーキへ送る（ATA29_32 p.390・400）。レバーが DN を離れてから 12.5 s は alternate antiskid の解放を抑止（p.452・476）。
- DN（主脚、p.242–248）：ドアが約 2 s で開く → アップロックを外す → 脚が下がる（ドアは開いたまま保持）→ ダウンロック → ドアが約 5 s で閉じる → 脚アクチュエータの圧を切る。その後トラックが飛行姿勢（傾き）に戻る（FCOM p.1513）。前脚はドア約 2 s で開閉（p.256–262）。
- OFF：脚の油圧系を抜く（FCOM p.1512）。ステアリングは「脚 DOWN 圧」で動くので、地上で OFF にするとステアリングも抜ける（`推定`、ATA29_32 p.566 から）。
- 移行時間：GEAR DISAGREE の 30 s が上限の目安。実機の上げ下げ時間は `資料に記載なし`。

### 4.4 代替下げ（FCOM p.1513、ATA29_32 p.268–282）
- NOSE/BODY スイッチ：115V AC bus 4 で前脚・左右胴体脚の回転アクチュエータを回す（リレー制御は 28V DC bus 4）。ドアの safety valve を OFF、ドアのロックを外し、アップロックを外す → 自重と風圧で下がり、ばねでダウンロック。ドアが開ききらなくても脚が押し開ける。3 個のリレーが戻り、PSEU の ALL GEAR DOWN が来ると R1220 で 1 サイクルを最後まで回す（p.270・276–282、p.279 図）。
- WING スイッチ：115V AC bus 1、R7510/R7511 → R126/R127。まずドアを開け、ドアが 45° を超えるまで待ってからアップロックを外す（p.272–274・280、p.281 図）。系統 4 が無圧のときは逆止弁の絞りで、上から下まで約 20 s（p.250）。
- 代替下げの後、ドアは開いたまま（FCOM p.1513）。EICAS は展開形、GEAR DOOR は抑止（p.660・673）。

### 4.5 位置監視（ATA29_32 p.658–666）
- disagree（pri/alt それぞれ）：主脚は lever DN でダウンロックでない、または lever not DN でアップロックでない。前脚は「DN でロックでない、または not DN で上ロックでない」（p.663 図）。同じ脚で pri・alt 両方なら 30 s で GEAR DISAGREE と展開形。
- GEAR DOOR：同じドアで pri・alt 両方が「閉でない」→ 30 s。GEAR MONITOR（status）：pri と alt の位置指示の不一致（展開形は出さない）（p.666）。

### 4.6 ブレーキ源・accumulator・パーキングブレーキ（ATA29_32 p.384–420、FCOM p.1514–1516）
- `src = 系統4 ≥ 1200 psi ? 4 : (系統1 ≥ 1500 psi ? 1 : (系統2 加圧 ? 2 : accumulator))`。系統 1・2 で制動するとき accumulator は切り離す（p.390）。normal（系統 4）は 1 輪ずつ antiskid、alternate（1・2）は同じ車軸の 2 輪ずつ（FCOM p.1514）。autobrake は normal だけ（FCOM p.1511）。
- accumulator はパーキング用で、機体を止める能力は無い（FCOM p.1516）。設定前に 3000 psi を確認（ATA29_32 p.416）。
- BRAKE SOURCE：系統 4 用と alternate 源用の圧力スイッチを直列（p.392）。作動圧は `資料に記載なし`（ATA-29 ノートは 1200/1500 psi を `推定`）。
- パーキング：レバー SET で S313 → モーターで弁を閉じ、圧を閉じ込める。OFF で開く。R732＝弁開、R7514＝弁閉。PARK BRAKE SET は S313 と R7514。レバー OFF で 2 s 以内に開かなければ BRAKE LIMITER と ANTISKID OFF。air mode で弁が閉なら同じ 2 つ（p.420、p.421 図）。熱逃がし 3400 psi で開き 3100 psi で閉じる（p.418）。
- 最初に加圧した系統の作動油が少しブレーキ配管に入り、解除で系統 4 へ戻る。系統 4 を先に加圧すれば移らない（FCOM p.1516）。

### 4.7 antiskid・torque limiter（ATA29_32 p.446–480・540–550）
- 常時電源（スイッチ無し）（p.386）。normal は 1 輪ずつ、alternate は車軸の 2 輪ずつ（どちらかの滑りで 2 輪とも緩める）。
- locked wheel：同じ側の前後輪で、片方がもう片方の 30 % 未満なら遅い方を全解放。どちらかが 25 kt 超で有効（p.478）。
- touchdown / hydroplane：後輪が IRS 対地速度より 50 kt 遅ければ後輪を全解放。着地前は後輪に圧をかけない。左 IRU → 内側後輪、右 IRU → 外側後輪。レバーが両方 not DN なら無効（p.450・478）。
- 低速 dropout：車輪速約 8 kt 未満では解放信号を出さない（p.474）。
- torque limiter：約 30,000 ft-lb で圧を下げる。故障は BRAKE LIMITER（p.548–550）。
- ANTISKID か ANTISKID OFF が出ていると autobrake は使えない（p.480）。

### 4.8 autobrake（ATA29_32 p.498–563、FCOM p.1515–1516）
- 減速率（セレクタモジュール、p.503 図）：

| 位置 | 減速 ft/s²（g） | 最大圧 psi |
|---|---|---|
| 1 / 2 / 3 / 4 | 4.0 (0.124) / 5.0 (0.155) / 6.0 (0.186) / 7.5 (0.233) | 1,300 / 1,500 / 1,750 / 2,050 |
| MAX AUTO | 11.0 (0.342) | 3,000 |
| RTO | 減速計算なし | 3,000 |

  - 遅れ 0.1 s（同図）。乾いた滑走路では MAX AUTO もペダル全踏みより弱い（FCOM p.1515）。減速は機長側で選んだ IRU から（FCOM p.1044 (10.10.82)）。逆推力・スピードブレーキが効く分だけ圧を下げ、一定の減速を保つ（FCOM p.1515）。
- 着陸の arm（p.519 図）：セレクタ 1–MAX ∧（pri と alt が air mode ∨ スラストレバーがアイドル）∧ 機長側 IRS が有効 ∧ 左右の metered 圧が低 ∧ autobrake 故障なし ∧ normal antiskid 故障なし ∧ 系統 4 圧 HI → ラッチコイルでセレクタを保持。条件が欠けるとセレクタは保持されない（p.502）。arm 後の系統 4 喪失ではセレクタは外れない（p.518）。
- 適用（p.520・521 図）：armed ∧ スラストレバーが retard ∧ ground mode（pri か alt）∧ 車輪スピンアップ（前側 8 輪の速い方から 4–7 番目の平均が 60 kt 超を 3 s、その後 30 kt 超を保つ。ラッチ）。弁の電源はスラストレバー 2 と 4 のスイッチ経由。FCOM の表現は「全スラストレバー閉、ground、車輪スピンアップ」。適用後に ground か spin-up を失うと制動は外すが disarm はしない。停止まで、または disarm まで続ける（FCOM p.1515）。
- disarm（p.522–523、FCOM p.1515–1516）：ペダル（metered 圧 750 psi スイッチ、左右どちらか）、着地後にいずれかのスラストレバーを進める、地上で展開したスピードブレーキを DOWN に戻す、DISARM か OFF の選択、autobrake 故障、normal antiskid 故障、機長側 IRS 故障、適用後に control 圧低かつ減速が指令より 1 ft/s² 以上不足（＝normal 圧喪失）。disarm するとセレクタが DISARM に戻り AUTOBRAKES。OFF にすると電源が切れリセット。disarm 時の圧は 0.070 in のオリフィスでゆっくり抜ける（p.512）。
- RTO arm（p.525 図）：セレクタ RTO ∧ 故障なし ∧ pri と alt の両方が ground mode。RTO は地上でだけ選べる（FCOM p.1515）。
- RTO 適用（p.527 図）：スラストレバー retard ∧ ラッチ（前側車輪速の平均（最高 2・最低 2 を除く）が 85 kt 超で IRS 対地速度と一致）∧ 故障なし ∧ ペダルスイッチが踏まれていない → 最大圧（3000 psi）。85 kt 未満で中止すると働かない（FCOM p.1515）。
- RTO の disable（適用後）：ペダル 12° 以上、スラストレバー前進、故障、スピードブレーキ展開→収納。弁の電源だけ切り、セレクタは RTO のまま（p.528–529）。
- RTO の disarm：セレクタ OFF、または pri か alt が air mode → セレクタが OFF へ trip、表示なし（p.502・528）。FCOM の表現は「離陸中の disarm ではセレクタは RTO のまま、離陸後に OFF」（p.1516）。
- 表示（p.530–531 図）：memo＝セレクタ armed（レベルつき）。AUTOBRAKES＝disarm 位置、armed なのに disabled（電源、系統 4、内部故障）、セレクタ OFF なのに遮断弁下流が高圧、RTO 開始で故障、RTO 開始で手動 override。

### 4.9 ステアリング（ATA29_32 p.566–633、FCOM p.1513）
- 前輪：strut が 8 in 以上縮み、センタリングカムが外れたときだけ操向できる（空中はカムで中立）（p.570）。指令 `nose = tiller ≠ 0 ? tiller×70° : pedal×7°`（tiller 優先、FCOM p.1500・1513）。rollout 中の AP もペダル経由で ±7° まで（p.570）。tiller・ペダルを離すとばねで中立に戻る（p.595）。約 54–55° まで 2 本で押し引き、そこから 70° までは 1 本で押す（p.595–596）。shimmy damper 200 psi（p.596）。無圧時は bypass 弁で牽引可能（p.596–598）。tiller は 30 kt を超えて使うことを勧めない（FCTM p.93 (3.5)）。
- 胴体脚：
  - arm（BSCU）：両 A/G 入力が ground を 10 s 以上 ∧ 翼脚 8 輪の 4 番目に速い車輪速 < 15 kt ∧ 左か右の IRU 対地速度 < 40 kt → R7500・R7501 → ECU に電源。前輪が 20° を超えると S808 でソレノイド弁を付勢（p.622、p.623 図）。
  - disarm：車輪速 > 20 kt、IRU 対地速度 > 50 kt（本文は 40 kt）、air mode、前輪 20° 未満（p.622–623）。disarm でソレノイドが外れ、トラックは油圧でセンターへ（FCOM p.1513）。
  - 指令：前輪と逆向き。20° から動き始め、約 70° で最大 13°（p.604）。間は比例（`推定`、p.608「前輪角に比例」から）。
- EICAS：>BODY GEAR STRG、BODY GR STRG SYS（arm A と B の不一致、armed で IRS 対地速度 > 50 kt、20° スイッチ閉で > 50 kt も含む）、PEDAL STEERING（p.626・630・633）。

### 4.10 BTMS（ATA29_32 p.426–436、FCOM p.320・282）
- 表示は 0–9 の整数で温度に比例。level 5 = 482 °C で数字が琥珀になり BRAKE TEMP（p.428）。比例なら 1 level ≈ 96.4 °C（`推定`）。4 まで下がると消える（FCOM p.320 (PI.18.8)）。
- ブレーキ冷却表（FCOM p.282 (PI.12.8)）：ブレーキ 1 個あたりのエネルギー（百万 ft-lb）と、停止 10–15 分後の BTMS 表示の目安。15 以下＝2 まで、16–20＝2、22–27＝3、31＝4、34–45＝5–6（caution zone、ヒューズプラグが溶けうる）、45 以上＝7 以上（fuse plug melt zone）。地上冷却時間は 16＝10 分、20＝28 分、22＝35 分、24＝42 分、27＝52 分、31＝62 分。タキシー 1 mile ごとに 1.0 を足す。
- ヒューズプラグはブレーキ熱でタイヤを抜く（ATA29_32 p.348、FCOM p.282）。温度は `資料に記載なし`。

### 4.11 TPIS（ATA29_32 p.374–376）
- TIRE PRESSURE（主脚）：100 psi 未満、平均から ±18 %、同じ車軸の 2 本の差が低い方の 25 % 超。前脚：100 psi 未満、2 本の差が 12 % 超。故障チャンネルは平均に含めない。E&M は「地上で離陸推力でないとき」とも書く（抑止条件と `推定`）。
- 車輪番号（p.371 図）：1–4 左翼脚（1 前外・2 前内・3 後外・4 後内）、5–8 左胴体、9–12 右胴体、13–16 右翼脚、17–18 前脚（左・右）。コードの配列（`B747.10.xt.gear.lua:627-655` のコメント）と一致。

## 5. 他系統とのつながり

| 向き | 系統 | 信号・内容 | 典拠 |
|---|---|---|---|
| 入力 | 油圧（ATA 29） | 系統 1（前・胴体脚、ステアリング、alternate brake 1 番手、de-spin）、系統 4（翼脚、normal brake、accumulator 充圧、de-spin 作動）、系統 2（alternate 2 番手）。HYDIM 1・4 の低圧 → PSEU | FCOM p.1511–1516、ATA29_32 p.319・390 |
| 入力 | 電源（ATA 24） | §2 の各 bus（PSEU：battery bus・DC 2、ロック：DC 2、antiskid：DC 1–4、BTMU：DC 2、ECU：AC 2、arm：DC 1、代替下げ：AC 4・AC 1、パーキング弁：battery bus） | §2 |
| 入力 | IRS（ATA 34） | 機長側 IRU（autobrake の減速・速度）、左/右 IRU（hydroplane、胴体脚ステアリング） | ATA29_32 p.478・498・622、FCOM p.1044 |
| 入力 | 推力（ATA 76） | スラストレバースイッチ（idle / 前進、レバー 2・4 経由で autobrake 弁に給電） | p.519–529 |
| 入力 | 操縦（ATA 27） | スピードブレーキレバー（autobrake disarm）、rudder pedal（ペダル操向） | p.523、p.570 |
| 出力 | 全系統 | 空地（pri/alt の air/ground、§4.1 の表）、NG COMPRESSED | ATA29_32 p.296–323 |
| 出力 | 警報（ATA 31） | ALL GR DN・胴体脚ロック・パーキングレバー → MAWEA。位置・故障 → EIU | p.320・421 |
| 出力 | GPWS・ILS（ATA 34） | 脚位置（TOO LOW GEAR）、NG NOT DN/LKD（アンテナ） | FCOM p.68、ATA29_32 p.320 |
| 出力 | 灯火（ATA 33） | レバーが UP/OFF なら翼の着陸灯を減光（コードはレバー位置で実装済み、`B747.90.xt.lighting.lua:753-759`） | FCOM p.499 (1.40.1) |

- 今のコードの空地：全モジュールが `sim/flightmodel/failures/onground_any`（どれか 1 輪が接地）を直接読む。変数名は `all_wheels_on_ground` でも中身は any。逆推力のロックアウトだけ `onground_all`（前輪を含む全輪）を使う（`B747.40.xt.engines.lua:752-757`）。使っているのは、燃料（`B747.25.xt.fuel.lua:1114-3226` の 20 か所）、エンジン・EEC、電源（APU 発電機）、防氷（主翼）、操縦（configuration warning、スピードブレーキ）、AFDS（A/T、モード）、計器、灯火、FMC、FDR、手動操作（FD スイッチ）。

## 6. 実装上の注意

### 6.1 空地（PSEU）の作り方
- 1 か所（脚モジュール）で計算し、pri/alt の air・ground、NG COMPRESSED、ALL GR DN、LG LVR UNLK、AUTO SPLR ENABLE を dataref で出す。名前は新規（例 `laminar/B747/gear/air_ground/pri_air`）。各系統はこれに順に乗り換える（L：全モジュールに波及）。
- X-Plane からの入力（acf の脚の順番は 0 前脚、1 右胴体、2 左胴体、3 右翼、4 左翼。`747-400.acf` の `_gear/n/_gear_x`）：
  - トラック傾き：`sim/flightmodel2/gear/eagle_claw_angle_deg[1..4]`。acf の `_eagle_claw_deg`（胴体 8°、翼 58°、両 acf 同じ）に達していれば傾き、と `推定`。根拠はコードの使い方だけ（`B747.10.xt.gear.lua:544`、FMOD `fmod/747-400.snd` の autobrake_reset が 8/58 との一致を離陸の合図にしている）。代わりに `on_ground[i]`、`tire_vertical_deflection_mtr[i]` にヒステリシスを付ける方法もある。
  - 胴体脚ダウンロック：`deploy_ratio[1,2] ≥ 0.99`。前脚圧縮：`tire_vertical_deflection_mtr[0]` か `on_ground[0]`（8 in に当たる量は要確認）。系統 1・4 の HI/low は ATA 29 のモデル。
- 故障（片系の誤り）を入れられるようにすると AIR/GND SYSTEM、A/G DISAGREE、GEAR TILT が意味を持つ。

### 6.2 脚の作動
- X-Plane の脚は 1 本のハンドル（`sim/cockpit2/controls/gear_handle_down`）。両 acf とも `_hyd_gear` 3（X-Plane の油圧に依存。ATA-29 §6.1 のとおり X-Plane 側はほぼ常に加圧）、`_cyc_time` は前 12 s・胴体 9 s・翼 7 s、`_gear_retract_protect` 1。カスタムだけ `_gear_extend_protect` 1（ACF_DIFF §3.3）。
- 系統 1 と 4 で別々に動かすには、`override_gearbrake` と `sim/aircraft/parts/acf_gear_deploy[i]`（DataRefs.txt で書き込み可）が候補。脚ごとの順序、代替下げ（翼は約 20 s）、GEAR DISAGREE の故障、ドアの状態を作れる。ただし `override_gearbrake` がブレーキも奪うかは不明（要シム確認）。だめなら X-Plane のハンドルのまま、油圧が無ければハンドル指令を止め、代替下げは `sim/flight_controls/landing_gear_emer_on` で全脚を下げる（翼と胴体を分けられない）。
- 空中開始では、X-Plane が置いた脚の状態（`deploy_ratio`）に合わせてレバーを決める。

### 6.3 ブレーキと autobrake
- 使える X-Plane の口：`left/right_brake_ratio`（`override_toe_brakes` で plugin が書ける）、`sim/cockpit2/controls/parking_brake_ratio`（XP12 の DataRefs.txt では REPLACED。今も fltCtrls・gear・hydraulics が使う。3D のレバーは `laminar/B747/flt_ctrls/parking_brake_ratio`）と `park_brake_valve`、`auto_brake_level`（0 RTO、1 OFF、2–5）と `sim/aircraft/specialcontrols/acf_autofbrk_decels[4]`（書き込み可、既定 0.125・0.155・0.225・0.4 g。acf に設定なし）、`sim/aircraft/gear/acf_has_abs`（書き込み可）、`sim/flightmodel2/gear/brake_absorbed_J`・`tire_part_brake`（全入力の合計制動）。
- 推奨：
  1. 先にすぐ直す（S）：毎フレーム、セレクタ位置から `auto_brake_level` を決めて書く（DISARM/OFF → 1）。1–3 は `acf_autofbrk_decels[0..2]` を 0.124・0.155・0.186 g に、4 と MAX は X-Plane の max 枠を共用し、選択に応じて 0.233 / 0.342 g を書く。
  2. 本命（M）：`override_toe_brakes` を常時 1 にし、ブレーキ比 = max(ペダル, autobrake 指令) × 源の可否（§4.6）で書く。autobrake は §4.8 の論理と減速 PID（対地速度の微分）で自前にし、X-Plane の autobrake は OFF 固定。ペダル入力は joystick 軸（`joy_mapped_axis_value` の toe brake の添字は要確認）と `sim/flight_controls/brakes_regular/max` の wrap で取る。
- BTMS：`brake_absorbed_J`（脚ごと、÷4 でブレーキ 1 個）を FCOM の冷却表（§4.10）で level に写し、熱の遅れと冷却時間を合わせる。`brake_temp` は °C のまま出す（`Exterior_Gear1/2.obj` のブレーキの光が `brake_temp[0]`・`[1]` を使う）。
- antiskid：X-Plane の ABS（両 acf `_hyd_brakes_abs` 1）に任せ、ANTISKID OFF のときだけ `acf_has_abs` を 0 にする（効果は要確認）。

### 6.4 ステアリング
- `override_wheel_steer` を常に 1 にし、§4.9 の論理で前輪と胴体脚を書く（X-Plane の大型機用の胴体脚ステアリングと acf の `_steerdeg_*` は使わない）。条件は「前脚圧縮 ∧ 系統 1 圧 ∧ レバー DN」。空中は 0。系統 1 を失ったら操向しない（前輪の扱いは要確認）。
- tiller の入力：X-Plane の tiller 軸（`joy_mapped_axis_value` の添字は要確認）。cockpit の 3D には tiller の操作子が無い（`747-400_cockpit.obj` に該当なし）。tiller 軸を持たない利用者はペダル ±7° では地上走行できないので、「低速でペダルに全角を与える」設定を simconfig に置くかは利用者の判断（非実機）。
- 最小限の手当てなら、`sim/aircraft/gear/acf_nw_steerdeg1/2`（書き込み可）に 70 と 7 を書けば acf を変えずにカスタム acf の 75/35 を打ち消せる。

### 6.5 表示（acf のパネル定義）
- EICAS の脚表示（`747-400.acf:123804-123890`、カスタム `:113515` 付近）は通常形だけ：`gear/EICAS1_display_status` = 1 で表示、`gear/gear_position/annun_status` 0＝UP、1＝DOWN、2＝斜線。展開形と故障形は無い（追加はカスタム acf の変更で、承認が要る）。
- GEAR synoptic（`747-400.acf:137498-139300`、カスタム `:127209` 付近、`dsp/synoptic_display` = 8）：
  - ブレーキ温度：数字は `brake_temp_ind[i]`、色も `brake_temp_ind[i]`（< 4.5 白、> 4.5 琥珀。2026-10-25 に替えた：前は `brake_temp[i]` の < 484.0 °C 白、> 484.1 °C 琥珀）。数字は 1 桁。
  - タイヤ圧：`tire_pressure[i]`（< 100 と > 240 で琥珀、その間は白）。3 か所に定義の誤り：左胴体 [6] の琥珀（低）が [9] を見ている（`747-400.acf:138345`、カスタム `:128056`）、左胴体 [7] と右翼 [15] の白に表示条件が無い（`:138397`・`:138798`、カスタム `:128108`・`:128509`）。
  - ドアの箱：`sim/flightmodel2/gear/deploy_ratio[i]` で切り替え（CLOSED は `SHOW_LESS 0`、斜線は `SHOW_GREATER 0.01`）。脚の位置であってドアではないので、脚が下りていると「開」になる（実機は CLOSED）。Lua からは直せない。
- 名前と意味を保つもの（INTERFACES.tsv）：`actuator/gear_handle`（0 DN・1 OFF・2 UP）、`gear_handle_detent`、`gear_lock_ovrd/position`、`gear_lock/override`、`gear/overrideUp/Down/Off`（AutoATC）、`gear/autobrakes/sel_dial_pos`（0 RTO・1 OFF・2 DISARM・3–6 = 1–4・7 MAX）と `sel_dial_up/dn`、`gear/brake_temp`（°C、[18]）、`brake_temp_ind`（[18]）、`tire_pressure`（psi、[18]）、`gear_position/annun_status`、`EICAS1_display_status`、`gear/chocked`、`flt_ctrls/parking_brake_ratio`、`button_switch/altn_nose_gear_extend`・`altn_wing_gear_extend`、`hydraulics/indicators/hydraulic_pressure_1_2_4`、`dsp/gear_switch`。FMOD は `sel_dial_pos` の変化と `< 3`、`parking_brake_ratio` == 0/1、`gear_handle`・`gear_handle_detent` の値で音を鳴らす（`fmod/747-400.snd:5020-5511`）。

### 6.6 簡略化してよいもの・いけないもの
- してよい：torque limiter（メッセージだけ）、antiskid の車輪ごとの細部（X-Plane の ABS）、BITE・CMC・ground test、PSEU の pri/alt の二重化（1 つのモデル＋故障注入で足りる）、ドアの油圧の細部（時定数だけ）、de-spin、TPMU の細かい計算。
- してはいけない：空地の式（左右両側、前脚圧縮は別信号）、レバーロック、autobrake の arm・適用・disarm と減速率、RTO の 85 kt とスラスト条件、胴体脚ステアリングの arm/disarm（20°・15/20 kt・40/50 kt・10 s）と 13°、操向角 70°/7°、ブレーキ源の順序と accumulator の意味、BRAKE TEMP の level 5、メッセージの遅れ（15 s・30 s）、代替下げの 2 系統。

## 7. 現状実装との比較（GAP 候補）

ファイル名は一意なので名前だけ書く。`B747.10.xt.gear.lua`・`B747.45.xt.fltCtrls.lua`・`B747.01.xt.manipulators.lua`・`B747.40.xt.engines.lua`・`B747.25.xt.fuel.lua` は `plugins/xtlua/scripts/<モジュール>/`、`B747.10.gear.lua`・`B747.87.warning.lua` は init 側（`plugins/xtlua/init/scripts/<モジュール>/`）、`B747.19.xt.hydraulics_override.lua`・`B747.19.xt.hydraulicsmodel.lua`・`B747.20.xt.hydraulics.lua`・`B747.60.xt.fltInst02.lua`・`B747.90.xt.lighting.lua` は `plugins/xtlua_keysystems/scripts/<モジュール>/` 配下。

| ID | 種別 | 重要度 | 規模 | 内容 | 根拠 | 該当コード |
|---|---|---|---|---|---|---|
| GEAR-01 | 欠落 | 高 | L | 空地判定（PSEU）が無い。全モジュールが `onground_any`（どれか 1 輪接地）を直接読む。実機は主脚トラック傾きによる pri/alt の air/ground（片側接地では air のまま、両側で ground）と、別信号の前脚圧縮。着地で 1 輪触れただけで全系統が ground に切り替わる。逆推力だけは前輪を含む全輪接地を要求（実機は主脚の ground relay）。前脚圧縮・ALL GR DN・LG LVR UNLK も無い | ATA29_32 p.296–323・336–338、FCOM p.1511 | §5 の各ファイル（例 `B747.10.xt.gear.lua:79`、`B747.40.xt.engines.lua:752-757`） |
| GEAR-02 | バグ | 高 | S | コードがセレクタを DISARM/OFF に動かしても X-Plane の `auto_brake_level` を書かない：着地後の disarm（ペダル・スラスト・スピードブレーキ・故障）、30 kt 以下の自動 DISARM（GEAR-05）、離陸後の RTO → OFF。表示は DISARM/OFF なのに X-Plane の autobrake が残る（X-Plane が自分で解除するかは要確認）。RTO で離陸すると空中でも X-Plane は RTO のまま | FCOM p.1515–1516 | `B747.10.xt.gear.lua:404-442`、`B747.45.xt.fltCtrls.lua:1195-1197`・`:1352-1361` |
| GEAR-03 | 挙動の誤り | 高 | M | autobrake の中身が X-Plane 任せで 747 と違う。対応付けで AUTOBRAKES 4 が X-Plane の max（0.4 g）になり MAX と同じ（実機 0.233 / 0.342 g）。3 も 0.225 g（実機 0.186）。arm 条件（系統 4、antiskid、IRS、スラスト idle）、normal 系だけ、適用条件（60 kt・3 s のスピンアップ）、セレクタが保持されない条件、AUTOBRAKES advisory の条件（DISARM 位置だけ）が無い | ATA29_32 p.502–531、FCOM p.1515–1516、DataRefs.txt `acf_autofbrk_decels` | `B747.10.xt.gear.lua:369-401`・`:857-920` |
| GEAR-04 | 挙動の誤り | 中 | S | RTO：X-Plane の RTO を入れるのはスロットル軸 > 0.8 か軸 = 0.0 のとき。それまで AUTOBRAKES RTO memo も出ない。85 kt の条件、ペダルによる disable、RTO の AUTOBRAKES advisory は X-Plane 任せか無し | FCOM p.1503・1515、ATA29_32 p.525–531 | `B747.10.xt.gear.lua:233-236`・`:379`・`:396`・`:913-917` |
| GEAR-05 | 挙動の誤り | 中 | S | 地上・IAS 30 kt 以下・逆推力なし・スピードブレーキ < 0.3 で、着陸用レベルが 1 s 後に DISARM になる。実機は停止まで制動を続け、地上（スラスト idle）でも arm できる | FCOM p.1515、ATA29_32 p.519 図 | `B747.45.xt.fltCtrls.lua:1195-1197`・`:1352-1361` |
| GEAR-06 | 挙動の誤り | 高 | M | ステアリング：IAS 20 kt で切替（実機は対地・車輪速）。20 kt 未満は X-Plane 任せで acf の `_steerdeg_*` が効く（カスタムは低速 75°・高速 35°。tiller 軸が無ければペダルでその角度まで、`推定`）。20 kt 以上は総ヨー入力 ×7° で tiller が効かない（向かい風 20 kt なら停止中も）。前脚圧縮の条件が無く空中でも前輪がラダーで動く。レバー DN（脚 DOWN 圧）の条件なし。胴体脚は X-Plane の算法（acf 15°）で、20° 起動・最大 13°・15/20 kt・IRU 40/50 kt・ground 10 s が無い。系統 1 喪失で前輪が直前の角度で固まる（HYD-12 を含む） | FCOM p.1500・1513、ATA29_32 p.570・604・622–623 | `B747.19.xt.hydraulics_override.lua:1123-1136` |
| GEAR-07 | 挙動の誤り | 中 | S | ACF_DIFF §3.4：前輪 `_steerdeg_lospeed/hispeed` はカスタム 75/35、純正 70/7（FCOM の tiller 70・ペダル 7 と一致）。胴体脚はどちらも 15（実機 13）。コードは読まないが、`override_wheel_steer` = 0（IAS < 20 kt）の間は X-Plane が使う。`acf_nw_steerdeg1/2` は書き込み可なのでコードで 70/7 にできる。カスタムの `_gear_extend_protect` 1 は実機に無い保護（acf の Vle 270 kt 超で下げられない恐れ、要確認） | FCOM p.1500–1501、ATA29_32 p.604、ACF_DIFF §3.3–3.4 | `B747.19.xt.hydraulics_override.lua:1125-1126`、`747-400_custom.acf`（`_gear/0/_steerdeg_*`） |
| GEAR-08 | 欠落 | 中 | M | レバーロックが効かない。実際に使われる init 側のハンドラはロック変数（常に 0）を見るだけ。xt 側のロック計算は死んだコードで、しかも [1] を 2 回見て左胴体脚を見ず、傾きは翼脚の claw 角だけ。地上でもレバーを UP にできる（実際に上がるかは X-Plane の `_gear_retract_protect` 次第、要確認） | FCOM p.1512、ATA29_32 p.224–225 | `B747.10.gear.lua:98-133`、`B747.10.xt.gear.lua:146-174`・`:528-551` |
| GEAR-09 | 欠落 | 高 | M | 脚の作動が 747 の油圧と無関係（X-Plane のハンドル 1 本と X-Plane の油圧）。前・胴体脚＝系統 1、翼脚＝系統 4 の分離、ドアの順序、OFF での減圧、de-spin が無い。HYD-11 の脚の部分と同じ | FCOM p.1511–1513、ATA29_32 p.242–262 | `B747.10.gear.lua:101-133`、`B747.10.xt.gear.lua:232-248` |
| GEAR-10 | 欠落 | 高 | M | 代替下げが無い。ALTN スイッチはボタン位置 [1]・[2] を反転するだけで、どこからも読まれない。2 系統の自由落下、ドアが開いたまま、展開形表示、GEAR DOOR の抑止、電源（AC 4・AC 1）が無い | FCOM p.1499–1500・1513、ATA29_32 p.268–282 | `B747.01.xt.manipulators.lua:562-568` |
| GEAR-11 | 欠落 | 中 | M | 位置監視のメッセージが無い：GEAR DISAGREE（30 s）、GEAR DOOR（30 s）、GEAR TILT（15 s）は一覧にあるが立てるコードが無い。X-Plane の脚故障（`rel_lagear*`）を出せない。展開形と故障形はパネルに無い（追加はカスタム acf、承認事項） | FCOM p.1505–1506・1522、ATA29_32 p.336–337・660–666 | `B747.87.warning.lua:78-79`・`:298`（定義のみ）、`747-400.acf:123804-123890` |
| GEAR-12 | 欠落 | 高 | M | ブレーキが油圧源で制限されない（HYD-09 と同じ不具合。実装は ATA 32 側）。normal → alternate（2 輪単位 antiskid）→ accumulator（駐機用で止める力なし）の順、autobrake は normal だけ。ブレーキは X-Plane の標準のまま | FCOM p.1514–1516、ATA29_32 p.388–390 | `B747.10.xt.gear.lua:727-734`、`B747.19.xt.hydraulics_override.lua:198-213` |
| GEAR-13 | 挙動の誤り | 中 | M | BTMS：加熱はペダル比とパーキング比×車輪回転だけで、X-Plane の autobrake・RTO の制動は入らない見込み（`tire_part_brake` を使っていない、要確認）。重量・速度²によらず、冷却は一律 1.8 °C/s。表示は floor(T/100)（コメントは 482 °C = 5、864 °C = 9 なのに）で、482–499 °C では BRAKE TEMP が出るのに数字は 4。10 以上にもなる。パネルの琥珀は 484.1 °C。500 °C 超で 25–45 s 後に脚ごとタイヤ故障。リプレイ中（空中）は外気温に戻しパーキングブレーキを外す | FCOM p.282・320、ATA29_32 p.428 | `B747.10.xt.gear.lua:736-847` |
| GEAR-14 | 欠落 | 低 | S | TIRE PRESSURE が立たない（caution 一覧にも "TIRE PRESSURE" があり、レベルが違う）。圧は乱数 198–210 psi＋地上で 10 psi、故障時 5 psi。±18 %・車軸 25 %・前脚 12 % の判定が無い。パネルの色は 100/240 psi の固定値 | FCOM p.1522、ATA29_32 p.376 | `B747.10.xt.gear.lua:618-697`、`B747.87.warning.lua:105`・`:408` |
| GEAR-15 | 欠落 | 低 | M | ANTISKID、ANTISKID OFF、BRAKE LIMITER が立たない。パーキング弁の不一致（2 s）、空中で弁閉、antiskid 故障による autobrake 抑止が無い。X-Plane の ABS と antiskid の電源・故障が結びついていない | FCOM p.1514–1515・1521、ATA29_32 p.420・480・550 | `B747.87.warning.lua:128-129`・`:163`（定義のみ） |
| GEAR-16 | バグ | 低 | S | パーキングブレーキの副作用：レバーが DN を離れるとパーキングブレーキを外す。リプレイ中（空中）に外す。X-Plane のパーキングブレーキのコマンド（`brakes_toggle_max` など）は wrap されず、レバーと X-Plane がずれる | FCOM p.1516 | `B747.10.gear.lua:129-132`、`B747.10.xt.gear.lua:749-757` |
| GEAR-17 | 挙動の誤り | 中 | S | configuration warning の脚の部分：CONFIG GEAR は「いずれかのレバーが閉」を全体のスロットル比で見る、空中の条件なし、ラッチなし、GND PROX GEAR OVRD（ボタン [5]、どこからも読まれない）による解除なし、`deploy_ratio` で判定。CONFIG GEAR CTR と PARK BRK はエンジン 2 と 3 の両方を要求（FCOM は 2 か 3）。CTR はロックスイッチでなく操向角 > 0.5° | FCOM p.1557–1558・1603 | `B747.45.xt.fltCtrls.lua:1018-1048`・`:1050-1090` |
| GEAR-18 | 欠落 | 低 | S | GEAR synoptic のパネル：ドアの箱が脚の位置（`deploy_ratio`）で、脚が下りていると「開」。タイヤ圧の LED 3 か所の定義誤り（§6.5）。どちらもパネルの変更（カスタム acf、承認事項）が要る | FCOM p.1508、ATA29_32 p.668–670 | `747-400.acf:137644-137688`・`:138345`・`:138397`・`:138798` |
| GEAR-19 | 欠落 | 低 | S | X-Plane のコマンドが wrap されていない：`brakes_toggle_auto`・`brakes_dn_auto`・`brakes_up_auto`（X-Plane の autobrake だけ変わりセレクタと食い違う）、`landing_gear_emer_on`、`brakes_toggle_max/regular` | — | `B747.10.xt.gear.lua:337-340`（wrap はこの 4 つだけ） |
| GEAR-20 | バグ | 低 | S | autobrake の誤 disarm：スロットル（全体比と軸の大きい方）が少しでも増えれば disarm（軸のノイズ、逆推力収納で起こりうる）。ブレーキ故障の判定 `> 0` は「故障を予約しただけ」でも成立 | FCOM p.1515 | `B747.10.xt.gear.lua:421-434` |
| GEAR-21 | バグ | 低 | S | wing sweep 軸が一度でも動くと `override_toe_brakes` を 1 にし、以後戻さない（1 本のブレーキ軸を wing sweep に割り当てる人向けの工夫）。他の利用者ではペダル軸が効かなくなる恐れ（`推定`） | — | `B747.10.xt.gear.lua:727-734` |
| GEAR-22 | 欠落 | 低 | M | AIR/GND SYSTEM、>BODY GEAR STRG の advisory と、脚関係の status（GEAR MONITOR、A/G DISAGREE、BRAKE TEMP SYS、PARK BRK VALVE、BODY GR STRG SYS、PEDAL STEERING、TIRE PRESS SYS）が無い。STATUS 画面自体が未実装（ATA 31 と共通） | FCOM p.1521、ATA29_32 p.338・626–633 | `B747.87.warning.lua:123`・`:161`（定義のみ） |
| GEAR-23 | バグ | 低 | S | 空中で飛行を始めると、X-Plane が脚を下ろして置いた場合（進入開始など）でもレバーを UP へ動かして脚を上げる | — | `B747.10.xt.gear.lua:1003` |

- 件数：高 7（GEAR-01・02・03・06・09・10・12）、中 7（04・05・07・08・11・13・17）、低 9。GEAR-12 は HYD-09 と、GEAR-06 は HYD-12 と、GEAR-09 は HYD-11 の一部と重なる。
- ACF_DIFF §3.4（前輪 75/35 vs 70/7）は GEAR-07。答え：コードは acf の値を読まないが、IAS 20 kt 未満で `override_wheel_steer` を 0 にしている間は X-Plane がその値で操向する。20 kt 以上ではコードが ±7° を直書きする。

## 8. 作り直しか部分修正か

- 推奨：**作り直し**（脚モジュール `B747.10` を書き直し、ステアリングを `B747.19.xt.hydraulics_override.lua` から移す）。理由：
  - 今の `B747.10.xt.gear.lua`（1061 行）は、X-Plane の脚・ブレーキ・autobrake の上に表示を載せた薄い層。肝心の論理（空地、ロック、油圧依存、代替下げ、autobrake、ステアリング、監視メッセージ）がほぼ無く、直すより書く方が早い。
  - 継ぎはぎの副作用が多い：init と xt に同名のハンドラがあって片方が死んでいる、3 つのモジュール（gear・fltCtrls・hydraulics_override）がセレクタやパーキングブレーキを別々に書く。所有者を 1 つにしないと直しても戻る。
  - ステアリングは AFDS の PID が詰まったファイル（ATA-29 §6.4）にあるので、脚側へ移すのが安全。
- 順序：
  1. すぐ効く S の手直し（作り直しの前でもよい）：GEAR-02（`auto_brake_level` をセレクタに常に合わせる）、GEAR-03 の減速率（`acf_autofbrk_decels`）、GEAR-07（`acf_nw_steerdeg1/2` = 70/7）、GEAR-16・GEAR-23。
  2. PSEU（空地）を作り、新しい dataref を出す（GEAR-01）。各系統の担当が順に乗り換える（L）。
  3. 脚の作動・ロック・代替下げ・監視（GEAR-08–11）。`override_gearbrake` の試験が先（§6.2）。展開形の表示とドアの箱はカスタム acf のパネル変更として承認を取る。
  4. ブレーキ源と autobrake 自前化（GEAR-03–05・12・20、`override_toe_brakes`）、ステアリング（GEAR-06）。
  5. BTMS・TPIS・antiskid のメッセージ（GEAR-13–15・22）。
- 作り直しでも §6.5 の dataref・コマンドの名前と意味（値の範囲、°C、psi、セレクタの番号）を保つ。

## 9. 未確認事項

- X-Plane の挙動：
  - autobrake：`auto_brake_level` を残したまま、ペダル・スラスト・スピードブレーキで X-Plane が自分で解除するか。RTO の速度閾値と、空中で RTO のまま着陸したときに制動がかかるか（GEAR-02・04）。`left/right_brake_ratio` や `l_brake_add` に autobrake の制動が出るか（GEAR-13・20）。
  - `eagle_claw_angle_deg` が「荷重が抜けるとトラックが傾く」角度か、格納中の角度か（§6.1）。`tire_vertical_deflection_mtr[0]` と前脚の 8 in の関係。
  - `override_gearbrake` と `acf_gear_deploy` で脚ごとに動かせるか、ブレーキにも及ぶか。`_gear_retract_protect` で地上の UP が止まるか、カスタムの `_gear_extend_protect` で何が止まるか。
  - `override_wheel_steer` = 0 のときの lo/hi speed 角の補間（速度）と、X-Plane の胴体脚ステアリング算法。tiller 軸と toe brake 軸の `joy_mapped_axis_value` の添字、`joy_mapped_axis_value[4]` がスロットルか。
  - `acf_has_abs`・`acf_autofbrk_decels`・`acf_nw_steerdeg1/2` を実行中に書いて効くか。`parking_brake_ratio`（REPLACED）の XP12 での後継。
  - パネルの `SHOW_LESS 0` が「< 0」か「≤ 0」か（ドアの CLOSED が出る瞬間があるか）、`HIDE` の意味。
- 資料：
  - GND SAFETY RLY の bus（1 か 3）、PSEU primary の bus（battery bus か APU battery bus）。
  - BRAKE SOURCE の圧力スイッチの作動圧、ブレーキ源選択弁の戻りのヒステリシス。
  - 脚の上げ下げ時間、ヒューズプラグの温度、BTMS の温度と level の正確な対応（比例と `推定`）。
  - 胴体脚の角度の詳細（20°→13° の間の形）、前輪のステアリング速度、無圧時の前輪（自由かセンターか）。
  - TIRE PRESSURE の抑止条件（地上・離陸推力でない）の扱い。
- シムで確かめること：着地で片側の主脚だけ接地したときの各系統の切替、タッチアンドゴー、向かい風 20 kt での tiller、autobrake 各レベルの実減速（ft/s²）、RTO の作動速度、ブレーキ温度の上がり方（autobrake 着陸で BRAKE TEMP が出るか）。

## 10. 実装（4-2 段 1、2026-10-25：脚の作動・代替下げ・位置監視・表示）

- 新しいモデル `plugins/xtlua/scripts/B747.10.xt.gear/B747.10.gear_model.lua`（X-Plane なし、試験 `tests/gear/gear_model_test.lua`）と、グルー `B747.10.xt.gear_act.lua`（脚のモジュールが PSEU のグルーの後に読み、毎フレーム `B747_gear_act()`。試験 `tests/gear/gear_act_module_test.lua`）。§4.3〜§4.5 と §3.2・§3.4 をそのまま作った。
- 作動：前脚・胴体脚は系統 1、翼脚は系統 4（FCOM p.1511）。レバーの選択弁と系統の圧で、ドアが約 2 秒で開いてから脚が動き、ロックしてからドアが約 5 秒で閉じる（ATA29_32 p.242・248・256）。レバー OFF か圧が無いと、脚とドアはその場で止まる（推定）。重さのかかった脚は上がらない（X-Plane の脚が地上でつぶれないように。推定）。
- 代替下げ：NOSE/BODY は AC bus 4 と DC bus 4、WING は AC bus 1 があるときにスイッチで始まり、最後まで回る（p.270–282）。前脚・胴体脚はアップロックとドアのラッチが外れて落ち、ドアを押し開ける。翼脚はモーターがドアを開け、45° を過ぎて（ドアの行程の半分：推定）アップロックが外れ、上から下まで約 20 秒（p.250・272）。代替下げをした脚は、そのフライトの間ドアが開いたまま（FCOM p.1513）で、通常の系統では動かさない（推定）。
- 監視：GEAR DISAGREE（レバー DN でダウンロックでない、または DN でなくアップロックでない脚が 30 秒）、GEAR DOOR（閉じていないドアが 30 秒。代替下げの選択中と使用後は抑止）、GEAR TILT（air mode で主脚のトラックが傾いていない脚が 15 秒。系統 1 か 4 が 1500 psi 未満なら抑止）。pri と alt の 2 系は 1 つのモデルで（§6.6 の簡略化）。
- 表示：通常形（DOWN、斜線、UP は 10 秒で消える、全指示の故障で空の箱）、展開形（GEAR DISAGREE か代替下げの使用で、脚ごとの DN・斜線・UP・琥珀の X）。UP でロックのまま DN にしても、どれかの脚がアップロックを離れるまでは表示は消えたまま（E&M p.658 の「UP は 10 秒」）。カスタム acf のパネルに展開形と空の箱を足した（ACF_DIFF.md §5）。
- X-Plane へ：脚ごとの位置を `sim/aircraft/parts/acf_gear_deploy` に毎フレーム書く。X-Plane は脚を 1 本のハンドルの向きへ動かし続けるので（`override_gearbrake` を入れても同じ。2026-10-25 に確かめた）、書き続けて止める。X-Plane のハンドル（`gear_handle_down`）はレバーの向き（UP、または OFF で全脚が上なら 0）。X-Plane の故障 `rel_lagear1`〜`5`（脚 0〜4。2026-10-25 に確かめた）と `rel_gear_act` は脚が動かない故障、`rel_gear_ind` は位置指示の故障として受ける。自前の故障は `laminar/B747/gear/fail/actuator`・`door`・`indication`・`truck_tilt`。
- レバーのロック：PSEU の LG LVR UNLK と DC bus 2 でソレノイドが外れ、LOCK OVRD で手で外す（FCOM p.1512、ATA29_32 p.224–225。電源が無いとロック：推定）。グルーではなく脚のモジュールが `gear/lever_lock` に書き、init スクリプトのレバーのハンドラーが UP の手前の OFF で止める。前はハンドラーのロックが常に 0 で効いていなかった（GEAR-08）。レバーを動かすコマンド（`overrideUp`、`landing_gear_up`・`toggle`）もロック中は OFF まで。
- 開始：最初の 3 秒は X-Plane の脚に合わせ（XTLua の最初の読み取りは 0）、そのあとレバーを脚の位置に合わせる（全部上なら UP、ほかは DN）。前は空中開始でレバーを UP へ動かして脚を上げていた（GEAR-23）。
- X-Plane の非常下げのコマンド（`landing_gear_emer_on`）は、ALTN GEAR EXTEND の 2 つのスイッチを押す（GEAR-19 の脚の部分）。

## 11. 実装（4-2 段 2、2026-10-25：ブレーキ）

- 新しいモデル `plugins/xtlua/scripts/B747.10.xt.gear/B747.10.brake_model.lua`（試験 `tests/gear/brake_model_test.lua`）とグルー `B747.10.xt.brakes.lua`（脚のモジュールが作動のグルーの次に読み、毎フレーム `B747_brakes()`。試験 `tests/gear/brakes_module_test.lua`）。ブレーキは脚のモジュールだけが持つ：X-Plane の `override_toe_brakes` を常に入れ、左右のブレーキ（`left/right_brake_ratio`）とパーキングブレーキ（`parking_brake_ratio`）をここで書く。
- 源：油圧のモデルが選ぶ源（系統 4、次に 1、次に 2、最後に accumulator：§4.6）とその圧を、油圧のグルーが `hydraulics/brake_source`・`brake_psi` に出す（新設）。ブレーキの効きは圧に比例し、3000 psi で全部（推定）。accumulator だけなら、その圧のぶんしか効かず、ペダルを踏むたびに作動油を使う（油圧のグルーが X-Plane のブレーキの比の増えた分から引く）。
- パーキングブレーキ：レバー（3D の `flt_ctrls/parking_brake_ratio`）で、電池バスのモーターの弁が約 1 秒で閉じ（推定。p.420 では 2 秒以内に開く）、閉じたときの圧を閉じ込めて保持する（漏れと熱逃がしは作らない：推定）。X-Plane のパーキングブレーキは、閉じ込めた圧の割合。PARK BRAKE SET はレバーが入りで弁が閉（p.420。前は X-Plane の比とレバー）。両ペダルを踏むとレバーが外れる（FCOM p.1516）。レバーを入れるのにペダルは要らない（実機は両ペダルを踏んで引く。推定で省いた）。輪止めは前どおり保持にする（地上作業の扱い）。
- 監視：レバーを OFF にして 2 秒弁が開かない、または air mode で弁が閉なら、BRAKE LIMITER と ANTISKID OFF（p.420）。ANTISKID OFF は antiskid の wheel card の電源（DC 1〜4）がすべて無いか、BSCU（BITE の DC 4 と 2）の電源が無いとき。ANTISKID は使っている antiskid（系統 4 では正規、1・2 と accumulator では代替）の故障（ANTISKID OFF で抑止）。BRAKE LIMITER は torque limiter の故障か BSCU の電源。antiskid が働かないとき X-Plane の `acf_has_abs` を 0 にする（効きは確かめていない）。故障は `gear/fail/antiskid`（[0] 正規、[1] 代替）・`fail/brake_limiter`・`fail/park_valve`。
- 乗員のブレーキ：X-Plane のブレーキのコマンドを置き換えた。`brakes_regular`（押している間、両ペダル 0.5：推定）、`brakes_max`（1）、`left_brake`・`right_brake`（その側 1）、`brakes_toggle_regular`・`_max`。ペダルは 0.25 秒で踏み込む（推定）。上流の「1 本のブレーキの軸を wing sweep に割り当てる」使い方は両ペダルとして残した。X-Plane の toe brake の軸は、`override_toe_brakes` の間 X-Plane が使わないので、ここで `joy_mapped_axis_avail`・`value` の 6（左）・7（右）を読む（X-Plane の開発者のページの軸の割り当ての表からの推定。利用者の機器には無く、試していない。2026-10-25 に足した：段 2 から段 4 までは、toe brake のペダルを持つ利用者のブレーキが効かなかった）。軸はすぐ効き、両方でレバーが外れ、750 psi でオートブレーキを disarm する。X-Plane の `park_brake_set`・`release`・`toggle` は 747 のレバーを動かす。X-Plane の `brakes_regular`・`max` は、上書きの外で X-Plane のパーキングブレーキの比を上げていた（2026-10-25 に確かめた）。
- 外した前の処理：fltCtrls のレバーと X-Plane のパーキングブレーキの同期（輪止め、accumulator が 1000 psi 未満で抜く、レバーを戻す）、脚レバーを DN から動かすとパーキングブレーキを外す（GEAR-16）、wing sweep の軸で `override_toe_brakes` を入れる（GEAR-21）、古い油圧のモジュールの PARK BRAKE SET。CONFIG PARK BRK はレバーで見て、エンジン 2 か 3（FCOM p.1557。前は 2 と 3 の両方）。
- 作らなかったもの：de-spin（§6.6 の簡略化）、2 輪ずつの代替の antiskid（X-Plane の ABS は 1 つ）、torque limiter の働き（メッセージだけ）。

## 12. 実装（4-2 段 3、2026-10-25：オートブレーキ）

- 新しいモデル `plugins/xtlua/scripts/B747.10.xt.gear/B747.10.autobrake_model.lua`（試験 `tests/gear/autobrake_model_test.lua`）。ブレーキのグルー `B747.10.xt.brakes.lua` が、ブレーキのモデルの前に毎フレーム回し、指令の圧をブレーキのモデルに渡す（ペダルとの大きい方を源の圧で制限：§11）。§4.8 をそのまま作った。X-Plane のオートブレーキ（`auto_brake_level`）は常に OFF にし、X-Plane のオートブレーキのコマンドは 747 のセレクターを動かす（GEAR-19 のオートブレーキの部分）。
- セレクターの保持：1〜MAX を選ぶと、air mode か推力レバー 4 本のアイドル、機長側の IRS、ペダルが 750 psi 未満、故障なし、正規の antiskid、ブレーキの源が系統 4 で armed。そろわなければばねで DISARM に戻る（p.502・519）。arm した後に系統 4 を失っても外れない（p.518）。前は地上・低速で 1 秒後に DISARM にしていた（GEAR-05）。
- 適用：armed で、推力レバー 4 本がアイドル、ground mode、車輪のスピンアップ（60 kt を 3 秒。車輪の速さは IRS の対地速度で代える：推定）。そのあとは止まるまで、または disarm まで（FCOM p.1515）。
- 減速：IRS の対地速度の変化（0.5 秒でならす：推定）を、選んだレベルの減速（4.0・5.0・6.0・7.5・11.0 ft/s²、p.503）に合わせる PI 制御で、圧はレベルの最大圧（1,300〜3,000 psi）まで。逆推力とスピードブレーキが効く分だけ圧が下がる（FCOM p.1515）のは、この制御でそのまま起こる。ゲインはカスタム acf に合わせた（推定）。前は X-Plane の 4 段のオートブレーキ（4 と MAX が同じ 0.4 g）だった（GEAR-03）。
- disarm（p.522–523、FCOM p.1515–1516）：ペダル（どちらかが 750 psi）、地上でアイドルにした後の推力レバーの前進、地上で出したスピードブレーキを DOWN、故障（オートブレーキ、正規の antiskid、機長側の IRS）、適用中に系統 4 を失って減速が 1 ft/s² 以上足りない。セレクターが DISARM に戻り AUTOBRAKES。圧は 2 秒で抜ける（p.512 のオリフィス。時間は推定）。前は推力の少しの増加でも disarm した（GEAR-20）。
- RTO：地上（pri と alt の両方が ground）で armed、対地速度が 85 kt を超えるとラッチ（p.527）、推力レバーがアイドルで最大圧。ペダル 12°（17° のうち）、推力レバーの前進、故障、スピードブレーキの展開と収納で止めるが、セレクターは RTO のまま（p.528）。air mode でセレクターが OFF へ戻る（p.502・528）。前は推力の軸が 0.8 を超えたときに X-Plane の RTO を入れ、それまで memo も出なかった（GEAR-04）。離陸すると X-Plane の RTO が残った（GEAR-02）。
- 表示（p.530–531）：memo AUTOBRAKES 1〜4・MAX・RTO（armed のときレベルつき）、AUTOBRAKES（DISARM の位置、armed なのに系統 4 が無い）。
- 推力レバーのアイドルと前進は、レバー 0.05 と 0.1（推定。資料にスイッチの角度が無い）。
- 外した前の処理：脚のモジュールの RTO の線、セレクターのコマンドでの `auto_brake_level` の書き込み、`autobrake_check`、memo と advisory、fltCtrls の 30 kt での DISARM とその時計。
- 作らなかったもの：AUTOBRAKES のうち「セレクター OFF なのに遮断弁の下流が高圧」と「RTO の開始で故障・手動の override」（弁と圧のモデルが無い）、前側 8 輪の車輪速（IRS の対地速度で代える）、セレクターが arm するときのラッチコイルの電源。
- X-Plane で確かめたこと（カスタム acf、2026-10-25）：RTO（`s38_rto`）は、95 kt を超えてからアイドルにすると左右のブレーキが 1 になり、約 11 秒で止まる（平均 15 ft/s² 前後）。セレクターは RTO のまま。70 kt で中止したときは働かない。着陸（`landing.sh`）の 100〜60 kt の減速は、4 で 7.92 ft/s²（指令 7.5）、MAX で 10.08 ft/s²（指令 11.0）で、逆推力の 8 秒も含む。乾いた滑走路では MAX AUTO よりペダルいっぱいの方が強い（FCOM p.1515）ことと合う。

## 13. 実装（4-2 段 4、2026-10-25：ステアリング）

- 新しいモデル `plugins/xtlua/scripts/B747.10.xt.gear/B747.10.steering_model.lua`（試験 `tests/gear/steering_model_test.lua`）とグルー `B747.10.xt.steering.lua`（脚のモジュールがブレーキのグルーの次に読み、毎フレーム `B747_steering()`。試験 `tests/gear/steering_module_test.lua`）。§4.9 をそのまま作った。ステアリングは脚のモジュールだけが持つ：X-Plane の `override_wheel_steer` を常に入れ、前輪と胴体脚の角度（`tire_steer_command_deg`）をここで書く。前は油圧のモジュールが、IAS 20 kt 未満では X-Plane 任せ（acf の 75°/35°）、それより上は総ヨー入力 ×7° を書いていた（GEAR-06・07）。acf の `_steerdeg_*` はもう使わない。
- 前輪：系統 1 の脚 DOWN 圧（レバー DN のときの系統 1 の圧。1000 psi 以上：推定）で動く（ATA29_32 p.566、p.595）。tiller は 70°、ペダルは 7°（FCOM p.1513）。tiller を中立から動かすとペダルより優先（p.578）。ペダルは前脚が 8 in 縮んだとき（PSEU の前脚圧縮）だけ効き、ラダートリムで動いたペダル（`flt_ctrls/rudder_input`）も含む。前脚が伸びるとカムで中立（p.570、p.574）。圧が無いと、前輪はその場にとどまる（metering valve が閉じ、bypass 弁は牽引の力でだけ開く：p.596–598 から推定）。前輪の速さは 20°/s（推定）。
- tiller の入力：X-Plane の「Nosewheel tiller」の軸（軸の割り当ての番号 37。`joy_mapped_axis_avail`・`value` をこの番号で読む：X-Plane の開発者のページの割り当ての表からの推定で、軸を持たないので試していない）。軸が無ければ `laminar/B747/gear/steering/tiller`（-1〜1、試験や外部の道具用）。
- 実機ではない手当て：tiller の軸が無いときは、ペダルを tiller の代わりにする（10 kt まで 70°、30 kt で 7° まで減らす。FCTM p.78 の「tiller は低速の地上走行で」から）。`laminar/B747/gear/steering/pedal_tiller`（1 で入、機体の読み込みで入）。tiller の軸がある利用者には効かない。
- 胴体脚：両方の air/ground が ground を 10 秒、翼脚の車輪速 15 kt 未満、IRU の対地速度 40 kt 未満で arm、車輪速 20 kt 超・IRU 40 kt 超・air mode で disarm（p.622。車輪速は対地速度で代える：推定）。arm して前輪が 20° を超えると、前輪と逆向きに、70° で 13° まで比例（p.604・606・608）。disarm か 20° 未満で、圧があれば中立に戻ってロック。動く速さは 5°/s（推定）。
- ロック：胴体脚のアクチュエーターのロックスイッチ（中立から 0.1° 以内）を `laminar/B747/gear/steering/body_unlocked` に出し、CONFIG GEAR CTR（fltCtrls。エンジン 2 か 3 に直した：FCOM p.1603）と PSEU の LG LVR UNLK（脚レバーのロック）が読む。前は X-Plane の胴体脚の角度で見ていた（GEAR-17 の CTR の部分）。
- メッセージ：>BODY GEAR STRG と STATUS の BODY GR STRG SYS は、指令が無いのにアクチュエーターのロックが外れているとき（中立に戻る間を除くため 5 秒：推定）（FCOM p.1521、ATA29_32 p.626・630）。STATUS の PEDAL STEERING は interconnect actuator の故障（p.580・600。もう片方で engage するのでペダルは効く）。故障は `gear/fail/pedal_steering`・`body_steering`。
- 作らなかったもの：モジュールの圧力スイッチ（指令なしの加圧）、arm A と B の不一致、shimmy damper と牽引、STATUS の不揮発の保持、ステアリングの作動油の消費（油圧のモデルの負荷の表の `steering` は使っていない）。

## 14. 実装（4-2 段 5、2026-10-25：ブレーキ温度・タイヤ圧・GEAR synoptic）

- 新しいモデル `plugins/xtlua/scripts/B747.10.xt.gear/B747.10.btms_model.lua`（試験 `tests/gear/btms_model_test.lua`）と `B747.10.tpis_model.lua`（試験 `tests/gear/tpis_model_test.lua`）、グルー `B747.10.xt.wheels.lua`（脚のモジュールがステアリングのグルーの次に読み、毎フレーム `B747_wheels()`。試験 `tests/gear/wheels_module_test.lua`）。前の脚のモジュールのタイヤ圧・ブレーキ温度・BRAKE TEMP の処理と、500 °C で 25〜45 秒後にタイヤを壊す処理は外した（GEAR-13）。
- ブレーキ温度：熱は X-Plane のブレーキの吸収エネルギー（`brake_absorbed_J` の増えた分。X-Plane が自分で冷ます減りは数えない）を、各主脚トラックの 4 個で分ける。ブレーキ 1 個のヒートシンクを外気に向けて冷まし（地上と脚上げは時定数 90 分、空中で脚下げは 10 分）、熱電対がそれに 3 分遅れて付いていく。熱容量 87 kJ/°C は、FCOM PI.12.8 の表（停止 10〜15 分後の BTMS：31 百万 ft-lb で 4、34 で 5）に合わせた。表は比例でないので、20・27 百万 ft-lb は 1 段高く出る。冷却の時間は表（地上で 31→15 百万 ft-lb が約 62 分、脚下げの空中で約 7 分）と合う（すべて推定）。表示 0〜9 は温度に比例し、5 が 482 °C（ATA29_32 p.428。0 °C からの比例は推定）。BRAKE TEMP は 5 以上（FCOM p.1521）。故障 `gear/fail/btms` で BRAKE TEMP SYS（p.428）。`gear/brake_temp`（°C）と `brake_temp_ind` の名前と意味は前のまま（3D のブレーキの光も `brake_temp` を読む）。
- タイヤ圧：整備したときの圧（198〜210 psi の乱数、前のまま）、荷重がかかると 10 psi 増し、X-Plane のタイヤ故障（`rel_tire1`〜`5` は脚 0〜4）でその脚の 4 本（前脚は 2 本）が数秒で 5 psi（推定）。>TIRE PRESSURE は §4.11 のとおり（100 psi 未満、主脚の平均から ±18 %、同じ車軸の 2 本の差が低い方の 25 % 超、前脚の 2 本の差 12 % 超。故障チャンネルは平均に入れない）。離陸推力（地上で推力レバー 0.7 以上：推定）では出さない。advisory は警報の表の advisory 290（caution の 65 にも同じ名前があるが使わない）。故障 `gear/fail/tpis` で全チャンネルが無効になり TIRE PRESS SYS（p.376）。
- GEAR synoptic（カスタム acf、ACF_DIFF.md §5）：ドアの箱を脚の位置（X-Plane の `deploy_ratio`）からドアの状態（`gear/door`）に替えた。前は脚が下りていると斜線（開）だった。タイヤ圧の表示の 3 か所の誤り（§6.5）を直した。
- パネルの数字の琥珀は表示の 5 から（`brake_temp_ind` > 4.5。承認済みのパネル変更の外で、2026-10-25 に利用者の承認を得て替えた：ACF_DIFF.md §5）。前は `brake_temp` > 484.1 °C で、482〜484 °C の間は白い 5 だった。
- 作らなかったもの：ヒューズプラグの溶融（溶ける温度と時間が資料に無い。前の 500 °C・25〜45 秒の故障は外した）、タイヤ圧の温度による変化、ドアの箱の空箱（位置指示の故障）、405 の TILT・ANTISKID・LIMITER の表示、BTMS の mini 形式。
- X-Plane で確かめたこと（カスタム acf、2026-10-25）：地上で脚が下りていてドアは CLOSED、空中の DN の途中で 5 つとも斜線。左胴体脚に 1 個 60 MJ を入れると 3.7 分で表示 5（琥珀）と BRAKE TEMP、右は 0 のまま。左胴体脚のタイヤ故障で 4 本が 5 psi（琥珀）と >TIRE PRESSURE。

## 15. CONFIG GEAR の条件と保持（GEAR-17 の残り、2026-11-04）

- FCOM p.1557–1558（15.20.11–12）：空中で、どれかの脚がダウンロックでなく、かつ（どれかのスラストレバーが閉で電波高度 800 ft 未満、またはフラップが着陸位置（25 以上））。スラストレバーで出たものは、レバーを進めるか脚が下りるまで残る。フラップで出たものは、脚が下りるか GND PROX GEAR OVRD を押すまで残る。p.1603 も同じ。
- 前のコード（fltCtrls）：地上でも出し、脚は X-Plane の脚の比で見て、保持が無く、GEAR OVRD が両方を消していた。
- 直したもの（`B747.45.xt.fltCtrls.lua`）：空中は PSEU（`pri_gnd` が 1 でない）、脚は PSEU の ALL GR DN（`gear/air_ground/all_gear_down`、ATA29_32 p.320）。スラストレバーの保持（800 ft を超えてもレバーが閉なら残る）とフラップの保持（2026-11-13 まではフラップを 20 に戻しても残った：下の項）を別々に持ち、GEAR OVRD はフラップの方だけを消す。地上か脚が下りると両方消える。フラップの着陸位置は前と同じく後縁 4 枚の最小が 21° 以上（25 は 22°）。
- 2026-11-13（フルレビューの SF-2＝FG-1、案 18、利用者の決め）：フラップで出たものは、フラップが着陸の範囲を出たら消える。ATA31 p.212（31-51 p.130）は「フラップが着陸の範囲、かつ脚がダウンロックでない」を原因とし、成り立たなくなれば灯・サイレン・メッセージが消えると書く。FCOM p.1558 の「脚が下りるか GEAR OVRD まで残る」とは食い違うが、内部の論理は整備マニュアルを優先する（CLAUDE.md）。フラップは後縁で見る（復行の最初の約 9 秒は鳴る）。前は、フラップ 30 からの着陸復行（フラップ 20、positive rate で脚上げ：FCTM p.205）で、脚を下ろすか GEAR OVRD を押すまでサイレンが止まらなかった。
- 離陸の抑止（FCOM p.1594–1595、notes/ATA-31-warning.md §4.4.5）：リフトオフ（PSEU の地上から空中）から、電波高度 800 ft か 140 秒の早い方まで出さない（その間は保持も立てない）。空中開始では抑止しない。ATA31 p.180 は脚上げから 140 秒と書くが、乗員に見える FCOM のリフトオフに従った。
- 資料の食い違い：ATA31 p.209–214 はスラストレバーの方を「800 ft を超えても消える」とするが、FCOM p.1558 は「レバーを進めるか脚が下りるまで」。FCOM に従った。
- GEAR-22 の残り（AIR/GND SYSTEM、GEAR MONITOR、A/G DISAGREE、PARK BRK VALVE）は、PSEU や表示の片系の故障で出るもので、故障の入口が要る。故障の窓のときに作る。

## 16. 空地判定の乗り換え（1-2 の残り、2026-11-04）

X-Plane の `sim/flightmodel/failures/onground_any`（どれか 1 輪が接地）を読んでいた所のうち、系統の論理は PSEU（§4.1、`laminar/B747/gear/air_ground/*`）に替え、シムの都合（飛行の始まりの状態づくり、物理の手当て）は X-Plane のまま残した。前から PSEU を読んでいた系統（電源、燃料、油圧、防氷、火災、エンジンの逆推力、EEC の推力、FCU、スピードブレーキ、ヨーダンパー、航法（エアデータ・IRS・GPWS・TCAS）、通信（ACP）、安全、警報）はそのまま。

| モジュール | 使い道 | 今 | 理由 |
|---|---|---|---|
| autopilot | A/T の地上、AFDS の地上（モード、ロール・ピッチの則）、VNAV の engage（空中で 400 ft より上）、FMA（地上は TO/GA だけ）、VNAV の速さの選び直し | PSEU の primary の地上 | AFDS は PRI・GND の relay（R7332・R330・R627：ATA29_32 p.299・303） |
| fms | FMC の地上・空中（推力制限、段階、経路、同調、位置の更新、flight complete、ページの入力の可否など） | PSEU の primary の地上 | FMC の relay は表に primary と alternate の両方（R121・R183・R628・R768・R769）。primary にしたのは推定 |
| fms | 空中で始めたときの A/P などの立ち上げ（`didFlightInit`） | X-Plane のまま（`simDR_xp_onGround`） | シムの都合 |
| fltInst02 | DH の reset、V1・VR の音 | PSEU の primary の地上 | 表示と音の論理 |
| fltCtrls | スピードブレーキのレバーの止め（空中で電波高度 15 ft より上） | PSEU の primary の地上 | 系統の論理 |
| fltCtrls | エンジン運転中の開始のパーキングブレーキ | X-Plane のまま | シムの都合 |
| EEC | 離陸の derate（地上か TO のモード）、着陸の後の段階の戻し | PSEU の primary の地上 | 系統の論理（R228・R628・R768・R769） |
| EEC | 止まったエンジンを地上で止めておく、低い N2 の PID、A/T のレバーの動きの速さ、型式ごとの推力と表示の式 | X-Plane のまま | X-Plane のエンジンの物理の手当てと絡む |
| manipulators・fuel・engines・srm・fltMgmt | 開始の状態（スイッチ、燃料の積み込み、安定板、トランスポンダ） | X-Plane のまま | シムの都合 |
| FDR（xtlua_fdr） | 飛行中の記録をファイルに書く | X-Plane のまま | シムの道具（機体の DFDR ではない） |
| lighting | STROBE LIGHT OFF の memo（どちらの枝も 0。資料の memo の一覧に無い） | 読むのをやめた | 不要 |
| hydraulicsmodel・autopilot・warning02（init）・electrical | bind だけで読んでいない | bind を消した | 不要 |

- 飛行の始まり：XTLua はモジュールを機体の読み込みの数十秒後に動かすので、gear の init スクリプトが、機体の読み込みと各飛行の始まりに、PSEU の air・ground を X-Plane の接地から入れておく（gear のモジュールが毎フレーム計算するまでのつなぎ）。地上の開始で FMC や AFDS が空中と取り違えないため。
- 回帰試験：モジュールを単独で読む試験は gear のモジュールが PSEU を計算しないので、`onground_any` を書く所で `laminar/B747/gear/air_ground/pri_gnd` も同じ値にした（autopilot・fms・displays・fltctrls・eec の 59 本、機械的に）。

## 17. 故障の入力（2026-11-04：故障の窓の F0、GEAR-22 の残り）

- 新しい dataref（1 で故障。init `B747.10.gear`）：`laminar/B747/gear/fail/air_gnd[2]`（[0] primary、[1] alternate の landing gear subsystem が空中の位置に固着）、`fail/position_sensor[5]`（その脚の位置の検知の片系統の故障。順は前脚、左胴体、右胴体、左翼、右翼）。前からの `fail/actuator`・`door`・`indication`・`truck_tilt`、ブレーキ・ステアリング・BTMS の故障はそのまま。
- 空中に固着した subsystem は、センサーに関係なく AIR を出す（GND は出さない）。地上では、それを読む系統が空中として動く。両方なら QRH 14.1 のとおり、逆推力・自動のスピードブレーキ・オートブレーキが働かず、手動のスピードブレーキは飛行の位置まで（各系統の論理が PSEU を読む結果：§16）。
- AIR/GND SYSTEM（advisory 5）：どちらかの subsystem が空中に固着（FCOM p.1521）。PSEU の監視（ATA29_32 p.325–328 の BITE）が見つけるとして、地上でも空中でもすぐ出す（片系統でも出すことと、すぐ出すことは推定）。
- STATUS A/G DISAGREE（139）：primary と alternate の出力の不一致が 10 秒。main battery bus・AC bus 2・AC bus 4 のどれかが無いと出さない（ATA29_32 p.338、p.341）。両方が固着すると一致するので消える。
- STATUS GEAR MONITOR（140）：位置の検知の片系統の故障（primary と alternate の位置の表示の不一致を PSEU の BITE が見つける）。表示はもう片方の系統で出たまま、MULTIPLE GEAR の表示にはしない（ATA29_32 p.666）。遅れは資料に無いのですぐ。
- STATUS GEAR TILT（141）：caution の GEAR TILT と同じ条件（ATA29_32 p.341。系統 1・4 の低圧で抑止）。
- 作らないもの：NOSE A/G DISAGREE（前脚の圧縮の検知の片系統の故障：p.338、p.341）は、片系統の前脚の検知がどの系統の論理に効くか資料に無いので作っていない。PARK BRK VALVE の STATUS は資料に見つからない。
- 試験：新しい回帰 `pseu_fail_test`（15 件）、`pseu_module_test` 20、`gear_act_module_test` 32。
- X-Plane（カスタム acf、2026-11-04）：新しい `s233_gear_failures` 17/17（成田でエンジン運転中：前脚の位置の検知の片系統で STATUS GEAR MONITOR、表示は DN のまま。alternate の固着で alternate だけ空中、AIR/GND SYSTEM、10 秒で STATUS A/G DISAGREE（SPEEDBRAKE AUTO と CPCS AIR/GND も、それぞれの系統の不一致の判定で出る）。primary も固着すると両方が空中で A/G DISAGREE は消え、与圧は飛行のモード、ANTISKID OFF・BRAKE LIMITER・>FUEL LOW CTR などが空中の論理で出る。上の EICAS と STATUS ページの写真）、回帰の `s35_gear` 29/29、`s36_gear_lock` 11/11。Log.txt に Lua の誤りなし。

## 18. tiller の軸を X-Plane の割り当てからも読む（2026-11-05：利用者の報告、別の PC のラインフライト）

- 報告：tiller の軸を割り当てたはずなのに効かず、ペダルでしか曲がらなかった。§13 の `joy_mapped_axis_avail`・`value` の 37 番（X-Plane の開発者のページの割り当ての表の「Nosewheel tiller」）は、軸を持たないので試していなかった。
- 利用者の Log.txt（X-Plane 12.4.4）の機器：Honeycomb Alpha（2 軸）、Thrustmaster T.16000M（X・Y・スライダー・Rz）、CH Throttle Quadrant（6 軸）、Saitek のラダーペダル（3 軸）。どの軸を何に割り当てたかは Log.txt に出ない（`Output/preferences/X-Plane Joystick Settings.prf` の `_joy_AXIS_use` の行）。この PC には軸が無く（`has_joystick` 0）、X-Plane で確かめられない。
- 足したこと（`B747.10.xt.steering.lua`）：`joy_mapped_axis` が何も出さないときは、ハードの軸の割り当て（`joystick_axis_assignments`）が 37 の軸を探し（2 秒ごと。500 本を毎フレームは見ない）、その生の値（`joystick_axis_values`）を、見た範囲（`joystick_axis_minimum`・`maximum`）と反転（`joystick_axis_reverse`）で -1〜1 にし、中立の ±5 % を無感帯にして使う（X-Plane の無感帯と感度の処理を通らないので自前）。`joy_mapped_axis` が動いていればそちらを先に使う。軸が見つかると、ペダルを tiller の代わりにする手当ては切れる（tiller の軸がある利用者と同じ）。ハードの軸の割り当て（「軸=割り当て」の並び）と tiller の軸の番号を、変わったときに `Output/B747_steering.txt` に 1 行書く（XTLua の print はどのログにも出ない）。tiller の割り当てが 37 でなくても、この行で利用者の割り当ての番号が分かる。
- 割り当ての番号そのものが 37 でない（X-Plane 12 の割り当ての表が変わった）なら、どちらでも見つからない。利用者の prf の行で確かめる。
- 試験：`steering_module_test` 35（軸 6 に割り当てた生の軸：中立でペダル 7°、範囲の上端で 70°、4 分の 1 で左へ半分から無感帯の分を引いた角度、反転、中立の近くは無感帯、`joy_mapped_axis` が動けばそちら）。
- X-Plane（カスタム acf、2026-11-05。この PC には軸が無い）：`s39_steering` 23/23（ペダルと tiller の dataref の回帰）。`Output/B747_steering.txt` に「joystick axes (axis=assignment): 0=2 1=1 3=4; the tiller (37) on axis nil; joy_mapped_axis_avail[37] 0」と書かれた（XTLua から io で書ける。この PC の割り当ては横 2・縦 1・推力 4）。
- （2026-11-05 の続き）利用者の報告：tiller の軸を割り当ててもペダルでしか曲がらず、ラダー（Yaw）の軸を消すと tiller の軸で曲がった。モデルは tiller を中立から動かせばペダルより優先する（p.578）ので、両方を割り当てたときに曲がらないのは、tiller の値がこちらに届いていないということ。ラダーの軸を消すと曲がるのは、X-Plane が tiller の軸をラダーとして渡し、tiller の軸が見つからないときの「ペダルを tiller の代わりに」（低速で 70°）で曲がっている、と考えられる（推測）。割り当ての番号 37 が tiller なのは FlyWithLua の見本（`get_axis_assignments.lua` の表：Pitch 1、Roll 2、Yaw 3 … Landing gear 36、Nosewheel tiller 37）でも確かめた。
- 足したこと（まだ X-Plane で確かめていない）：`Output/B747_steering.txt` に、tiller とペダルが動いたとき（0.5 秒ごと、0.1 を超える変化、1 回の読み込みで 30 行まで）の値を書く（`joy_mapped_axis[37]` の有無と値、生の軸の値と範囲と反転、使った tiller、ペダル、前輪の指令）。生の軸の範囲は比の範囲（-0.5〜1.5）のときだけ使う（X-Plane 12 は較正の前に ±9.9e9、後は機器の単位を持つことがある：この PC の joystick の設定）。反転は 0 より上で（FlyWithLua の見本：軸の番号のことがある）。`steering_module_test` 37。
- （2026-11-05 夕方）記録を広げた（まだ X-Plane で確かめていない。利用者が後で別の PC で試す）：割り当ての行に、X-Plane が「いまハードが出している」とする機能の番号（`joy_mapped_axis_avail` が 1 のもの、81 本）も書き、変わったら書き直す（1 回の読み込みで 20 行まで）。値の行は、使った tiller・ペダルのほかに、割り当てのあるハードの軸（`joystick_axis_values`）と X-Plane の処理済みの値 81 本（`joy_mapped_axis_value`）のうち、前に書いてから 0.1 以上動いたものを「moved: raw 28 0.731, mapped 3 0.120」の形で書く（最初の行は、ハードの軸を全部と、0 でない処理済みの値）。前輪は、こちらの指令、X-Plane の実際の角度（`tire_steer_actual_deg[0]`）、override の値も書く。1 回の読み込みで 60 行まで。これで、tiller が 37 とは別の番号で処理されていないか、ラダーの軸を外すと tiller の軸がラダー（3）として渡るのか、ほかのプラグインが前輪を取っていないか（XPRealistic・BetterPushback）が分かる。`steering_module_test` 41（記録の行の形も）。
- （2026-11-05 午後）利用者の 2 回目の記録（別の PC、custom 24c62649 で X-Plane を起動し直した 12:38 の回。ラダーの軸も割り当てたまま、tiller で曲がった）：
  - X-Plane は処理した tiller の値を `joy_mapped_axis_value[37]` に出しているのに、`joy_mapped_axis_avail[37]` はずっと 0 だった（軸 28 の生の値 0.859 で 0.717、0 で -1.000、0.416 で -0.078：X-Plane の無感帯と応答の曲線を通った値）。ほかの機能の avail も、Yaw（3）が 2 秒おきに 1 と 0 を繰り返すなど当てにならない（操縦輪を動かした間だけ 1・2 が出た）。avail を条件にしていたので、X-Plane の値をずっと使っていなかった。
  - 生の軸の値は較正済みの比（止めで 0.000 と 1.000、つま先ブレーキは離して -0.010）。見た範囲（`joystick_axis_minimum`・`maximum`）はこの回は 0 と 1。朝の回（同じ割り当てで効かなかった）の範囲は記録が無く、効かなかった理由は分からない（朝の版は範囲の幅が 0.1 を超えれば範囲で割っていた。X-Plane の較正前の ±9.9e9 なら値がほぼ 0.5 になり中立のまま、という推測）。
  - XTLua の配列の dataref をときどきしか読まないと、前に読んだときの値が返る（記録の行でだけ読んだ X-Plane の前輪の実際の角度が、いつも前の行の指令と同じ。TESTING.md の xpmtdatarefs.cpp の注：読むと次のフレームで X-Plane から読み直す）。値は毎フレーム読む。
- 直したこと（`B747.10.xt.steering.lua`）：tiller があるのは、avail[37] が一度でも 1、X-Plane の値が一度でも中立を外れた、または割り当てが 37 のハードの軸があるとき。X-Plane の値は毎フレーム読み、一度動いたらそれを使う（利用者の X-Plane の設定の無感帯・応答・反転が効く）。それまでは割り当てが 37 の軸の生の値（範囲で割らない比、反転、±5 % の無感帯）。軸が見つからなくても X-Plane の値が動けば tiller ありとして、ペダルを tiller の代わりにする手当ては切れる。値の記録（動いた軸の行）はやめ、割り当ての行（変わったとき、1 回の読み込みで 20 行まで）だけ残した。`steering_module_test` 44（12.4.4 の形：avail 0 で値が動く、軸 28 の生の値からの切り替え、割り当ての無い tiller）。

## 2026-11-19 の資料から（段取りの段 2。[SOURCES_2026-11-19_reports.md](../SOURCES_2026-11-19_reports.md) の担当 5・11）

- 747-100 のシミュレーター（NASA_SIM p.321–325）：転がり μ 0.015（acf の _roll_co と同じ）、ブレーキの μ 乾 0.4・湿 0.1（主脚だけ）、横力の上限 0.6 × 垂直荷重、主脚の空気ばねと減衰の曲線（strut の目安）。AFM の着陸（p.432）：anti-skid で接地から 2 秒以内にスピードブレーキいっぱいと最大のブレーキ。最大のブレーキの X-Plane での確かめ（N19-GEAR-01）。
- MMEL：飛行中の車輪制動（p.191：N19-GEAR-02）、ペダル操向が不作動なら自動 rollout の誘導が要らない進入に限る（p.194）、主脚室の火災検知が不作動なら離陸後 10 分は脚下げ（p.122）。


## 19. 最大のブレーキの効き：acf のタイヤの摩擦 1.0 → 0.65（2026-11-20：GAP N19-GEAR-01。段 3 の中）

- 資料：FCOM PI.12（p.275、PW4056、乾いた路面、フラップ 30）の MAX MANUAL の着陸距離は 250 t で 1,055 m（海面・標準・無風・4 発の逆推力いっぱい・自動のスピードブレーキ、50 ft から。空中の約 305 m を含む）、重さ 5 t ごとに +20/−15 m、VREF30 より 10 kt 速いごとに +115 m。VREF30 は 240 t で 140 kt、260 t で 146 kt（p.228）。747-100 のシミュレーターは乾いた路面の制動の μ 0.4・主脚だけ（NASA_SIM p.323・p.432：-100 の値）。
- 測り：`tests/flight/measure/gear_landing_max_manual.json`（`s340` と同じ自動着陸：245 t・フラップ 30・MCP 150 kt、オートブレーキ OFF、接地で手のブレーキいっぱい、4 発の逆推力いっぱいを 60 kt まで）。読むのは記録（`session.csv` の緯度経度）の 50 ft から接地・停止までの距離。
  - 1 回目（10:57）は、シナリオが `sim/cockpit2/controls/left_brake_ratio` を書いていた。ブレーキの系統（`B747.10.xt.brakes.lua`）が X-Plane のトウブレーキを毎フレーム上書きするので効かず、100 kt から 30 kt に 78 秒かかった。X-Plane のコマンド `sim/flight_controls/brakes_toggle_max` で踏む形に直した（押して離す 0.2 秒：Web API の 0 秒のコマンドは離しが届かない）。
- 結果（X-Plane、カスタム acf、50 ft で 150.7 kt＝VREF30 + 9 kt、244.7 t）。FCOM を速さと重さで直すと 1,055 + 106 − 16 ＝ 1,145 m：
  - 前（`acf/_brake_co` 1.0、11:30）：50 ft から停止 976 m（空中 360 m、接地から 616 m、平均 4.95 m/s²）。FCOM より 15 % 短い。減速は 130 kt で 4.9 m/s² から、止まる手前で 7.2 m/s²（0.73 g）まで増えた：低い速さで揚力も逆推力も効かない所の値が、タイヤの摩擦 約 0.75 に当たる。
  - 後（0.65、12:00）：1,146 m（空中 360 m、接地から 786 m、平均 3.87 m/s²）。減速は 4.2〜5.3 m/s²。
- 直したこと：カスタム acf の `acf/_brake_co` 1.0 → 0.65（純正も 1.0。DataRefs.txt：「Coefficient of static friction for braking and side-loading (steering)」で、横の荷重（操向）にも効く）。**推定**：FCOM の距離に合う値を、1 回の比べから比例で選んだ（-100 の μ 0.4 は主脚だけの制動の値で、X-Plane の係数とは同じでない）。控え `D:\747-400-local-assets\acf_backup\747-400_custom.acf.20261120_before_brake_co`。見た目の項目ではない（外観の写真は前後で同じ：`aero_exterior_ground`）。
- 回帰（X-Plane）：`s38_rto` は 2 回目（70 kt で中止）が「30 秒で止まらない」で落ちた。シナリオが Web API の上限の 10 秒だけ `brakes_max` を押し、離した後はアイドルで転がり続けたため（止まるのに 10 秒より長くかかるようになった）。`brakes_toggle_max` で止まるまで踏み続ける形に直した。1 回目（95 kt の RTO、オートブレーキ RTO）は止まるまで 13.5 秒（前は 8.9 秒）。
- ほかに見たこと（直していない）：`s340` のオートブレーキ 2 の着陸は 50 ft から 2,382 m（摩擦を変える前 2,367 m：オートブレーキの減速の目標 5 ft/s²（ATA29_32 p.503）で決まり、変わらない）。FCOM の AUTOBRAKE 2 を速さと重さで直すと 2,188 m で 9 % 長いが、そのうち約 55 m は空中の距離（自動着陸の 360 m と FCOM の約 305 m）の差。目標は整備資料の値なので変えない。
- 直した後の X-Plane：`s38_rto` 12/0（2 回目は止まるまで踏む形）、`s243_failure_arm` 35/0（40 kt からの手のブレーキ 10 秒で止まる）。

## 20. RTO を手で止めたとき・掛からなかったときの AUTOBRAKES（WARN-2、2026-11-23 の段 4 のレビュー）

- 指摘：RTO のオートブレーキが掛かった後、ペダル・推力レバー・スピードブレーキで止める（disable）と、AUTOBRAKES が出なかった。85 kt より上でペダルを踏んだまま推力レバーを閉じたとき（掛からない）も出なかった。§12 の「作らなかったもの」に「RTO の開始で故障・手動の override」（弁と圧のモデルが無い）とあったが、要る状態（ラッチ、アイドル、掛かっているか）はモデルが既に持っていた。
- 資料：
  - FCOM p.1521 (14.30.1)：AUTOBRAKES は「RTO initiated above 85 knots and autobrake has not been applied」でも出る。
  - ATA29_32 p.528 (32-42 p.32)：disable は弁の電源だけを切り、セレクターのラッチコイルの電源は残す。「RTO が始まりブレーキが掛からないとき」に故障の表示。p.530 (p.34)：AUTOBRAKES の条件に「RTO initiated but manually overridden」。
  - ATA29_32 p.527 (p.31) の図：RTO の適用は、ラッチ（85 kt 超の車輪速）と推力レバー retard の AND に、故障なしとペダルのスイッチが踏まれていないことを AND したもの。p.529 (p.33) の図：disable の論理は「RTO の適用が起きた後」だけ。
- 直したこと（`B747.10.autobrake_model.lua`）：「RTO の開始」を、適用の論理の前半（ラッチと推力レバー 4 本のアイドル）と読み、それでブレーキの指令が無いときに、RTO のセレクターで地上なら AUTOBRAKES を出す。disable の後（ペダル・レバー・スピードブレーキ）と、ペダルで掛からない間の両方。推力レバーを進める（地上滑走）と「開始」でなくなり消え、戻すとまた出る（ラッチはセレクターが RTO の間残る）。セレクター OFF で消える。
- 直さなかったもの：
  - memo の AUTOBRAKES RTO は、disable の後も残す（前のまま）。FCOM p.1522 (14.30.2) の memo の条件は「Autobrake RTO selected」、ATA29_32 p.530 もセレクタースイッチの位置で、disable はセレクターを RTO に残す（p.528）。レビューの案の「memo を消す」は資料と合わない。
  - セレクターを触らずに 2 回目の RTO が掛からないこと（前のまま）。disable がいつ解けるかは資料に無い。図（p.524 (p.28)・p.529）では RTO の回路の電源はセレクターのラッチから来るので、セレクターが RTO の間は残ると読める（推定）。今は AUTOBRAKES が出るので、乗員には分かる。解くかどうかは利用者への問い。
- 試験：`tests/gear/autobrake_model_test.lua`（ペダルで外した後の AUTOBRAKES と memo、ペダルを離しても残る、レバーを進めると消え戻すと出る、OFF で消え RTO を選び直すと出ない。ペダルを踏んだまま 100 kt で中止すると掛からず AUTOBRAKES、離すと掛かり消える）。直す前のコードでは 4 件が落ちる。
- X-Plane の確かめ：新しい `tests/flight/scenarios/s370_rto_override.json`（RJAA 34L、s38 と同じ形。`laminar/B747/CAS/advisory_status[17]` と `memo_status[7]`）。

## 21. 輪止め（チョーク）を入れるのは地上で止まっているときだけ（2026-11-24：段 4 のレビューの NAV-3。利用者の決定「勧めどおり全部」。worktree `D:/b747_cd_fix`）

- 指摘：CDU の GROUND HANDLING の L2 と、シムの地上作業の窓のボタン（`laminar/B747/gear/chocks_toggle`）で、空中でも滑走中でも輪止めが入った。輪止めはブレーキのモデルで駐機ブレーキの扱いになる（`B747.10.brake_model.lua`）ので、離陸の滑走で入れると止まる。
  - 電源車（GPU）には、地上で止まっているときだけつなぐ守りがある（`B747.03.xt.electrical.lua` の `ELEC_GPU_STANDING_MS`）。
- 資料：無い（シムの便利機能）。
- 直し（**推定**）：`B744.fms.pages.lua` の `B747_fms_toggle_chocks`。
  - 入れるのは、地上（FMS の地上の判定：PSEU の `pri_gnd`）で、対地 1 m/s 未満のときだけ（GPU と同じ値）。
  - 外すのはいつでもできる。
- 試験：`tests/fms/wb_window_fmc_test.lua` に 4 件（41 件）。
  - 5 m/s では入らない、空中では入らない、地上で止まっていれば入る、滑走中でも外せる。
  - 直す前のコードでは 1 件が落ちる。

## 22. 脚上げのときの車輪の制動（de-spin）：作らない（2026-12-04：GAP N19-GEAR-02。worktree `D:/b747_n19_misc`）

- 資料：
  - ATA29_32 p.400 (32-41 p.20)：de-spin の作動筒は代替の metering valve（内側）に付き、脚のレバーを UP にすると系統 4 の圧で押され、系統 1 の減圧した圧をブレーキに送って、脚上げの間に車輪の回転を止める。p.390 (32-41 p.10)：胴体脚と翼脚の上げの間の制動は系統 1。
  - MMEL p.191 (32-41-4 Inflight Wheel Braking System)：不作動で出発してよいのは、離陸性能を脚下げで出し、離陸の後 2 分以上脚を下げたままにするとき（乗員の手順だけ。表示は無い）。
  - 減圧の値、どこで終わるか（レバー OFF か、ドアの閉か）は資料に無い。前脚は対象でない（ブレーキが無い）。
- X-Plane で車輪の回転を変えられるか（`Resources/plugins/DataRefs.txt`）：
  - 車輪の回転（`sim/flightmodel2/gear/tire_rotation_speed_rad_sec`・`tire_rotation_rate_rad_sec`・`tire_rotation_angle_deg`）は書けない（読むだけ）。止めるには X-Plane のブレーキを掛けるしかない。
  - 左右のブレーキ（`sim/cockpit2/controls/left_brake_ratio`・`right_brake_ratio`）は、操縦室のブレーキペダルの絵がそのまま動く（`objects/747_cockpit/Cockpit_Accy.obj` のペダルの回転が、この 2 つで 0〜15°）。脚上げのたびにペダルが踏まれて見える。
  - 駐機ブレーキ（`sim/cockpit2/controls/parking_brake_ratio`）は、ブレーキの系統が駐機ブレーキの保持（閉じ込めた圧）と輪止めに使っている（§2.4、§21）。空中で X-Plane のブレーキが車輪を止めるか、`brake_absorbed_J`（ブレーキの温度のモデル `B747.10.btms_model.lua` が読む）にどれだけ熱が入るかは、X-Plane で確かめないと分からない。
- 回転が効く所：外の 3D の車輪の回転（`objects/747_exterior/Exterior_Gear1.obj`・`Exterior_Gear2.obj` の `tire_rotation_angle_deg[0]〜[4]`）と、前脚の回転で鳴る音（`.snd` の rattle：前脚は de-spin の対象でない）だけ。X-Plane の空中の車輪は飛び方に効かない。系統（油圧の流量、EICAS、ブレーキの圧の計器）にも出ない。
- 判断：作らない。
  - 実機で見えるのは、外から見た主脚の車輪が脚上げの間に止まることだけで、3D は対象外（CLAUDE.md）。
  - 作るには X-Plane のブレーキを空中で掛けるしかなく、ペダルの絵が動くか、駐機ブレーキの使い方を変えることになる。減圧の値も資料に無い（推定になる）。
  - 作るなら、故障の窓の「飛行中の車輪の制動」（MMEL p.191）と一緒に、ブレーキのモデル（`B747.10.brake_model.lua`）に de-spin の出力（レバー UP、系統 4 の圧、系統 1 の圧）を足し、X-Plane には駐機ブレーキの比で渡す形（ペダルを動かさない）。X-Plane で、車輪が止まるか、ブレーキの温度が上がりすぎないか、駐機ブレーキの見た目と PARK BRAKE SET に出ないかを見る。
- 利用者の判断（2026-12-04「そこら辺はやらなくていいや」）：見た目だけの de-spin（外の 3D の車輪の回転だけを止めるもの）も作らない。

## 23. 故障の窓に足した品目（N19-FAIL-01、2026-12-04）

故障の窓（`plugins/b747_fms_bridge/failures.txt`）の 32 章の終わりに、群 GEAR LEVER AND PEDAL STEERING を足した（前の行はずれない）。

- **GEAR LEVER LOCK (STAYS LOCKED)**（`laminar/B747/gear/fail/lever_lock`）。脚レバーのロックのソレノイドがラッチのまま：空中でトラックが傾き胴体脚が中立でも、レバーは OFF で止まる（FCOM p.1512、ATA29_32 p.224）。LOCK OVRD を押している間は外れる（MMEL p.188 (32-31-1)：ソレノイドがラッチの位置で、override が効けば使えなくてよい）。
  - 書く所：`B747.10.xt.gear.lua` の `B747_set_gear_handle_lock()`。試験：`tests/gear/gear_lever_lock_fail_test.lua`。X-Plane：s488。
- **RUDDER PEDAL STEERING (INOPERATIVE)**（`laminar/B747/gear/fail/pedal_steering_inop`）。どちらの interconnect actuator もペダルのステアリングの機構をつながない：ペダルで前輪は曲がらず、tiller は効く（ATA29_32 p.578、p.580：どちらか一つでつながる。MMEL p.194 (32-51-1)）。STATUS PEDAL STEERING も出す（p.600：actuator がつなげない故障）。
  - 前からある `gear/fail/pedal_steering` は actuator 一つの故障（もう一つでつながるのでペダルは効き、STATUS だけ）。窓の名前を「RUDDER PEDAL STEERING」から「PEDAL STRG ACTUATOR (ONE)」に変えた。
  - ペダルを tiller の代わりにする手当て（実機ではない）は、故障のとき tiller の分だけ残す（止まって 70°、30 kt で 0：推定）。
  - autoland の rollout で A/P の方向舵の指令も前輪に効かなくなる（`flt_ctrls/rudder_input` を通るため）。
  - 書く所：`B747.10.steering_model.lua`、`B747.10.xt.steering.lua`。試験：`tests/gear/pedal_steering_fail_test.lua`。X-Plane：s487。

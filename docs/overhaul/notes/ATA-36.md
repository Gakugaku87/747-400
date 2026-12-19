# ATA 36 Pneumatic（抽気）調査メモ

2026-10-23 調査。対象コードは `overhaul`（041c9ffa）。出典の書き方は REFERENCE_INDEX.md に従う。

## 1. 概要

- 対象: エンジン抽気（IP/HP ポート、HPSOV、PRV、プレクーラー/FAMV、PRSOV）、左・中央・右のダクトと隔離弁（L/R ISLN）、APU 抽気、地上空気、ダクト圧の表示、過熱・過圧・ダクトリーク、エンジン始動用の空気、ECS synoptic の抽気部分、関係する EICAS メッセージ。
- 対象外: パック弁から先（パック、温度、与圧）は ATA 21、NAI・WAI の弁と防氷は ATA-30.md、始動弁とスターター本体は ATA 80 の担当。境界の取り合いは §5 に書く。
- 用語: FCOM の「engine bleed air valve」は整備資料の PRSOV（pressure regulating and shutoff valve）、「HP bleed valve」は HPSOV。本メモは整備資料の略号を使う。
- 使った資料:
  - FCOM 2.10 p.575–586、2.40 p.611–617、2.50 p.619–622。関連で 7.13 p.862–864、7.14 p.867、7.20 p.879・p.893、7.30 p.895–897、7.40 p.902、SP.7 p.183、NP p.104–110・p.123–126、PI p.261–263・p.300・p.358–360、0.1 p.5。
  - ATA30_32_35_36 p.3–148（E&M 36-00 / 36-10 / 36-20）。IP/HP を 8th/14th stage、PRV 97 psig、過圧 110 psig とし、ファンケースの GND SVC スイッチで逆推力へ空気を送る記述がある。CF6-80C2 機の資料と推定（PW 機の LH36 は 8th/15th、64 psig、76 psig）。
  - LH36 p.3–105（PW4000 機）。
  - ATA26_28 p.277–286（26-18 主翼前縁・ストラットの過熱検知。BLD DUCT LEAK の出どころ）。
- FCOM の effectivity は 109 = PW 旅客機、405 = PW 改造貨物機、570 = GE 貨物機 (FCOM p.5 (0.1.1))。シムの機体は旅客機なので、機体側の項目は 109、エンジン側の項目（逆推力、ポート段数、補正表）はエンジン型式で選ぶ（この扱いは推定）。RR は資料なし。

## 2. 構成

### 2.1 エンジン側（4 基とも同じ）

| 部品 | 働き | 根拠 |
|---|---|---|
| IP / HP ポート | PW: IP = 8th stage 2 か所、HP = 15th stage 3 か所。E&M（CF6 と推定）: 8th / 14th。低出力では HP、高出力では IP を使う | LH36 p.28 (36-10)、ATA30_32_35_36 p.6 (36-00)、FCOM p.611 (2.40.1) |
| IP check valve | HPSOV が開のとき HP 空気が IP 段へ逆流するのを防ぐ | LH36 p.42 (36-10) |
| HPSOV と制御器 HPSOVC | 開閉だけの弁（5.5 in、ばねで閉、サーボ圧 14 psi 以上で開）。HP 圧が切替圧に達すると閉じて IP 運用になる | LH36 p.30–40 (36-10) |
| PRV と制御器 PRVC | プレクーラー入口の圧力を制限。PW: 64±5 psig（59 以下で全開、69 超で全閉）。E&M: 97 psig。始動中は閉 | LH36 p.44–54、ATA30_32_35_36 p.64 (36-10) |
| プレクーラー・FAMV・FATS | ファン空気で冷やす。出口 177°C を目標に、160–193°C の間で FAMV が開度を調節 | LH36 p.56–62 (36-10) |
| 過熱スイッチ | プレクーラー下流 >243°C/470°F が 5 s 続くと ASCTU がラッチし HPSOV・PRV を閉じる | LH36 p.98–100 (36-20) |
| 過圧スイッチ・圧力センサー | プレクーラー出口。PW >76 psig、E&M >110 psig | LH36 p.96 (36-20)、ATA30_32_35_36 p.114 (36-10) |
| PRSOV（FCOM の engine bleed air valve） | ストラット内で主翼ダクトの入口。6 in、ばねで閉。スイッチで開閉、下流を 45 psi に調圧、温度制限、逆流防止、始動時の逆流許可。閉リミットスイッチが OFF 灯を点ける | LH36 p.64–76 (36-10)、ATA30_32_35_36 p.92–104 (36-10) |
| NAI の取出し | PRV・プレクーラーの下流、PRSOV の上流 | FCOM p.615 (2.40.5) の図、FCOM p.632 (3.20.2) |
| 始動弁（ATA 80） | PRSOV を逆向きに通ったダクトの空気をスターターへ送る | FCOM p.612 (2.40.2)、p.879 (7.20.9) |
| GE だけ | 逆推力は同じエンジンの抽気で動く | FCOM p.893 (7.20.23) |

### 2.2 ダクト

- 左（エンジン 1・2）、中央（クロスオーバー）、右（エンジン 3・4）の 3 区画。L ISLN・R ISLN（7 in、115V AC モーター駆動の蝶形弁）で区切る。通常は両方とも開 (FCOM p.613 (2.40.3)、ATA30_32_35_36 p.20 (36-00))。
- 区画ごとの主な消費先 (FCOM p.611 と p.615 の図、LH36 p.4 (36-00))
  - 左: パック 1、左の LE フラップ駆動、左 WAI、エンジン 1・2 の始動と NAI 側。油圧 1 の ADP（FCOM p.614 の「demand pump one or four」と図の左右対称から推定）
  - 中央: パック 2、トリムエア、後方貨物室加熱、貨物室煙検知、飲料水タンク加圧、APU、地上接続口
  - 右: パック 3、右の LE フラップ駆動、右 WAI、油圧 3・4 リザーバー加圧、油圧 4 の ADP、エンジン 3・4
  - TAT プローブの吸引（aspiration）にも抽気を使う (ATA30_32_35_36 p.4 (36-00))。どの区画からかは資料に記載なし
- ダクト圧トランスミッター 2 個（L、R）は各 ISLN のエンジン側（主翼側）にある (LH36 p.10 (36-00)、LH36 p.94 (36-20)、FCOM p.615 の図)。APU だけで両 ISLN が閉なら L/R とも 0 を示す (LH36 p.94)。
- APU: APU isolation valve（7 in、115V AC モーター）→ APU check valve → 中央区画 (LH36 p.80–82 (36-10))。
- 地上空気: 3 in の接続口 2 個（check valve 付き）が中央区画につながる (LH36 p.84 (36-10)、FCOM p.613)。

### 2.3 電源と制御

| 対象 | 電源 | 根拠 |
|---|---|---|
| ASCTU（2 チャンネル。エンジンごとの制御カード 4 枚） | 28V DC bus 1–4（CB: AIR SUPPLY CONT ENG 1–4） | LH36 p.90–92 (36-00) |
| HPSOVC・PRVC・PRSOV の開閉ソレノイド | 28V DC、0.5 s パルスのラッチ式。電源が切れても直前の状態を保つ | ATA30_32_35_36 p.54・p.68・p.100、LH36 p.74 |
| L ISLN / R ISLN | 115V AC bus 1 / bus 3 | LH36 p.87 (36-10) |
| APU isolation valve | 115V AC bus 2、制御は 28V DC bus 2 | LH36 p.89 (36-10) |

- ASCTU は P5 の bleed air control module（M7328）のスイッチ、エンジン火災スイッチ、NAI スイッチ、始動スイッチ、始動弁位置、逆推力、空地を受けて弁に指令を出し、SYS FAULT 灯と EICAS へ出力する (LH36 p.6・p.90)。
- ASCTU の一部が無電源になると、どの DC bus でも ENG n AUTOSTART（caution）、DC bus 1 で BLEED ASCTU A、DC bus 3 で BLEED ASCTU B（status）が出る (LH36 p.92)。

## 3. 操作と表示

### 3.1 P5 の Bleed Air Control（FCOM p.575–576 (2.10.23–24)）

| 操作子・灯 | 動作 |
|---|---|
| L / R ISLN スイッチ | ON（バー表示）で弁開、off で閉。スイッチがモーターを直接動かす (LH36 p.14) |
| ISLN VALVE 灯（琥珀） | 弁位置とスイッチ位置が不一致。移動中も点灯 (LH36 p.78) |
| APU bleed スイッチ | ON: APU RUNNING メモが出ているときに開指令。off: 閉 |
| APU VALVE 灯（琥珀） | APU 弁の位置が指令と不一致、または移動中 (FCOM p.576、LH36 p.14) |
| ENGINE BLEED 1–4 スイッチ | ON: 始動時に PRSOV を開く。抽気圧があれば PRSOV・PRV・HPSOV をシステムロジックで開く。off: 3 弁とも閉。ただし off でも NAI ON なら PRV は開く（過去・現在の過熱、始動弁が閉でない、HPSOV failed open のときを除く）。GE は逆推力でも HPSOV と PRV が開く（過熱、始動弁未閉を除く） |
| ENGINE BLEED OFF 灯（琥珀） | PRSOV が閉 (FCOM p.576、LH36 p.68) |
| SYS FAULT 1–4（琥珀） | 抽気過熱、抽気過圧、HPSOV が閉指令なのに開、PRV が閉指令なのに開 (FCOM p.575) |

- PW の SYS FAULT 条件 (LH36 p.12): HPSOV が開指令で開かない、HP 段 >127 psi で HPSOV が閉じない、PRV の開閉が指令と不一致（それぞれ 5 s。LH36 p.53 の図）、始動弁が閉でないのに PRV 開、>243°C、>76 psi。
- ENGINE BLEED スイッチを off から ON にすると故障検知（過熱ラッチ）がリセットされる (FCOM p.612 (2.40.2))。
- 現コードとの対応: `laminar/B747/button_switch/position` の [75] L ISLN、[76] R ISLN、[77]–[80] ENG BLEED 1–4、[81] APU。灯は `laminar/B747/annunciator/brightness_ratio` の [72]/[73] ISLN VALVE、[74] APU VALVE、[75]–[78] OFF、[118]–[121] SYS FAULT、[122]–[125] 始動灯（B747.90.xt.lighting.lua:1829-1835、1904-1913）。

### 3.2 始動スイッチ（抽気に関わる部分）

- Pull（autostart ON）: 始動弁を arm、PRSOV を開。Pull（autostart OFF）: 始動弁を開、PRSOV を開。50% N2 でスイッチが戻り、始動弁と PRSOV が閉じる (FCOM p.862 (7.13.4))。始動灯は始動弁が開で点灯 (FCOM p.864 (7.13.6))。
- autostart では燃料制御スイッチを RUN にすると EEC が始動弁を開く (FCOM p.879 (7.20.9))。

### 3.3 ECS synoptic の抽気部分

- 表示要素 (FCOM p.577–581 (2.10.25–29)、LH36 p.16–18 (36-00))
  - ダクト圧 L/R: 12 psi 以上は白、11 psi 以下は琥珀 (FCOM p.578)。LH36 p.18 は「11 psi 以上白、11 未満琥珀」と書く。乗員表示なので FCOM に従う。
  - エンジン弁（PRSOV）の記号: 開は緑で流れバー付き。OFF 白 = 閉でスイッチ off、または閉でスイッチ ON かつエンジン停止。OFF 琥珀 = 閉、スイッチ ON、エンジン運転中（N2 >50%）(LH36 p.16)。
  - ISLN・APU 弁の記号: 開と閉は白、空気が流れていれば緑の流れバー、移動中は琥珀 (LH36 p.16)。
  - 流れバー: 空気源と、空気を使う系統が同時に ON のとき表示。実際の流量ではなく、弁位置・スイッチ位置・パック状態から作る表示 (FCOM p.576、LH36 p.16)。
  - EXT AIR: APU もエンジンも止まっていて、パックが動いているかダクトが加圧されているとき。外部空気を外したあともしばらく残る (FCOM p.578)。LH36 p.18 は「APU 弁と全 PRSOV が閉で、ダクト圧センサーが圧力を感じている」。
  - NAC TAI・WING TAI の流れは ATA-30.md。
- 現在の acf の ECS synoptic（`laminar/B747/dsp/synoptic_display` = 5、747-400.acf:135168 から）
  - エンジン区間の流れ: `laminar/B747/air/engineN/bleed_air_psi` > 11
  - エンジン弁の記号: `laminar/B747/air/engineN/bleed_valve_pos` > 0.5 で開、< 0.5 で閉（白と琥珀の区別なし）
  - ダクト圧 LED: `duct_pressure_L/R` < 12 で琥珀、> 12 で白（12.0 ちょうどではどちらも出ない）
  - 左右区間の流れ: `duct_pressure_L/R` > 5.01、中央区間: `duct_pressure_C` > 5.01、APU 区間: `duct_pressure_C` > 0.01
  - ISLN・APU 弁の記号: `isolation_valve_L/R_pos`・`apu/bleed_valve_pos` の 0–1 で 0–90° 回転
  - EXT AIR の要素、琥珀の OFF・移動中の記号は acf に無い

### 3.4 主 EICAS のダクト圧ブロック

- ダクト圧、客室高度、変化率、着陸高度、差圧は、着陸高度 MAN、客室高度が注意/警告域、差圧が注意/警告域、または二次 EICAS で ECS か ENG synoptic を選んだときに出る (FCOM p.585 (2.10.33))。E&M は「二次エンジン表示、ECS synoptic、ECS 整備ページを選ぶと出て、ほかを選ぶと消える」(ATA30_32_35_36 p.128 (36-20))。
- ダクト圧の色は 3.3 と同じ (FCOM p.585)。
- acf（747-400.acf:124703-124781）: `laminar/B747/air/pressurization/EICAS1_display_status` = 1 で表示。L/R の LED は < 11 で琥珀、> 11.01 で白。右の白 LED の表示条件が `duct_pressure_L` を参照している（747-400.acf:124780。カスタム acf も同じ）。

### 3.5 EICAS メッセージ

| メッセージ | レベル | 条件 | 根拠 |
|---|---|---|---|
| BLD DUCT LEAK L, C, R | Caution（beeper） | 左・中央・右区画の抽気リークまたは過熱 | FCOM p.619 (2.50.1)、ATA26_28 p.286 (26-18)（L/R は主翼前縁・ストラットの温度スイッチ） |
| BLD 1–4 OVHT/PRV | Advisory | 抽気過熱、または PRV failed closed | FCOM p.619、LH36 p.100 |
| BLEED 1–4 | Advisory | 抽気過圧、または HPSOV か PRV が閉指令で閉じない | FCOM p.619、LH36 p.8・p.46・p.96 |
| >BLEED 1–4 OFF | Advisory | ENGINE BLEED off、エンジン運転中（LH36 は N2 >50%）、PRSOV 閉 | FCOM p.619、LH36 p.68 |
| BLEED HP ENG 1–4 | Advisory（beeper） | HPSOV failed closed | FCOM p.619 |
| BLEED ISLN L, R | Advisory（beeper） | ISLN のスイッチと弁位置の不一致が 10 s 以上 | FCOM p.619、ATA30_32_35_36 p.22 (36-00) |
| >BLEED ISLN APU | Advisory | APU 弁の位置が指令と不一致（10 s 以上） | FCOM p.619、ATA30_32_35_36 p.28 |
| APU RUNNING | Memo | APU セレクター ON かつ APU N1 >95% | FCOM p.902 (7.40.4) |

- STATUS（二次 EICAS、整備向け）: BLEED ASCTU A/B（20 s 遅延）、BLEED HP ENG n（60 s）、BLEED OVPRESS n、BLEED PRV ENG n（125 s）、BLEED FAMV ENG n、BLEED n OVHT（60 s）、BLEED ISLN L/R/APU、ENG n START VLV (ATA30_32_35_36 p.16・p.58・p.72・p.84・p.90、LH36 p.68・p.92)。
- 名前の違い: E&M は「BLEED 1 OVHT」(ATA30_32_35_36 p.90)、FCOM は「BLD 1 OVHT/PRV」。FCOM に従う。
- 警報モジュールの表（B747.87.xt.warning.lua:114-116、208-228）には FCOM 2.50 に無い「BLEED LOSS L/R」(223-224) もある。
- ATA 80 側の関連: ENG n START VLV（始動弁位置と指令の不一致）、STARTER CUTOUT n（始動弁が閉じない）(FCOM p.902)。

## 4. 内部ロジック

### 4.1 エンジン抽気の弁ロジック（1 基分）

入力: ENGINE BLEED スイッチ、エンジン火災スイッチ、NAI スイッチ、始動スイッチ、始動弁位置、逆推力（GE のみ）、過熱ラッチ、HP 段圧、高度、ダクト（下流）圧。

1. 過熱ラッチ: プレクーラー下流 >243°C が 5 s 続くとセット。ENGINE BLEED を off→ON（または ON→off→ON）でリセット。温度が下がっても自動では戻らない (LH36 p.100、FCOM p.612、ATA30_32_35_36 p.19 の注記)。
2. HPSOV（開閉だけ）
   - 開指令 = スイッチ ON（GE は逆推力展開でも）かつ火災スイッチ NORMAL かつ過熱ラッチなし (LH36 p.26・p.34、ATA30_32_35_36 p.54)。
   - 開指令があっても HP 圧が切替圧以上なら閉じる（IP 運用）。PW: 105±5 psig（27,000 ft 以下）、27,000→42,000 ft で 77 psig（LH36 p.8）または 74 psig（LH36 p.30）まで直線に下がり、42,000 ft 超はその値で閉。E&M: 105 psig@27,000 ft → 71 psig@45,000 ft (ATA30_32_35_36 p.50)。
   - スイッチ off で NAI ON のとき HPSOV は閉のまま、IP 空気だけになる (FCOM p.632 (3.20.2)、ATA30_32_35_36 p.19)。
3. PRV（調圧）
   - 開指令 = (スイッチ ON または NAI ON) かつ火災スイッチ NORMAL かつ過熱ラッチなし かつ始動弁が閉になってから 15 s 経過。スイッチ off・NAI ON のときは HPSOV の閉を確認してから (LH36 p.48・p.53 の図、ATA30_32_35_36 p.68)。GE は逆推力でも開 (FCOM p.576)。
   - 始動弁が閉でないあいだは閉 (FCOM p.612、LH36 p.26)。
   - 開のときは PW で 64±5 psig に調圧 (LH36 p.54)。
4. PRSOV（engine bleed air valve）
   - スイッチ ON（火災スイッチ NORMAL）でラッチ式ソレノイドが「有効」になり、空気圧で開く。作動に最低 10 psi、30 psig で全開 (LH36 p.74、ATA30_32_35_36 p.94)。スイッチ off と火災スイッチで閉 (LH36 p.74)。
   - 下流を 45 psi（30–50 psi）に調圧 (LH36 p.64)。
   - 温度制限: PW は 220°C で閉じ始め 232°C でほぼ全閉。E&M は 405°F（207°C）で閉じ始め 450°F（232°C）で全閉し OFF 灯。始動中は働かない (LH36 p.64、ATA30_32_35_36 p.94)。
   - 逆流防止: 下流（ダクト）圧が上流（エンジン）圧を 0.13 psi 上回ると閉じる (LH36 p.76)。APU・地上空気・他のエンジンのほうがダクト圧が高ければ閉じる (FCOM p.612)。
   - 始動時の逆流許可: スイッチ ON・火災スイッチ NORMAL・始動スイッチ pull で逆流ソレノイドが働き、ダクト圧で開いて始動弁へ空気を送る（LH36 は「始動弁が閉でない」で働くと書く）(LH36 p.64・p.74、ATA30_32_35_36 p.100)。このあいだ PRV は閉、温度制限と逆流防止は働かない (FCOM p.612、LH36 p.76)。
   - 50% N2 で始動弁が閉じると逆流許可が終わり、その 15 s 後に PRV が開いて通常の運用に戻る (FCOM p.612、LH36 p.48)。
   - 始動弁が閉じないときは PRV と PRSOV が閉のままでスターターへの空気が止まり、そのエンジンの NAI も使えない (FCOM p.612)。
5. 過熱のとき: HPSOV・PRV が閉 → PRSOV は上流圧を失って閉 → OFF 灯、SYS FAULT、BLD n OVHT/PRV (LH36 p.100)。
6. 過圧: PW は >76 psig が 5 s（一部の機体は 65 s。改修 ASCTU は 60 s 遅延リレー付き）続くと SYS FAULT と BLEED n。弁の動作は変えない (LH36 p.96・p.102)。E&M は 110 psig、60 s + 5 s (ATA30_32_35_36 p.114)。全パック OFF の離陸で出ることがある (LH36 p.102)。

E&M の弁状態表（ATA30_32_35_36 p.19 (36-00)）の要約（O = 開、C = 閉）

| 条件 | HPSOV | PRV | PRSOV | 灯 |
|---|---|---|---|---|
| スイッチ ON、アイドル | O | O | O | |
| スイッチ ON、離陸出力 | C | O | O | |
| スイッチ off | C | C | C | OFF |
| スイッチ ON、過圧 | C/O | O | O | SYS FAULT |
| スイッチ ON、過熱 | C | C | C | SYS FAULT（ラッチ）、OFF |
| スイッチ ON、NAI ON | C/O | O | O | |
| スイッチ off、NAI ON | C | O | C | PRV は HPSOV 閉の確認後 |
| 過熱中に NAI ON（スイッチ ON/off とも） | C | C | C | SYS FAULT（ラッチ）、OFF |
| スイッチ ON、逆推力（GE） | O/C | O | O | 低出力では HPSOV 開 |
| スイッチ off、逆推力（GE） | O/C | O | C | 同上 |
| スイッチ ON、火災スイッチ | C | C | C | OFF |
| スイッチ ON、始動中 | C | C | O | |
| スイッチ off、始動中 | C | C | C | OFF（ダクトから始動できない） |

### 4.2 ダクトと圧力

- 区画は §2.2 のとおり。ISLN が開なら隣の区画とつながる。L/R の表示は主翼側の区画の圧力 (LH36 p.94)。
- 圧力の源: 各エンジンの PRSOV 下流（最大 45 psi で調圧、30–50 psi）、APU、地上空気。逆流は check valve（APU、地上）と PRSOV の逆流防止で止まる (FCOM p.612–613)。
- 量の手がかり（モデルの調整目標）
  - FCOM の例示値は 30 psi (FCOM p.585)、LH36 の例示は 28 psi (LH36 p.18)。
  - APU は全パックを動かせるが、エンジン始動中は除く。飛行中は 1 パックまで、15,000 ft 以下 (FCOM p.895 (7.30.1))。
  - 地上空気での始動はダクト圧 30 psi 以上（気圧高度 1,000 ft ごとに 1 psi 減）(FCOM p.183 (SP.7.1))。
  - クロスブリード始動では、運転中のエンジンを約 70% N2 まで上げる (FCOM p.183)。アイドルの抽気では始動できない前提と読める（推定）。
  - 始動時はパックを 2 つか 3 つ OFF にする (FCOM p.123 (NP.21.29))。
  - 左右どちらかの区画を隔離したら、残る 2 エンジンの推力を確保するためパックは最大 1 つ (FCOM p.614 (2.40.4))。
  - APU 抽気時の具体的なダクト圧、アイドル時のダクト圧は資料に記載なし。
- 区画を隔離したときの影響 (FCOM p.614)
  - 中央: 後方貨物室加熱を OFF（逆流防止）、全温度ゾーンがトリムエア無しのバックアップ制御、飲料水加圧と貨物室煙検知は使えない。
  - 左/右: その側の LE フラップは電動（secondary）、ADP 1 または 4 を OFF にする（進入中の HYD PRESS DEM を避ける）、パックは最大 1 つ。

### 4.3 隔離弁（L/R ISLN）

- スイッチの ON/off がそのまま 115V AC モーターの開閉指令（L は AC bus 1、R は AC bus 3）(LH36 p.86–87)。
- VALVE 灯: 移動中、またはスイッチと位置が不一致。EICAS（BLEED ISLN L/R）は不一致が 10 s 以上続いたとき (ATA30_32_35_36 p.22)。
- 移動時間、電源喪失時の位置は資料に記載なし（モーター弁なので位置を保持すると推定）。

### 4.4 APU 抽気

- 開く条件: APU bleed スイッチ ON、APU セレクター ON か START（APU start latch relay）、APU 火災スイッチ NORMAL、APU N1 95% 以上 + 2 s (LH36 p.88–89 (36-10))。FCOM は「APU RUNNING メモが出ているとき開指令」(FCOM p.575)、APU RUNNING は APU セレクター ON かつ N1 >95% (FCOM p.897 (7.30.3)・p.902)。LH36 p.80 には「APU N1 100%」の記述もあるが、同書の回路説明（p.88）の 95% + 2 s を採る。
- 閉じる条件: 上の条件が一つでも欠けたとき。APU セレクター OFF で APU 抽気弁はすぐ閉じ、APU は 60 s 無負荷で冷却してから止まる (FCOM p.897、p.867 (7.14.1))。
- APU の抽気ダクトには過熱（リーク）検知があり、それで APU が止まると再始動できない (FCOM p.613)。
- VALVE 灯は移動中か指令と不一致。>BLEED ISLN APU は 10 s 以上の不一致 (ATA30_32_35_36 p.28、LH36 p.80)。
- APU 側の遅い・固着した可変案内翼の検出で APU 制御器が APU 弁を閉じ、ダクト圧が 0 になる事例がある (LH36 p.88 の整備ヒント)。

### 4.5 地上空気

- 地上の高圧空気源を中央区画の接続口 2 か所につなぐ (FCOM p.613、LH36 p.84)。
- 表示: EXT AIR（§3.3）。ダクト圧は ISLN を通じて L/R に出る。
- 地上空気での始動はダクト圧 30 psi 以上（1,000 ft ごとに 1 psi 減）(FCOM p.183)。
- 接続・切り離しの操作手段（機外の作業）は機体側の資料に無い。シムでは地上作業ページなどで扱う必要がある（推定）。

### 4.6 始動の空気

- 空気源は通常 APU。地上空気、運転中の別エンジン（クロスブリード）も使える (FCOM p.879)。
- 順序: 始動スイッチ pull → PRSOV が逆流許可で開く → 始動弁が開く（autostart は燃料制御 RUN で EEC が開く）→ ダクトの空気がスターターを回す → 50% N2 で始動スイッチが戻り、始動弁と PRSOV が閉じる → 15 s 後に PRV が開き、PRSOV は順流で開く (FCOM p.612・p.862・p.879、LH36 p.48)。
- ENGINE BLEED スイッチが off だと PRSOV が開かず、そのエンジンはダクトから始動できない (ATA30_32_35_36 p.19 の最終行、LH36 p.74)。
- スターターのトルクとダクト圧の関係（何 psi で何 % N2 まで回せるか）は資料に記載なし。下限の目安は §4.2 の 30 psi。

### 4.7 ダクトリークと過熱検知

- 主翼前縁に 9 個、各ストラットに 2 個の温度スイッチ（常時開、並列）。作動温度は主翼前縁の内外側 82–93°C、ストラット 132–149°C、中央の前縁 104–121°C と 82–93°C。どれかが閉じると BLD DUCT LEAK L/R (ATA26_28 p.280–286 (26-18))。中央（C）の検知の詳細は資料に記載なし（APU ダクトの過熱検知は §4.4）。
- 自動では隔離しない。乗員が該当区画の ISLN とエンジン抽気を閉じる (FCOM p.613)。

### 4.8 GE の逆推力

- GE は空気駆動の逆推力で、そのエンジンの抽気を使う。エンジンが止まっていると逆推力は動かない (FCOM p.893 (7.20.23))。PW は油圧駆動 (同)。
- 逆推力のとき HPSOV と PRV が開く（スイッチ off でも）。過熱ラッチと始動弁未閉のときは除く (FCOM p.576)。PRSOV はスイッチ off なら閉 (ATA30_32_35_36 p.19)。

### 4.9 PW と CF6 の数値

| 項目 | PW（LH36） | E&M（CF6 と推定） |
|---|---|---|
| ポート | 8th / 15th | 8th / 14th |
| HPSOV 切替圧 | 105±5 psig（≤27,000 ft）→ 77 または 74 psig（42,000 ft） | 105 psig（27,000 ft）→ 71 psig（45,000 ft） |
| PRV | 64±5 psig | 97 psig |
| 過圧スイッチ | 76 psig、5 s（または 65 s、60 s 遅延） | 110 psig、60 s + 5 s |
| PRSOV 調圧 | 45 psi（30–50） | 45 psi |
| PRSOV 温度制限 | 220→232°C | 207→232°C |
| 過熱スイッチ | 243°C、5 s | 243°C、5 s |
| プレクーラー出口 | 177°C（160–193） | 177°C（160–193） |
| 逆推力 | 油圧（FCOM 109/405） | 抽気（FCOM 570） |

## 5. 他系統とのつながり

- ATA 21（空調・与圧）: パック 1/2/3 は左/中央/右の区画から取る。パック弁の開閉と流量（高流量）はダクトの需要になる。現コードは X-Plane の `sim/cockpit2/pressurization/actuators/bleed_air_mode` を抽気状態から決めている（B747.55.xt.air.lua:770-791）。主 EICAS の与圧ブロックの表示判定は同じファイル（892-922）。
- ATA 29（油圧）: ADP 1・4 は L/R のダクト圧で動く。現コードは `ADP の圧力 = ダクト圧 × 110`（上限なし）(B747.19.xt.hydraulicsmodel.lua:410-455)。`laminar/B747/air/duct_pressure_L/R` を作っているのは油圧の init（plugins/xtlua_keysystems/init/scripts/B747.19.hydraulicsmodel/B747.19.hydraulicsmodel.lua:40-41）で、B747.55.air の init ではない（`duct_pressure_C` だけが B747.55.air の init で作られる）。
- ATA 27（操縦系統）: LE フラップは空気駆動。区画を隔離すると電動の secondary になる (FCOM p.614)。
- ATA 30（防氷）: NAI は PRSOV 上流から取り、PRV の開閉条件に NAI スイッチが入る。WAI は L/R 区画から取る。ATA-30.md 参照。
- ATA 80 / 73（エンジン・EEC）: 始動弁、50% N2 のカットアウト、autostart。抽気による推力補正（PI の補正表）、NAI による進入アイドル。X-Plane 側の抽気損失（§6）。
- ATA 26（火災）: エンジン火災スイッチで PRSOV・PRV・HPSOV を閉 (LH36 p.26)、APU 火災スイッチで APU 弁を閉 (LH36 p.88)。ダクトリーク検知（26-18）。
- ATA 49（APU）: N1 95% と APU RUNNING（現コードは電源モジュール B747.03.xt.electrical.lua:921-926 で N1 >95% だけを見ている）、APU セレクター。
- ATA 24（電源）: §2.3 のバス。ASCTU の DC bus が切れると ENG n AUTOSTART が出る (LH36 p.92)。
- ATA 31（EICAS）: §3.5 のメッセージ、10 s・5 s などの遅延、STATUS ページ。現在の警報モジュールには遅延や抑止の仕組みが無く、状態配列の 0/1 をそのまま表示する（B747.87.xt.warning.lua:795-894）。
- ATA 34（航法）: TAT プローブは抽気で吸引される。地上で冷房車の空気しか無いと TAT が高く出て、FMC が assumed temperature を受け付けないことがある (FCOM p.212 (SP.16.12))。
- ATA 38・26: 飲料水タンク加圧、貨物室煙検知は中央区画 (FCOM p.614)。

## 6. 実装上の注意

- 名前を変えてはいけないもの
  - INTERFACES.tsv: `laminar/B747/air/apu/bleed_valve_pos`、`laminar/B747/air/isolation_valve_L_pos`・`_R_pos`、`laminar/B747/air/duct_pressure_L`・`_R`、コマンド `laminar/B747/button_switch/bleed_air_isln_vlv_L`・`_R`・`bleed_air_vlv_apu`・`bleed_air_vlv_engine_1`〜`_4`、`laminar/B747/button_switch/position`。
  - INTERFACES.tsv に載っていないが acf の表示条件（SHOW_*）が参照しているもの: `laminar/B747/air/engine1`〜`4/bleed_air_psi`、`engine1`〜`4/bleed_valve_pos`、`laminar/B747/air/duct_pressure_C`、`laminar/B747/air/pressurization/EICAS1_display_status`、`laminar/B747/dsp/synoptic_display`。INTERFACES.tsv は acf の SHOW_* 条件を拾っていない（acf の SHOW_* に出る laminar 名 242 個のうち 175 個が未掲載）。書き換えではこれらも同じ名前と意味を保つ。
  - 他モジュールが読むもの: `laminar/B747/air/engineN/bleed_start_valve_pos`（エンジン、照明、防氷）、`engineN/bleed_air_psi`（防氷）、`duct_pressure_L/R`（油圧、防氷）。
- XTLua: ロジック側の `deferred_dataref` は `find_dataref` に置き換えてあるので、新しい dataref は必ず init スクリプトで作る。`duct_pressure_L/R` は油圧の init が作っているので、抽気モジュールの init で作り直すなら二重作成を避ける（油圧の担当と調整）。最初の読みが 0 になる件（OLD_FORK_NOTES §14）に注意。
- 表示の制約（acf は純正を変えない。変更はカスタム acf のみで要承認）
  - 主 EICAS の右の白 LED が左の圧を見ている。11.00〜11.01 psi ではどちらの LED も出ない。ECS synoptic は 12.0 ちょうどで出ない。プラグイン側で出力を整数に丸め、FCOM の「12 以上白・11 以下琥珀」に合う値を出す工夫が要る（例: 表示用の値を別に持つ）。右 LED の誤りはカスタム acf の修正でしか直らない。
  - ECS synoptic のエンジン区間の流れは `bleed_air_psi` > 11 だけで決まる。この dataref を「PRSOV 下流（ダクトへ流れ込む）圧」と定義し直せば、スイッチ off で流れが消える。防氷側は別の内部値（エンジン側の圧）を使うように同時に直す。
  - APU 区間の流れは `duct_pressure_C` > 0.01 で、APU 弁と無関係に出る。PRSOV の琥珀 OFF、移動中の琥珀記号、EXT AIR は acf に要素が無い。
- X-Plane 本体の抽気モデル
  - acf は `acf/_has_full_bleed_air 0`（純正・カスタムとも）。そのため現コードが書いている `sim/cockpit2/bleedair/actuators/isol_valve_left/right` は効いていない可能性が高い（推定、要確認）。
  - `sim/cockpit2/bleedair/indicators/engine_loss_from_bleed_air_ratio[16]` は `override_pressurization` を立てたときだけ書ける。立てなければ X-Plane が自分の判定（acf の `_bleed_draw_dice_engn 15`、`_bleed_draw_dice_wing 20`、`_bleed_draw_pressurization 10`、`_bleed_draw_starter 35`）で推力・効率を下げる（推定、要確認）。ATA 21 が `override_pressurization` を使うなら、この値も同じ担当が書く必要がある。
- 単純化してよいもの: プレクーラー・FAMV の温度（故障注入用の温度だけ持てばよい）、HP/IP 切替（N2 と高度の連続関数で近似）、ASCTU の BITE、STATUS メッセージ、整備ページ。
- 単純化してはいけないもの: P5 のスイッチと灯の論理、PRSOV の逆流防止と始動時の逆流許可、始動弁との連動（PRV 閉と 15 s）、APU 弁の条件、3 区画と ISLN、L/R 表示が主翼側の圧であること、EICAS メッセージと 10 s の遅延、過熱ラッチとスイッチでのリセット。
- 圧力の計算の案（推定。資料に式は無い）: 各源の供給能力（エンジン: N2・高度の関数で 45 psi 上限、APU: 定格、地上空気: 設定値）と、区画ごとの需要（パック、高流量、NAI、WAI、ADP、スターター、LE フラップ駆動、後方貨物室加熱など）の和から、区画の圧力を「源の圧力 − 需要 × 係数」のように下げる。ISLN が開なら区画を合わせて計算する。調整目標は §4.2 の数字（APU で全パック可、始動中は不可、アイドルのクロスブリードでは始動不可、ダクト隔離で 1 パック）。
- 故障の注入: SYS FAULT は今は X-Plane の `sim/cockpit2/annunciators/bleed_air_fail` をそのまま出している（B747.90.xt.lighting.lua:1434-1437）。書き換えでは内部の故障フラグ（過熱、過圧、HPSOV/PRV 固着、ダクトリーク）を持ち、X-Plane の故障（`sim/operation/failures/rel_bleed_air_lft/rgt` など）から設定できるようにする。
- 地上空気: 接続の操作を FMC の地上作業ページ（activepages の groundhandling。今は外部電源だけ）に足す案。EXT AIR 表示はカスタム acf の変更が要る。

## 7. 現状実装との比較（GAP 候補）

該当コードの略記: AIR = `plugins/xtlua_keysystems/scripts/B747.55.xt.air/B747.55.xt.air.lua`、LIT = `plugins/xtlua_keysystems/scripts/B747.90.xt.lighting/B747.90.xt.lighting.lua`、ENG = `plugins/xtlua/scripts/B747.40.xt.engines/B747.40.xt.engines.lua`、WRN = `plugins/xtlua/scripts/B747.87.xt.warning/B747.87.xt.warning.lua`、EEC = `plugins/xtlua/scripts/B747.42.xt.EEC/`、HYD = `plugins/xtlua_keysystems/scripts/B747.19.xt.hydraulicsmodel/B747.19.xt.hydraulicsmodel.lua`、ACF = `747-400.acf`。

| ID | 種別 | 重要度 | 規模 | 内容 | 根拠 | 該当コード |
|---|---|---|---|---|---|---|
| PNEU-01 | 欠落 | 高 | L | ダクト圧が「開いている源の最大値」で、需要（パック、NAI/WAI、ADP、スターター、LE フラップなど）に全く依存しない。源の圧は N1 から線形（エンジン 0–50% N1 で 0→約 35〜40 psi、APU 0–80% N1 で 0→約 35〜41 psi、上限は読込みごとの乱数）。APU で全パックのまま始動できる、ダクト隔離時の 1 パック制限が意味を持たない、ADP の出力も需要と無関係になる | FCOM p.895 (7.30.1)、p.183 (SP.7.1)、p.123 (NP.21.29)、p.614 (2.40.4)、LH36 p.64 | AIR:425-454、AIR:701-762、HYD:410-455 |
| PNEU-02 | 欠落 | 中 | M | エンジン側が PRSOV 1 弁だけ（「スイッチ ON かつ psi ≥12 で開」）。HPSOV/PRV、IP/HP 切替、PRSOV の逆流防止（ダクト圧のほうが高いと閉）、始動中の PRV 閉と 15 s 遅れ、過熱ラッチとスイッチでのリセットが無い。>BLEED n OFF は N2 >50% でなく X-Plane の ENGN_running で判定 | FCOM p.576 (2.10.24)、p.612 (2.40.2)、LH36 p.12・p.48・p.64・p.76・p.100、ATA30_32_35_36 p.19 | AIR:465-661、AIR:955-997 |
| PNEU-03 | 欠落 | 中 | M | 抽気系の故障と警報が無い。SYS FAULT 灯は X-Plane の bleed_air_fail アナンシエーターの直結。BLD n OVHT/PRV、BLEED n、BLEED HP ENG n、BLD DUCT LEAK L/C/R はメッセージ表にあるだけで、立てるコードが無い | FCOM p.575 (2.10.23)、p.619 (2.50.1)、LH36 p.12・p.100-102、ATA26_28 p.284-286 | LIT:1434-1437、WRN:114-116、WRN:208-219 |
| PNEU-04 | 欠落 | 中 | S | BLEED ISLN L/R（advisory、beeper、10 s）と >BLEED ISLN APU が未実装。弁の動きがほぼ瞬時（アニメーション速度 20）なので VALVE 灯も実際にはほとんど点かない | FCOM p.575、p.619、ATA30_32_35_36 p.22・p.28、LH36 p.78 | AIR:671-694、WRN:220-222、LIT:1338-1357 |
| PNEU-05 | 挙動の誤り | 中 | S | APU 抽気弁が APU N1 約 27%（psi >12）で開き、APU セレクター OFF（60 s の冷却中）や APU 火災スイッチで閉じない。電源も不要として扱っている。実機は APU RUNNING（N1 ≥95%、+2 s）で開き、セレクター OFF で即閉、115V AC bus 2 のモーター弁 | FCOM p.575、p.867 (7.14.1)、p.897 (7.30.3)、LH36 p.88-89 | AIR:440、AIR:488-496 |
| PNEU-06 | 挙動の誤り | 低 | S | ISLN の電源判定が X-Plane の bus 0 だけで、電源が切れると閉じる。実機は L が AC bus 1、R が AC bus 3 のモーター弁（電源喪失時の位置は資料に記載なし。保持すると推定） | LH36 p.86-87 | AIR:468-485 |
| PNEU-07 | 欠落 | 中 | M | 地上空気（エアカート）が無い（psi 0 固定、TODO）。地上空気での始動（30 psi 規定）、EXT AIR 表示が再現できない。EXT AIR は acf に要素が無い | FCOM p.183 (SP.7.1)、p.578 (2.10.26)、p.613 | AIR:435-437 |
| PNEU-08 | 欠落 | 中 | M | 始動の空気条件が緩い。始動弁はダクト圧 >12 psi で開き、スターターの回転はダクト圧に依存しない。`min_engine_start_duct_pressure = 25` は未使用。アイドルのエンジンからのクロスブリード始動や 3 パック ON のままの APU 始動もできてしまう（ENG 側との調整が要る） | FCOM p.183 (SP.7.1)、p.879 (7.20.9)、p.895 | AIR:469、AIR:499-536、ENG:1815-1872 |
| PNEU-09 | 挙動の誤り | 低 | S | 主 EICAS のダクト圧ブロックの表示条件に FCOM に無い条件（ダクト圧 <11、CABIN ALT AUTO、OUTFLOW VLV、変化率）が入っている。表示の大半は ATA 21 の担当なので調整して直す | FCOM p.585 (2.10.33)、ATA30_32_35_36 p.128 | AIR:892-922 |
| PNEU-10 | 挙動の誤り | 低 | S | 表示の閾値: 主 EICAS の右の白 LED が `duct_pressure_L` を参照し、11.00〜11.01 psi ではどの LED も出ない。ECS synoptic は 12.0 ちょうどで出ない。FCOM は 12 以上白・11 以下琥珀。プラグイン側の出力で回避し、右 LED はカスタム acf で直す（要承認） | FCOM p.578、p.585 | ACF:124722-124781、ACF:135413-135430 |
| PNEU-11 | 挙動の誤り | 低 | S | ECS synoptic のエンジン区間の流れが `bleed_air_psi` >11 だけで決まり、スイッチ off で PRSOV が閉でも流れが出る。APU 区間の流れも APU 弁と無関係。PRSOV の琥珀 OFF、移動中の記号が無い（acf の制約。§6 の再定義で一部は直る） | FCOM p.576、LH36 p.16 | AIR:442-452、ACF:135190-135260 |
| PNEU-12 | 欠落 | 低 | M | GE の逆推力用の抽気（スイッチ off でも HPSOV/PRV 開、低出力で HPSOV 開）が無い | FCOM p.576 (570)、p.893 (7.20.23)、ATA30_32_35_36 p.19 | なし |
| PNEU-13 | 挙動の誤り | 中 | M | EEC の抽気補正: パック数を選択器の値の合計で数えるため A（2）・B（3）を選ぶと誤る。実際の抽気源（APU→パック、エンジン抽気 off）を見ない。GE は Go-around の補正表（PI.20.32 と同じ値）を離陸・上昇・巡航に流用。防氷の補正は ATA-30 の ICE-11 | FCOM p.263 (PI.10.37)、p.300 (PI.15.6)、p.360 (PI.20.32) | EEC/B747.42.xt.EEC.GE.lua:501-516、EEC/B747.42.xt.EEC.PW.lua:547-562、EEC/B747.42.xt.EEC.tbls.lua:93-107・338-342 |
| PNEU-14 | 挙動の誤り | 低 | S | X-Plane 本体の抽気モデルとの関係が未整理。`isol_valve_left/right` を書いているが `_has_full_bleed_air 0` なので効かないと推定。X-Plane の抽気損失（engine_loss_from_bleed_air_ratio）はプラグインの弁状態と無関係に X-Plane が計算している（推定） | DataRefs.txt（X-Plane 12）、acf | AIR:102-103、AIR:712・717・739・744 |

ACF_DIFF.md との関係: 抽気に関わる acf 値（`_has_full_bleed_air`、`_has_APU_bleed_air`、`_bleed_draw_*`）は純正とカスタムで同じ。ACF_DIFF.md の差分項目にこの系統の項目は無い。コードは acf の値を読んでいない（X-Plane 本体が使うだけ）。

## 8. 作り直しか部分修正か

作り直しを勧める。

- 抽気部分（AIR:424-791 と AIR:955-997）は約 400 行で、源の最大値を取る単純な作り。必要なのは「エンジン 4 基の弁の状態機械 + 3 区画のダクト + 需要」で、構造が違うため直すより書き直すほうが速く安全。
- 同じファイルにパック・与圧（ATA 21）がある。ファイルを抽気（新モジュール）と空調・与圧に分け、抽気側は区画ごとの圧力と「供給可能かどうか」を出し、パック側は需要を返す取り決めにする。
- 守るもの: §6 の dataref・コマンドの名前と意味（INTERFACES.tsv と acf の SHOW_* 条件）、`button_switch/position` の添字、灯の `brightness_ratio` の添字、AI の自動手順（B747.95.xt.AI が同じコマンドを使う）。
- 順序の案: (1) 抽気モジュールを作り、今と同じ出力 dataref を出す → (2) 防氷（ATA-30）を新しい出力に合わせる → (3) パック需要（ATA 21）、ADP（ATA 29）、始動（ATA 80）とつなぐ → (4) 故障と EICAS メッセージ。

## 9. 未確認事項

- X-Plane の `isol_valve_left/right` に効果があるか、X-Plane の抽気損失（engine_loss_from_bleed_air_ratio）がどの条件でどれだけ推力・EGT に効いているか（シムで確認）。
- アイドルと APU のときのダクト圧の実値、スターターが回せる最低ダクト圧と N2 の関係（資料に記載なし）。
- HPSOV 切替圧の 42,000 ft の値（LH36 の中で 77 psig と 74 psig が食い違う）。
- ISLN と APU 弁の移動時間、電源喪失時の位置（資料に記載なし）。
- BLD DUCT LEAK C の検知元（ATA26_28 は L/R だけ）。
- ATA30_32_35_36 の 36 章が CF6 機の資料かどうか（14th stage と TR の記述からの推定）。
- INTERFACES.tsv が acf の SHOW_* 条件の dataref を拾っていない件（全系統に関わる。175 個）。
- `sim/cockpit2/annunciators/bleed_air_fail` の 4 発機での割り当て（どの故障で何番が立つか）。

## 10. 故障の入力（2026-11-04：故障の窓の F0、PNEU-03）

- 新しい dataref（1 で故障、`[4]` はエンジン 1〜4）：`laminar/B747/air/fail/bleed_ovht[4]`（過熱）、`fail/bleed_ovpress[4]`（過圧：PRV の調圧の故障）、`fail/hpsov_closed[4]`・`fail/hpsov_open[4]`（HPSOV が閉・開のまま）、`fail/prv_closed[4]`・`fail/prv_open[4]`（PRV が閉・開のまま）、`fail/apu_air`（APU の空気が出ない。X-Plane の `rel_APU_press` も今までどおり効く）。ダクトリークは火災の `laminar/B747/fire/fail/duct_leak[3]`（FIRE-15）。
- 監視は ASCTU。エンジンが回っている（N2 50 % 超：弁を動かす空気がある）ときだけで、そのエンジンの ASCTU の DC bus が無いと監視しない。
- 振る舞い（advisory は FCOM p.619、SYS FAULT は FCOM p.575、STATUS は ATA30_32_35_36 p.58、p.72、p.90）：
  - 過熱：前からのラッチ（5 秒、LH36 p.100）で HPSOV と PRV を閉じ、SYS FAULT と BLD n OVHT/PRV。60 秒で STATUS BLEED n OVHT。故障が消えてもラッチしたままで、ENGINE BLEED スイッチの OFF・ON で戻る（FCOM p.612）。閉じた弁は指令どおりなので、弁の故障のメッセージは出ない。
  - 過圧：PRV が開いているあいだ 5 秒（76 psig の過圧スイッチと 5 秒：LH36 p.96）で BLEED n、SYS FAULT、STATUS BLEED OVPRESS n（遅れなし：ATA30_32_35_36 p.72、p.116）。弁は閉じない（LH36 p.96、p.102）。ENGINE BLEED を OFF にすると PRV が閉じて止む。
  - HPSOV が閉のまま：HP 段を使う低出力（N2 85 % 未満：前からの推定）で、5 秒で BLEED HP ENG n（beeper あり：FCOM p.619。警報モデルの `ADVISORY_BEEPER`）。SYS FAULT は点かない。空気は IP 段だけになり、アイドルで圧が下がる（N2 45〜85 % で 0 から全圧：推定）。高出力（指令が閉）では何も出ない。
  - HPSOV が開のまま：指令が閉の高出力で、5 秒で BLEED n と SYS FAULT、60 秒で STATUS BLEED HP ENG n。STATUS の BLEED HP ENG n は advisory と同じ名前で条件が違う（advisory は閉のまま：FCOM p.619、STATUS は開のまま：ATA30_32_35_36 p.58）。資料のとおりにした。127 psig を超える圧は作らない（推定の圧の範囲に無い）。
  - PRV が閉のまま：5 秒で BLD n OVHT/PRV（SYS FAULT は点かない）。そのエンジンの空気は来ない。125 秒で STATUS BLEED PRV ENG n（「PRV failure to close when commanded or PRV closed when bleed pressure < 65 psig」を、指令と弁の不一致 125 秒とした）。
  - PRV が開のまま：指令が閉（スイッチ OFF、火災スイッチ、過熱、始動中とその後 15 秒）のとき、5 秒で BLEED n と SYS FAULT、125 秒で STATUS BLEED PRV ENG n。PRSOV はスイッチで閉じるので、スイッチ OFF なら >BLEED n OFF も出たまま。
  - APU の空気：弁は開いたまま、空気が来ない（ダクト C が空になる）。
- STATUS の番号（`laminar/B747/CAS/status_status`）：107〜110 BLEED HP ENG 1〜4、111〜114 BLEED OVPRESS 1〜4、115〜118 BLEED PRV ENG 1〜4、119〜122 BLEED 1〜4 OVHT。advisory は前からの 22〜25（BLD n OVHT/PRV）、26〜29（BLEED n）、30〜33（BLEED HP ENG n）。
- ダクトリーク（2026-11-04、PNEU-03 の残り）：故障は火災の `laminar/B747/fire/fail/duct_leak[3]`（L・C・R）。漏れはその区画の空気を取る（パック半分の 0.5：推定）。BLD DUCT LEAK は、リークの区画に空気がある（5 psi 以上）あいだ出る：前縁とストラットの温度スイッチは、破れたダクトの熱い空気で閉じる（ATA26_28 p.284）。自動の隔離は無い（§4.7）。乗員が QRH 2.2 のとおり ISLN とエンジンの抽気を閉じて区画の空気が無くなると、スイッチが冷えて 30 秒（推定）で消える。故障を消したときも同じ 30 秒。
- 推定：弁の不一致の 5 秒（資料に値が無い）、IP 段だけのときの圧の範囲、リークの流量 0.5、熱い空気とみなす 5 psi、冷える 30 秒。
- 試験：新しい回帰 `bleed_fail_test`（53 件）、`bleed_module_test` 61（dataref から advisory・STATUS・SYS FAULT 灯まで、APU の空気の故障）。
- X-Plane（カスタム acf、2026-11-04）：新しい `s230_bleed_failures` 38/38（成田でエンジン運転中のアイドル：HPSOV 1 の閉で 5 秒後に BLEED HP ENG 1 と beeper、SYS FAULT なし、エンジン 1 の圧は 36 psi（IP 段だけ）。エンジン 2 の過圧で BLEED 2・SYS FAULT・STATUS BLEED OVPRESS 2、弁は開いたまま、ENGINE BLEED 2 OFF で消えて >BLEED 2 OFF。PRV 3 の閉で BLD 3 OVHT/PRV、空気 0、右のダクトはエンジン 4 が保つ。エンジン 4 の過熱で BLD 4 OVHT/PRV・SYS FAULT・弁が閉、STATUS BLEED 4 OVHT と BLEED PRV ENG 3、故障を消してもラッチ、スイッチの OFF・ON で戻る。上の EICAS と STATUS ページの写真）、回帰の `s05_bleed` 64/64。Log.txt に Lua の誤りなし。頭上の SYS FAULT 灯の写真は視点が電源パネルを向いていたので、抽気パネルの視点（`bleed`）に直した（次の回で撮る）。

## 11. 地上空気（2026-11-04、PNEU-07）

- 空気車をつなぐ操作：FMC の GROUND SERVICES ページ（MENU → GND HANDLING → GROUND SERVICES）の R3（見出し GROUND AIR、CONNECT> と REMOVE>）か、新しいコマンド `laminar/B747/air/ground_air/connect`（つなぐ・外すの切り替え）。状態は新しい `laminar/B747/air/ground_air/connected`（1 でつながっている）。つなげるのは PSEU の地上で止まっている（対地速度 1 m/s 以下）ときだけ。動き出すか空中になると外れる（地上の作業員：推定）。
- 空気車は中央の区画（§4.5）に 40 psi を入れる。始動に要るのはダクト圧 30 psi（1,000 ft ごとに 1 psi 少なく：FCOM p.183（SP.7.1））、空気車は 30〜45 psi（ATA70_80 p.549–550）なので、その間の 40 psi（推定）。出せる量はパック 3 台分（前からの推定 `GND_CAP`）。
- APU とエンジンが止まっていてダクトに空気があれば ECS synoptic の EXT AIR（前からの論理：FCOM p.578）。
- 試験：`bleed_module_test` 69（コマンドでつなぐ、APU とエンジンなしでダクトに空気と EXT AIR、動くと外れる、もう一度で外す）。
- X-Plane（カスタム acf、2026-11-04）：新しい `s238_ground_air` 19/19（成田でエンジン運転中：CDU の MENU → GND HANDLING → GROUND SERVICES の R3 に GROUND AIR の CONNECT>、押すとつながり REMOVE>。ENGINE BLEED を 4 つとも切ると、3 パックのままでは空気車の出せる量いっぱいで 28 psi、FCOM p.184 のとおりパックを 1 つにすると 35.8 psi（始動に要る 30 psi 以上）。R3 で外すとダクトが空。CDU の写真）、回帰の `s05_bleed` 64/64。Log.txt に Lua の誤りなし。

## 12. start valve の固着（2026-11-04：故障の窓のため）

- 新しい dataref（1 で故障。init `B747.55.air`）：`laminar/B747/air/fail/start_valve_open[4]`（開のまま）、`fail/start_valve_closed[4]`（閉のまま。両方なら閉）。
- 抽気のモデル（`B747.55.bleed_model.lua`）が、指令の代わりに弁の位置を決める。始動のモデルは弁の位置を読むので、前からの論理がそのまま働く：
  - 開のまま：エンジンが回った後も starter に空気が流れる。N2 54 % 超が 5 秒で STARTER CUTOUT n（caution）、指令との不一致 8 秒で ENG n START VLV（advisory）（ATA70_80 p.558–559）。
  - 閉のまま：始動で starter に空気が来ず、エンジンが回らない。8 秒で ENG n START VLV。
- 試験：`bleed_fail_test` 61、`bleed_module_test` 71（`engine2/bleed_start_valve_pos` が 1）。
- X-Plane（カスタム acf、2026-11-04）：`s247_failures_more` 38/38（エンジン運転中に start valve 3 の開固着：5.4 秒で STARTER CUTOUT 3、そのあと ENG 3 START VLV。`engine3/bleed_start_valve_pos` は 1）。Log.txt に Lua の誤りなし。

## 13. APU の空気で 2 発同時に始動する（2026-11-11：利用者の「2発同時始動ができる条件って何」「合わせて」「3つともOFFにする必要があることがある、ということは1つONでも2発同時始動できる条件があるということじゃないの？」）

- 資料：
  - FCOM p.123（NP.21.29、570）・p.124（NP.21.30、109）：「パックを 2 つか 3 つ OFF にする。2 発を同時に始動するには、3 つとも OFF にする必要があることがある」。
  - FCOM p.895：APU はパック 3 つを回せるが、エンジンの始動中は除く。
  - FCOM p.183（SP.7.1）：地上の空気の始動はダクト 30 psi 以上（1,000 ft ごとに 1 psi 少なく）、クロスブリード始動は空気を出すエンジンを N2 約 70 % に。
  - 「必要があることがある」は、条件によってはパック 1 つ ON でも 2 発同時に始動できる、と読める（利用者の指摘）。その条件（気温・標高）は資料に無い。
  - パックと始動の連動は無い：パック弁が自動で閉じるのは、選択スイッチ OFF、過熱、ラムエアのドアの順序の異常、与圧の過大（パック 2）、貨物室の火災の ARMED（パック 3）だけ（ATA21 p.56・58・64、PDF p.86・88・94）。始動弁の側にもパックの条件は無い（ATA70_80 の 80-00）。
  - 逆に、START を引くと（autostart は燃料制御スイッチを RUN にすると）APU の制御器に始動のための空気の増しを求め、N2 50 % で START が戻ると戻す（ATA70_80 p.556、80-00 p.26）。最初の形は、模型の APU の量を始動のときの値として常に使った。Fable のレビューの後は、始動の信号の間だけ増やす（下）。
  - FCOM p.119（NP.21.25）：始動の前にデマンドポンプ 4 を AUX、1〜3 を AUTO にする。p.1483：AUTO のデマンドポンプは、エンジンのポンプの圧が低いか燃料制御スイッチが CUTOFF なら回る。ポンプ 1 は空気で回る ADP なので、始動の前は APU の空気を使う。
  - 利用者：「システム上に2つONでは能力の有無に関わらずスターターを起動しないという仕組みが無いならそうしよう」。パック 2 つ ON でも、空気が足りれば 1 発ずつ始動できる（模型では、試したどの条件でも足りる）。
- 前の模型（§6 の推定）：APU の空気の量はパック 3.2 個分で外気によらず、スターターは 1.8。2 つのスターター（3.6）を足すとダクトが始動の圧（25 psi、1,000 ft ごとに 1 psi 少なく：推定）を割り、パックを全部 OFF にしても 1 発ずつだった（2 発目は 1 発目の starter cutout の後）。
- 直したこと（`B747.55.bleed_model.lua`、推定。Fable のレビューの後の形）：
  - パックだけのときの APU の空気は前と同じパック 3.2 個分（`APU_CAP`）。
  - 始動の信号（どれかのエンジンの始動の指令：START を引く、autostart は燃料制御スイッチ RUN から、N2 50 % まで）の間は、ISA の海面で 4.38（`APU_START_CAP`）に外気の比を掛けたもの。ただし 3.2 を下回らない。
  - 外気の比（`apu_air_ratio`）：圧力の比 δ ÷ 温度の比の平方根 √θ（修正回転が一定のときの空気の量の目安。調速された回転では、暑い日の量はもっと減るはず）。その気圧の ISA の値（δ^0.9049）を上限にした（寒い日も増やさない）。グルーは外気の圧力（`barometer_current_pas`）と外気温（`temperature_ambient_deg_c`）を渡す。圧力が無いうちは ISA。
  - ADP の空気を油圧の負荷で決める：負荷が軽い（系統の漏れだけ：始動の前）ならパック 0.1 個分（`ADP_IDLE_FLOW`）、定格の流量で 0.3（`ADP_FLOW`）。グルーは負荷をデマンドポンプの圧から渡す（流れ 0 で 3,000 psi、定格の流量で 2,850 psi：油圧の模型の式）。前は回っていれば 0.3。
  - 結果（模型、ADP 1 が回る FCOM の構成）：
    - パック 3 つ OFF なら、2 発同時に始動できる（ダクトは海面で 31 psi、13,300 ft で 22 psi）。
    - パック 1 つ ON で 2 発同時は、海面の 1013 hPa でおよそ 21 °C まで。気圧が 1 hPa 低いごとに約 0.6 °C 下がり、約 1,002 hPa より低ければできない。ISA なら約 750 ft まで。それより暑い・低い気圧・高い空港では 1 発ずつ（「3 つとも OFF が要ることがある」）。デマンドポンプが OFF なら 34 °C・2,700 ft まで。
    - パック 2 つ ON で 1 発の始動はできる。
    - パック 3 つ ON のままの始動は、約 12,000 ft より低い空港ではできない（p.895）。それより上は、始動に要る圧（1,000 ft ごとに 1 psi 少なく）が下がって開く（前の模型と同じ）。
    - 3 発同時はできない（3 つ目は待つ）。
  - 空中の APU の空気（1 パック分、15,000 ft まで）は前のまま。
  - 外気で変わるのは APU の始動の空気だけ。エンジンの抽気、地上の空気、使う側の量、42 psi は外気によらない。
- Fable のレビュー（同日夜、[REVIEW_2026-11-11.md](../REVIEW_2026-11-11.md) の最後）で直したこと：最初の形（4.3 を常に使い、比の上限は 1）では、ADP 1 が 0.3 を使う FCOM の構成で、パック 1 つ ON の 2 発同時が海面で一度もできなかった。寒い日の高い空港（ミュンヘン −15 °C など）で、パック 3 つ ON の始動ができた。始動の外でもダクトの圧が上がった（3 パックで 30.2 から 33.2 psi）。
- 残したこと（「次にやること」30）：空気を待つ始動弁に ENG n START VLV が 8 秒で出る（前から。実機は待たずに両方開いて、両方ゆっくり回るはず）。高い空港の X-Plane は未確認。X-Plane の APU の抽気の損失が始動の間に 64.5（前は 48）まで上がる。
- 試験：`bleed_model_test` 118（HEAD から +30：外気の比 4 件、始動 20 場面、始動の信号の有無と ADP の負荷 6 件。3 発を引くと 2 発が開いて 3 つ目が待つ、に書き換え）。`bleed_module_test` 77（+6：ADP の負荷を `dem_pressure_1` から、始動の空気が X-Plane の気圧と気温で減る、START を戻すとパックだけの量に戻る）。
- X-Plane（カスタム acf、2026-11-11、RJAA・外気 14.7 °C・100,831 Pa）：新しい `s283_two_engine_start`。1・2 回目は最初の形、デマンドポンプは OFF のまま。
  - 1 回目（71/71）：パック 3 つ OFF・APU だけで ENG 3・4 を同時に引き、始動弁が 2 つとも開いた（ダクト 31.4 psi）。2 発とも N2 20 % まで 17 秒、運転に入った。続く ENG 1・2 はパック 2 ON だったが、エンジン 3・4 の空気も来ていて、APU だけの確かめにならなかった。
  - 2 回目（並べ替えた版、74/74）：パック 2 ON・APU だけで ENG 3・4 を同時に引き、始動弁が 2 つとも開いた（ダクト 25.5 psi：模型の計算の 25.46 psi のとおり、始動に要る 24.9 psi をわずかに上回る）。パック 2 の弁は開のまま。N2 20 % まで 21 秒、60 % まで 42 秒。続く ENG 1・2（パック OFF）も同時に開いた（38.5 psi）。4 発とも運転、Lua の誤りなし。
  - 3 回目（Fable のレビューの後の形、79/79）：デマンドポンプを FCOM p.119 のとおり 4 AUX・1〜3 AUTO にした（3D のつまみと同じコマンド。ADP 1 は 2,997 psi：漏れだけの軽い負荷、AUX 2,986 psi）。パック 2 ON・APU だけでダクト 37.7 psi（パックだけの 3.2：模型の 37.67）。START 3・4 を同時に引き、始動弁が 2 つとも開いた（ダクト 25.3 psi：模型の 25.35、要る圧 24.9）。N2 20 % まで 21 秒、60 % まで 42 秒。ENG 1・2 はパック OFF で同時に開いた（38.4 psi）。4 発とも運転、XTLua の誤りなし。

## 14. 故障の窓に足した品目（N19-FAIL-01、2026-12-04）

- 役 FB2（worktree `D:/b747_n19_fb2`、ブランチ n19-fb2）。MMEL の候補のうち抽気の弁の固着。新しい dataref（1 で故障、init `B747.55.air`）：`laminar/B747/air/fail/isln[2]`（ISLN L・R）、`fail/apu_isln`（APU の抽気の隔離弁）。故障の窓の 36 の終わりに「ISOLATION VALVES (STUCK WHERE THEY ARE)」の 3 行。
- MMEL：翼の隔離弁 L・R（MMEL p.229 36-11-4：開で固定して 1 つまで）、APU の抽気の隔離弁（p.230 36-11-7：エンジンの始動の後は閉で固定）。
- 抽気の模型（`B747.55.bleed_model.lua`）は、固着した弁を電源の無い弁と同じに扱う：その時の位置のまま（モーターの弁：LH36 p.86-87）。前からの論理で、スイッチと弁の不一致が VALVE 灯（FCOM p.576、LH36 p.86）、10 秒で BLEED ISLN L・R か >BLEED ISLN APU（FCOM p.619）と STATUS（ATA30_32_35_36 p.24）になる。新しい枠は要らない。
- 作っていない：CMC の ISOLATION VALVE L/R FAIL（LH36 p.86）、故障の窓の系統図（36 の D）の箱。
- 試験（LuaJIT）：`bleed_fail_test` 73（+12）、`bleed_module_test` 92（+11）。全試験が通った。
- X-Plane（2026-12-04 13:09、カスタム acf）：`s501_n19_fail_isolation_valves`（ICL 4X-ICB）は、ISLN L・R の段の 15 件が合格し、APU の弁の段の初めの確かめ「APU BLEED ON」（止める確かめ）で止まった。この開始の状態（エンジン運転中の地上）では APU BLEED のスイッチが OFF で、シナリオの前提の誤り。スイッチを入れる手順にした。直した後の s501（2026-12-04 14:20、566f3a99）は 26 件すべて合格：APU の隔離弁が閉で固着すると、APU の N1 95 % から 12.7 秒（2 秒と 10 秒の遅れ）で >BLEED ISLN APU、VALVE 灯、STATUS の BLEED ISLN APU。直すと弁が開いて消える。

## 15. 始動弁は始動の空気を待たずに開く（2026-12-18：「次にやること」30、2026-11-11 の Fable のレビューの APU）

- 前の作り：始動弁は、このスターターの流れを足してもダクトが始動に要る圧（海面で 25 psi、1,000 ft ごとに 1 psi 少なく）を保てるときだけ開き、保てなければ待った。この圧は、FCOM p.183 の乗員の確かめ（30 psi）を弁の条件にした推定だった。待つと、指令と位置の不一致で ENG n START VLV（advisory、PW 5 秒・GE 8 秒）が出た（§13 の残り）。
  - パック 1 つ ON の 2 発同時は、涼しい日の海面の近くだけ両方開いた。それ以外は、2 発目が 1 発目の starter cutout まで待った。
  - パック 3 つ ON のままの始動は、約 12,000 ft より低い所では開かなかった。
- 資料：
  - ATA70_80 p.543〜544（80-00、CF6）：始動弁は、電磁弁で制御し、空気で動かすバタフライ弁。ばねで閉じている。アクチュエーターが、上流の空気（調圧したもの）でばねに逆らって開く。電磁弁は ECU（EEC）の A・B チャンネルが動かす。空気が足りるまで待つ仕組みは無い。
  - FCOM p.879（7.20.9）：autostart の EEC か START スイッチが、始動弁を開ける。
  - FCOM p.902：ENG START VLV は、始動弁の位置が指令と食い違うこと。
  - LH36 p.74：PRSOV は 10 psi で開く。始動の空気は PRSOV を逆に通る（§4）。
  - FCOM p.183（SP.7.1）：地上の空気の始動の前に、乗員がダクト 30 psi（1,000 ft ごとに 1 psi 少なく）を確かめる。クロスブリード始動では、空気を出すエンジンを N2 約 70 % にする。どちらも乗員の手順で、弁の論理ではない。
  - FCOM p.123・124：パックを 2 つか 3 つ止める。2 発同時には、3 つとも止める必要があることがある。FCOM p.895：APU は、エンジンの始動中を除いて、全部のパックを回せる。
  - ATA21 p.40〜42：パックの弁（FCSOV）は 12 psi で開き、ばねで閉じる（パックの模型の `VALVE_MIN_PSI`）。
  - PW_PPM p.502：始動の打ち切りの条件に、スターターの空気の弱さそのものは無い（N2 の加速が鈍く EGT が急に上がる、燃料から idle まで 120 秒を超える、など）。
- 直したこと（`B747.55.bleed_model.lua`）：
  - 始動弁は、指令があり、PRSOV が逆に開いていれば（ダクト 10 psi 以上）、始動の空気を待たずに開く。空気が弱ければ、X-Plane のエアスターターがゆっくり回す。X-Plane の空気は、ダクト圧 ÷ 27.5 psi（上限 1.5：`B747.55.xt.bleed.lua`）のまま。
  - ただし、開くのは、このスターターの流れを足してもダクトが PRSOV の 10 psi を保てるときだけ（開いたとたんに閉じるのを防ぐ：推定）。その区画のパックが空気を取っている間は、パックの弁の 12 psi（新しい `PACK_MIN_PSI`）を保てるときだけ（パックの弁が閉じては開くのを防ぐ：推定）。開いた後は、前と同じく、指令が終わるかダクトを失うまで開いたまま。
  - 始動に要る圧の定数（`START_SL_PSI`・`START_PER_KFT`）は消した。
  - `APU_START_CAP` の注を、新しい結果に書き換えた。値（4.38）は前のまま。
- 結果（模型。ADP 1 が APU の空気で回る FCOM の構成。括弧は X-Plane の空気）：
  - 2 発同時、パック OFF：海面 31.4 psi（1.14）、13,300 ft・ISA+20 で 22.0 psi（0.80）、MMMX（7,316 ft・20 °C）23.5 psi（0.85）、SKBO（8,360 ft・14 °C）22.2 psi（0.81）。
  - 2 発同時、パック 1 つ ON：ISA の海面 25.5 psi（0.93）、25 °C で 24.6 psi、1,000 ft で 23.9 psi、MMMX で 14.6 psi（0.53）。前は、この多くで 2 発目が待った。
  - 2 発同時、ADP なし：パック 2 つ ON で 18.0 psi（0.65）、3 つ ON で 13.0 psi（0.47）。前は 1 発と 0 発。
  - 1 発：パック 3 つ ON で 23.5 psi（0.85。前は開かなかった）、2 つ ON で 30.8 psi。
  - 3 発同時：パック OFF なら 3 つとも開く（18.6 psi、0.68。前は 2 つ）。パック 3 つ ON なら 2 つ開き（12.6 psi）、3 つ目は待つ（足すと 7.8 psi で、パックの 12 psi を割る）。
  - クロスブリード始動：空気を出すエンジンが idle（N2 65 %）でも開く（21.9 psi、0.80。前は待った）。70 % なら 32.9 psi。
  - X-Plane の APU の抽気の損失は、パック 3 つと始動で、APU の空気を使い切って 65.7（4.38 × 15）まで上がる（前は、パック 3 つの始動は開かなかった）。
  - 弱い空気で始動がどれだけ遅くなるかは、X-Plane のエアスターター次第。autostart は N2 15 % まで燃料を入れずに回し続ける（`B747.40.engine_start_model.lua`。時間の打ち切りは無い）。
- 試験（LuaJIT）：`bleed_model_test` 151（HEAD の 118 から +33。2 発同時の 20 場面と高い空港の 3 場面を、開く弁の数とダクト圧で確かめる。パック 3 つ ON の 3 発で 3 つ目が待つ。古い模型では 36 件落ちる）、`bleed_module_test` 95（+3。古い模型では 4 件落ちる）、`bleed_fail_test` 73（変わらず）。s283 の説明と確かめを、新しい作りに合わせた（パック 1 つ ON の 2 発目の確かめを warn から fail に）。
- X-Plane（カスタム acf）：
  - 測り `starter_air`（2026-12-18 6:10、41/0）：始動弁 4 を開いたまま（故障）にして、X-Plane のエアスターターの回り方を、パックの数ごとに測った（始動の信号は無いので、APU の空気はふだんの上限のまま）。
    - パック 3 つ（ダクト 13.1 psi、X-Plane の空気 0.48。模型の計算は 12.5 psi・0.46）：N2 は 5 秒で 7.8 %、30 秒で 26.2 %、60 秒で 34.3 %（まだ上がる）。APU の抽気の損失は 48（3.2 × 15）、APU の EGT は 570 °C。
    - パック 2 つ（20.8 psi、0.76）：45 秒後に 43.0 %。止まった所から回しても、45 秒で 42.9 %。
    - パック 1 つ（31.0 psi、1.13）：48.2 %。パック 0（34.9 psi、1.27）でも 48.2 %（X-Plane のスターターの上限）。
    - 弁を閉じると、N2 は 32 秒で 2 % を下回った。
    - パック 3 つの弱い空気でも、N2 は 30 秒で 26 % に届く（遅いだけで、燃料を入れる回転には届く）。
  - s529：92/0（12-18 6:20、359 秒、270 t、15 °C、P&W）。
    - パック 3 つ ON で START 4：ダクト 23.3 psi（X-Plane の空気 0.85）。始動弁 4 は開で、ENG 4 START VLV は出ない。N2 は 10 秒で 6.9 %、約 33 秒で 20 %（s283 の 25.5 psi では 21 秒）。燃料を入れてから 44 秒で 60 %。
    - パック 2 つ ON で START 2・1 を同時に：左のダクト 17.2 psi（0.63）。始動弁 1・2 は開。N2 は 10 秒で 4.0・4.6 %、エンジン 2 は約 63 秒で 20 %（エンジン 1 は 19.5 %）。パックを止めると、5 秒でダクトは 31.1 psi（1.13）に戻った。燃料を入れてから 36 秒で 60 %。
    - APU の EGT は 601 °C（始動の間の空気の上限で、抽気の損失 65.4）。3 発の idle は N2 66〜70 %、EGT 280〜343 °C。
  - s283：`s283` 79/0（2026-12-18 09:40、カスタム acf。外気 14.7 °C・1008 hPa）：パック 2 を ON にした ENG 3・4 の同時の始動で、始動弁は 2 発とも開、ダクトは 25.3 psi。N2 20 % は始動弁を確かめてから 20.9 秒（エンジン 3 はその 0.6 秒後）、燃料を入れてから 42.0 秒で 60 %。パック OFF の ENG 1・2 も 2 発とも開き、17.6 秒で 20 %、40.2 秒で 60 %。4 発の idle は N2 66〜70 %、EGT 282〜344 °C。START VLV は出ない。この外気では前の作りでも 2 発とも開いていたので、12-04 の回（21.3 秒・41.2 秒・16.6 秒・40.0 秒）と同じ。Lua の誤りなし、Log.txt はいつもの外装のテクスチャだけ。
- X-Plane の高地・高温の 2 発同時の始動（新しいシナリオ `s530_high_hot_two_starts`。「次にやること」の 30）：`s530` 72/0（2026-12-18 19:32、カスタム acf）。MMMX（標高 2,236 m）、外気 29.9 °C、791.2 hPa。パック 3 つ OFF の APU の空気だけで ENG 4・3 を同時に始動：ダクトは始動の前 41.6 psi、2 発のスターターで 23.8 psi（模型は約 20〜24 psi。X-Plane の空気 0.867、APU の抽気の損失 50.0）。始動弁は 2 つとも 10 秒後に開き、ENG 3・4 START VLV は出ない（FCOM p.902）。N2 20 % は START 4 から 30.3 秒（エンジン 3 はその 0.6 秒後）、燃料を入れてから 54.0 秒・54.5 秒で 60 %。idle は N2 64.8・64.9 %、EGT 368・366 °C。APU の EGT は始動の間に 530〜594 °C、終わって 391 °C。Lua の誤りなし。
- レビューの指摘（2026-12-18 の Fable のレビュー、`D:\b747_review\review_1218\fable_review_1218.md` の 5）、直していない：
  - 状況（模型単体）：パックを全部 OFF にして、APU の空気だけで 4 発を同時に始動すると、ダクトは 10.6 psi になる。そこにパック 1 台か翼の防氷を足すと、4 つの弁が同じフレームで閉じる。0.04 秒後に 1〜3 番が開き直し、4 番は閉じたまま残る（ENG 4 START VLV になる状態）。
  - 理由：開く確かめ（開いた後もダクトが 10 psi を保てるか）を番号の順にしていて、開いた弁の流れを足していくため。開いた後の余裕を持たせていない。実機なら、どの弁も同じダクトの圧を受ける。
  - 直さない理由：手順の範囲（2 発同時：FCOM p.123-124 (NP.21.29-30)）では、ダクトは 22 psi 以上で余裕がある。4 発同時は手順に無い。直すなら、弁を同じ圧で一度に決める形（全部が開けないときに、どれを待たせるか）を決める必要がある。

## 16. GE の逆推力の抽気（2026-12-19、PNEU-12。利用者の「僕の許可取らずに勝手に開発続けてていいよ」）

- 前の作り：
  - GE の機体の逆推力は、そのエンジンが運転中で、火災スイッチが通常の位置で、PRV・HPSOV が故障で閉じていなければ動いた（N19-ENG-25、notes/ATA-70-80.md §43）。
  - 抽気の模型とはつながっていなかった。ENGINE BLEED スイッチが OFF なら PRV と HPSOV は閉じたままなのに逆推力は動き、抽気の過熱のラッチや始動中でも動いた。
- 資料：
  - FCOM p.576（2.10.24、570）：逆推力のとき、HP bleed valve と PRV が開く。ただし、前のまたは今の抽気の過熱のときと、始動弁が閉じていないときは、PRV は閉じたまま。
  - FCOM p.613（2.40.3、570）：逆推力の抽気は、Engine Bleed Air スイッチが ON でも OFF でも使える。ただし、PRV が故障で閉じている、抽気の過熱で PRV が閉じた、始動弁が閉じていない、のどれかのときは使えない。
  - ATA30_32_35_36 p.54（36-10 p.20、HPSOV の制御回路）：開のソレノイドは、ENGINE BLEED の ON か逆推力の操作で 0.5 秒動く。閉は、スイッチ OFF・火災スイッチ・470 °F の過熱スイッチ。過熱のラッチは、スイッチと逆推力による開を止める。
  - ATA30_32_35_36 p.68（36-10 p.34、PRV の制御回路）：過熱のラッチは、スイッチ・逆推力の展開・NAI による開を止める。始動中は閉じ、始動弁が閉じてから 15 秒は開かない（§4 の `PRV_START_DELAY_S`）。
  - ATA70_80 p.440（78-00 p.44）：逆推力の空気は、precooler の下流の供給ダクトから、T/R PRSOV（28 V DC のソレノイド、70 psig に調圧）を通る。
  - ATA70_80 p.469（78-00 p.73）：逆推力を動かすのに要るのは、地上・DC・空気（エンジン、APU、地上の空気）。逆推力レバーを上げると T/R PRSOV と DPV が開く。FCOM p.893（7.20.23、570）：エンジンの抽気で動き、エンジンが回っていないと動かない。APU と地上の空気は整備のためと見て、今までどおりエンジンの運転を要るとした。
  - ATA70_80 p.473：GE の ENG n REVERSER は、要求と位置の食い違いが 2 秒（N19-ENG-19 から）。
- 直したこと：
  - 抽気の模型（`B747.55.bleed_model.lua`）：GE の機体で逆推力が格納の位置から出ている間（新しい入力 `rev_out`）、ENGINE BLEED が OFF でも HPSOV（N2 が低い所で）と PRV を開く。過熱のラッチ、火災スイッチ、始動弁が閉じてからの 15 秒は、今までどおり開かない。PRSOV はスイッチのまま。
    - `rev_out` は、グルー（`B747.55.xt.bleed.lua`）が X-Plane の `sim/flightmodel2/engines/thrust_reverser_deploy_ratio`（1 % を超える）から作る。P&W と RR の機体では作らない。
  - 逆推力の空気 `rev_air`（新しい dataref `laminar/B747/air/engine_rev_air[4]`。keysystems の init のスクリプトで作る）：PRV が開いているか、逆推力の指令で開けられるときに 1。開けられるのは、ASCTU の DC があり、火災スイッチが通常の位置で、過熱のラッチが無く、始動弁が閉じて 15 秒たったとき。
    - PRV の故障の閉で 0、故障の開で 1。ASCTU の DC が無いときは、PRV の位置のまま。
  - 逆推力の模型（`B747.40.reverser_model.lua`）：GE の逆推力は `rev_air` が無いと動かず、要求と食い違えば 2 秒で ENG n REVERSER。P&W と RR は使わない。読むのは `B747.40.xt.reverser.lua`（別のプラグインの dataref なので 1 フレーム遅れる）。
- 簡略と推定：
  - 実機では、逆推力の操作が開のソレノイドを 0.5 秒動かし、ラッチ式の弁がその位置に残る。ここでは、逆推力が格納の位置から出ている間だけ開く形にした（推定）。スイッチ OFF なら、格納すると PRV はまた閉じる。
  - `rev_air` を「PRV が開いているか、逆推力の指令で開けられる」としたのは、逆推力が PRV の開を待ち、PRV が逆推力の展開を待つ行き詰まりを避けるため（推定）。
  - T/R PRSOV と DPV、逆推力の空気の圧（70 psig）は作らない。空気の有無だけ。
  - HPSOV が故障で閉じていると動かない（N19-ENG-25）のは前のまま。
  - `laminar/B747/air/engine_rev_air` は keysystems の init で 0 から始まる。抽気のグルーが初めて書くまで（読み込みの直後のフレーム）、GE の逆推力は動けない（試験のモックは既定が真なので見えない。2026-12-19 のレビュー）。
- 試験（LuaJIT）：
  - `bleed_model_test` 164（+13）：スイッチ OFF の逆推力で HPSOV と PRV が開く。格納でまた閉じる。火災スイッチ・PRV の故障の閉・DC の無いときは空気が無い。過熱のラッチでは、逆推力でも開かない。始動弁が閉じて 14 秒はまだ無く、16 秒で戻る。
  - `bleed_module_test` 101（+6）：GE は X-Plane の逆推力の位置から PRV を開く。P&W は開かない。始動弁の故障の開で `engine_rev_air` が 0、閉じて 15 秒で 1。
  - `reverser_model_test` 55（+5）、`reverser_module_test` 101（+2）。`bleed_fail_test` 73 は変わらず。静的な試験はすべて合格。
- X-Plane（カスタム acf、2026-12-19 午後）：
  - `s539_rev_bleed_ge`（新しい）22 合格・0 不合格。
    - Saudia の GE の機体で ENGINE BLEED 1 を OFF にすると、エンジン 1 の抽気の圧は 0 になり、`engine_rev_air[0]` は 1 のまま。
    - 逆推力を引くと、逆推力 1 は 2.8 秒で出て、PRV が開いて圧が 60 psi になった。格納して 2 秒で圧は 0 に戻った。
    - 抽気の過熱の故障を入れると 5.6 秒でラッチして `engine_rev_air[0]` が 0 になり、故障を消してもラッチは残った。
    - そこで逆推力を引くと、逆推力 2〜4 は 2.8 秒で出て、1 は格納のまま、ENG 1 REVERSER が出た（ENG 2 REVERSER は無い）。写真では、EICAS に ENG 1 REVERSER・BLD 1 OVHT/PRV・>BLEED 1 OFF があり、REV は 2〜4 番だけ。
    - 格納で ENG 1 REVERSER は消えた。ENGINE BLEED 1 を ON に戻すとラッチが戻り、空気が戻った（圧 60 psi）。
  - `s538`（ICE-05：抽気スイッチ ON の逆推力）15 合格・0 不合格。逆推力は 2.8 秒で出た。
  - 回帰試験は 388 本・27,547 件すべて合格。Lua の誤りは 0。

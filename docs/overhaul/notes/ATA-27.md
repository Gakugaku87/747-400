# ATA 27 Flight Controls — 実装ノート

GAP ID の接頭辞：`FCTL`。2026-10-23 作成。コードは `overhaul` ブランチ（041c9ffa）時点。

## 1. 概要

- 対象：エルロン（内側・外側と外側ロックアウト）、スポイラーとスピードブレーキ（自動を含む）、後縁（TE）・前縁（LE）フラップ（FCU による制御・保護・表示）、水平安定板トリム（SRM・STCM・cutout・alternate・greenband）、エレベーターとフィール、ラダー（rudder ratio changer、トリム）、FLT CONTROL HYD POWER、フラップ表示、FCOM 9.30 の EICAS メッセージ。
- 担当外（接点だけ書く）：ヨーダンパーの制御則・AP サーボ・autotrim 指令の計算（ATA 22）、油圧の発生（ATA 29、`notes/ATA-29.md`）、stall / configuration warning（27-32・27-90、crew alerting 担当）、STATUS ページそのもの（ATA 31）。
- 使った資料（ページは PDF ページ）：
  - ATA27：27-00 p.3–48、27-10 p.49–136、27-60 p.137–210、27-50 p.211–340、27-80 p.341–414、27-40 p.415–524、27-30 p.525–590、27-20 p.591–688。見た図：p.57・59・107・133・165・181・183・205・207・289・335・337・339・345・399・411・413・521・523・587・637・685。27-90 は接点だけ（p.726–740）。
  - FCOM 9.10（p.927–940）、9.20（p.941–956）、9.30（p.957–958）。関連：L.10（p.79・80・82・83）、NP.21（p.107・117・120–121・126・140・148–149）、Bulletin TB1-4（p.47）・TB1-14（p.49）・TB1-15（p.53–54）、2.40.4（p.614）、6.20（p.803・804・819）、11.40.44（p.1320）。FCTM p.283（8.5）、p.289–290（8.11–8.12）。
- 型式差（FCOM の 109/405/570）：舵面位置表示は 109 が STATUS、405/570 が secondary engine 画面（FCOM p.938 (9.10.12)）。Mach stability trim は 570 だけ（FCOM p.945 (9.20.5)）。greenband の mid 帯の照明方式（FCOM p.944 (9.20.4)）。スピードブレーキ使用の非推奨はフラップ 10 超（405）／20 超（109, 570）（FCOM p.83 (L.10)）。エンジン型式（PW/GE/RR）による操縦系統の違いは資料に無い（takeoff configuration warning の N1 閾値だけ：ATA27 p.730 (27-90)）。
- 資料の食い違いと採用：
  1. 外側エルロンのロックアウト：FCOM は「238 kt で中立に固定」（FCOM p.947 (9.20.7)）、E&M は 232/238 kt・M 0.51/0.53 のヒステリシスと LE group A の条件（ATA27 p.106 (27-10)）。内部論理は E&M に従う（矛盾しない）。
  2. >SPEEDBRAKES EXT：FCOM（p.958 (9.30.2)）、ATA27 p.205（脚 down&locked でないことを追加、推力レバー「アイドルから 5° 以上」）、ATA27 p.740（27-90：TRA 40°）で食い違う。条件の組み立ては FCOM、閾値は p.740 を採用。
  3. >STAB GREENBAND：FCOM は Advisory（p.958）、ATA27 p.523 は caution/status で「地上のみ・CG 入力無効」を付記。レベルは FCOM、条件に E&M の付記を採用。
  4. stab trim cutout の復帰：FCOM は「自動遮断後は ON にするまで遮断のまま」（p.945 (9.20.5)）、E&M は「ON か CUTOUT から AUTO に戻すと 5 s 後に開」（ATA27 p.450）。両立するので両方実装する。
  5. エレベーターの可動範囲：E&M は内側 25° 上・15° 下（ATA27 p.548）。コードと acf は 22°/17°。E&M を採用（要確認）。
  6. LE フラップが secondary に切り替わる遅れ：FCOM は 20–45 s（p.953 (9.20.13)）、E&M は「time delays」とだけ（ATA27 p.381）。FCOM の値を使う。TE は E&M の 7 s（脚の動作中 42 s）（ATA27 p.284）。

## 2. 構成

### 2.1 舵面とアクチュエータ

| 舵面 | 駆動 | 油圧系統 | 可動範囲 | 典拠 |
|---|---|---|---|---|
| 内側エルロン ×2 | PCP 1 台（2 系統、内部で分離） | L 1+3、R 2+4 | ±20°（ホイール約 45° で最大） | FCOM p.948 図、ATA27 p.94・98、p.59 図 |
| 外側エルロン ×2 | PCP 1 台（2 系統）＋ lockout 機構（電動アクチュエータ） | L 1+2、R 3+4 | 上 25°・下 15° | FCOM p.948 図、ATA27 p.102・112・114 |
| CLCP ×2 | デュアルタンデムの油圧ブースター。AP サーボ弁内蔵。第 3 AP 横アクチュエータは系統 1 | 2 系統（組は資料に記載なし） | ±2 in | ATA27 p.80–86 |
| スポイラー 1–12 | 各 1 本（単系統）。1–5・8–12 が flight、6・7 が ground | 2: 2,3,10,11／3: 1,4,9,12／4: 5–8 | 45°（5・8 は空中 20°、6・7 は 0/20/45 の 3 位置） | FCOM p.952 図、ATA27 p.138・156・160・190 |
| 内側エレベーター ×2 | PCP（2 系統） | L 1+2、R 3+4 | 上 25°・下 15° | FCOM p.943 図、ATA27 p.532・548 |
| 外側エレベーター ×2 | 内側に機械的に追従（単系統）。リンク破断で中立へ | L 1、R 4 | 内側に追従（中立は内側より 2° 下） | ATA27 p.550・552 |
| 水平安定板 | ボールねじ。油圧モーター 2（STCM 2 台）、モーター毎の油圧ブレーキ | 左 STCM＝3、右 STCM＝2 | 0–15 units（電気トリムの制限は §4.5） | ATA27 p.418・432・462・468–470 |
| 上ラダー | アクチュエータ 3（PCM） | 上 1、中・下 3。YD 上は 3 | 低速 32°、高速 5° | ATA27 p.600・652・658、FCOM p.950 図 |
| 下ラダー | アクチュエータ 2（PCM） | 上 4、下 2。YD 下は 2。系統 4 にヒューズ | 同上 | ATA27 p.600・602・650 |
| TE フラップ ×4 | 各翼 IB・OB（triple slotted）。IB と OB で別の PDU（油圧モーター＋電動モーター、トルクチューブ、ボールねじ） | IB 1、OB 4（電動は交流） | 0–30 units | FCOM p.953、ATA27 p.216・234・244・248 |
| LE フラップ 28 | VC 22（1A–10、17–27）＋ Krueger 6（11–16）。PDU 8（空気圧モーター＋電動モーター） | 空気圧（左右ダクト） | 格納／展開の 2 位置 | ATA27 p.344・346・359・368・374 |
| エレベーターフィール | フィール計算機＋フィールユニット | 2+3（遮断弁の上流から取る） | — | FCOM p.943、ATA27 p.532・564 |

- 一次操縦系統に manual reversion は無い（FCOM p.941 (9.20.1)）。
- LE の群（FCOM の表示は各翼 outboard・midspan・inboard の 3 箱）：PDU は各翼 1–4（外→内）（ATA27 p.359）。group A＝PDU 2・3・4、group B＝PDU 1（ATA27 p.413 図）。outboard＝1A–5、midspan＝6–10、inboard＝Krueger 11–13（ATA27 p.368・372）。midspan が PDU 2・3、outboard が PDU 1 なのは p.345 の図の配置からの `推定`。

### 2.2 Flight Control Electronics（FCE）

- FCU ×3（L/C/R、同一品で取付位置で機能が決まる）：フラップの制御・保護・表示。安定板位置の中継も行う（ATA27 p.16・35–36・228）。
- SRM ×2（stab trim / rudder ratio module）：stab trim、aileron lockout、RRC。各機能は双方の SRM が持ち、一方が制御・他方が待機（ATA27 p.16・31–32・104・640）。
- YDM ×2：上下ヨーダンパー（ATA 22）（ATA27 p.16・38）。
- PSM ×4：左 PSM 1L・2L が左 FCU・左 SRM・上 YDM、右 PSM 1R が中央 FCU・下 YDM、2R が右 FCU・右 SRM（ATA27 p.18–24）。

### 2.3 電源

| 機器 | 電源 | 典拠 |
|---|---|---|
| PSM 1L・2L | 115V AC standby bus、監視は 28V DC battery bus | ATA27 p.22 |
| PSM 1R／2R | 115V AC bus 1＋28V DC bus 1／AC bus 2＋DC bus 2 | ATA27 p.24 |
| フラップ input actuator（一次） | 115V AC bus 1（PRI TE FLAPS）、28V DC bus 1 | ATA27 p.232、p.339 図 |
| TE alternate モーター | 115V AC bus 4（IB）、bus 3（OB）。ALT FLAP リレーは 28V DC bus 3（OB は bus 4） | ATA27 p.339 図 |
| LE 駆動制御・alternate モーター | 例（左翼 group A）：制御 115V AC bus 3・28V DC bus 3、alternate モーターは drive 2＝AC bus 3、drive 3＝bus 4、drive 4＝bus 1 | ATA27 p.413 図 |
| TE フラップ制御 | main battery bus にも負荷あり（詳細は資料に記載なし） | FCOM p.819 (6.20.25) |
| auto speedbrake | 28V DC bus 1（AUTO SPD BRK） | ATA27 p.181・183 図 |
| speedbrake lever lock solenoid | 28V DC（bus は資料に記載なし） | ATA27 p.166 |
| RRC（上／下） | 115V AC・28V AC・28V DC の bus 3／bus 2 | ATA27 p.639 |
| stab trim（手動） | L STAB CONTROL CB（bus は資料に記載なし）。位置表示は 28V AC（STAB TRIM POS IND CB 2 つ） | ATA27 p.483・512 |
| 舵面・トリム位置トランスミッタ | 28V DC（SPD カード）、28V AC（synchro） | ATA27 p.120・202・580 |

- standby bus だけの状態：左翼 TE の位置センサーが非通電（expanded 表示で amber X）（FCOM p.955 (9.20.15)、ATA27 p.320）。LE は AC 制御が要るので展開できず、フラップ 1 選択後に FLAPS DRIVE（FCTM p.283 (8.5)）。

## 3. 操作と表示

### 3.1 操作（FCOM p.927–940 (9.10.1–14)）

- 操縦輪・操縦桿・ペダル：機長の操縦輪は ±90°、F/O は ±100°（ATA27 p.64・66）。操縦桿を押す／引くとトリムの反対方向を阻止（FCOM p.927）。ペダル約 4 in（ATA27 p.608）。
- 操縦輪の STAB TRIM スイッチ（2 個を同時に押す、ばねで中立）（FCOM p.927）。
- STAB TRIM cutout（2・3、ガード付き）：ON／AUTO（予定外のトリムで自動遮断）／CUTOUT（FCOM p.928 (9.10.2)）。
- ALTN STAB TRIM スイッチ（2 個同時、別チャンネル）（FCOM p.929）。
- AILERON トリムスイッチ（2 個同時）、RUDDER トリム選択器（ばねで中立）（FCOM p.930–931）。
- YAW DAMPER UPPER/LOWER スイッチと INOP 灯（スイッチ OFF か YD 不作動）（FCOM p.931）。
- SPEEDBRAKE レバー：DN／ARM／FLIGHT DETENT／UP。空中は自動ストップで FLIGHT DETENT まで（FCOM p.933 (9.10.7)）。
- フラップレバー：0（UP）・1・5・10・20・25・30、ゲートは 1 と 20（FCOM p.934–935、ATA27 p.224）。
- ALTN FLAPS ARM スイッチ（ALTN）と ALTN FLAPS 選択器（RET／OFF／EXT、最大フラップ 25）（FCOM p.935 (9.10.9)）。
- FLT CONTROL HYD POWER（overhead maintenance panel）：系統ごとに TAIL・WING の NORM／SHUT OFF と VALVE CLOSED 灯（FCOM p.940）。

### 3.2 表示

- 安定板トリム指示器（ペデスタル両側）：0–15 units、greenband（mid・nose down・nose up の 3 帯）、OFF フラグ（FCOM p.929・944、ATA27 p.502）。
- エルロントリム指示（操縦輪、最大 6 units）、ラダートリム指示（左右 10 units、不作動で黒いテープ）（FCOM p.930・949、ATA27 p.76・614）。
- EICAS のフラップ表示：normal／expanded（secondary）／alternate（§4.4）（FCOM p.936–938）。
- 舵面位置（STATUS または secondary engine 画面）：上下ラダー、左右外側エレベーター、4 枚のエルロン、スポイラー（左はスポイラー 4＝flight・speedbrake・ground、右はスポイラー 12＝flight・ground のみ）（FCOM p.939・947・951）。

### 3.3 EICAS メッセージ（FCOM p.957–958 (9.30.1–2)）

| メッセージ | レベル | 条件 | 典拠 |
|---|---|---|---|
| AILERON LOCKOUT | Advisory | lockout アクチュエータ位置が指令と不一致（両 SRM で検出） | FCOM p.957、ATA27 p.110・p.133 図 |
| >FLAP RELIEF | Advisory | load relief 作動中（relief 20 か 25） | FCOM p.957、ATA27 p.288・p.335 図 |
| FLAPS CONTROL | Caution・beeper | 3 台の FCU が制御不能、または ALTN FLAPS ARM、または flap lever RVDT 2 個故障 | FCOM p.957、ATA27 p.335・411 図 |
| FLAPS DRIVE | Caution・beeper | secondary でも駆動できない、または非対称 | FCOM p.957、ATA27 p.290・294・384 |
| FLAPS PRIMARY | Caution・beeper | 1 つ以上の群が secondary（電動）で動作 | FCOM p.957、ATA27 p.284・381 |
| >FLT CONT VLVS | Advisory | 操縦系統の遮断弁が 1 つ以上「全開でない」 | FCOM p.957、ATA27 p.14 |
| RUD RATIO DUAL／SNGL | Advisory | RRC が両方／片方故障 | FCOM p.957、ATA27 p.647 |
| SPEEDBRAKE AUTO | Advisory | 自動スピードブレーキの故障（§4.2） | FCOM p.957、ATA27 p.184・p.205 図 |
| >SPEEDBRAKES EXT | Caution・beeper | §4.2 | FCOM p.958、ATA27 p.740 |
| >STAB GREENBAND | Advisory | 前脚オレオ圧スイッチと選択 greenband の不一致 | FCOM p.958、ATA27 p.510・523 |
| >STAB TRIM 2, 3 | Advisory | 自動遮断、cutout が CUTOUT、または指令したが該当アクチュエータが動かない | FCOM p.958、ATA27 p.455–456 |
| STAB TRIM UNSCHD | Caution・beeper | 予定外の動きで自動遮断しない、または AP engage 中に ALTN トリム使用 | FCOM p.958、ATA27 p.458 |
| >YAW DAMPER LWR, UPR | Advisory | YD 故障・電源喪失（モジュール、アクチュエータ、IRU OFF/ALIGN、スイッチ OFF、電源 OFF） | FCOM p.958 |
| SPEEDBRAKE ARMED | Memo | レバーが ARM | FCOM p.958 |

- STATUS（E&M）：AILERON LOCKOUT、SPEEDBRAKE AUTO、TE FLAPS、FLAP SYS MONITOR、FLAP CONTROL (L,C,R)、FLAP LOAD RELIEF（エアデータ喪失）、LE SINGLE DRIVE、LE MULT DRIVE、STAB TRIM UNSCHD、STAB AUTO CUTOUT、STAB TRIM、STAB SPEED TRIM、STAB AUTO TRIM、ELEVATOR FEEL、RUDDER RATIO、RUD TRIM CTR（ATA27 p.133・205・337・411・523・587・685 の各図）。

## 4. 内部ロジック

擬似コードの「A が t s」は条件 A が t 秒続いたら成立の意味。角度はホイール・レバーの角度、units はフラップ／トリムの単位。

### 4.1 エルロンと外側ロックアウト

- 横操縦の入力は左ケーブル→feel・trim・centering 機構→左右 CLCP→aileron programmer→内側 PCP と（lockout 経由で）外側 PCP。programmer は初期の舵角が大きく、ホイール約 45° で全舵角、それ以上はスポイラーだけが増える（ATA27 p.54・88・134）。曲線（p.59 図からの読み取り、`推定`）：内側 10°→5.5°、20°→11°、30°→15.5°、40°→19°、45°→20°。外側上げ 10°→7.5°、20°→14°、30°→20°、47°→25°。外側下げ 10°→4.5°、20°→8.5°、30°→12.5°、45°→15°。
- AP：CLCP を逆駆動。約 14 lb で乗員が override、AP の権限はホイール約 25°（ATA27 p.82）。
- トリム：feel 機構の中立を電動アクチュエータで移動。最大 6 units＝ホイール 47°（±3°）（ATA27 p.76、FCOM p.947–948）。AP engage 中のエルロントリムは禁止（FCOM p.79 (L.10)）。

```
LOCK   = GRP_A_LE_RETRACTED & (Vc > 238 | M > 0.53)
UNLOCK = !GRP_A_LE_RETRACTED | (Vc < 232 & M < 0.51)
それ以外は前回の指令を保持                              -- ATA27 p.106、p.107 図
制御 SRM：電源投入時にランダムで 1 台、他方は待機。左 SRM は左 ADC が主・右 ADC が副（右は逆）（p.104・108、p.44）
FCU のフラップ入力喪失 → 速度/Mach だけで判定（p.108）
両 SRM の lockout 機能が無効 & 空中 → 両方 unlock（default）（p.108）
監視：指令から 45 s 以内に lock/unlock しない → 他 SRM へ移管、移管後も同じ → AILERON LOCKOUT（advisory＋status）
      locked と unlocked の位置信号が同時に 40 s → 同様（p.110）
```

- 3 台の FCU が同時に故障した事例では外側エルロンが unlock した（FCOM p.53 (TB1-15)）。乗員から見える挙動はこれに従う。
- アクチュエータの移動時間は `資料に記載なし`。

### 4.2 スポイラー・スピードブレーキ

- 横操縦：差動機構 2 台。左は 3・4・5 と 8・9・10、右は 1・2 と 11・12 を動かす（ATA27 p.143）。ホイール約 8–14° で動き始め、比例して 1–4・9–12 は最大 45°、5・8 は最大 20°、6・7 は横操縦では動かない（ATA27 p.206、p.207 図）。スピードブレーキ展開中も横操縦で上下に動く（mixer）（ATA27 p.150、FCOM p.947 (9.20.7)）。スピードブレーキ展開中は横操縦のロール率が増す（ATA27 p.207 図）。
- レバーの位置：DN 0°、ARM 約 3°（ARM で S217 が閉）、FLIGHT DETENT 約 37°、UP 約 80°（ATA27 p.162、p.165 図）。空中は 28V DC の lock solenoid が FLIGHT DETENT で止める。solenoid 故障時もばねのローラーが detent を作る（ATA27 p.166）。

| スポイラー | 空中（FLIGHT DETENT まで） | 地上（UP まで） | 典拠 |
|---|---|---|---|
| 3,4,9,10 | 約 6° から増え、FLIGHT DETENT で 45° | 45° | ATA27 p.164、p.165 図 |
| 5,8 | 約 6° から増え、約 35° で 20°（ratio changer 格納で 20° 制限） | 約 49° で 45°（系統 4 の U2 で ratio changer 伸長） | ATA27 p.156・194、p.165 図 |
| 6,7 | 約 28° で 20°（ground spoiler valve の U1） | 約 49° で 45°（U1＋U2） | ATA27 p.188・190、p.165 図 |
| 1,2,11,12 | 動かない | 約 43° から増え、約 74° で 45° | ATA27 p.164・186、p.165 図 |

```
IDLE13  = TL1 と TL3 がアイドルから 6–8° 以内（S1B・S3B → R7519・R7520）            -- ATA27 p.176・179
GND     = R837（primary）と R838（alternate）がともに GND：
          (HYD1 > 1600 psi & 胴体脚 down&locked & 胴体脚 not tilted) | (HYD4 > 1600 psi & 主翼脚 not tilted)  -- p.182、p.183 図
EXTEND  = IDLE13 & (S217=ARM | S861=リバースレバー 2 か 4 を引いた) & GND → R835 → アクチュエータ伸長 → レバー UP（全スポイラー 45°）
RETRACT = TL1 か TL3 を進める → R834 → アクチュエータ格納 → レバー DN（自動・手動どちらで出したときも）  -- p.180、FCOM p.951
          空中でも R834 側に給電される（p.181 図からの `推定`）
レバーを手で DN にすると no-back brake が滑り、アクチュエータは格納側へ電気的に戻る（p.170）
リバースレバー 2/4 はクラッチパックのカムでレバーを DN から機械的に持ち上げる（p.174）
電源：28V DC bus 1
SPEEDBRAKE AUTO = (S217 が非 ARM & アクチュエータが格納でない) | (R834 & R835 が同時) | (R837 ≠ R838)  -- p.184、p.205 図
```

- 用途：着陸（ARM）、RTO と ARM し忘れの着陸（リバース）、接地後のゴーアラウンドで格納（FCOM p.933・951 (9.20.11)、ATA27 p.158）。
- SPEEDBRAKE AUTO が出ているとき：自動展開を失う恐れ。ARM なら空中で不意に展開する恐れ。DN なら不意の展開は無い（FCOM p.952 (9.20.12)）。
- CONFIG SPOILERS 用に S217 が「レバー DN でない」を MAWEA へ出す（ATA27 p.169）。

```
>SPEEDBRAKES EXT = レバーが ARM より後ろ & RA > 15 ft &
                   ( RA ≤ 800 ft | TE フラップ 25/30 | 推力レバー 2 本以上が speedbrake power level（TRA 40°）より前 )
                   -- FCOM p.958、ATA27 p.740（MAWEA。left EIU の推力レバー、left 側の LRRA を優先）
```

- レバーの RVDT 3 個は FCC へ（FMC 喪失時の最小速度計算に使う）（ATA27 p.198）。スポイラー位置の表示はスポイラー 4 と 12 のトランスミッタ（ATA27 p.200）。

### 4.3 フラップ（FCU）

```
FCU の役割：L＝primary 油圧（TE）・空気圧（LE）、R＝primary 電動、C＝EIU への位置出力（C→L→R）。
           3 台とも故障保護と位置表示を常時行い、1 台で全機能を持てる              -- ATA27 p.230・316・352
レバー：RVDT 3 個の median（p.284）
順序（primary・secondary 共通）：UP→1：group A（inboard＋midspan）展開、TE は UP のまま
      1→5：TE 5、group B（outboard）展開。10/20/25/30：TE のみ
      格納：レバー 1 で IB TE < 4.5 units になったら group B 格納、レバー UP で OB TE が UP になったら group A 格納
      -- FCOM p.954 (9.20.14)、ATA27 p.381
TE primary（油圧）：input actuator（115V AC）→ IB/OB の PDU。priority valve は 2000 psi 超で開く（脚を優先）  -- p.232・241
```

- TE が secondary（電動）に移る条件（ATA27 p.284・290・292・294、FCOM p.953）：
  - 指令と位置の不一致（動かない）が 7 s（脚の動作中は 42 s）→ その群を右 FCU の電動へ（FLAPS PRIMARY）。動いた群は左 FCU の油圧のまま。
  - 油圧 < 1400 psi が 4 s → 電動。> 1600 psi が 4 s → 油圧へ戻る。油圧があるのに電動になった群は、格納して 10 s 後に油圧へ戻る（不具合が残っていれば次の操作で再び不一致）。
  - 逆方向に動く（moving away）0.5 s → bypass valve を閉じて電動。油圧中の逸走（uncommanded motion）0.5 s → 電動。電動中の逸走 4.0 s → electric disable relay で停止（FLAPS DRIVE）。
  - 電動で 25 s 動かない → FLAPS DRIVE と STATUS の TE FLAPS。
- TE 非対称：左右の IB の差が全行程の 6.2 %、OB は 3.4 % を超えて 0.1 s → bypass valve を閉じて停止、その群は電動も禁止（FLAPS DRIVE）。位置が一致したら監視はリセットするが、制御はレバー操作を待つ（ATA27 p.290・292、FCOM p.953）。
- LE（ATA27 p.381・384・387、FCOM p.953）：
  - primary は空気圧 PDU（約 9 s）、secondary は電動（約 90 s）（ATA27 p.363）。左右ダクトが各翼の LE を駆動。ダクト区画を隔離するとその側の LE は電動（FCOM p.614 (2.40.4)）。全抽気が止まると全フラップが secondary（FCOM p.49 (TB1-14)）。
  - 空気圧での不一致 → 遅れの後（FCOM：20–45 s）その群を両翼対称で電動へ。inboard か midspan のどちらかが故障したら両方。FLAPS PRIMARY、STATUS は LE SINGLE DRIVE（1 台）／LE MULT DRIVE（複数）。目標位置に着いたら空気圧へ戻る。
  - 空気圧での逸走 → 電動、空気圧は禁止のまま（LE MULT DRIVE）。電動での不一致 → flap protection relay で停止、FLAPS DRIVE（このとき FLAPS PRIMARY は抑止）。電動での逸走 → 停止、電源再投入まで復帰しない。
  - LE に非対称保護と load relief は無い（ATA27 p.352）。
- LE の自動格納（ATA27 p.382、FCOM p.955）：地上で空気圧モードのとき、エンジン 1・4 か 2・3 がリバース → group A を格納（9 s）、リバース信号が消えたら再展開。PDU が空気圧で故障していればその区画は格納しない。15 s で左 FCU が不一致を検出して右 FCU に移り、格納した group A を電動で展開する。
- load relief（ATA27 p.288、p.289 図、FCOM p.954）：IB と OB がともに油圧モードのときだけ。レバーは動かない。>FLAP RELIEF。エアデータを失うと STATUS の FLAP LOAD RELIEF。

| レバー | 速度増 | 速度減 |
|---|---|---|
| 30 | 178 kt で 30→25、203 kt で 25→20 | 195 kt で 20→25、170 kt で 25→30 |
| 25 | 203 kt で 25→20 | 195 kt で 20→25 |

- alternate（ATA27 p.296–302・388–390、FCOM p.935・954）：ALTN ARM → FCU は位置出力だけ（standby）、bypass valve を bypass、flap lever は不作動。選択器 EXT/RET で TE・LE の電動モーターを直接駆動（open loop）。EXT では全群がすぐ動き、TE は 25 で止まる（limit switch）。RET では LE は IB TE が完全に格納されるまで出たまま（interlock）、その後一斉に格納。途中で止めるには OFF。非対称保護・load relief なし。解除するとフラップはレバー位置へ動く（レバー・input actuator・位置が一致していなければ）。
- 3 FCU 同時故障の影響（FCOM p.53–54 (TB1-15)）：FLAPS CONTROL、primary/secondary の制御と位置表示が不作動、alternate は使えるが expanded 表示が出ない、AP 不作動、FD が出ないことがある、PFD のフラップ速度が出ない、外側エルロン unlock、アイドルは approach idle、stall warning のマージン減、GPWS の TOO LOW FLAPS。
- 時間：TE の primary・secondary の所要時間は `資料に記載なし`（secondary は primary よりずっと遅い：FCOM p.953、FCTM p.290 (8.12)）。

### 4.4 フラップ表示（FCOM p.936–938・954–955、ATA27 p.318–322・398–400、p.399 図）

```
SHOW = (レバー ≠ UP) | (いずれかの面が UP でない) | (全面 UP になってから 10 s 以内)
MODE = ALTN ARM なら ALTERNATE、secondary 動作中か非正常位置なら EXPANDED、それ以外 NORMAL
NORMAL  ：テープ 1 本。UP と 1 の間＝group A 移動中（½ unit）、1＝group A 展開・TE UP、1–30＝最も遅い TE 群の実位置
EXPANDED：TE 4 本（白＝正常、amber＝非対称か駆動故障）、LE 6 箱（白枠＝格納、白斜線＝移動中、緑塗り＝展開、amber＝駆動不作動）
          位置データ無効の TE は amber X（STATUS の FLAP SYS MONITOR）
ALTERNATE：EXPANDED と同じ。ただしレバーの線と数字は出さず、5 と 25 に index mark
レバーの線と数字：移動中は magenta、全面がレバー位置に一致したら green
```

- 位置センサー：TE は各フラップ外側トランスミッションの RVDT（4）と PDU の RVDT（2）、LE は PDU の位置スイッチ（ATA27 p.310–314・394–396）。
- リバースによる LE 自動格納中は表示が「移動中」になる（FCOM p.955）。

### 4.5 水平安定板トリム

```
指令源：ALTN スイッチ（両 STCM のソレノイドへ直接）、操縦輪スイッチ（SRM の auto/manual transfer relay 経由）、
       autotrim（FCC→SRM）、speed trim（SRM）                                    -- ATA27 p.430・483・490
STCM：MOV（常時開）→ arm/control ソレノイド対 → ブレーキ解除 → 油圧モーター。片方だけなら半速（p.462・470）
位置：units と安定板の角度は 1 unit = 1°（0 units = 前縁上げ 3°、15 units = 前縁下げ 12°）  -- ATA22 p.132 の表
速度（rate solenoid：Vc ≤ 220 kt で ON、≥ 230 kt で OFF）                       -- p.452
  manual・ALTN・full-rate autotrim（2 モーター）：0.5°/s（低速）、0.2°/s（高速）
  autotrim・speed trim（1 モーター）：0.25°/s、0.1°/s。両 SRM の rate 制御故障 → 低速側の値
電気トリムの制限：ANU 11.6、AND 1.8。脚 down か LE フラップが UP でない、または speed trim 中 → AND 0.8。FRAT → ANU 13.5
ALTN：0.25–14.75（安定板のリミットスイッチ）                                    -- p.483・490・520、p.521 図
column cutout：操縦桿がトリム方向と逆に約 4.5° → 電気トリム（manual/auto/speed）の control ソレノイドを遮断。ALTN は遮断しない  -- p.476・483、FCOM p.945
両スイッチの不一致（機長と F/O、ALTN と操縦輪が逆）→ トリムしない（FCOM p.944）
```

- AP との関係（FCOM p.945 (9.20.5)、ATA27 p.483・488）：AP 1 台 engage 中に操縦輪スイッチ → AP 解除＋トリム。複数 engage 中は操縦輪スイッチ無効（autoland の autotrim 中は FCC が手動入力を無視して engage を保つ）。ALTN は AP の指令に優先し AP を外さない（autotrim 中の使用で STAB TRIM UNSCHD）。
- autotrim：左 SRM は L/C FCC、右 SRM は C/R FCC。エレベーター偏位に基づく指令が 3.5 s 続いたら作動（autoland 中は遅延なし）。FRAT は LAND 2・RA < 120 ft・両 SRM 有効（ATA27 p.488）。指令の計算は ATA 22。
- speed trim（ATA27 p.486、FCOM p.945）：1 台の SRM（ランダム）が半速で行う。空中 20 s 後、Vc ≤ 220 kt、手動/ALTN の入力なし、autotrim でないとき engage。速度増 → ANU、速度減 → AND（engage 時の速度と安定板位置に同期）。手動/ALTN 入力、FCC の engage/解除、column cutout で解除。両 SRM で失うと STATUS の STAB SPEED TRIM。
  - 制御則（ATA22 p.159 の図）：安定板の変化は 120 kt で 0、220 kt で機首上げ 2.55°（最大の権限）まで直線（1 unit = 1° なので 0.0255 units/kt）。engage のときの速度と位置に同期する。
  - 選び方（ATA22 p.155–157）：左 SRM は機長側の ADC が主・F/O 側が副、右は逆。副は他方の SRM が無効のときだけ使い、他方が有効なら主を失ったときに他方へ移る。2 つの ADC が 10 kt 違うと air data 無効（comparison fault）。select は air data・安定板位置・空地が有効で、他方の SRM が select していないとき。engage は select かつ「地上・手動・ALTN・左右の SRM の FCC autotrim」のどれでもないとき（p.157 の図）、空中 20 秒後（p.156）。
- cutout と自動遮断（ATA27 p.450、FCOM p.945）：CUTOUT＝MOV 閉。AUTO＝両 SRM が両 STCM の MOV を制御（AUTO に 5 s で開指令、開閉指令は 10 s パルス）。STCM のブレーキ解除圧スイッチが「圧あり」で unscheduled monitor が動きを検出 → 両 SRM が閉。ON は自動遮断を無効にして開。自動遮断後に開くには ON（FCOM）か、ON/CUTOUT から AUTO に戻す（E&M）。閉じない MOV は STATUS の STAB AUTO CUTOUT。

```
>STAB TRIM n = (有効な手動指令中に片方のブレーキ解除圧スイッチだけ「圧あり」＝半速) | 自動遮断 | cutout n = CUTOUT
  ラッチ（CUTOUT 以外）。解除：手動指令で全速に戻る | 系統圧の回復（低→高） | 自動開指令 | ON。CUTOUT→AUTO で 5 s 後に消える
  両 cutout が AUTO で自動遮断したら 2 と 3 の両方                                -- ATA27 p.455–456
STAB TRIM UNSCHD = (autotrim/speed trim/default mode で有効な指令なしに動く | 指令と逆に動く) & 自動遮断していない
  停止後 30 s 表示。自動遮断した場合は抑止（代わりに >STAB TRIM 2・3）               -- ATA27 p.458
```

### 4.6 greenband と STAB GREENBAND

- 帯（units）：mid 3.35–8.15、nose up 帯（前方 CG）3.35–10.15、nose down 帯（後方 CG）1.35–8.15（ATA27 p.521 図）。FCOM は「mid、mid＋AND 側、mid＋ANU 側の 3 種」（FCOM p.944 (9.20.4)）。
- 選択：MAWEA が FMC の CG・GW・thrust から表で選び、takeoff enable 中に点灯、V1（takeoff inhibit）を超えたら消灯（ATA27 p.514）。表の中身は `資料に記載なし`。TAKEOFF REF で CG を入れると FMC が離陸トリム（0.1 unit 刻み）を出し、指示器の greenband を更新する（109, 570）。405 では trim が greenband 内のときだけ小文字で出る（FCOM p.1320 (11.40.44)）。
- 実装案（`推定`）：FMC の離陸トリムが 8.15 を超えたら nose up 帯、3.35 未満なら nose down 帯、それ以外は mid 帯を選ぶ。3D は帯 1 本の平行移動しかできないので、選んだ帯の中心に置く（幅の違いは出せない）。→ 段 2c で実装（§13）。3D の帯は obj から測ると長さ 4.63 units、指示 0〜1 で中心 3.81〜8.12 units だったので、mid は中央、nose up は上端を 10.15、nose down は下端（3D の下限 1.49）に合わせる。
- 前脚オレオ圧スイッチ：圧高（前方 CG）で接地＝FWD、開＝AFT。mid 帯なら比較しない。選択帯と不一致 → >STAB GREENBAND（地上のみ、CG 入力無効でも出る）。設定圧は `資料に記載なし`（ATA27 p.508–510、p.523 図）。
- CONFIG STAB：離陸推力で安定板が選択帯の外（MAWEA、左 FCU の安定板位置を優先）（ATA27 p.496・729–730）。crew alerting 担当。
- 指示器：電源喪失で全体が暗く OFF フラグ、信号喪失は暗くなるだけ（ATA27 p.502・512）。

### 4.7 エレベーターとフィール

- 操縦桿→前後クアドラント→内側 PCP、外側は内側に追従（ATA27 p.528・534・552）。AP は後部クアドラントの 3 本のアクチュエータ（同 p.528）。
- フィール計算機は pitot/static（速度）と安定板位置（CG 補正）から系統 2・3 の圧を調圧してデュアルのフィールアクチュエータへ。片系統喪失でフィールは変わらない。両系統喪失ではセンタリングばねだけ（速度に依存しない）。安定板入力リンクの故障では high feel 側（FCOM p.943、ATA27 p.564–574）。調圧出力の差 25 % で STATUS の ELEVATOR FEEL（ATA27 p.564、p.587 図）。

### 4.8 ラダー・RRC・トリム

- ペダル→後部クアドラント→feel・centering・trim→上下 RRC→上下 PCM。YD は PCM 内で加算され、ペダルを動かさない。YD の権限は ±4°（ATA27 p.596・598・656、FCOM p.949）。
- RRC（ATA27 p.634・636、p.637 図）：アクチュエータは 155.5 kt まで 0 in、450 kt 以上で 1.0 in（全行程 1.02 in）。ラダー舵角は 0 in で 32°、1.0 in で 5°。曲線の読み取り（`推定`）：170 kt≒0.2、195≒0.4、245≒0.6、310≒0.8、355≒0.9、420≒0.97 in。延長量と舵角の関係は `資料に記載なし`（直線と仮定すると 250 kt で約 15°、367 kt で約 7°。地上試験の「367 kt 位置で 6–8°」（p.682）と合う）。
- RRC の制御（ATA27 p.636・639–648）：1 台の SRM（ランダム）が上下を制御、上下を別の SRM が持つこともある。ADC は SRM ごとに主・副。有効な速度を失うと上は 329 kt、下は 209 kt 相当に固定。SRM が autotrim/autoland なら 0 kt（全権限）。故障したアクチュエータは最後の位置のまま（FCOM p.949）。50 kt 未満が 20 s 続くと一定の格納信号（stall current limit）。監視は 2 s 系（feedback < 0.35 V、28V DC/AC 基準、励磁）と latch 系（servo 誤差 > 0.01 in で 160 kt 未満は抑止、mode/command/output coincidence）。片方失うと RUD RATIO SNGL、両方で DUAL、STATUS は RUDDER RATIO（latch）。
- 片方故障時：その舵面の応答は故障時のまま。高速での急な操作は過大舵角、低速では全舵角が出ないことがある、横風能力が減る（FCOM p.949）。
- トリム（ATA27 p.614–620・625–626、FCOM p.949）：28V DC アクチュエータが feel 機構を回し、ペダルの中立が動く。±10 units（全行程の 80 %）。指示はアクチュエータの RVDT（信号喪失で 0、電源喪失で OFF フラグ）。E&M には press-to-center（1° 以内で停止、30 s 超などで RUD TRIM CTR）があるが FCOM の操作子には無い。
- 系統 4 のヒューズ：14–16 gpm が 2 s で閉（ATA27 p.602）。

### 4.9 FLT CONTROL HYD POWER 遮断弁

- 主翼 4 個（エルロン・スポイラー）、尾翼 4 個（エレベーター・ラダー）、28V DC モーター。全開でないと VALVE CLOSED 灯と >FLT CONT VLVS（ATA27 p.10–14、FCOM p.940・957）。フィール計算機と STCM の供給は遮断弁を通らない（ATA27 p.432・532）。HYD-22（`notes/ATA-29.md`）と同じ部品。

## 5. 他系統とのつながり

| 方向 | 相手 | 内容 | 典拠 |
|---|---|---|---|
| 入力 | 油圧（ATA 29） | 系統 1–4 の圧で各舵面（§2.1）。フラップは 2000 psi の priority valve、FCU は 1400/1600 psi の判定。auto speedbrake は系統 1/4 > 1600 psi（HYDIM 経由）。STCM のブレーキ解除圧 | ATA27 p.40・183・241・292・455 |
| 入力 | 空気（ATA 36） | 左右ダクト圧 → 各翼の LE PDU | FCOM p.614・953、ATA27 p.346 |
| 入力 | 電源（ATA 24） | §2.3 | — |
| 入力 | エアデータ（ATA 34） | Vc・M → SRM（lockout・RRC・trim 速度・speed trim）、Vc → FCU（load relief）、TAS・impact pressure → YDM、pitot/static → フィール計算機 | ATA27 p.44・564 |
| 入力 | 空地・脚（ATA 32） | lever lock solenoid、auto speedbrake（脚の tilt と down&locked）、SRM（gear down でトリム制限）、FCU（LE 自動格納） | ATA27 p.31・35・166・183 |
| 入力 | エンジン・推力レバー | TL1/TL3 アイドル、リバースレバー 2/4、リバース信号（1&4、2&3） | ATA27 p.176・174・382 |
| 入力 | AFDS（ATA 22） | autotrim 指令・FRAT・AP engage 状態、AP サーボ、rollout | ATA27 p.488・628 |
| 入力 | FMC | CG・GW・thrust → greenband | FCOM p.944 |
| 出力 | EICAS（ATA 31） | フラップ位置・表示モード・メッセージ、舵面位置、STATUS | §3 |
| 出力 | MAWEA | TE/LE 位置（離陸は TE 10/20 かつ LE 全展開）、安定板位置と greenband、レバー非 DN、着陸フラップ（speedbrake alert・landing config） | ATA27 p.36・729–740 |
| 出力 | FCC（ATA 22） | フラップ・安定板位置、speedbrake lever RVDT | ATA27 p.36・198 |
| 出力 | HYDIM（ATA 29） | 右 FCU→系統 1、左 FCU→系統 4 の ADP 用（TE 移動中・TE > 0） | ATA27 p.36、ATA-29 §4.2 |
| 出力 | 燃料 FSMC（ATA 28） | フラップ位置（xfeed 2・3） | ATA27 p.36、ATA-28 §4.3 |
| 出力 | エンジン FGI | フラップ非格納で approach idle | ATA27 p.36 |
| 出力 | stall warning・GPWS・PFD | LE/TE フラップ位置、スピードブレーキ位置 | ATA27 p.36・701（27-32）、FCOM p.53–54 |

- コードの現状：他モジュールは位置ではなく指令（`laminar/B747/cablecontrols/flap_ratio`、load relief 後のレバー比）を「フラップ位置」として使う（エンジン、燃料、防氷、FDR）。AFDS と飛行計器はレバー（`sim/cockpit2/controls/flap_ratio`）を使う。作り直しでは FCU の出力として「群ごとの実位置」「フラップ非格納」「離陸範囲」を出し、利用側を移す。

## 6. 実装上の注意

### 6.1 X-Plane 側の仕組み

- 舵面：`B747.19.xt.hydraulics_override.lua:1119` が毎フレーム `override_control_surfaces`=1 にし、舵角（`wing2l_ail1def`、`wing4l_ail2def`、`hstab1/2_elv1/2def`、`vstab2_rud1/2def`、`wing1/3*_spo*def`、`wing1/3*_fla*def`）とスラット比を自分で書く。`override_joystick_*` はコメントだけで使っていない（ARCHITECTURE.md の表と違う）。
- 指令の大半は `xtlua/controlObject` の JSON 対応表（`B747.19.xt.hydraulicsmodel.lua:563-702`）。XTLua 本体（xpmtdatarefs.cpp、2026-10-23 確認）の動作：入力を minin..maxin に切り詰めて線形変換し、出力に scale（`scaledref` があればその値）を掛ける。同じ dst への複数の対応は加算して範囲で切り詰める（順序依存）。Lua の書き込みより後に毎回上書きする。利点は Lua の 1 フレーム遅れが無いこと。欠点は非線形の表（programmer、spoiler の不感帯、RRC 曲線）を折れ線の和で書く必要があることと、切り詰めの規則の確認が要ること。
- X-Plane 本体の機能をまだ使っている部分：トリム（`sim/flight_controls/pitch_trim_*`・`aileron_trim_*`・`rudder_trim_*` と acf の時間）、接地時の自動スピードブレーキ（`speedbrake_ratio`=-0.5 と acf `_sbrk_on_td_EQ` 1）、speedbrake 1 の面（acf `_sbrk1_up_flit` 20、`_up_grnd` 45。プラグインは書かないので、スポイラー 6・7 の空力は X-Plane が出すと `推定`）、スラット（acf `_slat1/2_dn` と時間 0.1 s。プラグインの書き込みと競合しないか要確認）。
- ACF_DIFF §3.4・§3.5：`_ailnN_v1/_v2`（速度ロックアウト）、`_ailn1_rat2`、`_ailn/_elev_def_time`、`_*_max_full_def_KIAS`、舵面別の `_hyd0123` は override で迂回され、コードも読まない（`推定`、FCTL-22）。`_ailn_trim_time`・`_rudd_trim_time` は X-Plane のトリムコマンド経由で効く。`_speedbrake_ext_time` は speedbrake 1 の面に効く可能性がある。`_flap_extend_protect` がレバー（`flap_ratio`）を止めるかは要確認。
- `B747.19.xt.hydraulics_override.lua` の約 369–1104 行は AFDS（FD・PID・autotrim・YD）。操縦系統を作り直す前に分離する（ATA-29 §6.4 と同じ）。

### 6.2 表示・3D の制約

- フラップ表示（`747-400.acf:123890-124700` 付近）：group「Flaps」（`EICAS1_display_status`=1）はテープ 1 本（`flap_deployed_ratio`）とレバー位置の数字・線（`sim/cockpit2/controls/flap_ratio`、`flap/transition_status` 0＝緑・1＝magenta）。group「Flaps Disagree」（=2）は TE テープ 4 本（`flap_deployed_ratio1`＝左 OB、`2`＝左 IB、`3`＝右 IB、`4`＝右 OB）と magenta の数字・線だけ。テープ目盛は 0＝UP、1/6＝1、2/6＝5、3/6＝10、4/6＝20、5/6＝25、1＝30。LE の箱、amber、amber X、alternate の目盛、expanded での緑は無く、画像も無い。直すにはカスタム acf のパネル変更と画像追加（承認事項）。
- 舵面位置（`747-400.acf:129993-130152`）：`rudder_upr/lwr_pos`（±25° で振り切り）、`outer_spoilers[0/1]`、`spoilers[6/7]`、`l/r_elev_outer`、4 枚のエルロン（外側は +15/-25 の目盛）。
- 3D：安定板の指針は `sim/flightmodel2/controls/elevator_trim`（−1..1 → 0..15 units）、greenband は `laminar/B747/flt_ctrls/elevator_trim/mid/indicator` で 1 本の帯を平行移動、OFF フラグは `sim/operation/failures/rel_trim_elv`（`objects/747_cockpit/Cockpit_Pedestal1.obj:40888-40908`）。3 区画の点灯、V1 での消灯、電源喪失の OFF は 3D を変えないと出せない。ラダートリムは `sim/cockpit2/controls/rudder_trim`、エルロントリムは `sim/cockpit2/controls/aileron_trim` で動く。
- 3D の操作子（`ATTR_manip` を持つのは `747-400_cockpit.obj` だけ）：stab trim up/dn（capt・fo）、フラップレバー（`flap_ratio`）、スピードブレーキレバー、ALTN FLAPS 選択器と ARM、エルロントリム・ラダートリム（X-Plane コマンド）、YD スイッチはある。STAB TRIM cutout、ALTN STAB TRIM、FLT CONTROL HYD POWER の操作子は無い → 論理とコマンドだけ作る（3D は範囲外）。
- 保つ名前（INTERFACES.tsv）：`laminar/B747/flt_ctrls/` の `aileron_trim/switch_pos`、`alt_flaps/sel_dial_pos`、`elevator_trim/mid/indicator`、`flap/transition_status`、`flap_lever_detent`、`flaps`（[1..4]＝TE の角度）、`flaps/EICAS1_display_status`、`flaps/alt_flaps/sel_dial_up/dn`、`l/r_aileron_inner/outer`、`l/r_elev_inner/outer`、`outer_spoilers`、`parking_brake_ratio`、`rudder_lwr/upr_pos`、`rudder_trim/sel_dial_pos`、`speedbrake_lever`、`speedbrake_lever_detent`、`spoilers`、`stab_trim_up/dn_capt/fo`、`laminar/B747/gauges/indicators/flap_deployed_ratio`・`1-4`、`laminar/B747/button_switch/altn_flap`・`yaw_damper_upr/lwr`。値の意味（TE の角度は detent 0/1/5/10/20/25/30 に対し 0/0/5/10/20/22/30°、`B747.19.xt.hydraulicsmodel.lua:633-651`）も保つ。

### 6.3 簡略化してよいもの・いけないもの

- してよい：CMC・BITE・地上試験、PSM の内部、SRM・FCU の二重チャンネル（「有効」フラグと優先順位で十分）、位置トランスミッタと SPD、ジャム時の override、フィールの力（FFB が無ければ表示用の STATUS だけ）、アクチュエータの過熱・duty cycle、LE の 28 枚個別（群単位で十分）。
- してはいけない：フラップの順序と primary/secondary/alternate の切替（時間・閾値を含む）、非対称保護、load relief の表、LE の自動格納、lockout の表とヒステリシス、RRC の速度表と故障時の固定、stab trim の制限・速度・cutout・alternate・column cutout・AP との関係、スピードブレーキの表と自動展開/格納の条件、表示の規則（§4.4）と EICAS の条件、油圧・空気・電源への依存。
- X-Plane の制約：LE のスラット比は 2 本（group A・B）で両翼共通 → LE の左右非対称は表示だけで再現し、空力と 3D は対称のままにする（`推定` で許容）。TE は 4 枚別に書けるので非対称は空力でも再現できる。

## 7. 現状実装との比較（GAP 候補）

`B747.45.xt.fltCtrls.lua`・`B747.01.xt.manipulators.lua`・`B747.87.xt.warning.lua` は `plugins/xtlua/scripts/<モジュール>/`、`B747.19.xt.hydraulicsmodel.lua`・`B747.19.xt.hydraulics_override.lua`・`B747.90.xt.lighting.lua` は `plugins/xtlua_keysystems/scripts/<モジュール>/` 配下。

| ID | 種別 | 重要度 | 規模 | 内容 | 根拠 | 該当コード |
|---|---|---|---|---|---|---|
| FCTL-01 | 欠落 | 高 | L | FCU 論理が無い：TE・LE とも primary だけで secondary（電動）が無い。TE は油圧 > 900 psi を「指令が変わった瞬間」にしか見ず（移動中に油圧を失っても動き続け、priority valve 2000 psi でもない）、不一致 7 s/42 s・1400/1600 psi・非対称 6.2/3.4 %・逸走・moving away の保護が無い。LE は空気圧（ダクト圧）を見ない。FLAPS PRIMARY・FLAPS DRIVE は定義だけで立たない | FCOM p.953、ATA27 p.284・290・292・294・363・381・384 | `B747.19.xt.hydraulics_override.lua:214-227`、`:342-368`、`B747.87.xt.warning.lua:137-138` |
| FCTL-02 | 欠落 | 高 | M | ALTN FLAPS：ARM スイッチは FLAPS CONTROL を出すだけで、選択器（RET/OFF/EXT）は位置を変えるだけ。レバーは不作動にならず、電動駆動・25 制限・LE 格納 interlock も無い。FLAPS CONTROL のもう一つの条件は X-Plane の `rel_flap_act` 故障だが、舵面はプラグインが書くのでその故障でもフラップは動く（`推定`） | FCOM p.935・954・957、ATA27 p.296–302・390 | `B747.45.xt.fltCtrls.lua:218-227`、`:1145-1153`、`B747.01.xt.manipulators.lua:558-560` |
| FCTL-03 | 欠落 | 高 | L | 安定板トリム系統：手動スイッチは X-Plane の `pitch_trim_up/down` を handler の各 phase で `once()` するだけ（速度は X-Plane 任せ＝acf `_elev_trim_time` 25 s で、対気速度に依存しない。実速度は要確認。`simDR_electric_trim` は未定義の global への代入）。電気トリム制限（1.8/11.6、0.8、13.5）が無く 0–15 units 全域。系統 2/3 依存と半速、cutout（ON/AUTO/CUTOUT）と自動遮断、ALTN トリム（コマンドも無い）、column cutout、手動トリムでの AP 解除（1 台）/無効（複数）が無い。>STAB TRIM 2・3、STAB TRIM UNSCHD は立たない。AP の autotrim は `elevator_trim` を直接書く | FCOM p.928–929・944–946・958、ATA27 p.450–458・476・483・488・490・520 | `B747.45.xt.fltCtrls.lua:233-289`、`:486-487`、`B747.19.xt.hydraulics_override.lua:925-957`、`B747.19.xt.hydraulicsmodel.lua:596` |
| FCTL-04 | バグ | 高 | S | ラダートリムが舵面に入らない見込み：ラダー指令は `total_heading_ratio`×32×ratio＋YD だけで `rudder_trim` を足していない（エルロンは `aileron_trim` を足している）。X-Plane の `total_heading_ratio` がトリムを含まないことを要確認 | FCOM p.949、ATA27 p.612–614 | `B747.19.xt.hydraulicsmodel.lua:566-573`、`:602` |
| FCTL-05 | 挙動の誤り | 中 | S | lockout：機長 IAS 232–238 kt の直線補間（ヒステリシスの保持でない）。Mach（0.51/0.53）、LE group A 展開での unlock、SRM/ADC/FCU 故障時の扱い（空中 default unlock）が無い。フラップを出したまま 238 kt 超で外側がロックされ、高高度の低 IAS で unlock する。AILERON LOCKOUT は立たない | FCOM p.947・957、ATA27 p.106–110、FCOM p.53 | `B747.19.xt.hydraulics_override.lua:1142-1143`、`B747.19.xt.hydraulicsmodel.lua:607-611` |
| FCTL-06 | 挙動の誤り | 中 | S | RRC：機長 IAS 150→450 kt で 1.0→0.156 の直線。実機の曲線より中速で舵角が大きい（250 kt で約 23° 対 約 15°、`推定`）。上下共通の 1 値、ADC 喪失時の 329/209 kt 固定・autoland 0 kt・故障位置保持が無い。YD 入力にも ratio を掛けている（実機は下流で加算、`推定`）。RUD RATIO SNGL/DUAL は立たない | FCOM p.949・957、ATA27 p.634–648・656 | `B747.19.xt.hydraulics_override.lua:1140`、`B747.19.xt.hydraulicsmodel.lua:566-570` |
| FCTL-07 | 挙動の誤り | 中 | M | 自動スピードブレーキ：着陸展開は X-Plane 本体（ARM＝ratio -0.5）に任せ、レバーを追従させるだけ。TL1/TL3 アイドル条件、地上判定（系統 1/4 > 1600 psi と脚 tilt）、DC bus 1 依存が無い。RTO は「どれかのエンジンが reverse」でレバー UP（実機はリバースレバー 2 か 4 と TL1/TL3 アイドル）。ゴーアラウンドの格納（TL1 か TL3）はコードに無い（X-Plane 任せか要確認）。SPEEDBRAKE AUTO は立たない | FCOM p.933・951–952、ATA27 p.172–184 | `B747.45.xt.fltCtrls.lua:654-708`、`:852-872`、`B747.45.fltCtrls.lua:97-155`（init） |
| FCTL-08 | 挙動の誤り | 中 | S | >SPEEDBRAKES EXT：`num_thrust_levers_open` が全レバー共通の `throttle_jet_rev_ratio_all` から作られ最大 1、演算子の結合で推力条件がフラップ条件にしか掛からない。「推力レバー 2 本以上」が欠け、着陸フラップ条件は RA > 15 ft でなく `onground` で判定。さらに空中の「スピードブレーキ＋推力レバー前方」を CONFIG SPOILERS（赤の warning）で出している | FCOM p.958、ATA27 p.740 | `B747.45.xt.fltCtrls.lua:1155-1168`、`:957-965`、`:1102-1111` |
| FCTL-09 | 挙動の誤り | 中 | S | 横操縦の対応：エルロンはホイールに比例（実機は約 45° で全舵角の曲線）、スポイラーは 0 から比例（実機は 8–14° の不感帯）。スピードブレーキ展開中に下げ側の翼のスポイラーが横操縦で下がらない（上げ側の対応しか無い） | FCOM p.947、ATA27 p.59 図・p.88・150・206 | `B747.19.xt.hydraulicsmodel.lua:600-629` |
| FCTL-10 | 挙動の誤り | 中 | M | greenband：FMC trim ±2.25 units の帯（CONFIG STAB）と、FMC trim に応じて平行移動する 1 本の帯。実機は固定の 3 帯（3.35–8.15／3.35–10.15／1.35–8.15）を MAWEA が選び、V1 で消灯。前脚オレオ圧スイッチとの比較（>STAB GREENBAND）が無い。OFF フラグは X-Plane のトリム故障で、指示器の電源でない | FCOM p.944・958、ATA27 p.502・508–514・521 | `B747.45.xt.fltCtrls.lua:912-921`、`:1113-1143` |
| FCTL-11 | 挙動の誤り | 低 | S | normal 表示：テープにレバー由来の 0–0.15 が足され、レバーを 1 にした瞬間に「1」を示す（group A の移動中・展開を反映しない）。テープは 4 枚の最大値（最も速い面。実機は最も遅い TE 群）。expanded への切替条件は TE の不一致だけ | FCOM p.936・954、ATA27 p.318、p.399 図 | `B747.19.xt.hydraulicsmodel.lua:655-679`、`B747.45.xt.fltCtrls.lua:818`、`:880-906` |
| FCTL-12 | 欠落 | 中 | M | expanded/alternate 表示：パネルに LE 6 箱、amber、amber X、alternate の index mark、expanded での緑が無い（画像も無い）。カスタム acf のパネル変更が必要（承認事項） | FCOM p.937–938、ATA27 p.320–322・398–400 | `747-400.acf:123890-124290`（パネル） |
| FCTL-13 | 挙動の誤り | 低 | S | LE の順序：group A の格納条件が IB TE（実機は OB TE）。リバースでの自動格納が「レバー > 0.5 とどれか 1 基の reverse」（実機は地上・空気圧モードでエンジン 1&4 か 2&3）、再展開がスピードブレーキを下げるまで遅れる | FCOM p.954–955、ATA27 p.381–382 | `B747.19.xt.hydraulics_override.lua:342-368` |
| FCTL-14 | 挙動の誤り | 低 | S | load relief：レバー 30 で 20→25 に戻る速度が 203 kt（実機 195 kt）。モード条件（油圧モードのときだけ）が無い。FLAP LOAD RELIEF（STATUS）が無い | FCOM p.954、ATA27 p.288、p.289 図 | `B747.45.xt.fltCtrls.lua:826-843` |
| FCTL-15 | 欠落 | 中 | S | YD の INOP 灯と >YAW DAMPER：条件はスイッチ・IRS 1 台以上 NAV・バッテリーだけ。油圧（上 3、下 2）、FCE 電源（上は左 PSM＝standby bus、下は PSM 1R＝AC bus 1）、ADC 有効、アクチュエータ故障が無い。制御則は ATA 22 | FCOM p.931・949–950・958、ATA27 p.22–24・44 | `B747.45.xt.fltCtrls.lua:714-744`、`:1170-1184`、`B747.90.xt.lighting.lua:1328-1330` |
| FCTL-16 | 欠落 | 低 | M | speed stability trim（SRM、Vc ≤ 220 kt、空中 20 s 後、半速）が無い。STAB SPEED TRIM も無い | FCOM p.945、ATA27 p.486 | なし |
| FCTL-17 | 挙動の誤り | 低 | S | エルロントリム：`aileron_trim` をロール入力にそのまま加算。権限は acf `_roll_acft_lf/rt_trim_rat` 0.05（全舵角の 5 % と `推定`）で、実機の 6 units＝ホイール 47° より大幅に小さい見込み。速度は acf `_ailn_trim_time`（カスタム 12 s／純正 10 s）。要確認 | FCOM p.947–948、ATA27 p.76 | `B747.19.xt.hydraulicsmodel.lua:602`、`B747.45.xt.fltCtrls.lua:481-482` |
| FCTL-18 | 挙動の誤り | 低 | S | エレベーター舵角が 22° 上・17° 下（acf も同じ）。E&M は 25°/15°。外側の中立 2° 下げも無い | ATA27 p.548・552 | `B747.19.xt.hydraulicsmodel.lua:580-595`、`B747.19.xt.hydraulics_override.lua:123-126` |
| FCTL-19 | 挙動の誤り | 低 | S | 舵面位置のスポイラー：`outer_spoilers` が 1–5／8–12 の平均。実機は左＝スポイラー 4、右＝スポイラー 12（右には空中のスピードブレーキが出ない） | FCOM p.939・951 | `B747.19.xt.hydraulics_override.lua:149-159` |
| FCTL-20 | 欠落 | 低 | M | FLT CONTROL HYD POWER：スイッチ・弁・舵面の遮断が無く、VALVE CLOSED 灯は常に 0、>FLT CONT VLVS は立たない。HYD-22 と同じ項目（実装は 1 か所） | FCOM p.940・957、ATA27 p.10–14 | `B747.90.xt.lighting.lua:1381-1389`、`B747.87.xt.warning.lua:329` |
| FCTL-21 | 欠落 | 低 | M | 故障で出るメッセージと STATUS：AILERON LOCKOUT、RUD RATIO、SPEEDBRAKE AUTO などは定義だけ。§3.3 末尾の STATUS メッセージ（ELEVATOR FEEL を含む）は無い（STATUS ページ自体が ATA 31 の課題）。この FCOM に無い `>LE FLAPS DIS` が定義されている | FCOM p.957–958、ATA27 §3.3 の図 | `B747.87.xt.warning.lua:189`、`:427`、`:447-448`、`:458-461` |
| FCTL-22 | 挙動の誤り | 低 | S | ACF_DIFF §3.4・§3.5：舵面系の値（`_ailnN_v1/_v2`、`_ailn1_rat2`、`_def_time`、`_max_full_def_KIAS`、`_hyd0123`）は override で迂回されコードも読まない（`推定`）。トリム時間は効く。`_speedbrake_ext_time` と `_sbrk1_*` は X-Plane の speedbrake 面、`_flap_extend_protect` はレバーに効く可能性。要確認、不要なら純正値に戻すか 0 | ACF_DIFF §3.4–3.5 | `B747.19.xt.hydraulics_override.lua:1119` |
| FCTL-23 | バグ | 低 | S | フラップのスナップ用タイマーの停止条件が逆（予定されていないときに stop）。`B747_flap_move_to_slot` のコメントの detent 名がずれている | — | `B747.45.xt.fltCtrls.lua:804-809`、`:747-766` |
| FCTL-24 | 挙動の誤り | 低 | S | スポイラー 6・7：プラグインは X-Plane の speedbrake 面を書かず、空力は X-Plane が `speedbrake_ratio` から比例で出す見込み（実機は 0/20/45 の 3 位置、系統 4 依存）。3D・表示（step）と空力（比例）が食い違う。地上で 5・8 が 45° まで出るかは controlObject の切り詰め次第（要確認） | ATA27 p.165 図・p.188–190 | `B747.19.xt.hydraulicsmodel.lua:682-701`、`B747.45.fltCtrls.lua:113`、`:144`（init、レバー→`speedbrake_ratio`） |
| FCTL-25 | 欠落 | 中 | M | 電源依存が無い：FCE（PSM）、input actuator（AC 1）、TE/LE の電動・alternate モーター（AC 1/3/4）、auto speedbrake（DC 1）、RRC（AC 2/3）、lever lock、trim 表示。standby だけでの amber X や「フラップ 1 で FLAPS DRIVE」が出ない。ATA 24 の作り直しが前提 | §2.3、FCOM p.955、FCTM p.283 | なし |

- 件数：高 4（FCTL-01, 02, 03, 04）、中 9（FCTL-05, 06, 07, 08, 09, 10, 12, 15, 25）、低 12（FCTL-11, 13, 14, 16, 17, 18, 19, 20, 21, 22, 23, 24）。合計 25。
- 油圧の組の誤り（HYD-06：上ラダー、L INBD AIL、R OUTBD AIL）とスポイラー 8 の消費（HYD-07）は ATA-29 の項目。ここでは重複させない。
- `B747.45.fltCtrls.lua`（init）は `plugins/xtlua/init/scripts/B747.45.fltCtrls/` 配下。
- 正しく実装されている点：エルロン（内側 ±20°、外側 25/15°）とラダー（最大 32°、高速 5°）の端点（`B747.19.xt.hydraulics_override.lua:116-135`、`B747.19.xt.hydraulicsmodel.lua:569-570・604-611`）。スポイラーの番号・flight/ground の区別と空中・地上の角度、スピードブレーキの表は p.165 の図に概ね一致（`B747.19.xt.hydraulicsmodel.lua:682-701`）。空中の FLIGHT DETENT ストップ（`B747.45.xt.fltCtrls.lua:637-646`）、SPEEDBRAKE ARMED memo。フラップの detent と TE の IB=系統 1・OB=系統 4、LE group A＝1・group B＝5、LE の約 9 s（8.5 s）、load relief の主な速度と >FLAP RELIEF、表示の 10 s 消去と magenta/緑。AP autotrim の速度切替 220/230 kt。

## 8. 作り直しか部分修正か

**推奨：ロジック（FCU・SRM・スピードブレーキ制御・表示用出力）は新しいモジュールとして作り直す。舵面への書き出しは controlObject の対応表を残して整理する。**

- 理由：
  - 主要機能が「無い」。secondary/alternate フラップ、FCU の保護、stab trim の制限・cutout・alternate・AP 連携、自動スピードブレーキの条件、greenband の 3 帯は既存コードに土台が無く、部分修正でも新規に書くことになる。
  - 処理が 2 つのプラグインの 3 ファイル（`B747.45.xt.fltCtrls.lua`、`B747.19.xt.hydraulicsmodel.lua`、`B747.19.xt.hydraulics_override.lua`）に散り、AFDS のコードと混ざっている。状態（モード、故障、タイマー）を持つ論理を 1 か所に集めないと、表示・EICAS・他系統への出力の整合が取れない。
  - 論理が資料に具体的に書いてある（閾値・タイマー・表）。状態機械として素直に組める。
  - 一方、controlObject による舵面の書き出しは遅れが無く、スポイラー表・フラップ角の表は概ね正しい。これは残し、Lua 側は scaledref（lockout の状態、RRC の比、スポイラーの mixer 限界など）と目標値を出す形にする。同じ dst を Lua と controlObject の両方から書かない。
- 進め方の案：
  1. すぐ直せる小物：FCTL-04（ラダートリムの加算。確認後）、FCTL-08、FCTL-14、FCTL-19、FCTL-23。
  2. AFDS 部分（`B747.19.xt.hydraulics_override.lua` の約 369–1104 行）を ATA 22 担当と分離。
  3. 新モジュール：FCU（フラップの指令・モード・保護・位置出力・表示状態）、SRM（stab trim・lockout・RRC）、スピードブレーキ制御（レバー・自動展開/格納・SPEEDBRAKE AUTO）、表示/EICAS 出力。入力は油圧（ATA 29 の「動力あり」）、ダクト圧（ATA 36）、bus 状態（ATA 24）、空地・脚（ATA 32）、エアデータ。
  4. X-Plane 本体任せの部分（自動スピードブレーキ、speedbrake 1、スラット、トリム）を一つずつプラグイン側に移し、acf の該当値は効かない状態に固定する。
  5. 表示の拡張（FCTL-12）と 3D の不足（cutout、ALTN trim、FLT CONT HYD POWER の操作子）は承認・範囲の判断を待つ。

## 9. 未確認事項

- X-Plane（シムで確認）：
  - `total_heading_ratio` にラダートリムが含まれるか（FCTL-04）。
  - `override_control_surfaces`=1 でも speedbrake 1 の面とスラットを X-Plane が動かすか、`_speedbrake_ext_time`・`_slat_ext*_time` が効くか。
  - X-Plane の自動スピードブレーキの条件（接地の判定、推力レバー、ゴーアラウンドでの格納）。
  - `_flap_extend_protect`=1（カスタム）がレバーや面を止めるか。
  - controlObject の加算と切り詰めの規則（地上のスポイラー 5・8 が 45° になるか、スポイラーの mixer を折れ線で書けるか）。
  - `aileron_trim` の範囲（±0.05 か）とトリム指示器の units の対応。`pitch_trim_up/down` を毎フレーム `once()` したときの実速度。
  - 安定板の units と角度の関係（コードは −1..1→±15°、1 unit＝2°）。実機の関係は `資料に記載なし`。
- 資料に無いもの（`推定` で決めて試験する）：TE の primary/secondary の所要時間、lockout アクチュエータの移動時間、RRC の延長量と舵角の関係、greenband の選択表、前脚オレオ圧スイッチの設定圧、TRA 40° と X-Plane のスロットル比の対応、LE の midspan 箱と PDU 2・3 の対応、CLCP の油圧系統の組。
- 資料の食い違い：エレベーターの可動範囲（E&M 25/15、コード・acf 22/17）、>SPEEDBRAKES EXT の脚条件（ATA27 p.205 だけにある）。
- 3D：操作子（`ATTR_manip`）を持つ obj は `747-400_cockpit.obj` だけで、STAB TRIM cutout・ALTN STAB TRIM・FLT CONTROL HYD POWER は無い（全 obj を検索）。スイッチの外形が 3D にあるか（操作子だけ足せるか）は未確認。

## 10. 実装（4-1 段 1、2026-10-24）

- フラップの FCU：モデル `plugins/xtlua/scripts/B747.45.xt.fltCtrls/B747.45.fcu_model.lua`、グルー `B747.45.xt.fcu.lua`（ARCHITECTURE.md §4.15）。§4.3・§4.4 のうち、逸走（uncommanded motion）と moving away の保護、レバーの RVDT の故障、standby bus だけのときの amber X（パネル）、逆推力で group A を格納中に PDU が故障したときの 15 秒（ATA27 p.382）は作っていない。前縁の空気圧の不一致は FCOM の 20–45 秒から 30 秒にした。
- 推定：後縁の主系統の速さ（前のコードと同じ 30° を 45 秒）、副系統と代替の速さ（その 1/10。前縁の 9 秒と 90 秒の比から）、前縁を動かすダクト圧（10 psi）、前縁の制御と電動の電源（AC 1・3・4 のどれか）、電動の前縁が動かないと止まるまでの時間（25 秒、後縁と同じ）、油圧が落ちたときの副系統への切り替えは群に指令があるときだけ（資料は動かす場面を書いている）。
- 前の流れ（2026-10-24 の調べ）：レバー → fltCtrls の荷重軽減 → `cablecontrols/flap_ratio` → controlObject で `cablecontrols/flap1–4`（度）→ 油圧のモジュールが 900 psi を超えるときだけ指令を受け付けて 0.667°/s で動かす。前縁は `normal_slats` がレバーに 8.5 秒で従い、電源も空気圧も見ない。表示 `flap_deployed_ratio1–4` も controlObject だった。§6.1 の行番号は古い（`hydraulics_override.lua:1119` は今 :318、controlObject は `hydraulicsmodel.lua` の 404–549、フラップの行は段 1 で外した）。controlObject は、同じ宛先の最初の行は切り詰めず、`min`・`max` は足し合わせるときだけ効き、配列の要素には書けない（XTLua の `xpmtdatarefs.cpp`）。
- §5 の現状：防氷はもうフラップを読まない。飛行計器は `flap1_deg[0]` と slat1（Vmax）を読み、EEC はレバーを読む。

## 11. 実装（4-1 段 2a、2026-10-24）

- SRM のうち外側エルロンのロックアウトとラダー比変換器：モデル `plugins/xtlua/scripts/B747.45.xt.fltCtrls/B747.45.srm_model.lua`、グルー `B747.45.xt.srm.lua`（ARCHITECTURE.md §4.15）。§4.1・§4.8 のうち、ロックアウトの位置信号の同時 40 秒の監視、RRC の 2 秒系の監視（電圧）・mode/command/output coincidence、50 kt 未満 20 秒の stall current limit は作っていない。SRM の選び方はランダムでなく L から。ヨーダンパーの舵角に比をかけるのは前のまま。
- 前の作り（2026-10-24 の調べ）：ロックアウトは機長の IAS で 232→238 kt の直線（`hydraulics_override.lua`）、比は 150→450 kt の直線で上下共通、controlObject はペダル・トリム・ヨーダンパーをそれぞれ比で縮めて足すので和は比で制限されなかった。§7 の行番号の更新：FCTL-03 の autotrim は `B747.19.xt.afds_control.lua:485-517`、安定板の角度は `hydraulicsmodel.lua:447`（`stabilizer_deflection_degrees` = −15 × トリム）、FCTL-05・06 は段 2a で書き直した、FCTL-10 は `B747.45.xt.fltCtrls.lua` のグリーンバンドと CONFIG STAB、FCTL-17 は `hydraulicsmodel.lua:453`、FCTL-18 は `hydraulicsmodel.lua:431-446`、FCTL-21 の CAS は `B747.87.xt.warning.lua` の 177（STAB TRIM UNSCHD）・206（AILERON LOCKOUT）・464–465（RUD RATIO）・476–478（>STAB GREENBAND・>STAB TRIM 2・3）。§6.2 に足すこと：外の安定板の 3D は `sim/cockpit2/controls/elevator_trim` で動く（`flightmodel2` と同じ値）。ATA-22 の AFDS-19 の「約 0.5/0.25 unit/s」は狙いの値で、実際は約 0.008/0.004 units/s。

## 12. 実装（4-1 段 2b、2026-10-24）

- 安定板トリム：SRM のモデルとグルーに足した（ARCHITECTURE.md §4.15）。§4.5 のうち、手動（機長・F/O、反対向きで無効、AP 1 台で解除・複数で無効）、ALTN（電池バス、0.25–14.75、column cutout なし、AP に優先し外さない）、オートトリム（engage した FCC の SRM：L→L、R→R、C→L 優先。その SRM の STCM で半速、3.5 秒の遅れ、autoland は遅れなし、FRAT は両 SRM で全速・機首上げ 13.5、dead trim で 1 回だけ他方の SRM へ）、制限（1.8／脚 down か前縁が出ていると 0.8、11.6）、速さ（rate solenoid は L から、エアデータか SRM が無ければ遅い方）、column cutout、cutout スイッチと MOV（CUTOUT で閉、ON で開き自動遮断を無効、AUTO に 5 秒で開。自動遮断の後は ON か CUTOUT を経るまで閉）、unscheduled trim monitor と自動遮断（ブレーキが解除されていて AUTO の STCM だけ閉じる）、>STAB TRIM 2・3（半速・自動遮断・CUTOUT、ラッチと解除）、STAB TRIM UNSCHD（停止後 30 秒、STATUS はラッチ。A/P engage 中の ALTN でも）、STATUS の STAB TRIM・STAB TRIM UNSCHD・STAB AUTO TRIM。電源は手動が DC 3、ALTN が電池バス、SRM L が standby AC か電池バスと DC 3、SRM R が DC 2（ATA22 p.116–118）。
- 作っていないもの：speed trim（段 2c で、ゲインが資料に無い）、MOV の故障と STATUS STAB AUTO CUTOUT、スイッチの一致の監視（片方だけ押す）、AP の SRM 喪失時の切断・caution（ATA22 p.150）、FRAT の発生と LAND 2 の trim bias（AFDS 側。500 ft 未満でトリム指令を出さないのは前のまま）。
- 決めたこと：>STAB TRIM の番号は STCM の系統（左 STCM = 系統 3 で STAB TRIM 3：p.462・FCOM p.946・p.958 の「respective actuator」）。p.455 の例（左が解除されず右が解除で STAB TRIM 2）とは合わないが、FCOM に従った。自動遮断は p.450 の条件どおりブレーキが解除されている STCM だけ閉じる（p.455 の「両方 AUTO なら両方の message」は両方が動いていた場合と読んだ）。ALTN は AP engage 中に UNSCHD を出すが自動遮断はしない（p.490 の監視の抑止と FCOM p.945 の「AP に優先」を両立させる読み）。
- 推定：STCM のブレーキが解除される圧 1000 psi、監視が見つける動き 0.1 units、dead trim の 2 秒、column cutout を操縦桿の行程の 35 %（4.5° を、行程 6.55/6.63 in と柱の長さ約 30 in で換算。柱の長さは資料に無い）、X-Plane のトリムの暴走（`rel_elv_trim_run`）を系統 3 の STCM の機首上げの暴走として受けること、STAB AUTO TRIM を A/P が全部外れるまで残すこと。
- 操作：3D の操縦輪のスイッチ（`stab_trim_up/dn_capt`・`_fo`。機長側は X-Plane の `pitch_trim_up/down` も押し続け、`.snd` のクリック音はそれで鳴る）。X-Plane の `pitch_trim_up/down` は置き換えて機長のスイッチとして受ける（ジョイスティックのボタン）。ALTN と cutout は 3D に操作子が無いので、コマンド（`altn_stab_trim_up/dn`、`stab_trim/cutout_2_up/dn`・`cutout_3_up/dn`）と dataref（`stab_trim/altn_sw`、`stab_trim/cutout_sw[2]`）。
- X-Plane のトリム（`elevator_trim`、−1..1 が 0–15 units）はグルーが書く。前は X-Plane のコマンド（acf の 25 秒）と AFDS の直接の書き込みだった。フライトの開始から 3 秒と、グルーが書いた値でない変化（トリムの軸、試験の書き込み）は、モデルの位置を X-Plane に合わせる（XTLua の 1 フレームの遅れを見込み、直前 2 回の書き込みと比べる）。
- AFDS：`B747.19.xt.afds_control.lua` はトリム指令（−1/0/1）を `flt_ctrls/stab_trim/autotrim_cmd` に出すだけにした。中立の幅は前のまま、昇降舵の指令は A/P の `sim_pitch_ratio`（前は操縦桿を含む `custom_pitch_ratio`）。A/P が外れたら A/P の昇降舵・補助翼の指令を毎秒 1 で 0 に戻す（推定）。前は 2 秒の窓が A/P の off の間ずっと続いて、最後の値が残っていた。
- 気づいたこと：プラグインの安定板の角度（`stabilizer_deflection_degrees` = −15 × トリム、0 units で +15°、15 units で −15°、1 unit 2°）は ATA22 p.132 の表（+3°〜−12°、1 unit 1°）と違う。X-Plane の空力はこの角度で調整されているので、今は変えない（同じ飛行状態での units が実機と違う可能性。PROGRESS の「気づいたこと」）。

## 13. 実装（4-1 段 2c、2026-10-24）

- speed trim：SRM のモデルに足した（§4.5）。選び方（主・副の ADC、10 kt の comparison fault、選んだ SRM が続けて持ち、できなくなれば他方）、engage（空中 20 秒後、220 kt 以下、手動・ALTN・autotrim でない、操縦桿が cutout スイッチの手前）、制御則（120〜220 kt で 2.55 units、engage の速度と位置に同期）、選んだ SRM の STCM で半速、機首下げの制限 0.8、STATUS STAB SPEED TRIM（両 SRM で失う）、`flt_ctrls/stab_trim/speed_trim`（状態）。外からのトリムの変化（X-Plane のトリムの軸・試験の書き込み）では同期し直す。推定：指令と位置の差が 0.05 units を超えたら動かし、着いたら止める。作っていないもの：p.155 の control loop の監視（指令と動きの比較による SRM の切替）。
- グリーンバンド：新しいモデル `B747.45.greenband_model.lua`（fltCtrls のモジュールが読む）。帯は 3 つ（§4.6）、選び方は FMC の離陸トリムから（推定。MAWEA の表は資料に無い。CG を入れる前は mid 帯）、地上で V1 未満なら選んだ帯の灯、それ以外は塗装の mid 帯（3D の帯の位置）。CONFIG STAB は選んだ帯の外で出す（前は FMC トリム ±2.25 の帯）。推力などの条件（エンジン 2 と 3 の両方の N1 > 90 など）は前のまま（WARN-11）。
- 作っていないもの：>STAB GREENBAND（前脚の圧力スイッチの設定値が資料に無い。FMC は自分の重量重心の CG で X-Plane の重心を動かし、入れた CG は離陸トリムの計算にだけ使うので、比べるなら「入れた CG」と「実際の CG」になる）、V1 の takeoff inhibit 以外の takeoff enable の条件。

## 14. 実装（4-1 段 3、2026-10-24）

- 自動スピードブレーキと >SPEEDBRAKES EXT：新しいモデル `plugins/xtlua/scripts/B747.45.xt.fltCtrls/B747.45.speedbrake_model.lua` とグルー `B747.45.xt.speedbrake.lua`（fltCtrls のモジュールが読む。ARCHITECTURE.md §4.15）。§4.2 の式をそのまま作った：IDLE13（推力レバー 1・3 がアイドルから 7° 以内）、R837・R838、EXTEND（ARM かリバースレバー 2・4）、RETRACT（推力レバー 1 か 3。空中でも）、SPEEDBRAKE AUTO の 3 条件、>SPEEDBRAKES EXT。電源は DC bus 1。
- 読み替え：推力レバーの角度はプラグインのレバー `laminar/B747/engine/throttle` × 50°（3D と EEC と同じ。X-Plane の `throttle_ratio` はレバーが従う入力で、A/T が働く間は EEC がレバーの平均をそこへ書くので、乗員のレバーとしては読まない）。逆推力中（`prop_mode` 3）の前進のレバーはアイドルとみなす（リバースレバーはアイドルでないと引けない）。リバースレバー 2・4（S861）は `prop_mode` 3。R837 は系統 1 か 4 が 1600 psi 超で PSEU の primary が地上、R838 は同じく alternate が地上（p.182 の、系統 1 に胴体脚・系統 4 に主翼脚を組む形は PSEU の 2 系統で代えた：簡略化）。リバースレバーがカムでレバーを DN から持ち上げる機構（p.174）は、S861 で EXTEND に入ることで代えた。
- アクチュエータ：位置（0〜1）を持ち、レバーを DN から UP まで 2 秒で動かす（推定。時間は資料に無い）。動かしている間と止まって 1 秒は、レバーの detent のスナップを止める（前からの `B747DR/speedbrake/auto_extend`）。手でレバーを DN にすると格納側へ戻る（p.170）。RETRACT でレバーを DN に戻すのは、アクチュエータが出ているとき（自動で出した）と、地上で手で ARM より上に出したとき（FCOM p.951 の「手で出したときも」）。空中で手で出したスピードブレーキと ARM のレバーはそのまま。
- SPEEDBRAKE AUTO：3 条件のどれかが 3 秒続いたら（推定。資料に遅れが無く、レバーを動かす途中で出ないように）。STATUS の SPEEDBRAKE AUTO も。故障は `laminar/B747/flt_ctrls/fail/auto_speedbrake`（アクチュエータがその位置で止まる）。
- >SPEEDBRAKES EXT：レバーが ARM の上（MAWEA のマイクロスイッチ、0.15）で RA > 15 ft、かつ RA ≤ 800 ft か、着陸フラップ（FCU の最も小さい後縁角が 21° 以上。フラップ 25 は 22°）か、推力レバー 2 本以上が speedbrake power level より前。power level の 40°（resolver 角、ATA27 p.740）は、CF6 の資料の idle の resolver 角 34.88°（notes/ATA-70-80.md）からレバー角 5.12° に換算した（PW も同じとした：推定）。ATA31 p.221 は同じ MAWEA の条件を TLRA 43° と書く（食い違い）。FCOM p.958 の「閉より前」に近い 40° を使った。逆推力中のレバーは数えない。§9 の「p.205 だけにある脚条件」は入れていない（FCOM p.958 と p.740 に従った）。
- X-Plane：X-Plane のスピードブレーキの比はレバーから書く（ARM の上 0.15 から、地上は UP・空中は flight detent で 1）。ARM でも −0.5 にしない（X-Plane 本体の自動展開を使わない。§9 の「X-Plane の自動スピードブレーキの条件」は調べる必要が無くなった）。X-Plane の比を外から変えたとき（スピードブレーキの軸）は、レバーをそれに合わせる。
- 前のコードから外したもの：X-Plane の比からレバーを追う同期（`B747_speedbrake_sync`・`autoSpeedbrakeDRrst`）、逆推力でレバーを UP にする処理（`B747_speedbrake_onreverse`。どれかのエンジンの reverse で上げていた）、前の >SPEEDBRAKES EXT（全レバー共通の値、推力の条件の結合の誤り）、空中の「スピードブレーキ＋推力レバー前方」で全機に出していた CONFIG SPOILERS（赤の warning）は、FCOM p.1558 では 405・570 だけの機能なので、貨物機（`laminar/B747/freighter`）のときだけにした：レバーが ARM より後ろで、推力レバー 2 本以上が上昇推力以上（EEC の上昇定格のレバー角 35°、ATA70_80 p.208。この使い方は推定）。109 は >SPEEDBRAKES EXT だけ。`flt_ctrls/numLeverClimb` はこの本数にした（前は X-Plane の `throttle_ratio` > 0.9。ほかに読む所は無い）。
- CONFIG GEAR：着陸フラップの条件を FCU の後縁角（25 か 30）に、推力レバーのアイドルを「どれか 1 本」（プラグインのレバー）にした（FCOM p.1603。WARN-12 の一部）。前は X-Plane のフラップ角 24.95° 超（フラップ 25 は 22° なので 30 だけ）と、全レバー共通の値だった。
- 作っていないもの：lock solenoid の故障、no-back brake、S217・アクチュエータの位置スイッチの故障、スポイラーの面ごとの動き（controlObject のまま。FCTL-09・24）。
- X-Plane で確かめたこと（2026-10-24、`s31`・`s32`）：3D の推力レバーと EEC が使うのはプラグインの `engine/throttle` で、X-Plane の `throttle_ratio` はレバーが従う入力（A/T が切れているとき、変わったときだけ）。A/T が働く間は EEC がレバーの平均を X-Plane の `throttle_jet_rev_ratio_all` に書く。空中開始では A/T が ARM・SPD で働いている。`thrust_reverse_hold` の間、X-Plane の `throttle_ratio` は 1.0（最大逆推力）になり、プラグインの前進のレバーは manipulators が 0 にする。放すと X-Plane の比は 0 に戻り、スピードブレーキは UP のまま。電波高度の dataref は 10,000 ft でも実際の高さを返すので、>SPEEDBRAKES EXT の RA > 15 ft はそのまま使える。

## 15. 実装（4-1 段 4、2026-10-24）

- 横操縦：新しいモデル `plugins/xtlua_keysystems/scripts/B747.19.xt.hydraulicsmodel/B747.19.lateral_model.lua` を、油圧のモジュール（`B747.19.xt.hydraulics_override.lua`。舵面の圧の門と速さはここ）が回す（ARCHITECTURE.md §4.15）。controlObject は操縦輪の角度だけを `cablecontrols/wheel`（度、右翼下げが正、機長の操縦輪の止め 90° が 1：ATA27 p.59）に出し、エルロン・スポイラーの指令は Lua で作る。前は各舵面が操縦輪に比例し（エルロンは全行程で全舵角）、スポイラーは上がる側の翼にしか足さなかった。
- エルロンのプログラマ：p.59 の図を 5° ごとに読んだ表（内側 10° → 5.65°、45° で 20°。外側上げ 10° → 7.6°、47° で 25°。外側下げ 10° → 4.3°、45° で 15°）。点の間は直線（推定）。外側はロックアウト（SRM）の値をかける。
- スポイラーの横操縦：操縦輪 11° から（p.206 の 8〜14° の中央）、操縦輪の止めで最大（1〜4・9〜12 は 45°、5・8 は 20°、6・7 は動かない：p.207）。動き始めと最大の位置は推定（資料に曲線が無い）。
- ミキサー（FCOM p.947、ATA27 p.150）：上がる側の翼はスピードブレーキの位置に足し、下がる側の翼はスピードブレーキの位置から引く。0 から各パネルの行程の間（5・8 は ratio changer が伸びるまで 20°）。
- スピードブレーキの段（p.165 の図を読んだ表、レバー角は DN 0・ARM 3°・flight detent 37°・UP 80° をレバーの位置 0・0.125・0.53・1 に対応させる）：3・4・9・10 はレバー約 6° から 37° で 45°、5・8 は約 35° で 20°、6・7 は 28° で 20°（ground spoiler control valve の U1）、5〜8 は 49° で 45°（U1・U2：p.188–190）、1・2・11・12 は 43° から 74° で 45°。前は controlObject の直線の行（3・4 は ARM から flight detent まで直線）。
- X-Plane の面：acf の主翼の要素は、主翼 1 のスピードブレーキ 1 がスポイラー 6・7、主翼 1 のスポイラー 1 が 5・8、主翼 2 のスポイラー 1 が 4・9、主翼 3 のスポイラー 2 が 3・10、主翼 3 のスポイラー 1 が 1・2・11・12。前は主翼 2 のスポイラーとスピードブレーキ 1 を誰も書かず、スポイラー 4・9 の一部と 6・7 は空力に入っていなかった（X-Plane は操縦面の上書き中はスピードブレーキ面を動かさない：2026-10-24 に確かめた）。いまは `speedbrake1_deg[0]`・`[1]` と `wing2l/r_spo1def` も書く。主翼 2 の要素 9 のエルロン 2 は書かない（実機の位置にエルロンが無い。acf の作り）。
- エルロントリム：controlObject のトリムの行を 0.5222 倍（X-Plane のトリムいっぱい = 6 units = 操縦輪 47° / 90°：p.76）。前は 1 倍で、トリムいっぱいが操縦輪いっぱい（全舵角）だった（2026-10-24 に X-Plane で確かめた）。トリムの速さは X-Plane のまま（acf の `_ailn_trim_time`、カスタム 12 秒・純正 10 秒で 6 units）。3D の操縦輪はトリムいっぱいで 54° 回る（obj の値。47° と違うが 3D は変えない）。
- 作っていないもの：昇降舵の舵角（E&M は上げ 25°・下げ 15°、外側は内側より 2° 下げ：p.548・552。今は 22°・17°。空力と A/P の調整に関わるので空力の項目で）、スポイラーの動きの速さ（前のまま 1 フレームに残りの 1 割。資料に値が無い）、F/O の操縦輪の lost motion と片側の詰まり、FLT CONTROL HYD POWER（段 4 の後半）。

## 16. 実装（4-1 段 4 の後半、2026-10-24）

- FLT CONTROL HYD POWER（§4.9、FCOM p.940・957、ATA27 p.10–14）：油圧のモジュールのグルー `B747.19.xt.hydraulics_override.lua` に作った（ARCHITECTURE.md §4.15）。翼（エルロン・スポイラー）と尾翼（昇降舵・ラダー）の遮断スイッチは系統 1〜4 の 8 個で、3D に無いのでコマンド `laminar/B747/flt_ctrls/hyd_power/wing_1`〜`tail_4`（NORM と SHUT OFF の切替）。状態は `hyd_power/wing_shut`・`tail_shut`（1 が SHUT OFF）、弁は `hyd_power/wing_valve_shut`・`tail_valve_shut`（0 が全開）。28V DC のモーターは系統と同じ番号の DC バス（p.14 は「関係する DC バス」：推定）で 2 秒（推定）。半分を超えて閉じた弁の系統は、その舵面の圧の門から外す（推定）。全開でない間 VALVE CLOSED（照明のモジュール、前は常に消灯）と >FLT CONT VLVS（advisory 143、前は立たなかった）。尾翼の弁はラダーのモジュールの中のヨーダンパーにも効く。安定板トリム（STCM）とフィールは通らない（p.432・532）。フライトの開始で全部 NORM・全開に戻す。HYD-22 と同じ項目。
- ヨーダンパーの INOP と >YAW DAMPER UPR、LWR（FCOM p.931・958）：fltCtrls の `B747_yaw_damper()`。スイッチ ON、電源（上のモジュールは左の FCE 電源：AC standby バスと電池バス、下は右の PSM 1R：AC 1 と DC 1。ATA27 p.20–22。電池バスと DC 1 は監視の電源と「FCE の電源からの 28V DC」の読みで推定）、IRU（1 台が整列していて選択器が NAV か ATT）、故障なし（`laminar/B747/flt_ctrls/fail/yaw_damper`、上・下）。前はスイッチ・IRU の選択器が NAV・バッテリーのスイッチだけだった。
- ヨーダンパーの作動筒の油圧：上は系統 3、下は系統 2（FCOM p.949）が尾翼の弁を通って要る（`B747.19.xt.yaw_damper.lua`、油圧のモデルの POWERED_PSI 以上）。無いと止まるが INOP は出さない（モジュールは油圧が無いことによる故障の表示を抑止する：p.40）。前は系統と関係なく、ラダーの門（上は 1・3、下は 2・4）のどれかが生きていれば効いた。
- 作っていないもの：ADC を 1 台失ったときの権限の減少（「両方の ADC で全権限」：p.42）、ヨーダンパーの制御則の誤り（片方向にしか効かない減衰、MCP の高度のダイヤルでのゲインの切替）は AFDS（6-3）で。遮断弁の手動の操作と、弁の位置のスイッチの故障。

## 17. 空中開始の安定板（2026-10-26）

- X-Plane は空中開始で、機体を自分のトリムの仕組みで釣り合わせる値をトリムに入れる。この機体ではトリムの比が controlObject で安定板（−1〜1 を 0〜15 units）に写されるので、その値は合わない：FL350・M0.85 で 0.5（11.25 units の機首上げ）。SRM のグルーは開始から 3 秒は X-Plane のトリムに合わせる作りだったので、A/P なしで機首 45°、40,000 ft まで上がり、A/P があっても 35° まで上がって失速の手前まで速度を失った（Web API で 0.2 秒ごとに読んで確かめた。全シナリオの s15 はこれで失速して墜落した）。落ち着いた巡航のトリムは約 −0.05。
- グルーは、開始の 3 秒に X-Plane のトリムへ合わせるのを X-Plane の地上（`onground_any`。空中開始の最初のフレームでは PSEU がまだ地上のことがある）のときだけにし、空中開始ではモデルの初期値 7.5 units（トリム 0。autopilot の flight_start も 0 を書く）のまま始める（推定：シミュレーターの開始の扱いで、資料は無い）。
- 試験：`tests/fltctrls/fltctrls_module_test.lua`（132 件：地上の開始は X-Plane の 0.2 に合わせ、空中開始は 7.5 units のままで X-Plane のトリムを 0 に書き戻す）。X-Plane：FL350・M0.85 の空中開始で安定板は 7.5 units のまま（X-Plane が入れた 0.5 を 0 に書き戻す。A/P なしでは 9 秒で機首 21°、前は 45°）。`s15_press_cruise` 41/41（トリム 0 から A/P が 40 秒で −0.26 にし、最高 36,012 ft。前は 41,000 ft まで上がって失速し墜落した）、`s00` 69/69。Lua の誤りなし。

## 18. 空中開始の安定板を速さから（2026-11-02）

- きっかけ：s215 の 2 回目と `aero_descent_fctm_sb` で、空中開始の後に A/P が入るまでに機首が上がった。何も押さない空中開始を開始から記録すると（`x_airstart_free`、FL250・334 kt）、8 秒で 26,300 ft・ピッチ 12.9°・+9,800 fpm。初期化が入れた A/P の ALT は 0.05 g の引き起こしなので、止まるまでに 4,600 ft 上がった。`aero_descent_fctm_sb` はこの上昇で 203 kt まで速さを失い、その後の FLCH の降下と MCP 高度の捕捉の後に、A/T OFF・アイドル・スピードブレーキのまま失速して海に落ちた（測定の作り：notes/AERO.md §3.15）。
- 原因：§17 で空中開始の安定板を 7.5 units（推定）にしたが、10-29・30 の空力の変更（主翼の取り付け角 −1° など）の後は、速い巡航に要る安定板は 5.0〜5.2 units（LF5 の FL250・305〜351 kt、s215 の 334 kt）。7.5 units は約 2.3 units 機首上げの側。
- 直したこと（`B747.45.xt.srm.lua`）：空中開始の 3 秒は、安定板を X-Plane の指示対気速度から 3.78 + 154,400 ÷ IAS² units（4.5〜7.5）にする（推定：A/P で釣り合った 2026-11-02 の記録、260〜270 t・フラップ上げ：231 kt で 6.7、305〜351 kt で 5.0〜5.2）。重量・重心・Mach による違いは入れていない。
- 試験：fltctrls_module +7 件（334・231・150 kt で 5.16・6.67・7.5 units、X-Plane のトリムへの書き込み、3 秒の後は速さで変えない）。
- X-Plane（同じ日 07:00、`x_airstart_free` を直した版で）：開始の 8 秒で 25,481 ft・+2,900 fpm・ピッチ 4.8°（前は 26,300 ft・+9,800 fpm・12.9°）、安定板 5.15 units、最高 26,170 ft（前は 29,600 ft）、速さは 310〜319 kt（前は 229 kt まで落ちた）。残る揺れは、開始から A/P が入るまでの数秒の分と、ALT の 0.05 g の引き起こし。`x_airstart_flch`（FLCH で FL250）は 25,900 ft まで上がってから FL250 を 327 kt で捕捉（前は 28,700 ft・231 kt）。回帰のシナリオ `s217_air_start` を足した（何も押さない空中開始で、MCP の速さ・安定板・高度 26,500 ft まで・速さ 290 kt より上を見る）。

## 19. フラップの拡大表示と代替表示（FCTL-12、2026-11-04）

- 資料：FCOM p.936–938（通常・副系統の拡大・代替の表示）、ATA27 p.320–322（後縁：拡大表示、位置データ無効の amber X と STATUS FLAP SYS MONITOR、standby 電源だけでは左翼の RVDT が励磁されず左の 2 本が X、代替表示はレバーの線と数字を出さず目盛りを出す）、p.398–400（前縁：格納＝白枠、移動中＝白の斜線、展開＝緑、故障で琥珀。代替も同じ）。
- モデル（`B747.45.fcu_model.lua`）が拡大表示の記号を出す：
  - 前縁の 6 箱（L OB、L MID、L IB、R IB、R MID、R OB）：0 白枠、1 白の斜線、2 緑、3〜5 その琥珀（その群の駆動が止まったとき＝FLAPS DRIVE の stall。FCOM の「drive unit is inoperative」）、6 白枠に琥珀の X（位置データなし）。
  - 後縁の 4 本（L OB、L IB、R IB、R OB）：0 白、1 琥珀（その群の非対称か駆動の停止）、2 琥珀の X（位置データなし）。
  - 位置データが無い面があると拡大表示を出す（10 秒の消去もしない）。後縁のときは STATUS FLAP SYS MONITOR（99 番）。前縁の X に STATUS は付けない（ATA は後縁だけを書く）。
  - 代替表示：ALTN ARM のとき（`altn_display` 1）。
- つなぎ（`B747.45.xt.fcu.lua`）：新しい dataref `laminar/B747/flt_ctrls/flaps/le_box[6]`・`te_tape[4]`・`altn_display`。故障の入口 `flt_ctrls/fail/te_sensor[4]`・`le_sensor[6]`（故障の窓のため）。後縁の位置センサーの励磁：右翼は main standby bus か AC、左翼は AC バス 1〜4 のどれか（どのバスかは資料に無い：推定）。読み込み直後の 3 秒は励磁ありとする。
- パネル（カスタム acf、`docs/overhaul/tools/panel_flap_expanded.lua`、絵は `make_flap_images.ps1`、ACF_DIFF.md §5）：後縁の帯は状態ごとに白・琥珀・枠と X、レバーの線と数字は移動中マゼンタ・位置で緑（前はマゼンタだけ）で代替表示では出さない、前縁の箱は帯の上に 1 つの計器で 7 コマ、代替表示の目盛りは外側の帯の外（UP・5・10・20・25・30 の目盛りに 5 と 25 の数字：純正の帯の目盛りの位置）。前縁の箱は胴体側へ 1 箱 3 px ずつ上がる（FCOM の図の前縁の形）。
- 脚の拡大表示（代替下げで出る）を 25 px 上へずらした。純正のパネルでは脚の表示が帯の上 48 px にあり、胴体脚の箱が前縁の箱の場所にあった（ATA27 p.321 の図では脚は帯の高さの約 0.85 倍上）。前脚の箱の上端は EICAS のメッセージの最下行より下のまま。
- 作らないもの：位置センサーの故障そのものの原因（RVDT、インターフェース。故障の窓で入口の dataref から入れる）。

## 20. 離陸警報カードと greenband の前脚圧スイッチの故障（2026-11-04：故障の窓のため）

- 新しい dataref（init `B747.45.fltCtrls`）：`laminar/B747/flt_ctrls/fail/config_warn`（1：MAWEA の configuration warning card の故障）、`fail/greenband_switch`（1：前脚圧スイッチが CG に関わらず FWD を読む、2：AFT を読む）。
- カードの故障：FCOM は「CONFIG の警報は出ることも出ないこともあり、出ても正しくないことがある」とする（FCOM p.1558）。ここでは出さない（推定）：離陸の CONFIG FLAPS・GEAR CTR・PARK BRK・SPOILERS・STAB と、着陸の CONFIG GEAR（カードは離陸と着陸の両方：ATA27 p.724）。>CONFIG WARN SY（advisory 52：FCOM p.1604）と STATUS CONFIG WARN SY（新しい 146：ATA31 p.270）。greenband もカードが選んで点けるので、灯は消え（塗装の mid 帯）、比較もしない（ATA31 p.200–202）。
- 前脚圧スイッチ：圧が高い（前方 CG）と接地＝FWD、開＝AFT。nose up 帯は FWD、nose down 帯は AFT を要し、mid 帯は比べない（ATA27 p.510、ATA31 p.201–202、§4.6）。帯の機能が働く地上で takeoff inhibit（V1）の前に、食い違えば >STAB GREENBAND（advisory 273：FCOM p.958）と STATUS STAB GREENBAND（新しい 147：ATA31 p.202、p.270）。選んだ帯はそのまま CONFIG STAB に使う（ATA31 p.202）。スイッチの設定圧は資料に無いので、故障でなければ帯の要るとおりに読む。FMC に CG を入れない（mid 帯）と、故障でもメッセージは出ない。
- 作らないもの：CDU で入れた CG が範囲外（8.5〜33 % MAC）のときの >STAB GREENBAND と灯の消灯（ATA31 p.202）。
- 試験：`greenband_model_test` 21、`fltctrls_module_test` 198。
- X-Plane（カスタム acf、2026-11-04）：`s247_failures_more` 38/38（成田でエンジン運転中：カードの故障で >CONFIG WARN SY と STATUS がすぐ出る。FMC の離陸トリム 9（nose up 帯：指示器の帯が 0.93 に動く）でスイッチが AFT を読むと >STAB GREENBAND と STATUS、直すと消える）、回帰の `s224_config_gear` 11/11。Log.txt に Lua の誤りなし。

## 21. 2026-11-19 の資料から（段取りの段 2。[SOURCES_2026-11-19_reports.md](../SOURCES_2026-11-19_reports.md) の担当 4・5・11、GAP は GAP_ANALYSIS.md §7 の N19-FCTL）

- 安定板（NASA_SIM p.42・p.247）：747-100 のペデスタルのレバーの範囲は +3〜−12°（前縁上げ正、1 unit 1°）、速さは動圧で 0.5→0.2°/s。プラグインは X-Plane に 1 unit 2° で書き、SRM のトリムの速さも units/s を °/s として持つので、X-Plane の安定板は 2 倍の角度・速さで動く（N19-FCTL-01、高：離陸トリムと一緒に）。
- 舵面の範囲と速さ（-100、p.42）：昇降舵 下げ 17・上げ 23°・37°/s、補助翼 内側 ±20°・外側 下げ 15・上げ 25°、スポイラー 45°（5・8 は 20°）・75°/s、方向舵 ±25°・50°/s。§16 の「資料に値が無い」に -100 の値（N19-FCTL-03）。高速の blowdown（p.385–387：スポイラーが 28° まで、N19-FCTL-02）。スピードブレーキの program（p.622）は §4.2 と同じ。
- MMEL（p.137–141）：右の FCU が不作動なら No.1、左なら No.4 の demand pump を離着陸で ON（系統 1 は右、系統 4 は左の FCU のフラップの信号を使う：N19-HYD-01）。

## 22. 空中開始の安定板の速さを動圧から（2026-11-20）

- きっかけ：縦の空力の補正（notes/AERO.md §3.24 の吹き下ろし・§3.25 の推力）を入れた回帰（2026-11-20 15:51〜18:22）で、`s217_air_start` が FL250 の空中開始から 26,634 ft まで上がり（上限 26,500 ft）、`s107_afds_vs_alt` は空中開始の上昇が残ったまま V/S +2,000 fpm に入り、12,000 ft の捕捉が 11,475 ft（600〜900 ft 手前のはず）で始まって 12,110 ft まで行き過ぎた。
- 原因（Web API で 0.13 秒ごとに読んで確かめた）：X-Plane の指示対気速度（`sim/flightmodel/position/indicated_airspeed`、機長の速度計も）は、空中開始で 0 から約 3 秒かけて上がる（322 kt の開始で、動き出しから 0.45 秒で 100 kt、1 秒で 215 kt、2 秒で 304 kt、3 秒で 321 kt）。真対気速度と動圧（`sim/flightmodel/misc/Qstatic`）は最初のフレームから正しい。§18 の式（2026-11-20 から 0.26 + 308,800 ÷ IAS²、上限 7.7 units：notes/AERO.md §3.23）は指示対気速度を使っていたので、204 kt に届くまでの約 1 秒は上限の 7.7 units（322 kt で釣り合う約 3.3 units より 4.4 units 機首上げ）のまま、その後も速度計の遅れの分だけ機首上げの側だった。A/P が入る前のこの間に、機首は 12.7°・迎角 8.9° まで上がった（A/P が入った時に +4,900 fpm）。吹き下ろしの補正は迎角とともに機首上げにかかるので、補正の前（+2,700 fpm・25,700 ft まで）より大きくなった。
- 直したこと（`B747.45.xt.srm.lua` の `eas_kt`）：式の速さを、動圧からの等価対気速度（√(2q ÷ 1.225)）にした。X-Plane の指示対気速度はほぼ等価対気速度（FL250 で 322 kt と 319 kt：圧縮性の補正が入っていない）なので、式はそのまま。
- 試験：`tests/fltctrls/fltctrls_module_test.lua` の空中開始を、指示対気速度 0・動圧だけで（230 件のまま）。X-Plane（2026-11-20 18:33）：`s217` 7/0。記録の最初（開始の約 3 秒後）で姿勢 0.75°・+134 fpm（前は 7.4°・+4,137 fpm）、60 秒の高度 24,964〜25,005 ft（前は 25,184〜26,634）、安定板 3.37 units。`s217` の高度の上限を 26,500 → 25,500 ft に締めた（同じ形の後戻りを捕まえる）。`s107` 20/0：12,000 ft の捕捉は 11,230 ft で始まり（前の回は 11,475 ft）、行き過ぎなし（最高 11,998 ft）。

## 23. 空中開始の安定板の式を、縦の空力の補正の後に合わせ直す（2026-11-22）

- きっかけ：2026-11-20 20:55〜11-22 05:10 の全シナリオの回で、空中開始の後の縦の乱れで 3 本が落ちた。
  - `s58_pfd_fpv`：10,000 ft・172 kt（等価対気速度）の開始で機首が上がって失速し、−64° まで突っ込んだ。
  - `s99_afds_engage`：開始の 15 秒後に A/P を外すと機首が上がり、+5,100 fpm で CMD C の V/S が入らなかった。
  - `s292_fd_windup_engage`：開始の 20 秒後に A/P を外すと、5 kt 速いぶん A/T が推力をアイドルまで絞り、手放しの 30 秒で −6,000 fpm まで沈んだ。
- 原因：§18 の式（2026-11-20 から 0.26 + 308,800 ÷ EAS²、1.7〜7.7 units）は、縦の空力の補正（notes/AERO.md §3.24 の吹き下ろし・§3.25 の推力の縦揺れのモーメント、2026-11-20 夕方）より前の釣り合いから作ったもの。補正は迎角が上がるほど機首上げにかかるので、遅いほど要る安定板が機首下げの側に動いた。§22 で速さを動圧から取るように直したときは、式そのものを見直していなかった（322 kt の s217 では差が小さかった）。
- 測り：新しい `tests/flight/measure/aero_airstart_trim_10k.json`。キットの 270 t（積荷なし、主タンクに 86,535 kg、重心 30 % MAC）、10,000 ft、フラップ上げ、無風の ISA で、A/P の ALT HOLD・A/T SPD のまま 100〜110 秒ずつ落ち着けた。

  | 等価対気速度 | A/P が釣り合わせた安定板 | 迎角 | 補正の角度 | 前の式 |
  |---|---|---|---|---|
  | 288 kt | 3.55 units | 2.8° | −0.5° | 3.99 |
  | 250 kt | 3.90 units | 4.7° | −1.5° | 5.21 |
  | 225 kt | 4.39 units | 6.9° | −2.7° | 6.35 |

  - 200 kt は、窓に入れても A/T が約 223 kt で止めたので測れなかった。
- 1 回目の直し（10,000 ft の 3 点だけで 2.18 + 111,100 ÷ EAS²）では、s58・s99 は合格したが、巡航の開始が機首下げの側になった。
  - `s261_mcp_mach_limit`（FL350・M.85・270 t）：開始の後に約 550 ft 沈んだ。ALT HOLD が戻る上昇（+250 fpm より上）の間に、IAS→Mach の自動の切り替え（`B747.70.xt.autopilot.lua` の M.84 より上・上昇中）が働いて MCP の窓を書き換え、4 件落ちた。
- 測り（2 本目）：新しい `tests/flight/measure/aero_airstart_trim_fl350.json`。同じ 270 t、FL350、MCP の高度を今の高さにして ALT HOLD・A/T SPD（Mach）で落ち着けた。

  | Mach | 揚力係数 | A/P が釣り合わせた安定板 | 10,000 ft の式 |
  |---|---|---|---|
  | M.85 | 0.43 | 4.27 units | 3.68 |
  | M.82 | 0.46 | 4.33 units | 3.79 |
  | M.78 | 0.51 | 4.33 units | 3.96 |

  - Mach が上がると、X-Plane の釣り合いは機首下げの側になる。また、同じ揚力係数でも迎角が小さく（揚力傾斜が大きい）、吹き下ろしの補正の機首上げが小さくなる。
- 直したこと（`B747.45.xt.srm.lua` の `air_start_units`）：**2.18 + 3.476 × 揚力係数 units に、M.75〜M.82 で 0〜0.6 units を足す（1.7〜7.7 のまま）**。
  - 揚力係数は、重さ（`sim/flightmodel/weight/m_total`）と動圧（`Qstatic`）と翼面積 511 m² から。270 t では、1 回目の式と同じ値になる。
  - Mach は、真対気速度と外気温から求める（どちらも空中開始の最初のフレームから正しい）。
  - 測った 7 点に ±0.1 units で合う。FL250・M.77 の s217 が落ち着いた 3.37 に +0.06。
  - 測っていない形との差：s328（FL359・M.85・310 t）の A/P の値 4.91 に −0.34、s263（FL370・M.85・238 t、重心が前）の 4.00 に +0.23。
  - 重心は入れていない。**推定**のまま：シミュレーターの開始の扱いで、資料は無い。
- 試験：`tests/fltctrls/fltctrls_module_test.lua` の空中開始を、新しい式の 10,000 ft の 334・250・172 kt、FL350 の M.85、上限の 120 kt と 100 kt の下に（238 件）。
- X-Plane（2026-11-22、カスタム acf）：
  - 1 回目の式で `s58` 15/0、`s99` 36/0、`s328` 41/0、`s217` 7/0、`s107` 20/0。
  - 2 回目の式（42 本の回し直し、06:48〜11:24。A/P の内側のループの直し（notes/ATA-22.md §66）も入れて）：`s58` 15/0、`s99` 36/0、`s261` 9/0、`s217` 7/0、`s107` 20/0、`s292` 8/0、`s55` 20/0、巡航の `s263` 11/0・`s279` 13/0・`s215` 11/0・`s07` 7/0・`s53` 11/0。ほかの回し直しの結果は PROGRESS.md の「全シナリオの X-Plane の回」。

## 24. 着陸の後、1 段ずつ戻すコマンドでスピードブレーキを下ろせる（WARN-1、2026-11-23 の段 4 のレビュー）

- 指摘：自動スピードブレーキが UP にした後、`sim/flight_controls/speed_brakes_up_one` はレバーを FLIGHT DETENT（0.53）に置くだけで、作動器が UP へ押し戻していた（`B747.45.speedbrake_model.lua` の EXTEND の枝：レバーが ARM 以上なら毎フレーム押し上げる）。何回押しても DN に届かない。X-Plane のレビューの `v08_speedbrake_stow` で再現（4 回押して 1.0 のまま）。3D のレバーを FLIGHT DETENT で離しても同じ。
- 資料：
  - ATA27 p.170 (27-60 p.34)：no-back brake はレバーに、作動器の前の入力にも今の入力にも完全な手の override を許す。DN まで戻すと作動器は格納へ電気で戻る。
  - ATA27 p.172 (p.36)：作動器はふつう格納で、ブレーキの円板を決まった位置に保つ（伸びた後も同じと読んだ）。
  - FCOM p.951 (9.20.11)：レバーは手で DN に戻せる。p.149 (NP.21.55)：着陸の後、機長がレバーを DOWN にする。
  - 伸びきった作動器が、手で動かしたレバーを押し戻すという記述は無い。
- 直したこと：作動器は伸びる間（位置 < 1）だけレバーを動かす。伸びきった後に手で戻したレバー（FLIGHT DETENT・ARM）はそのまま。DN で作動器は格納へ戻る（前のまま）。伸びる途中で戻したときは、残りの行程の分だけレバーを運ぶ。
  - リバースレバー 2・4 を上げている間は、クラッチパックのカムがレバーを DN から持ち上げる（ATA27 p.174 (p.38)）。この間に DN へ押したレバーは、DN の外（S217 が閉じる 0.07 のすぐ上）まで持ち上げる（前は UP まで押し上げていた）。カムの持ち上げ量は資料に無いので、S217 が閉じるところまでにした（**推定**）。
- 試験：`tests/fltctrls/speedbrake_model_test.lua`（UP の後に FLIGHT DETENT・ARM・DN へ戻すと、それぞれ 3 秒そのまま、SPEEDBRAKE AUTO なし、作動器は DN で格納、もう一度 ARM で伸びる。伸びる途中の戻し。リバース 2 の間の DN）、`tests/fltctrls/fltctrls_module_test.lua`（接地で UP の後、`speed_brakes_up_one` を 3 回で 0.53・0.125・0、3 秒後も 0、X-Plane の比 0）。直す前のコードでは、模型の 4 件と、モジュールの 5 件が落ちる。
- X-Plane の確かめ：レビューの `v08_speedbrake_stow`（合格が正しい動き：4 回押して 3 秒後にレバー < 0.01）。

## 25. 空中でスピードブレーキを動かした瞬間の、X-Plane のスポイラーの跳ね（FCTL-5、2026-11-23 の段 4 のレビュー）

- 指摘：空中のスピードブレーキの**補正**（notes/AERO.md §3.15：X-Plane のスポイラーの面には、実際の角度からスピードブレーキの program の角度の (1 − k) を引いて渡す。k は 240 kt まで 0.36）は、引く量をレバーの位置からその場で作っていた。実際の角度（3D の `laminar/B747/flt_ctrls/spoilers`）は 1 フレームに残りの 1/10 ずつ動くので、レバーを DN にしたフレームに引く量だけが 0 になり、X-Plane のスポイラー 3 が 16.2° → 40.5° に跳ねて、約 0.2 秒は定常より大きかった。出すときは逆に 9 フレーム 0° のまま。資料の話ではなく、補正の作りの誤り（補正の意図は「スピードブレーキの割り当てを k 倍」）。
- 直したこと（`B747.19.xt.hydraulics_override.lua`）：引く量を、program の角度を 3D のスポイラーと同じ遅れ（`B747_animate_value`、速さ 10）で追った値から作る。ロールの無いスポイラーは、X-Plane の角度がいつも実際の角度の k 倍になる。止まっているときの値は前と同じ（k、地上の全量、ロールの割り当ては変えていない）。3D と表示は実際の角度のまま。
- 試験：`tests/hyd/hyd_module_test.lua`（空中 200 kt・FLIGHT DETENT から DN：X-Plane のスポイラー 3 が 16.2° を超えず、毎フレーム 3D の 0.36 倍。FLIGHT DETENT へ戻す：最初のフレームから動き、毎フレーム 0.36 倍、16.2° に戻る）。直す前のコードでは 4 件が落ちる（40.5°、25.9° のずれ、出すときの 0°）。
- X-Plane の確かめ：見るなら、空中（例：280 kt・FLIGHT DETENT）から `speed_brakes_up_one` を押し、毎フレームの記録で `sim/flightmodel/controls/wing3l_spo2def` が定常の値（0.36 × 240 ÷ IAS × 45°）を超えないこと。

## 26. STAT の方向舵の針の目盛（2026-11-24：段 4 のフルレビューの PNL-7）

- 前の状態（本家から）：カスタム acf の STAT の舵面の位置の方向舵の針（`gen_pointer Upper Rudder`・`Lower Rudder`、`laminar/B747/flt_ctrls/rudder_upr_pos`・`rudder_lwr_pos`、度）が `-25 → -82 / 25 → 82` の 2 点だけ。目盛の端（±82 px）は 25°。ペダルいっぱいの 32°（`B747.19.xt.hydraulicsmodel.lua`）では 105 px で「RUD」の字に重なり、ヨーダンパーの 4° が乗ると 118 px。
- 資料：FCOM p.939 (9.10.13)：針がいっぱいに振れるのは舵面がいっぱいのとき。ATA27 p.658：上下の方向舵は低速（150 kt 未満）で左右 32°（p.682 の地上の試験は 31.5 ± 1.5°）。
- 直したこと：2 本とも `-99 → -82 / -32 → -82 / 32 → 82 / 99 → 82`（32° で目盛の端、その先は端で止まる）。変更前後の値は ACF_DIFF.md §5。
- 試験：`tests/fltctrls/panel_stat_rudder_test.lua`（24 件）：0° で真ん中、16° で半分、±32° で目盛の端、±33〜60° は端のまま。直す前の acf では 18 件が落ちる。
- X-Plane の確かめ（親）：`s24`（STAT の舵面、地上・油圧あり）で、ペダルを左いっぱいにして `rudder_upr_pos` が −31 以下になったら STAT を寄せて撮る。針が目盛の左端にあり、「RUD」の字に重ならないこと。

## 27. 安定板の写しの 2 行目の範囲（2026-11-24：2026-11-23 のレビューの FCTL-6）

- 指摘：`B747.19.xt.hydraulicsmodel.lua` の写し（controlObject）は、トリムの角度（+3〜−12°：ATA22 p.132）の行と、空力の補正（`laminar/B747/flt_ctrls/stab_corr_deg`：notes/AERO.md §3.23〜§3.25）の行の和を X-Plane の安定板（`sim/flightmodel2/controls/stabilizer_deflection_degrees`）に書く。XTLua は同じ行き先の 2 行目からを足し、和をその行の出力の範囲（それまでの値まで広げる）で切る（§6.1 の controlObject の規則）。2 行目の範囲が ±10 だったので、トリムが 8 units を超えると前縁下げの補正が −10° で切られた（9 units と −5° で −11° のはずが −10°。13 units から上は前縁下げの補正が全部消える）。当たるのはフラップ UP・高い迎角・8 units 以上で、ふつうの飛行では当たらない。
- 直したこと：2 行目の範囲を ±22 に（トリムの +3〜−12° と、補正の最大（フラップ 6.2、吹き下ろしと推力がそれぞれ ±5）の和 +19.2〜−22° が入る）。レビューの案の `"min"`・`"max"` の鍵は使わず、前からある範囲の鍵だけで直した（XTLua 本体の読み方に頼らない）。
- 試験：新しい `tests/hyd/stab_rows_test.lua`（23 件：トリムだけの 0・3・15 units、補正との和 17 通り、両端。前の作りでは 9 units・−5° などが落ちる）。
- X-Plane（カスタム acf、2026-11-24）：飛行の記録（v14 の `stab_deg`）では、X-Plane の安定板はどの回でも「3 − units ＋ `stab_corr_deg`」と同じ（例：4.49 units・補正 −2.68° で −4.18°）。切られていた所は、地上で fltCtrls のモジュールを止め（`laminar/B747/debug/fltctrls` 1）、トリムと補正を Web API で書いて確かめた：12 units・−8° で −17.0°、13.5 units・−5° で −15.5°、15 units・−10° で −22.0°、9 units・−6° で −12.0°、0 units・+16° で +19.0°（前の作りでは −10・−10.5・−12・−10・+10° で切られる）。

- 2026-12-05（GAP N19-AERO-05、notes/AERO.md §3.33）：方向舵にも同じ形の 2 行目を足した（空力の補正 `laminar/B747/flt_ctrls/rud_corr_deg` を、X-Plane の `sim/flightmodel/controls/vstab2_rud1def`・`vstab2_rud2def` へ。1 行目は前からの舵面の位置 `rudder_lwr_pos`・`rudder_upr_pos`）。範囲は 1 行目と同じ ±32° で、和はそこで切られる。舵面の位置の dataref（3D の方向舵と EICAS が読む）には書かない。試験：新しい `tests/hyd/rud_rows_test.lua`（74 件）。X-Plane の記録（v15 の `xrud_lwr`・`xrud_upr`）では、X-Plane の方向舵は「舵面の位置＋補正」と同じ（模型との差の rms 0.03°）。

## 28. 空中開始の安定板の式を、2026-11-24 の縦の空力の補正に合わせ直す（2026-11-24）

- きっかけ：2026-11-24 に、推力の縦揺れの補正を約 4 分の 1 に（notes/AERO.md §3.27）、吹き下ろしの補正を M.58 までは迎角 1° に 0.36°（前は 0.50°）に（§3.28）した。どちらも機首上げの補正が小さくなるので、遅いほど要る安定板が機首上げの側に動く。§23 の式（2.18 + 3.476 × 揚力係数、M.75〜.82 で +0.6）は前の補正の釣り合いから作ったもの。11-20 の縦の空力の変更のときは、この式を見直さずに s58・s99・s292 を落とした。
- 測り（同じ 2 本：`tests/flight/measure/aero_airstart_trim_10k`・`_fl350`、2026-11-24 04:03〜04:17。270 t・重心 30 % MAC・フラップ上げ、ALT HOLD・A/T の SPD）。今回は釣り合い（units − 昇降舵 ÷ 2.5）で合わせた（§23 は units そのまま：オートトリムの帯に残る昇降舵の分、最大 0.3 units ずれる）。

  | 形 | 揚力係数 | 迎角 | 補正の角度 | 釣り合い | §23 の式 | 新しい式 |
  |---|---|---|---|---|---|---|
  | 10,000 ft・290 kt | 0.386 | 2.8° | −0.30° | 3.64 | 3.52 | 3.65 |
  | 10,000 ft・250 kt | 0.512 | 4.7° | −0.99° | 4.37 | 3.96 | 4.38 |
  | 10,000 ft・223.5 kt | 0.630 | 6.4° | −1.63° | 5.06 | 4.37 | 5.06 |
  | FL350・M.851 | 0.432 | 2.4° | −0.28° | 4.44 | 4.28 | 4.42 |
  | FL350・M.822 | 0.463 | 2.8° | −0.49° | 4.31 | 4.39 | 4.36 |
  | FL350・M.782 | 0.510 | 3.3° | −0.77° | 4.29 | 4.23 | 4.37 |

- 直したこと（`B747.45.xt.srm.lua` の `air_start_units`）：**1.41 + 5.80 × 揚力係数 units に、M.79〜M.85 で 0〜0.5 units を足す（1.7〜7.7 のまま）**。10,000 ft の 3 点に ±0.01、FL350 の 3 点に ±0.08 units。**推定**のまま（シミュレーターの開始の扱いで、資料は無い。重心は入れていない）。
  - 測っていない所：揚力係数 0.63 より上は直線の延長（172 kt・270 t で 7.67 units：上限の 7.7 の手前）。M.85 より上は 0.5 のまま。
- 試験：`tests/fltctrls/fltctrls_module_test.lua` の空中開始を新しい式に（測った 3 点を足した：241 件）。
- X-Plane（2026-11-24 04:57〜06:01、カスタム acf、新しい式で）：`s58_pfd_fpv` 15/0、`s99_afds_engage` 36/0、`s261_mcp_mach_limit` 9/0（空中の荷重 0.994〜0.997 g）。220 kt・3,000 ft・270 t の開始（`s411`・`v04`・`s102`）：式は 5.24 units、A/P が落ち着けた値は 5.20。FL370・M.85・238 t の GE の `s280` は 8/0（落ち着いた値 4.06）。`s217`・`s292`・`s328` など、ほかの空中開始のシナリオは回していない（親の回で）。

## 29. 故障の窓に足した品目（N19-FAIL-01、2026-12-04）

故障の窓（`plugins/b747_fms_bridge/failures.txt`）の 27 章の終わりに二つの群を足した（前の行はずれない）。

- **STICK SHAKER L・R**（群 STALL WARNING。`laminar/B747/warning/fail/stick_shaker[0]` 機長、`[1]` 副操縦士の操縦桿のシェーカーのモーター）。
  - 操縦桿ごとにモーターがあり、失速警報の計算機はどちらも両方のシェーカーを動かす（ATA27 p.694、p.701）。片方の故障では、もう片方が揺れる。
  - 音の旗（`laminar/B747/warning/stick_shaker`、`.snd` の条件）は両方の故障でだけ下りる。一つの音で二つのシェーカーを表すのは模擬の単純化（片方の故障でも音は同じ）。
  - X-Plane の stall warning（計算機の警報。`sim/flightmodel/failures/stallwarning`）は変えない。
  - MMEL p.138 (27-32-1)：一つは使えなくてよい。
  - 書く所：`B747.60.xt.speedtape.lua`。試験：`tests/displays/stick_shaker_fail_test.lua`。X-Plane：s486。
- **FLT CONTROL VALVE WING 1〜4・TAIL 1〜4**（群 FLT CONTROL HYD VALVES (FAIL CLOSED)。`laminar/B747/flt_ctrls/fail/fcsov_wing[0..3]`・`fcsov_tail[0..3]`、系統 1〜4）。
  - 故障で弁はスイッチによらずすぐ閉じる（閉じる速さは資料に無い：推定）。VALVE CLOSED（照明のモジュールが同じ弁の位置を読む）と >FLT CONT VLVS が出て（FCOM p.940、p.957）、その系統の舵面は SHUT OFF と同じく圧が来ない（翼の弁は補助翼とスポイラー、尾の弁は昇降舵・方向舵・ヨー・ダンパー：ATA27 p.10-14）。
  - 直すと、弁の 28V DC のモーターがスイッチの位置へ 2 秒で戻す（スイッチと同じ：推定）。DC バスが無ければ閉じたまま。
  - MMEL p.138 (27-23-2)：弁は開いたままでだけ使えなくてよい。閉じた故障はそのまま飛ぶ故障。
  - 書く所：`B747.19.xt.hydraulics_override.lua` の弁の所（`fcsov_move`、`B747_fcsov`）だけ。試験：`tests/hyd/fcsov_fail_test.lua`。X-Plane：s487。

## 30. 舵面の速さ、スポイラーの blowdown、ヨーダンパーの作動筒の速さ（2026-12-04：GAP N19-FCTL-02・03・04）

- 前の作り：油圧のグルー（`B747.19.xt.hydraulics_override.lua` の `pressure_output`）は、XTLua の 1 回ごとに舵面を決まった量だけ動かしていた。XTLua の `SIM_PERIOD` はいつも 0.02 で、回は約 21 ms おきに来るので、速さは X-Plane の時間でなく回の数で決まった：昇降舵と補助翼は約 50°/s、方向舵とスポイラーは残りの 1/20・1/10（スポイラーの全量の段は初め約 210°/s）。系統が 1 つ切れても速さは同じ。高速の blowdown は無かった。ヨーダンパーの作動筒（`B747.19.xt.yaw_damper.lua`）は 1 回に残りの 0.3（約 25°/s）。
- 資料（どれも **-100 の値**。-400 の値は資料に無い）：
  - 舵面の平均の速さ（NASA_SIM p.42、Boeing D6-30643 p.1.3-7。全ての飛行の状態の平均、全系統と 1 系統の故障）：昇降舵 下げ 37・上げ 37°/s（1 系統の故障で 30・26）、内側補助翼 40・45（27・35）、外側補助翼 45・55（22・45）、スポイラー 1〜5・8〜12 75、6・7 25、方向舵 50（40）。
  - ヨーダンパー：舵角 3.6°、速さ 15°/s に制限（NASA_SIM p.279）。舵角は -400 の ±4°（§16）のまま。
  - blowdown（NASA_SIM p.387、p.14.1-62：20,000 ft・M.80・358.5 kt EAS、操縦輪いっぱい）：スポイラー 1・12 が 41.84°、2〜4・9〜11 が 28.29°、5・8 が 20.0°（その最大）、内側昇降舵 −16.97°、外側 −2.04°（操縦桿 12.67）、内側補助翼 20°、方向舵 2.86°。
- 作ったこと（新しい `B747.19.surface_model.lua`、X-Plane なしで試せるモデル）：
  - 舵面は X-Plane の時間（`sim/time/total_running_time_sec` の差、1 回 0.1 秒まで）で、上の速さで指令へ動く（行き過ぎなし）。2 系統の舵面（`FCSOV_SRC`：内側昇降舵、補助翼、方向舵）は、その 2 系統の一方だけが弁を通って圧を出す（900 psi を超える）とき 1 系統の故障の速さ。外側昇降舵とスポイラーは 1 系統なので速さは変わらない（圧が無ければ前と同じく動かない）。
  - スポイラーの blowdown：各パネルの最大を、動圧（`sim/flightmodel/misc/Qstatic`、Pa）に反比例として p.387 の点を通す：min(45, 角 × q(358.5 kt EAS) ÷ q)。2〜4・9〜11 は約 284 kt EAS から、1・12 は約 346 kt EAS から下がる。5〜8 は点が無い（p.387 では 5・8 は 20° のいっぱい）ので下げない（**推定**：同じ作動筒と蝶番のモーメントなら、20° の 5〜8 が下がり始めるのは約 426 kt EAS で、VMO の外）。反比例の形は**推定**（蝶番のモーメントが動圧と角に比例して、作動筒の力で止まるとした）。ロールの指令もスピードブレーキの program も、この最大を超えない。3D（`laminar/B747/flt_ctrls/spoilers`）と表示も blowdown の角。
  - ヨーダンパーの作動筒：15°/s（指令の比で毎秒 15/4）、X-Plane の時間で。
  - 作らなかったもの：昇降舵の blowdown。点が 1 つだけで、動圧に反比例とすると引き起こし（約 160 kt EAS）で外側の昇降舵が約 10° に抑えられる。p.387 の外側の小さい角は、blowdown でなく内外の割り振り（-100 の外側の昇降舵の速さによる切り離しなど）の別の仕組みかもしれない（資料に無い）。
- スピードブレーキの補正（notes/AERO.md §3.15：X-Plane のスポイラーの面には、スピードブレーキの割り当てを k 倍して渡す。k は 240 kt まで 0.36、それより速いと 0.36 × 240 ÷ IAS）は、そのまま blowdown の後の角にかける。blowdown が 340 kt の 3・4・9・10 を約 33° に下げるので、340 kt の X-Plane のスポイラーの角は前の約 0.82 倍（抗力が角に比例として、FCTM p.138 の 4,300 fpm に対して約 4,400 fpm の見込み。前は 4,743〜4,798）。k を速さによらず 0.36 にすると前の約 1.15 倍（約 5,000 fpm）になるので、1 ÷ IAS は残した。
- 試験：新しい `tests/hyd/surface_model_test.lua`（69 件：速さの表、動き、圧と弁による速さ、blowdown の値、時計）。`tests/hyd/hyd_module_test.lua`（速さを全系統と 1 系統の故障で、スポイラー 75 と 25、340 kt と 358.5 kt EAS の blowdown と 200・250 kt で無いこと、340 kt の X-Plane の割り当て、ヨーダンパーの速さ）。全試験が合格。
- X-Plane（2026-12-04 09:26〜、カスタム acf・P&W の貨物機）：
  - 測り（ロールの速さ・ダッチロール・縦・スピードブレーキの降下・引き起こし）は notes/AERO.md §3.32。前（07:51〜08:55）と後は、回ごとのばらつきの内で同じ。340 kt のスピードブレーキの降下だけ 4,798 → 4,509 fpm（FCTM p.138 の 4,300。blowdown の分）。
  - 横・ヨーダンパー・遮断弁（s33・s34・s125・s126・s342）、空中のスピードブレーキ（s32）、縦の空力を変えた後に回すもの（s263・s280・s58・s99・s261）は合格。s313 は ALT の捕捉の行き過ぎ 91 ft で、前からの不合格（PROGRESS.md の「次にやること」の 32。前の回は 68〜129 ft）。s31 は §31（この変更と関係ない）。油圧のグルーを通る油圧のシナリオ（s04・s241）、離陸（s109・s142）、逆推力（s12・s340）も合格（14:50〜15:49）。

## 31. 自動スピードブレーキのレバーが UP のわずか手前で止まる（2026-12-04、X-Plane の s31）

- X-Plane（2026-12-04、`s31_speedbrakes`）：逆推力レバー 2・4 を上げて DN から伸ばすと、レバーが 0.99999934 で止まり、`== 1` を待つ手順 30 と確かめる手順 34 が不合格だった（11-21 は合格。その後 s31 は回していなかった）。
- 原因：§24 の直し（7513b47c、11-24）で、作動器は伸びる間（位置 < 1）だけレバーを動かすようにした。レバーの dataref は float なので、DN から XTLua の 1 回 0.01（0.02 秒の分）を 100 回足すとそこでは 0.99999934 になる。作動器の位置（double）は同じ回に 1 に着くので、レバーはそこで止まっていた。今日の舵面の変更（§30）とは関係ない。
- 直したこと：作動器が動かしているレバーが UP の 1e-4 以内に来たら UP に置く（`B747.45.speedbrake_model.lua` の `M.LEVER_EPS`）。
- 試験：`tests/fltctrls/speedbrake_model_test.lua`（レバーを毎回 float に丸めて、DN（リバース 2）と ARM から 0.02 秒ずつ動かすと、ちょうど UP で作動器は止まる）。直す前のモデルでは 0.99999934 で落ちる。
- X-Plane：直した後の s31（2026-12-04 12:14）は 16 件すべて合格（手順 30 の待ちでレバーがちょうど 1）。

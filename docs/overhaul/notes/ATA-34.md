# ATA 34 Navigation（FMC を除く）調査メモ

2026-10-23 調査。対象コードは `overhaul`（041c9ffa）。出典の書き方は REFERENCE_INDEX.md に従う。GAP の ID は NAV-xx。

## 1. 概要

- 対象
  - エアデータ：pitot-static、ADC L/C/R、AOA・TAT、Vmo/Mmo と OVERSPEED、altitude alert
  - 計器ソース切替：instrument source select（FLT DIR、NAV、EIU、IRS、AIR DATA）、中央パネルの EIU と FMC master
  - スタンバイ計器：standby ASI・altimeter・attitude、磁気コンパス、RMI
  - IRS L/C/R（MSU、アライン、位置入力、ATT、電源と ON BAT）、GPS L/R
  - 無線航法受信機（VOR/MKR、ADF、ILS、DME）と同調（手動、FMC autotune、代替同調）
  - 電波高度計（RA）L/C/R、GPWS（mode 1–7、look-ahead、TCF）、windshear
  - ATC トランスポンダ、TCAS、気象レーダー（WXR）
  - 上記の EICAS メッセージ
- 対象外（境界は §5）：FMC の航法計算と CDU ページ一覧（ATA 34-61）、表示器の書式全般（ATA 31）、警報の共通の仕組み（aural 発生器、master caution/warning の共通部）、ACP の構成（ATA 23）、probe heat の加熱制御（ATA 30）、AFDS（ATA 22）。
- 使った資料（PDF ページ）
  - ATA34_1：p.3–32（20-11。ARINC 429 の SSM と EIU だけ）、p.33–70（34-11）、p.71–82（34-13）、p.83–168（34-12）、p.169–200（34-16）、p.201–274（34-43）、p.275–322（34-57）、p.323–386（34-51）、p.387–422（34-32）、p.423–512（34-31）、p.513–572（34-55）、p.573–646（34-53）。図は `_ref/text/img/ATA34_1/` の p.99・103・111・113・143・283・435・525 を見た。
  - ATA34_2：p.3–68（34-45）、p.69–110（34-33）、p.111–240（34-46）、p.241–256（34-24）、p.257–262（34-22）、p.263–374（34-21）、p.375–426（34-58）。図は `_ref/text/img/ATA34_2/` の p.39・89・99・117・129・145・153・155・163・169・175・181・185・187・195・199・201・207・239・273・275・281・287・295・363 を見た。
  - FCOM：10.10 p.981–1000・1013–1018・1030–1044・1052–1057・1060、10.20 p.1071–1079、10.40 p.1110・1144–1155、10.50 p.1197–1199、11.10 p.1210・1215–1224、11.20 p.1225–1232、11.31 p.1240–1244、11.40 p.1285–1287・1303–1307、11.50 p.1422・1427–1428、11.60 p.1429–1435、15.10 p.1527–1545、15.20 p.1547–1602（GPWS・windshear・TCAS の部分）、15.30 p.1603–1605。ほかに NP（p.95–152 の該当箇所）、SP.11 p.194、L.10 p.77、3.30 p.635、4.20 p.666、6.20 p.800・803、0.1 p.5。
  - FCOM 5.10（p.683–712）にはトランスポンダの記述が無い。トランスポンダと WXR のパネルは 11.10.12–18（p.1218–1224）にある。
- effectivity：FCOM の 109（PW 旅客機）を基準にする（ATA-36.md と同じ扱い。FCOM p.5 (0.1.1)）。ただし 3D コクピットは次の点で別の型に近い。どちらに合わせるかは利用者の判断（§9）。
  - WXR パネルは 570 型（747-400_cockpit.obj:22986-23028）。
  - GND PROX パネルの TERR OVRD、EFIS の TERR スイッチと RADIO/BARO の MINS は 405/570（look-ahead 付き EGPWS）の構成。
  - RMI は 405 だけの装備（FCOM p.1074 (10.20.6)）だが 3D にある。
  - TCAS は 109 に Ver 6.04A と 7.0 がある（FCOM p.1553–1554）。FMOD の warnings.bank の音声素材は 7.0 の文言なので 7.0 とする（推定）。
- 資料が食い違うときは本文に両方を書き、乗員に見える挙動は FCOM に従った。
- 現状の要約：ATA 34 の大半は、X-Plane のセンサーをパネルが直接読んで成り立っている（§2.3）。プラグインのロジックがあるのは、IRS のアライン（簡略）、NAV RADIO ページと VOR/ILS の autotune（簡略）、トランスポンダのノブ（対応が誤り）、ソース選択器のノブ（ほぼ飾り）、OVERSPEED（条件が誤り）、DH alert、一部の EICAS メッセージだけ。GPWS と TCAS の判定ロジックは無い。
- ACF_DIFF §2 の「ADF 方位針」は、実は ND の VOR L/R 方位針だった。純正 acf の `[2]/[3]` が正しい（NAV-41）。

## 2. 構成

### 2.1 機器と電源

| 系統 | 機器 | 電源 | 主な出力先 | 根拠 |
|---|---|---|---|---|
| エアデータ | ADC L / C / R。C は L か R の代替 | L：115V AC standby bus、C：Capt transfer bus、R：F/O transfer bus | EIU、FCC、YDM、SRM、FCU、CPC、EEC、FMC、IRU、ATC、GPWC、MAWEA | ATA34_1 p.84・p.103・p.111・p.113 (34-12)、FCOM p.800・p.803 (6.20) |
| | ADC source select relay（Capt 用・F/O 用。ラッチ式） | 28V DC bus 3 | ADC 出力バスと C の構成の切替 | ATA34_1 p.99–100・p.114 (34-12) |
| | pitot-static probe 4 本（CAPT、F/O、AUX 1、AUX 2）、flush static port 4 個（前方 = alternate、後方 = dedicated）、C 用の pitot/static source select valve | valve は電気駆動 | §2.2 | ATA34_1 p.36–58 (34-11) |
| | AOA vane L/R（各 2 出力）、TAT probe（L は L と C の ADC 用の 2 素子、R は 1 素子） | AOA は ADC の 26V AC。TAT heater は 115V AC（空中のみ） | ADC | ATA34_1 p.94・p.102・p.120 (34-12)、FCOM p.1079 (10.20.11) |
| | EIU L / C / R（3 ADC を直接受け、選択は discrete） | L：standby bus、C：Capt transfer、R：F/O transfer | PFD、ND、EICAS | ATA34_1 p.113、FCOM p.800・p.803 |
| | crew alerting card（MAWEA 内。altitude alert） | PSU A（資料の表記は「standby bus No. 3」）/ PSU B（F/O instrument transfer bus） | EIU、aural | ATA34_1 p.170・p.188 (34-16) |
| スタンバイ | standby ASI（AUX 1 pitot + alternate static、60–450 kt、故障旗なし） | 照明 5V AC だけ | — | ATA34_1 p.76・p.80 (34-13)、FCOM p.1055 (10.10.93) |
| | standby altimeter（alternate static、BARO 22.00–31.99 inHg / 745–1084 hPa、故障旗なし） | vibrator 28V DC（無いと固着） | — | ATA34_1 p.78、FCOM p.1055–1056 |
| | standby attitude（独立の垂直ジャイロ。APP で左 ILS を表示） | main battery bus 28V DC → inverter 20V AC 400 Hz | — | ATA34_2 p.244・p.252 (34-24)、FCOM p.1075 (10.20.7) |
| | 磁気コンパス | 照明 5V AC | — | ATA34_2 p.258 (34-22) |
| IRS | IRU L / C / R（RLG。ARINC 429 出力 3 本） | AC：L = AC bus 3、R = AC bus 2、C = AC bus 1。backup は APU hot battery bus（C は条件付きで 5 分後に切断、§4.5） | EIU、FCC、FMC、CDU、YDM、WXR、GPWC、DMU。ブレーキと失速警報へは source select relay 経由 | ATA34_2 p.266・p.273–275・p.281 (34-21) |
| | MSU（IRU ごとに OFF-ALIGN-NAV-ATT。NAV はデテント）、IRS ON BAT 灯（頭上整備パネル P461、白） | ON BAT 回路は APU hot bat bus | — | ATA34_2 p.286・p.294–295、FCOM p.1216–1217 (11.10.10–11) |
| GPS | GPS/MMR L / R（12 ch。MMR は ILS 受信機と一体） | L：AC STBY bus、R：AC bus 2 | FMC、DMU（405/570 は GPWS も） | ATA34_2 p.384・p.386・p.388 (34-58)、FCOM p.1225 (11.20.1) |
| 無線航法 | VOR/MKR L / R（108.00–117.95 MHz。MKR は L の分だけ有効） | L：AC STBY bus、R：AC bus 2 | EIU、FMC、AMU | ATA34_1 p.330・p.343 (34-51)、p.388・p.394 (34-32) |
| | ADF L / R（190–1749.5 kHz） | L：AC bus 3、R：AC bus 2 | EIU（ND）、AMU | ATA34_1 p.276・p.283・p.288 (34-57) |
| | ILS L / C / R（LOC 108.10–111.95、GS 329.15–335.00 MHz） | L：AC STBY bus、C：AC bus 1、R：AC bus 2 | 自側 FCC、EIU、FMC（ID）、GPWC（L）、AMU | ATA34_1 p.435・p.446・p.448 (34-31) |
| | DME L / R（5 ch、252 ch を走査、320 NM まで） | L：AC bus 3、R：AC bus 2 | EIU、FMC、AMU | ATA34_1 p.524・p.525・p.539 (34-55) |
| RA・GPWS | RA L / C / R（4,300 MHz FM/CW、−20〜2,500 ft、AID 57 ft、暖機 1 分） | L：AC bus 3、C：AC bus 1、R：AC bus 2 | EIU、FCC、MAWEA（L/R）、GPWC、TCAS | ATA34_2 p.70・p.76・p.78・p.82・p.84 (34-33) |
| | GPWC（EGPWS：mode 1–7、look-ahead、TCF。地形 DB と 3,500 ft 以上の滑走路 DB） | AC bus 3 | EIU、MAWEA、TCAS（inhibit）、WXR、terrain select relay → ND | ATA34_2 p.114・p.129・p.135 (34-46) |
| | GND PROX パネル（F/O 計器盤） | — | GPWC、MAWEA（CONFIG GR OVRD） | ATA34_2 p.139・p.207、FCOM p.1537–1539 |
| 監視 | ATC トランスポンダ L / R（Mode S）、ATC/TCAS パネル | L：AC standby bus、R：AC bus 2。アンテナスイッチは DC bus 2 | TCAS、EIU（故障） | ATA34_1 p.584・p.590 (34-53) |
| | TCAS コンピュータ、上下の指向性アンテナ | AC bus 3 | PFD、ND、DMU、MAWEA（音声） | ATA34_2 p.17・p.21–22・p.30 (34-45) |
| | WXR R/T L / R、アンテナ 1 基（導波管スイッチ。無励磁で L） | 115V AC（バス名は資料に記載なし） | ND（ARINC 453） | ATA34_1 p.208・p.210・p.212・p.253 (34-43) |

### 2.2 pitot-static の配管（ATA34_1 p.44・p.47–48・p.76・p.104、FCOM p.1077 (10.20.9)）

| 受け手 | pitot | static |
|---|---|---|
| ADC L | CAPT | CAPT（左上 S1 + 右下 S2） |
| ADC R | F/O | F/O（右上 S1 + 左下 S2） |
| ADC C（通常 = L の代替） | AUX 2 | AUX 1（左上 S2 + 右下 S1） |
| ADC C（F/O が C を選択 = R の代替） | F/O | AUX 2（右上 S2 + 左下 S1） |
| standby ASI / standby altimeter | AUX 1 / なし | alternate（前方の flush port 左右） |
| elevator feel computer | AUX 1・AUX 2 | dedicated（後方の flush port） |

### 2.3 シムでの現状の実体

| 実機 | 現状 | 根拠コード |
|---|---|---|
| ADC L/C/R、EIU | 無い。表示と全利用者が X-Plane の pilot（Capt）/ copilot（F/O）系を直接読む | B747.60.xt.fltInst02.lua:3223-3234、B747.42.xt.EEC.lua:53・194・213-215、B747.45.xt.fltCtrls.lua:131 |
| IRU L/C/R | `irs/irs_system.lua` のアライン状態だけ。姿勢・方位はパネルが X-Plane の AHARS 1（Capt）/ 2（F/O）を直接読む | irs_system.lua、747-400.acf の PFD/ND |
| GPS L/R | シムの真位置そのもの | irs_system.lua:78-83 |
| VOR L/R | X-Plane の NAV3/NAV4（配列 index 2/3） | B744.fms.pages.lua:2562-2565、irs/rnav_system.lua:76-85、B747.60.xt.fltInst02.lua:103-104 |
| ILS L/R（C は無い） | NAV1/NAV2（index 0/1）。コースは `nav_obs_deg_mag_pilot[0]/[1]` | B744.fms.pages.lua:401-404、B747.70.xt.autopilot.lua:1752-1786 |
| ADF L/R | ADF1/ADF2 | B744.fms.pages.lua:2566-2567 |
| DME | X-Plane の受信機ごとの DME（`nav_dme_distance_nm[N]`。NAV 周波数に自動で対） | パネル定義 |
| MKR | X-Plane の marker 受信機 1 台 | パネル定義 |
| RA | X-Plane の pilot 側 RA を −8 ft して 1 系統 | B747.60.xt.fltInst02.lua:2366-2378 |
| GPWS・windshear | PFD は X-Plane の annunciator、音声は FMOD .snd の条件式 | 747-400.acf:87129-87154、fmod/747-400.snd:5942-6103 |
| TCAS | X-Plane の traffic 位置を ND に白い 1 種類のアイコンで描くだけ | B747.61.xt.nd.lua:496-509 |
| WXR | X-Plane のレーダーそのまま | — |
| トランスポンダ | X-Plane の `transponder_mode` に 1 か 2 だけを書く | B747.30.xt.fltMgmt.lua:216-229 |
| standby 計器 | obj が Capt の速度・高度・気圧と X-Plane の AHARS を読む | Cockpit_Panel.obj:32047-32401 |

## 3. 操作と表示

### 3.1 計器ソース切替

左右の instrument source select パネル（FCOM p.1042–1044 (10.10.80–82)。通常位置は FCOM p.110 (NP.21.16)・p.115 (NP.21.21)）

| 選択器 | 位置 | 働き | 通常位置（Capt / F/O） |
|---|---|---|---|
| FLT DIR | L / C / R | PFD の FD を出す FCC | L / R |
| NAV | FMC L、FMC R、CDU L（Capt）、CDU C、CDU R（F/O） | FMC L/R が PFD と ND に航法情報を出す。CDU は alternate navigation で ND へ | FMC L / FMC R |
| EIU | L / AUTO / C / R | PFD・ND へ出す EIU。AUTO は Capt が L→C→R、F/O が R→C→L の順に作動中のものを選ぶ。各側の LOC/GS 受信機もこれで決まる | AUTO / AUTO |
| IRS | L / C / R | PFD の姿勢と V/S。heading・track・風・GS は FMC と IRU の状態と NAV/IRS 選択で決まる。Capt 側で選んだ IRU が autobrake の基準 | L / R |
| AIR DATA | L / C / R（109・405。570 は L / R） | PFD と ND に出す ADC | L / R |

- AFDS 作動中の heading 表示は、NAV で作動中の FMC を選んでいれば IRS 選択によらず NAV モードの IRU から出る（FCOM p.1228 (11.20.4)）。
- 中央パネルの EIU selector（EICAS 用）：L / AUTO / C / R。AUTO は L→C→R の順に作動中の EIU を選ぶ。手動選択では自動切替をしない。standby 電源で L を選んでいて左 EIU が故障すると全 CRT が消える（FCOM p.1529 (15.10.3)）。
- FMC master selector：L / R。誘導指令を出す FMC を選ぶ。A/T 作動中に切り替えると A/T が切れる（再作動は可）（FCOM p.1215 (11.10.9)、p.666 (4.20)）。飛行中に選択外の FMC が故障すると SINGLE FMC OPERATION、選択中の FMC が故障すると全 CDU に TIMEOUT - RESELECT が出て、NAV でその FMC を選んでいる側の ND は消える（FCOM p.1275 (11.32)）。

### 3.2 ADC の表示と BARO

- PFD 速度テープは ADC の CAS。30 kt 未満と NCD は 30 を表示し、故障でテープを消して SPD 旗（ATA34_1 p.126 (34-12)）。Mach は .40 未満と NCD で空白、故障で MACH 旗（ATA34_1 p.128、FCOM p.999 (10.10.37)）。高度は選択 ADC の気圧高度で、故障でテープと窓を消して ALT 旗（ATA34_1 p.130、FCOM p.992 (10.10.30)）。V/S は ADC V/S を IRS で減衰したもの（FCOM p.996 (10.10.34)）。
- TAT は EICAS に常時、CAS/Mach/高度/SAT は AUX EICAS の PERF、TAS/SAT は CDU PROGRESS 2/2、TAS は ND（100 kt 超）。故障で各表示を消す（ATA34_1 p.132）。C ADC 選択時は V/S 表示が遅れることがある（FCOM p.1079 (10.20.11)）。
- EFIS control panel の BARO：外側 IN/HPA、中間ノブで設定、内側 STD 押しボタン（ATA34_1 p.124、FCOM p.1037 (10.10.75)）。STD は 29.92 in / 1013 hPa。STD 表示中にノブを回すと 2 行目に preselect を出し、次の STD 押しでその値に戻る。preselect が無ければ STD を押す直前の値に戻る（FCOM p.1037、ATA34_1 p.135–136）。電源投入時は電源断時の値（ATA34_1 p.135）。
- PFD の気圧表示は、気圧設定のまま転移高度 + 300 ft を超えて上昇、または STD のまま転移レベル − 300 ft を下回ると枠付きの琥珀（FCOM p.995 (10.10.33)）。

### 3.3 Altitude alert（FCOM p.992・p.1559、ATA34_1 p.178–184）

- 接近：選択高度の 900 ft 手前から 300 ft まで、PFD の選択高度表示と現在高度の枠を白で強調。
- 逸脱：300 ft 以上 900 ft 以内に離れると、EICAS >ALTITUDE ALERT（琥珀）、master caution、level B aural、高度窓の枠が琥珀（2 重線）。

### 3.4 スタンバイ計器と RMI（FCOM p.1052–1056、ATA34_2 p.244–258）

- standby attitude：bank 目盛 0/10/20/30/45°、GYRO 旗、G/P 旗、LAT 旗、caging（引くと水平に戻す）、APP 選択（OFF / APP = 左 ILS / B/CRS）。表示範囲は上 107°・下 63°・ロール 360°。
- standby ASI は未補正の IAS、standby altimeter は未補正の気圧高度で自前の BARO ノブ。RVSM の精度要件を満たさない（FCOM p.77 (L.10)）。
- RMI（405 だけ）：細い指針 = 左 VOR/ADF、太い指針 = 右。heading は F/O の IRS 選択が R なら右 IRU、C か L なら中央 IRU。NORM で極域なら HDG 旗、TRUE で VOR を選ぶと VOR 旗（FCOM p.1056–1057 (10.10.94–95)、p.1075）。

### 3.5 IRS・GPS

- MSU（FCOM p.1216 (11.10.10)）：OFF でアラインを失う。ALIGN は駐機中に選ぶとアライン開始、NAV から選ぶとセンサー誤差を除く。NAV はアライン完了で NAV モードへ入る通常位置。ATT は姿勢モードで、位置と速度は地上で再アラインするまで失い、CDU から磁方位の入力が要る。NAV はデテントで、引かないと NAV から動かせない（ATA34_2 p.294–295）。
- IRS ON BAT 灯：IRS がバックアップ電源（APU hot battery bus）で動作中（FCOM p.1217 (11.10.11)）。点灯条件は §4.5。
- CDU POS INIT 1/3（FCOM p.1285–1287 (11.40.9–11)）：LAST POS、REF AIRPORT、GATE、UTC（GPS / MAN）、GPS POS。SET IRS POS は、いずれかの IRU が align 中で位置が未入力ならボックス、align 中でなければ空白。SET HDG は、いずれかの IRU が ATT のときダッシュ。0–360 を受け付け、ATT の全 IRU の磁方位を更新し、2 秒後にダッシュへ戻る。
- POS REF 2/3：FMC POS（括弧内に更新源）、IRS(3) の位置と GS、RNP/ACTUAL、`<PURGE`、GPS NAV INHIBIT/ENABLE。POS REF 3/3：IRS L/C/R と GPS L/R の位置・GS（ATA34_2 p.396–400 (34-58)、FCOM p.1244 (11.31.10)）。地上で NAV の IRU の GS はドリフト率、IRS MONITOR（地上のみ）は IRU ごとの平均ドリフト率（ATA34_2 p.356–358 (34-21)）。
- PFD・ND：姿勢・方位・V/S は IRS から（FCOM p.966–967・p.997）。源の故障か計算値が無いとき ATT・HDG・VERT 旗（FCOM p.999）。ATA は NCD（消すだけ）と invalid（旗）を分ける（ATA34_2 p.310–328）。乗員表示なので FCOM に従い、アライン中も旗を出す。ND の track・GS・風は通常 FMC から、FMC 故障で選択 IRU から（ATA34_2 p.314）。
- ND MAP 左下の更新状態：IRS (3)/(L)/(C)/(R)、GPS / LOCGPS、DD / VD / LOC など。IRS (3) から変わると 10 秒間緑の枠。POS スイッチで IRU 位置と GPS 位置を FMC 位置に対して表示（FCOM p.1150 (10.40.42)、p.1225 (11.20.1)）。

### 3.6 無線航法

- CDU NAV RADIO ページ（FCOM p.1303–1307 (11.40.27–31)）
  - VOR L/R：周波数と状態。P = procedure、R = route（直前の VOR か 250 NM 以内の先の VOR）、A = 位置決めに最適な局、M = 手動。手動が優先し、DELETE で autotune へ戻る。入力は識別符号か周波数（XXX.X / XXX.XX）、または識別符号か周波数とコース。対の DME も同調する。
  - CRS は autotune 中は空白。VOR 進入では IAF/FAF の通過で FMC が procedure 同調し、inbound コースも入れる。RADIAL は局から機体への radial。
  - ADF L/R：手動だけ。末尾 A で ANT（方位を出さず音声優先）、B で BFO。
  - ILS：周波数/フロントコース、またはコースだけ（/YYY）。状態は PARK、「XXX.XX/YYY PARK」、A、M。PARK は電源投入時、T/D まで 200 NM 超、または目的地まで半分未満。周波数/コース PARK は、ILS・LOC・BC か ILS/LOC のある滑走路への進入を選び、T/D まで 200 NM 未満か半分を過ぎたとき。A は同じ進入選択で T/D まで 50 NM 未満、滑走路端まで 150 NM 未満、または FMC が descent のとき。E&M p.540 (34-55) も同じ規則だが、p.460 (34-31) は「200 NM か半分で autotune」で食い違う。FCOM に従う。
- ALTN NAV RADIO（両 FMC 故障。FCOM p.1422 (11.50.2)、p.1427–1428）：autotune 無し。左 CDU が VOR L・DME L・ADF L・ILS L、右 CDU が右側、中央 CDU が ILS C だけを同調。ILS は故障時に autotune 中だった値を写し、無ければ PARK。
- EFIS control panel の VOR/ADF スイッチ（左右）：VOR で VOR 指針・周波数か ID・DME（PLN 以外）、ADF で ADF 指針と周波数か ID、OFF で消去（FCOM p.1038–1040 (10.10.76–78)）。ND の APP は基準 ILS 受信機・コース・DME・LOC/GS 偏位、VOR は基準 VOR・コース・DME・TO/FROM・偏位を出す。VOR は緑、ADF は cyan（FCOM p.1228・p.1230）。ID 解読前は周波数。同調中の VHF 局は STA スイッチに関係なく緑で地図に出る。手動同調の VOR は選択コースと逆方向も出す（FCOM p.1145 (10.40.37)）。
- 無効表示（E&M）：ADF NCD は指針を消し周波数は残す、invalid は ADF 旗、ANT で指針を消す（ATA34_1 p.304–308 (34-57)）。VOR 方位 NCD は偏位・TO/FROM を消し、invalid は VOR 旗。autotune 中は VOR 偏位・コース指針・選択コース・TO/FROM を消す（p.358–368 (34-51)）。DME は 99.95 NM 未満 0.1 NM 刻み、以上 1 NM 刻み、NCD はダッシュ、invalid は PFD で空白・ND で旗。左 ND は左 DME、右 ND は右 DME（p.546–552 (34-55)）。
- PFD（FCOM p.986–989 (10.10.24–27)、ATA34_1 p.466–470 (34-31)）
  - approach reference：ILS の ID か周波数、ILS DME、コース。同調中の ILS 同士で周波数（コース）が違うと琥珀の横線。周波数・ID は、周波数が有効で、roll が 53° 未満で、選択 ILS が PARK でないときに出す（E&M p.466）。
  - MB：OM 青、MM 琥珀（E&M は yellow）、IM 白。局の符号に合わせて点滅。VOR L 故障時は出ない（FCOM p.987）。
  - LOC/GS：受信で指針、中心から 2 1/3 dot 以内で塗りつぶし（ND は 2 1/2 dot：FCOM p.1144）。scale は周波数同調後に出る。過大偏位警告は §4.7。expanded localizer は 1 目盛 1/2 dot。rising runway は RA 2,500 ft 未満で出て、200 ft 未満で近づく。

### 3.7 電波高度計と minimums

- RA 表示：−20〜2,500 ft のデジタル。2,500 ft 超は空白。刻みは 100 ft 未満 2 ft、500 ft 未満 10 ft、以上 20 ft（ATA34_2 p.95 (34-33)、FCOM p.981）。RA 故障で RA 旗、NCD で空白（ATA34_2 p.96）。
- minimums：EFIS CP の MINS（RADIO/BARO）、設定ノブ、MINS RST。RA が設定以下で、109 は大きな琥珀 DH が点滅、405/570 は「RADIO」と値が琥珀で点滅。リセットは接地、設定 + 75 ft への上昇、RST。RST は点滅のリセットだけ（FCOM p.981–982、p.1036 (10.10.74)）。E&M は「最初の 3 s 点滅、DH + 75 ft の上昇で arm」（ATA34_2 p.95）。EFIS CP 故障時は CDU の EFIS CONTROL で DH −20〜999 ft と DH RESET（ATA34_2 p.92、FCOM p.1060）。GPWS の minimums voice は機長側の設定を使う（FCOM p.1540）。

### 3.8 GND PROX パネル、PFD・ND の GPWS 表示、aural

| 操作子・灯 | 動作 | 根拠 |
|---|---|---|
| GND PROX G/S INHB（押しボタン） | 1,000 ft RA 未満で押すと GLIDE SLOPE を禁止（鳴る前なら禁止、鳴っていれば取消）。再押しでは戻らず、30 ft 未満への降下か 1,000 ft 超への上昇で mode 5 が再 arm | FCOM p.1537 (15.10.11)、ATA34_2 p.139・p.174 (34-46) |
| GND PROX 灯（琥珀） | GLIDE SLOPE、SINK RATE、TERRAIN、TOO LOW FLAPS/GEAR/TERRAIN、look-ahead caution・TCF の間。inhibit/override した警報では点かない | FCOM p.1538、p.1573 |
| FLAP OVRD（ガード付き alternate、OVRD 灯） | flaps 25 以上を模擬し TOO LOW FLAPS を禁止。押したまま IAS > 250 kt が 60 s 超で GND PROX SYS | FCOM p.1538、ATA34_2 p.139・p.205 |
| CONFIG GR OVRD（同） | gear down を模擬し TOO LOW GEAR と EICAS の CONFIG GEAR を禁止（MAWEA にも配線）。IAS > 290 kt が 60 s 超で GND PROX SYS | FCOM p.1538、ATA34_2 p.207 |
| TERR OVRD（405/570） | look-ahead 警報と terrain 表示（TCF も）を禁止。mode 1–7 は影響なし。>TERR OVRD | FCOM p.1538、ATA34_2 p.128・p.140 |

- 109 の GND PROX パネルは G/S INHIBIT スイッチと白の G/S INHIBIT 灯、GND PROX 灯、FLAP OVRD、CONFIG GR OVRD で、TERR OVRD は無い（FCOM p.1538–1539）。
- PFD の赤 PULL UP は mode 1・2 の warning と look-ahead warning、赤 WINDSHEAR は immediate windshear。表示中は他の GPWS 警報を禁止（FCOM p.1531 (15.10.5)、ATA34_2 p.142）。PULL UP・WINDSHEAR の間は master WARNING 灯（FCOM p.1532、p.1555）。
- ND の terrain（405/570）：TERR スイッチで MAP/MAP CTR/VOR/APP に表示し WXR を解除。2,000 ft 境界の緑の濃淡、点の緑・琥珀・赤・マゼンタ、警報中は塗りの琥珀/赤。TERRAIN/OBSTACLE、TERR、TERR OVRD、TERR FAIL、TERR POS、TERR TEST、TERR RANGE DISAGREE（FCOM p.1540–1543）。

| voice（405/570） | 条件 | 灯 |
|---|---|---|
| SINK RATE → PULL UP | mode 1 | GND PROX → PFD PULL UP + master WARNING |
| TERRAIN → PULL UP | mode 2（landing config では TERRAIN だけ） | 同上 |
| DON'T SINK | mode 3 | GND PROX |
| TOO LOW, GEAR / TOO LOW, FLAPS / TOO LOW, TERRAIN | mode 4（TERRAIN は高速時）、TCF | GND PROX |
| GLIDE SLOPE | mode 5（音量と反復は偏位で増加） | GND PROX |
| 2500, 1000, 500, 100, 50, 40, 30, 20, 10 | mode 6（405。109 は 100/50/30/10、570 は 500 が条件付きで 100〜10） | なし |
| APPROACHING MINIMUMS（設定 + 80 ft）、MINIMUMS | 405（570 は MINIMUMS だけ） | なし |
| BANK ANGLE | 35°・40°・45°。低高度では 10° から（405） | なし |
| CAUTION TERRAIN / CAUTION OBSTACLE | look-ahead caution（40–60 s 前） | GND PROX、ND 琥珀 |
| TERRAIN, TERRAIN, PULL UP / OBSTACLE…PULL UP | look-ahead warning（20–30 s 前） | PFD PULL UP、ND 赤、master WARNING |
| siren + WINDSHEAR ×3 | immediate windshear | PFD WINDSHEAR、master WARNING |

- 根拠：FCOM p.1573・p.1576–1578・p.1581。E&M は mode 3 を SINK RATE/TERRAIN、mode 4 を TERRAIN と書く（ATA34_2 p.161・p.168）。FCOM に従う。

### 3.9 トランスポンダ（109、FCOM p.1219–1220 (11.10.13–14)、p.1533–1534）

- モードセレクタ：TEST（試験）、STBY（無効）、ALT OFF（高度報告なし）、ALT ON（空中で高度報告）、TA（トランスポンダと TCAS の TA。RA になるはずの機体は TA として扱う）、TA/RA。
- ATC スイッチ 1 / 2 で L / R を選ぶ。選ばない側には standby discrete（ATA34_1 p.584）。表示はコード、ATC 1 / ATC 2、R（応答）。ATC FAIL 灯（琥珀）は選択中のトランスポンダの故障。IDENT は SPI を 18 秒送る（ATA34_1 p.620・p.633）。
- Mode S は STBY 以外なら常に動く。空中では ALT ON・TA・TA/RA で高度を報告する（FCOM p.1231 (11.20.7)）。
- E&M の ATC/TCAS パネルには ABOVE/N/BELOW スイッチ（ABV +9,900/−2,700 ft、N ±2,700 ft、BLW +2,700/−9,900 ft）がある（ATA34_2 p.26）が、FCOM の 109 パネルには無い。FCOM に従い ±2,700 ft の窓だけにする。
- 手順：離陸滑走路に入るとき TA/RA（FCOM p.128 (NP.21.34)）。停止時 STBY（FCOM p.152 (NP.21.58)）。
- 3D のモードノブは 5 位置（0–4）で TEST が無い（Cockpit_Pedestal1.obj:40246-40252）。コードからみて 0 STBY、1 ALT OFF、2 ALT ON、3 TA、4 TA/RA（推定）。

### 3.10 TCAS の表示と音声

- ND のシンボル（FCOM p.1534 (15.10.8)、p.1152 (10.40.44)、ATA34_2 p.42–44 (34-45)）：RA は赤の塗り四角、TA は琥珀の塗り丸、proximate（6 nm 以内かつ ±1,200 ft 以内）は白の塗り菱形、other は白の中抜き菱形。相対高度は 100 ft 単位の 2 桁で上なら +、下なら −。±500 fpm 以上で上下矢印。no-bearing は右上に最大 2 件。
- 表示できる ND モードは MAP、MAP CTR、VOR、APP（FCOM p.1560 (15.20.14)、p.1039 (10.10.77)）。160 nm 未満で直径 3 nm のリング（ATA34_2 p.42）。

| ND メッセージ | 色 | 条件（FCOM p.1032 (10.10.70)、p.1153–1154、p.1535、p.1562–1563） |
|---|---|---|
| TFC | cyan | traffic 表示が有効。TCAS FAIL / OFF / TEST の表示中は出さない |
| TRAFFIC | 琥珀 / 赤 | TA / RA 発生中。全モード・全レンジ、TFC の有無によらない |
| OFFSCALE | 琥珀 / 赤 | TA / RA が ND レンジ外 |
| TA ONLY | cyan | TA モード（RA を出せない）。全モード |
| TCAS TEST | cyan | 試験中 |
| TCAS FAIL | 琥珀 | 故障、または ND に出せない。TFC 選択時 |
| TCAS OFF | 琥珀 | モードが TA・TA/RA 以外。TFC 選択時 |

- TFC スイッチは traffic 表示の入切。TCAS FAIL 表示中に押すとその表示を消す（FCOM p.1042）。TA/RA 発生時、どちらの ND にも TFC が出ていなければ、該当モードの ND を自動で TFC にする（片側が既に TFC ならもう片側はしない）。該当モードでない ND は armed になり、そのモードにした時点で TFC。自動で入った TFC は TFC スイッチを押すまで残る（FCOM p.1534、p.1584 (15.20.38)）。
- PFD（109）：RA pitch region（赤枠）。1 つの RA に 1 つ、複数 RA で 2 つ（FCOM p.1537、p.1562）。570 は赤の VS 帯も出す。E&M は赤のピッチ記号と VS 帯（ATA34_2 p.46）。FCOM の 109 に従う。
- 音声（109、Ver 7.0。FCOM p.1553 (15.20.7)、p.1563–1568）：TA は TRAFFIC, TRAFFIC（1 回）。RA は CLIMB, CLIMB / DESCEND, DESCEND、CLIMB, CROSSING CLIMB / DESCEND, CROSSING DESCEND、INCREASE CLIMB / INCREASE DESCENT、CLIMB, CLIMB NOW / DESCEND, DESCEND NOW、MAINTAIN VERTICAL SPEED, MAINTAIN（CROSSING 付きも）、MONITOR VERTICAL SPEED、ADJUST VERTICAL SPEED, ADJUST。終了は CLEAR OF CONFLICT。Ver 6.04A は ADJUST の代わりに REDUCE CLIMB / REDUCE DESCENT（FCOM p.1554、p.1568–1569）。試験は TCAS TEST OK / TCAS TEST FAIL（ATA34_2 p.50）。目安の上昇降下率は 1,500 fpm、INCREASE で 2,500 fpm（ATA34_2 p.49–50）。

### 3.11 気象レーダー

- 109 のパネル（FCOM p.1221–1222 (11.10.15–16)）：GAIN（CAL = 較正値）、SYS L/R、MODE（TEST、WX、WX+T、MAP）、TILT ±15°、GND CLTR SPRS。WX+T の乱気流は 40 nm 以下。TEST は送信せずに試験し、WXR 選択中の ND に試験パターンを出す。
- 570 のパネル（3D の型。FCOM p.1223–1224 (11.10.17–18)）：左右別の TILT と MAP GAIN（MAP だけに効く）、LR/T・RR/T（R/T 選択）、左右別のモードスイッチ TFR（反対側の表示を選ぶ。両側同時で TEST）、WX と WX+T（ゲイン自動）、MAP、GCS。WX+T でレンジを 40 nm より大きくすると WX に変わる。TEST は地上で 12 秒の PWS 試験（PWS は 405/570 だけ）。
- EFIS の WXR スイッチは選択中の R/T を入れ、MAP/MAP CTR/VOR/APP に表示する。WXR FAIL 表示中に押すと消す（FCOM p.1040）。640 nm 選択時 R/T は 320 nm で動く（ATA34_1 p.238）。TCAS と WXR は同時表示できる（FCOM p.1583 (15.20.37)）。
- ND：エコーは緑・琥珀・赤・マゼンタ（乱気流）。注記はモード、ゲイン、チルト。故障は WXR FAIL と原因（RT、ANT、CONT、ATT、WEAK）、WXR RANGE DISAGREE、MAP/WXR RANGE DISAGREE、RSTR INOP（FCOM p.1031 (10.10.69)、p.1151・p.1155、ATA34_1 p.244–250）。

### 3.12 EICAS メッセージ

「現状」：○ = 条件どおり出る、△ = 出るが条件が違う、× = 警報モジュールの表に定義だけ、− = 表にも無い。

| メッセージ | レベル | 条件 | 根拠 | 現状 |
|---|---|---|---|---|
| >OVERSPEED | Warning（siren） | Vmo/Mmo 超過。下回るまで表示 | FCOM p.1605 (15.30.3)、p.1557 (15.20.11) | △ NAV-02 |
| >ALTITUDE ALERT | Caution（beeper） | MCP 選択高度から 300 ft を超えて逸脱 | FCOM p.1605、p.1559 | × |
| ALT DISAGREE | Caution（beeper） | 両席の未補正高度の差 > 200 ft。5 s 継続まで抑制 | FCOM p.1197 (10.50.1) | × |
| IAS DISAGREE | Caution（beeper） | 両席の速度差 ≥ 5 kt。5 s 継続まで抑制 | FCOM p.1198 (10.50.2) | × |
| >BARO DISAGREE | Advisory | 両席の気圧設定の不一致が 1 分超 | FCOM p.1198 | ○（B747.60.xt.fltInst02.lua:3141-3195） |
| >SOURCE SEL ADC / EIU / F/D / IRS / NAV | Advisory | 両席の表示が同じ ADC / EIU / FCC / IRU / FMC を参照 | FCOM p.1197 | × |
| >SNGL SOURCE RA | Advisory | 両席が同じ RA を参照 | FCOM p.1197 | × |
| >ATTITUDE | Caution（beeper） | 両席が選んだ IRS の姿勢差 ≥ 3° | FCOM p.1197 | × |
| >HEADING / >TRACK | Advisory | 表示 heading の差 ≥ 4° / 選択 track の差 ≥ 6° | FCOM p.1198 | × |
| >AOA RIGHT | Advisory | 右 AOA 故障（109・405） | FCOM p.1198 | △ NAV-07 |
| >EIU LEFT | Advisory | 左 EIU 故障。飛行中は抑制 | FCOM p.1199 (10.50.3) | × |
| HEAT P/S CAPT, F/O, L AUX, R AUX | Advisory | probe heater の電流なし（ATA 30 と共有） | FCOM p.635 (3.30.1) | CAPT/F/O ○、AUX × |
| VMO GEAR DOWN / VMO SPARE ENGINE | Memo | 電子機器室で dispatch 設定 | FCOM p.1557 | × |
| IRS CENTER, LEFT, RIGHT | Advisory | IRU 故障 | FCOM p.1429 (11.60.1) | ×（表は CENTRE） |
| >IRS AC / >IRS DC CENTER, LEFT, RIGHT | Advisory | IRU の AC 電源喪失 / backup DC 喪失 | FCOM p.1429 | × |
| IRS MOTION | Advisory | アライン中の過大な動き | FCOM p.1430 (11.60.2) | △ NAV-22 |
| IRS ALIGN MODE C, L, R | Memo | IRU が align モード。全 IRU が NAV で消える。電源投入の 12 秒後に出る | FCOM p.1430、ATA34_2 p.338 | △ NAV-16 |
| >GPS / >GPS LEFT, RIGHT | Advisory | GPS 2 台故障 / センサー故障 | FCOM p.1429 | × |
| ILS ANTENNA | Caution（beeper） | GS か LOC のアンテナが切り替わらない | FCOM p.1429 | × |
| >SNGL SOURCE ILS | Caution（beeper） | 両席が同じ LOC/GS 受信機を参照 | FCOM p.1430 | × |
| >ALT CALLOUTS | Advisory | 進入中の高度 voice（405/570 は minimums も）が出ない | FCOM p.1604 (15.30.2) | × |
| GND PROX SYS | Advisory | GPWS 警報が出ない可能性（GPWC 故障、または override + 速度条件） | FCOM p.1604、p.1538 | × |
| >TERR OVRD / TERR POS | Advisory | TERR OVRD が OVRD / GPS 故障で look-ahead 不能（405/570） | FCOM p.1604–1605 | × |
| WINDSHEAR SYS | Advisory | windshear 警報が出ない可能性 | FCOM p.1605 | ×（表は >WINDSHEAR SYS） |
| >TRANSPONDER L, R | Advisory | トランスポンダ故障 | FCOM p.1430 | × |
| >TCAS OFF | Advisory | モードが TA・TA/RA 以外。離陸は地上〜400 ft RA、進入は 400 ft RA 以下〜復行 400 ft で抑止 | FCOM p.1605、p.1593、p.1601 | △ NAV-76 |
| >TCAS RA CAPTAIN, F/O | Advisory | その側の PFD に RA ガイダンスを出せない | FCOM p.1605、p.1570 | ×（表は RA CAPT。設定はコメントアウト） |
| >TCAS SYSTEM | Advisory | TCAS 故障（両 ND に TCAS FAIL、音声なし） | FCOM p.1605、p.1570 | × |

- STATUS（整備向け。乗員操作には不要）：P/S XFR VLV、ALT ALERT SYS（ATA34_1 p.58・p.194）、ILS L/C/R・G/S ANTENNA・LOC ANTENNA（ATA34_1 p.478）、IRS AC/DC/IRS（ATA34_2 p.332）、RADIO ALT L/C/R、GND PROX SYS・WINDSHEAR REAC・TERR SYS（ATA34_2 p.98–99・p.221・p.238–239）、ATC L/R（ATA34_1 p.644）、TCAS SYSTEM（ATA34_2 p.66）。表にあるのは ALT ALERT SYS（advisory 扱い）だけ。DME 故障の status 名は資料に記載なし（ATA34_1 p.568）。E&M はトランスポンダ故障を >ATC L/R と書く（ATA34_1 p.644）が、FCOM の名前に従う。
- 関係する FMC（scratchpad）メッセージ：ENTER IRS POSITION、CYCLE IRS OFF-NAV、IRS POS/ORIGIN DISAGREE、SET CLOCK TO UTC TIME（GPS UTC と時計の差 12 秒超）（FCOM p.1431–1434）、ILS TUNE INHIBITED - MCP、NAV INVALID-TUNE AAA、RW/ILS FREQ ERROR・CRS ERROR（FCOM p.1432–1434）。

## 4. 内部ロジック

### 4.1 ADC

- 計算（ATA34_1 p.138–152 (34-12)）：Pt と Ps から CAS・Mach、Ps に AOA を使う SSEC。高度変化率は気圧高度の変化率。TAT は probe 値と Mach、SAT は TAT と Mach、TAS は Mach と SAT から。AOA は AOA 1 を使い、故障時 AOA 2。C の AOA は通常左 vane の出力 2、F/O が C を選ぶと右 vane の出力 2（p.102）。
- baro 補正高度は 4 系統：ADC L（と L として働く C）は 1・3・4 番が baro 1（Capt）、2 番が baro 2。ADC R は 2・3・4 番が baro 2、1 番が baro 1（p.146）。baro は左 EFIS CP → 左 CDU → 全 ADC（baro 1）、右 → 右 CDU（baro 2）。EFIS CP が無効なら CDU の値（p.92・p.144）。
- probe heat が切れると ADC は discrete で知らせるだけで、出力値は変えない（p.60・p.106・p.148）。故障は SSM の fail で出し、表示側が旗にする（ATA34_1 p.24 (20-11)、p.155）。
- Vmo/Mmo（ATA34_1 p.140–143、FCOM p.1557）：Vmo 365 kt、高高度側は Mmo 0.92。gear down dispatch は 270 kt / M0.73。図の折れ点は 27,490 ft と 30,841.5 ft（365 kt と M0.92 の交点は標準大気で約 28,670 ft と推定）。OVERSPEED は ADC が判定して 3 EIU（R ADC は MAWEA にも）へ出し、EICAS と level A warning（p.108）。フラップ・脚の placard 速度は OVERSPEED の条件に入らない（FCOM p.1557 の条件は Vmo/Mmo だけ）。
- source select relay（ATA34_1 p.98–114、図 p.99）
  - Capt の AIR DATA スイッチの discrete は左 ATC・左 IRU・左 FMC・3 EIU・MAWEA へ、F/O は右側の同じ系統へ（p.98）。
  - Capt が C：Capt relay が Capt 側の 4 バスを C ADC にする。F/O が C：F/O relay が C ADC を R の代替に組み替える（program pin、SDI、baro の割り当て、AOA と HEAT ON の入力、pitot/static valve を F/O pitot・AUX 2 static へ）（p.100・p.104・p.106・p.151）。
  - 片方の relay の電源はもう片方の非 C 接点を通るので、両席同時に C にはできない。先に選んだ側がラッチする（p.98・p.100）。valve は 2 コイルのラッチ式で、位置を EIU へ出し、スイッチと不一致なら P/S XFR VLV（p.58）。
  - 出力の配分（p.111・p.113 の表）：EIU は 3 ADC を直接受ける。Capt relay（L か C）は FCC L・C、YDM、SRM、FCU、CPC、MAWEA、FMC、IRU、EEC 1–4、ATC、GPWC へ。F/O relay（R か C）は FCC R など右側へ。つまり FCC L・C は Capt 側 ADC、FCC R は F/O 側 ADC を使う。

### 4.2 Altitude alert（crew alerting card、ATA34_1 p.183–196 (34-16)）

- 入力：左バス（L か C ADC）と右バス（R か C ADC）の baro 補正高度、Capt の AIR DATA discrete、MCP の選択高度と valid、FCC in command、G/S capture、脚 down & locked（PSEU）、landing flaps（FCU）、parking brake。
- バス選択：L か C の FCC が in command なら左、R なら右。in command が無いか複数なら、Capt スイッチが L/C で左、R で右（p.186・p.190）。
- 判定：300 ≤ |偏差| ≤ 900 ft で advise（接近の白枠）。|偏差| < 300 で capture し alert を arm。arm 後に 300 ≤ |偏差| ≤ 900 で alert。900 ft を超えて離れるか選択高度が変わるとリセット。300 ft 以内に戻ると alert 解除（p.183–184・p.190–191）。
- inhibit：G/S capture、脚 down & locked かつ landing flaps、選択高度の変更中（rate detector）。地上で parking brake set なら inhibit を無効にする（試験用）（p.184・p.191–192、FCOM p.1559）。
- 出力：advise/alert を 3 EIU と aural へ。aural は level B（0.8 s に 4 回のビープ）（p.194）。master caution は両席のスイッチで消える（p.180）。

### 4.3 disagree とソースメッセージ

- 閾値と遅延は §3.12（FCOM p.1197–1198）。ALT DISAGREE は未補正高度の比較なので、気圧設定の違いでは出ない（文言からの解釈）。
- relay の interlock で両席 C はできないので、>SOURCE SEL ADC が出るのは実際には Capt が R か F/O が L を選んだとき（推定）。

### 4.4 スタンバイ計器（ATA34_2 p.244–252、ATA34_1 p.78・p.80）

- standby attitude：電源投入で自動 erect（3°/分）。30 s 回してから cage ノブを数秒引くと 0° に戻る。ロータ 18,000 rpm、停止まで約 9 分。ジャイロ電源の異常で GYRO 旗。
- standby ASI・altimeter は空圧の機械式。altimeter は vibrator（28V DC）が無いと固着して誤指示。

### 4.5 IRS

- モード（ATA34_2 p.335–338 (34-21)、FCOM p.1227 (11.20.3)）
  - OFF→ALIGN か NAV でアライン開始（局所鉛直と真北、姿勢・速度・高度（ADC から）・位置（FMC から）の初期化）。NAV 位置なら完了で自動的に NAV へ、ALIGN 位置なら NAV を選ぶまで align のまま。
  - 所要約 10 分。緯度による差は資料に記載なし。高緯度（70°12′ 超 78°15′ 未満）は OFF→ALIGN で最低 17 分置いてから位置を入れて NAV（FCOM p.194 (SP.11.4)）。
  - 完了には位置入力が要る（駐機中のみ）。入力は左右 CDU から FMC 経由（L FMC が無効なら R）（ATA34_2 p.304・p.340）。全 IRU が NAV に入るとアライン完了で SET IRS POS は空白になる。
- 位置の検査（ATA34_2 p.342–348）
  - 初回の入力は IRU が記憶する最後の位置と比べ、緯度か経度が 1° 以上違えば ENTER IRS POSITION と MSG 灯。直すか同じ値を再入力すれば受け付ける。
  - 10 分の終わりに IRU が求めた緯度と入力緯度を比べる（許容差は資料に記載なし）。外れれば ENTER IRS POSITION。正しい緯度を 2 回入れても外れれば IRU 故障（IRS L/C/R）で NAV に入らない。OFF で 30 秒置いてやり直す。
  - 10 分たっても位置が未入力なら ENTER IRS POSITION。
- 動き：align 中に動くとアラインを止め、memo を消して IRS MOTION。ATA は動きが止まって 30 秒後まで表示し、アラインを自動で再開する（ATA34_2 p.350）。FCOM は止まってから約 10 分で完了とする（FCOM p.1227）。
- NAV から出すとアラインを失う。ただし NAV→ALIGN は再アライン（FCOM p.1227）。前回のフルアラインから次の到着まで 18 時間を超えるならフルアライン（FCOM p.194）。
- fast realignment（FCOM p.1227・p.194、ATA34_2 p.352）：駐機中に ALIGN →（推奨）位置入力 → NAV で約 30 秒。track・GS・姿勢の誤差を除き、位置を更新する。ALIGN に置いたままなら速度を 0 にして誤差を直し続ける。位置の比較は緯度 1/2°・経度 1° 以内で、再入力でも外れれば CYCLE IRS OFF-NAV。
- ATT（ATA34_2 p.336・p.354、FCOM p.1216・p.1227–1228・p.1286）：NAV 故障か飛行中の電源喪失のときに使う。約 30 秒（ATA は 20–30 秒）水平を取り直し、その間 IRS ALIGN MODE。飛行中は一定速度・水平飛行が要る。出力は姿勢・角速度・方位・加速度・V/S で、位置と GS は出さない。方位は SET HDG で初期化（ドリフト量は資料に記載なし）。ATT はセレクターに関係なく OFF までラッチし、飛行中に失った NAV はその飛行では戻らない。
- 方位：IRU は真方位を求め、位置の変化表から磁方位も出す（ATA34_2 p.336）。高緯度では自動で真方位（FCOM p.1242）。
- 電源（ATA34_2 p.272–275・p.286–287・p.362–363、FCOM p.1217・p.1228・p.1429）
  - AC を失うと自動で DC（APU hot battery bus）へ移り >IRS AC。DC 側を失うと >IRS DC。両方失った IRU はアラインを失い、飛行中なら以後 ATT だけ。
  - C IRU：AC を失い、さらに DC bus 3 も失うと R7768 が消勢して R7475 の 5 分タイマーが動き（OFF 以外のモード）、5 分後に DC を切る（電池負荷のため）。
  - ON BAT 灯と地上員呼び出しホーン：地上（R733）で、いずれかの IRU の DC 動作が 10 秒続き（R7681）、かつ ground service bus が無電源（R7680 消勢）。FCOM は「バックアップ電源で動作中」としか書かない（p.1217）。点灯条件は ATA に従い、飛行中は灯が点かず >IRS AC だけと読む（推定）。
- ソース選択の副作用（ATA34_2 p.278・p.296–300）：機長の IRS select は左 PFD/ND（EIU への discrete）、左ブレーキチャンネル、WXR、失速警報の IRU を、F/O 側は右側と C IRU の ADC 入力ポートを切り替える。ADC 入力は L IRU = 機長選択 ADC、R IRU = F/O 選択 ADC、C IRU = F/O の IRS select が L か C なら F/O の ADC、R なら機長の ADC。
- critical fault は discrete で EIU へ送り IRS L/C/R を出す。前面のフォールトボールは電源の入れ直しで消える（ATA34_2 p.288・p.292・p.360）。

### 4.6 GPS（ATA34_2 p.378–418 (34-58)、FCOM p.1225・p.1286）

- 左右独立、同調は自動。モードは self-test → 初期化（約 30 秒）→ 捕捉（4 衛星以上）→ 航法 → 高度補助（3 衛星）→ 補助（30 秒未満の受信不良）→ 故障（p.411–412）。
- 初回測位は IRU の位置があれば電源投入から 75 秒以内、無ければ最大 10 分（p.378・p.411）。L GPS は L IRU（無効なら C）、R GPS は R IRU（無効なら C）を使う（p.386）。
- 出力は位置、時刻、HFOM、HIL など。RAIM は 5 衛星で完全性監視、6 衛星で故障衛星の除外。FMC は HIL を見て GPS を使うか決める（p.386・p.416）。
- POS INIT の GPS POS は L GPS が有効なら L、無ければ R、どちらも無効なら空白。UTC は L GPS → R GPS → 機長の時計（MAN）→ F/O の時計（p.394、FCOM p.1286）。乗員は POS REF 2/3 で GPS 更新を止められる（FCOM p.1225・p.1240）。

### 4.7 無線航法受信機と同調

- 同調の経路：CDU の入力は両 FMC へ。FMC master switch で決まる master FMC が全受信機の port B へ同調語を送る（ATA34_1 p.284 (34-57)、p.332 (34-51)、p.440 (34-31)、p.526・p.557 (34-55)）。選択 FMC が故障すると受信機は最後の有効周波数を保ち、master switch を回すと autotune が続く（p.350・p.440・p.460）。空中で master FMC 故障、地上で両 FMC 故障のとき、CDU が source select discrete を出し、受信機は port A で自側 CDU（ILS C は中央 CDU）から直接同調される（p.302・p.332・p.354・p.464・p.542）。
- VOR/DME の autotune：通常は選択 FMC が VOR 2 台を autotune（A）。autotune 中はコースを選べない（p.350）。手動入力で autotune を取り消し M、手動のときだけコースを入れられる（p.352）。FMC は位置更新用に VOR と同居 DME を同調し、REF NAV DATA で局を禁止できる。2 局とも手動にすると他の局を位置更新に使えない（FCOM p.1230 (11.20.6)）。
- DME：5 チャンネル。ch 1–4 を位置更新に使い、ch 3–4 は手動でも使える。手動 DME は FMC の DME 同調を妨げない。ch 5 は選択 ILS 用（FCOM p.1228）。E&M は 252 チャンネルを走査して近い 15 局を FMC へ渡す（ATA34_1 p.539）。DME の音声 ID は APP mode なら ILS と、ほかは VOR と対（1350 Hz、VOR/ILS ID 3〜4 回に 1 回）（p.528・p.544）。表示用の DME は常に自側 VOR/ILS と対（p.524）。
- ILS の autotune と禁止（FCOM p.1229 (11.20.5)、p.1305 (11.40.29)、ATA34_1 p.440・p.450・p.460・p.494）
  - autotune は飛行計画に進入があるときだけ。出発・折り返しは手動だけ。時期は §3.6。
  - 離陸後 10 分は ILS autotune を禁止。活性経路で新しい進入を選んで実行すれば 10 分以内でも同調し、目的地滑走路の変更で禁止は解除。2 回目以降の離陸には適用しない。手動同調中も autotune しない。
  - 同調禁止（autotune も手動も）：AP engage で LOC か GS capture、FD だけで capture かつ RA 500 ft 未満、地上で LOC alive・機首が LOC フロントコースの 45° 以内・GS 40 kt 超。解除は TOGA、または AP を外して両 FD OFF。実体は FCC から ILS 受信機への tune/test inhibit discrete。禁止中の操作で ILS TUNE INHIBITED - MCP。
  - ILS 受信機は偏位を 2 つのプロセッサーで別々に計算し、合わなければ invalid（p.494）。
- アンテナ切替（ATA34_1 p.436・p.438・p.482–492）：LOC は空中で FCC が APP/LOC でないとき尾翼の VOR アンテナ、APP/LOC で機首の LOC アンテナ。GS は前脚が down & locked でないとき capture アンテナ、down & locked で track アンテナ。切り替わらなければ LOC/G/S ANTENNA（status）、2 個以上で ILS ANTENNA。電源は図と本文で食い違う（図：L = main battery bus、C = DC bus 1、R = DC bus 2。本文：LOC スイッチ 3 個とも main battery bus）。
- PFD の過大偏位警告（scale 琥珀、指針 4 Hz 点滅。ATA34_1 p.468、FCOM p.987）：GS は APP 作動中・RA 100–500 ft で約 5/8 dot 超。LOC は APP 作動中・RA 0–500 ft で約 1/4 dot 超が 1 s 以上。LOC capture fail は LNAV で LOC arm のまま RA 0–950 ft、1,050 ft に戻るか capture で解除。
- ND の ILS 源は表示器が、アンテナ状態・偏位の状態・EIU source selector から決める（ATA34_1 p.474）。
- ADF：ANT では方位が NCD で指針が消える。BFO は 1020 Hz を混ぜる（p.312 (34-57)）。MB：400 Hz = OM、1300 Hz = MM、3000 Hz = IM（p.413 (34-32)）。
- 自己試験の手順（VOR 16 s、ILS 16 s、ADF、DME。ATA34_1 p.318・p.380–382・p.502–508・p.564）は実装しなくてよい。

### 4.8 電波高度計（ATA34_2 p.88–106）

- PFD の RA ソース：EIU 選択で優先順位が変わり、表示中の RA が故障すると次へ。機長 L/AUTO = L→C→R、C = C→L→R、R = R→L→C。F/O R/AUTO = R→C→L、C = C→R→L、L = L→R→C（p.88–89）。
- GPWC の RA：L が C か R と 500 ft 以内なら L、だめなら C が R と 500 ft 以内なら C、両方だめなら L（p.122 (34-46)）。GPWC への入力を p.70 は「L と R だけ」、p.122 は「3 台」と書く。詳しい p.122 に従う（推定）。
- DH alert（E&M）：DH + 75 ft の上昇通過で arm、DH の降下通過で発報、RST・DH + 75 ft の上昇・接地でリセット（p.95）。自己試験中は 40 ft、autoland 中は FCC が試験を禁止（p.106）。

### 4.9 GPWS・windshear（ATA34_2 p.122–206 (34-46)、FCOM p.1570–1585）

- 空地判定：地上→空中は air/gnd relay が air かつ RA ≥ 5 ft（relay が誤って ground のときは CAS ≥ 90 kt かつ RA ≥ 5 ft）。空中→地上は CAS ≤ 60 kt かつ RA ≤ 1 ft。地上では annunciation を禁止（p.127・p.205–206）。
- 入力：垂直速度は L IRU、無ければ ADC。CAS・baro は L ADC。G/S・LOC・滑走路方位は L ILS。磁方位は L FMC（故障で L IRU）。flaps は FCU の「25 以上」、gear は gear lever。AOA と stick shaker AOA は L stall warning card（故障で R）（p.122–123・p.147・p.157・p.189）。入力が損なわれるとそのモードだけ禁止（p.213、FCOM p.1581）。envelope modulation（約 100 地点で閾値を緩める）は省略可（p.200–202）。
- Mode 1（過大降下率）：上限 2,450 ft RA（降下率 ≥ 5,007 fpm）、下限 30 ft（998 fpm 未満では出ない）。G/S より上では境界を最大 300 fpm 緩める（2 dot 上で 300 fpm）。SINK RATE（反復）、続けば PULL UP。warning 曲線の数値は資料に記載なし（p.144）。
- Mode 2（過大接近率、closure = RA の変化率。p.151–157）
  - 2A（flaps ≤ 20 かつ G/S 偏位 > 2 dot）：CAS ≥ 310 kt・closure ≥ 9,800 fpm で 2,450 ft、CAS ≤ 220 kt・≥ 5,733 fpm で 1,650 ft、下限 30 ft。TERRAIN 2 回の後、続けば PULL UP。warning が 3 s 超続いた後に降下が止まり gear up なら、TERRAIN を止めて GND PROX 灯だけを 300 ft 上昇か 45 s か gear down まで残す。
  - 2B（flaps 25/30、または G/S 偏位 ≤ 2 dot）：closure ≥ 3,000 fpm で 789 ft、2,253 fpm で 200 ft。下限は flaps down で降下率 400 fpm 以下 200 ft〜1,000 fpm 以上 600 ft、flaps up で 30 ft。gear・flaps down なら TERRAIN の反復だけ。
- Mode 3（離陸・復行後の高度損失、landing config でない）：閾値は高度損失が RA の約 10–20%。上限は 190 kt 未満で約 700 ft、250 kt 超で約 1,350 ft。3B が 4A 閾値に達すると mode 4 へ（p.161–166）。
- Mode 4（landing config でない地表接近）：4A（gear up）500 ft（190 kt まで）、4B（gear down・flaps up）245 ft（159 kt まで）。速いと 250 kt で 1,000 ft まで増える。過大 closure 検出後 60 s は上限 800 ft。下限 30 ft。flaps down なら 4A は全速度 500 ft。4B 境界を gear・flaps down で通過すると mode 3 に戻る（p.166・p.168–172）。aural は TOO LOW GEAR（低速・gear up）/ TOO LOW FLAPS（低速・flaps up）/ TOO LOW TERRAIN（高速）（FCOM p.1577）。
- Mode 5（G/S 下方偏位）：1,000 ft RA 未満、gear down、500 ft より上で LOC 捕捉（2 dot 以内）で arm。1,000〜30 ft。1.3 dot 超で半音量、300 ft 未満かつ 2 dot 超で通常音量。back course（選択滑走路方位と track の差 > 90°）では禁止（p.174–178）。
- Mode 6：各 callout は 1 回だけで、1,000 ft 超への上昇でリセット。音量は他モードの 1/4。bank angle は L IRU の roll。E&M は 150 ft 以上で 40°、30 ft で 10°（間は線形）、20% 増すごとに反復（p.180–184）。FCOM 405 は 35°・40°・45°（FCOM p.1577）。
- Mode 7（reactive windshear）：1,500 ft RA 未満の離陸（rotation から）と最終進入。垂直・水平成分を合成し、flap 位置で決まる閾値と比べる（数値は資料に記載なし）。siren + WINDSHEAR 反復、PFD 赤 WINDSHEAR、master WARNING。windshear が続き、かつ AOA が stick shaker AOA の 4° 以内の間続き、最低 5 s。発報中は他の GPWS モードを禁止（p.186–190、FCOM p.1581）。
- look-ahead：GPS（無効時 IRS）位置・track・GS・高度で衝突までの時間を推定。caution 40–60 s、warning 20–30 s（E&M は約 60 s / 30 s。FCOM に従う）。FMC の経路は見ない。警報時、TERR 未選択の ND（MAP/MAP CTR/VOR/APP）に自動表示（FCOM p.1571–1573・p.1585、ATA34_2 p.193–194）。
- TCF：滑走路から 4 NM で 400 ft AGL、12 NM まで 400 ft、15 NM 以遠 700 ft の床。下回ると TOO LOW TERRAIN（高度 20% 減るごとに反復）、床の上に戻るまで GND PROX 灯。地上、離陸後 20 s 未満、30 ft RA 未満で禁止。landing config でも出る（p.197–199）。
- 優先と相互禁止（FCOM p.1582–1583、ATA34_2 p.124・p.130）：immediate windshear は TCAS の全警報と他の GPWS 警報、新しい TCAS・terrain の自動表示を禁止する。GPWS warning 中は TCAS が RA を止めて TA ONLY（RA 中なら TA に落とす）、warning が消えると TA/RA に戻る。warning の voice は新しい caution の voice を禁止する。モード間の voice 優先の全表は資料に記載なし（明記は mode 7 が最優先、3B > 3A だけ）。

### 4.10 トランスポンダ（ATA34_1 p.574–598・p.632–633 (34-53)）

- 選ばれた側だけが動き、STBY では両方止まる。Mode A（コード）、Mode C（高度）、Mode S（24 bit アドレス、毎秒 1 回の squitter）。地上では Mode A/C を返さない。故障は ATC FAIL 灯と 3 EIU へ。
- 高度は標準気圧高度。各トランスポンダは「L か C ADC」と「R か C ADC」の 2 バスを受け、ADC source select で切り替わる（p.586・p.632）。TCAS とは ARINC 429 で、ATC → TCAS は最大対気速度・気圧高度・アドレス・協調データ、TCAS → ATC はモード状態と協調データ（p.588、ATA34_2 p.21）。ATC・TCAS・DME は suppression 線で送信を止め合う（p.592・p.636）。

### 4.11 TCAS（ATA34_2 p.17–56 (34-45)、FCOM p.1560–1601）

- モード：STBY は送信・監視・追跡を止める。TA は RA を TA として出す。TA/RA は両方（ATA34_2 p.26）。30 nm 以内の 45 機を追跡し、近い 30 機を表示（p.24）。RA は相手が高度を報告しているときだけ（p.43）。RA は CPA の約 20–30 秒前、TA は約 25–45 秒前（FCOM p.1560–1561）。
- 入力：L/R RA（感度と抑止。1 台で動く）、F/O 選択 IRU の磁方位（ND の平滑化だけ）、GPWC からの windshear・GPWS warning・GPWS alert の discrete、脚レバー、air/ground、EIU からの RA 表示可否、高度上限 48,000 ft（CLIMB 系を出さない）（p.17–18・p.55–56）。
- パラメータ（ATA34_2 p.39 の表）

| 自機高度 | RA ≤ 500 ft | RA 500–2,500 ft | 気圧 ≤ 10,000 ft | 10,000–20,000 | 20,000–30,000 | > 30,000 |
|---|---|---|---|---|---|---|
| 感度レベル | 2 | 4 | 5 | 6 | 7 | 7 |
| RA tau（秒） | なし | 20 | 25 | 30 | 35 | 35 |
| TA tau（秒） | 20 | 35 | 40 | 45 | 45 | 45 |
| RA 相対高度（ft） | なし | 750 | 750 | 750 | 850 | 930 |
| DMOD（nm） | なし | 0.1 | 0.3 | 1.0 | 1.0 | 1.0 |
| RA 最小垂直間隔（ft） | なし | 400 | 400 | 500 | 640 | 740 |

- TA の相対高度は全域 1,200 ft。
- 高度による抑止（109、Ver 7.0）：離陸時は地上から TA 音声を約 500 ft RA まで、全 RA を約 1,000 ft まで（自動で TA ONLY、ND に TA ONLY）、DESCEND RA を約 1,100 ft まで抑止（FCOM p.1593 (15.20.47)）。着陸時は INCREASE DESCENT RA が約 1,500 ft 以下、DESCEND RA が約 1,100 ft 以下、全 RA が約 1,000 ft 以下（TA ONLY）、TA 音声が約 500 ft 以下で抑止。同じ高度での復行で解除（FCOM p.1600–1601）。Ver 6.04A は TA 音声も約 1,000 ft（FCOM p.1596）。E&M の「RA は 500 ft 未満、音声は 400 ft 未満」（ATA34_2 p.43）とは違うが FCOM に従う。
- GPWS・windshear との関係は §4.9 の末尾。両 PFD が RA を出せないとき、TA/RA なら ND に TCAS FAIL（ATA34_2 p.18）。

### 4.12 気象レーダー（ATA34_1 p.212–270 (34-43)）

- EFIS パネルの WXR スイッチはモーメンタリで、EFIS パネル側でラッチする。どちらからでも選択中の R/T が入り、表示の許可は自側の ND だけ。EFIS パネル故障で OFF、復帰で前の状態（p.253–254）。
- 姿勢は同じ側の IRU、予備は C IRU（IRS source select で切替）（p.242・p.263）。FCOM は SYS L = L と C、R = R と C の IRU（FCOM p.1222）。
- アンテナ走査 ±90°、安定化 ±40°（チルト ±15° を含む）（p.231）。ゲインは TEST・WX・WX+T で自動、WX(VAR) と MAP は手動（p.221・p.260）。乱気流は E&M が 50 nm 以下、FCOM が 40 nm 以下。FCOM に従う。
- 故障の優先：WEAK は ATT より優先し、WEAK・ATT の間は表示を続ける。FAIL ではデータを消す。EFIS パネルと R/T のレンジが違えば WXR RANGE DISAGREE、FMC も違えば MAP/WXR RANGE DISAGREE。IDU が 110°C でラスターを 30 秒後に消し RSTR INOP（p.246・p.248・p.250）。

## 5. 他系統とのつながり

- 電源（ATA 24）：§2.1 のとおり、ADC・EIU・VOR L・ILS L・MKR・GPS L・ATC L は standby / transfer bus、IRU の backup は APU hot battery bus、C IRU の 5 分は DC bus 3、ON BAT は ground service bus、standby attitude は main battery bus。いまの電源モジュールには transfer bus・standby bus・ground service bus の実体が無く、表示電源の flag だけ（B747.03.xt.electrical.lua:545-548）。受信機は X-Plane の avionics 電源だけで動く（xtlua/scripts/Avionics/Avionics.lua:29-38）。系統ごとの電源依存は ATA-24 の bus モデルが先に要る。
- AFDS（ATA 22）：ILS の偏位は自側 FCC へ。FCC は tune/test inhibit と VOR/LOC アンテナスイッチを出す（ATA34_1 p.436・p.446・p.450）。FCC L・C は Capt 側 ADC、R は F/O 側 ADC（§4.1）。altitude alert は FCC in command と G/S capture を使う。RA は autoland の進入ロジックへ。シムの AFDS は `nav_obs_deg_mag_pilot[0]` を LOC コースとし（B747.70.xt.autopilot.lua:2419・2519）、`laminar/B747/autopilot/ils_dots` で APP/LOC の arm を許す（同 2397・2430）。yaw damper の INOP 灯は最初の IRU がアラインするまで点く（FCOM p.107 (NP.21.13)）。
- FMC（ATA 34-61）：FMC master の選択、位置更新（GPS、DME/DME、VOR/DME、LOC）、局の ID 照合、POS REF ページ。IRS は FMC 位置の基準で、最低 1 台要る（FCOM p.1240 (11.31.6)）。同調状態は文字列 dataref `laminar/B747/radio/tuningmodes`（初期値 "AAAMM"）と `laminar/B747/radio/ilsData`（JSON）を FMS と autopilot が共有している（init/scripts/B747.68.fms/B747.68.fms.lua:21、B747.68.xt.fms.lua:193、B744.fms.pages.lua:389、B747.70.xt.autopilot.lua:352・1554・1741）。
- 警報（ATA 31）：EICAS メッセージは `laminar/B747/CAS/*_status` の index（§3.12、B747.87.xt.warning.lua）。GPWS・windshear・TCAS の voice の優先は警報系と GPWS の両方にまたがる。master WARNING はいま EICAS warning からだけ点く（B747.87.xt.warning.lua:818-833）。
- 脚・空地（ATA 32）：GS アンテナ切替、altitude alert の inhibit、GPWS の gear 条件、TCAS の脚レバー、トランスポンダの air/ground、IRS ON BAT の空地。
- 操縦系統（ATA 27）：FCU の flap 信号（GPWS、altitude alert）、stall warning の AOA（GPWS mode 7）、CONFIG GEAR と CONFIG GR OVRD（B747.45.xt.fltCtrls.lua:1030-1047）。
- 防氷（ATA 30）：probe heater の電流監視 → HEAT メッセージと ADC の HEAT ON discrete（B747.50.xt.antiice.lua:505-534）。
- ブレーキ：Capt 側で選んだ IRU が autobrake の基準（FCOM p.1044）。
- air data の現在の利用者：EEC（B747.42.xt.EEC.lua:53・194・213-215）、flap load relief（B747.45.xt.fltCtrls.lua:131・829-838）、油圧モデル（B747.19.xt.hydraulicsmodel.lua:76・167）、警報（B747.87.xt.warning.lua:570）、FDR。どれも X-Plane の pilot 系を直接読む。RA は `laminar/B747/efis/radio_altitude` を fltMgmt（B747.30.xt.fltMgmt.lua:422）と EEC（B747.42.xt.EEC.lua:319）が使い、AFDS（B747.70.xt.autopilot.lua:244-245）と CONFIG GEAR（B747.45.xt.fltCtrls.lua:1039）は X-Plane の RA を直接読む。

## 6. 実装上の注意

- X-Plane が持つもので土台にできるもの
  - pitot-static と ADC：pilot / copilot / standby の 3 系統と故障（`rel_pitot`・`rel_pitot2`・`rel_pitot_stby`、`rel_static*`、`rel_adc_comp`・`rel_adc_comp_2`、`rel_AOA`（pilot）・`rel_cop_AOA`（copilot））、standby 用の `airspeed_kts_stby`・`altitude_ft_stby`・`barometer_setting_in_hg_stby` と `barometer_stby_up/down`。案：ADC L ← pilot 系、ADC R ← copilot 系、ADC C は Lua で合成、standby ← stby 系（推定の設計案）。
  - IRS：AHARS 1/2（パネルが直接読む）、故障 `rel_g_arthorz`・`rel_lrn1/2`・`rel_gps`/`rel_gps2`。ATT の方位には `sim/cockpit/gyros/gyr_free_slaved` と `dg_drift_ahars_deg`（書込可）が使えそう（推定、シムで確認）。
  - 無線：NAV1–NAV6（12 要素配列）、ADF1/2、受信機ごとの DME（ch 5 相当の ILS DME も同時に出せる）。`nav_bearing_deg_mag` は「局への方位」なので radial はこれ + 180°。ADF の ANT/BFO は `adf1_power` の 1 = antenna、3 = tone で表せる（推定）。周波数は整数 kHz なので 0.5 kHz は表せない。
  - TCAS：X-Plane 12 の TCAS II（`transponder_mode` 6 = TA only、7 = TA/RA、`sim/cockpit2/tcas/indicators/tcas_message`、`tcas_active_advisory`、`tcas_vs_bands`、`targets/threat`）。判定は X-Plane に任せ、747 固有の層（GPWS・windshear 連動、高度抑止、EICAS、ND/PFD、音声）をプラグインで足すのが速い。抑止高度が FCOM と合うかは要確認。
  - WXR：X-Plane のレーダー（左右別の `EFIS_weather_mode`・`_gain`（0.95–1.05 が較正値）・`_tilt`・`_gcs`・`_stab`・`_pws`）。描画はこれを使い続ける。
  - windshear：`sim/cockpit2/annunciators/windshear_warning_systems` を mode 7 の検出器にし、高度・フェーズ・最低 5 s・禁止の論理だけ自前にする案（推定）。
- 表示の制約（純正 acf は変えない。カスタム acf の変更は承認が要る）
  - PFD 速度は Lua の `laminar/B747/gauges/indicators/airspeed_kts_pilot/copilot` なので Lua で切り替えられる。PFD 高度は `sim/cockpit2/gauges/indicators/altitude_ft_pilot/copilot`、Mach は真値の `sim/flightmodel/misc/machno` を直接読み（747-400.acf:85995 ほか）、SPD・ALT・MACH 旗の画像も無い。高度・Mach の source 切替と ADC 旗にはパネル変更が要る。`altitude_ft_*` を Lua で書いて X-Plane に上書きされないかは未確認。
  - PFD・ND の姿勢・方位は `{pitch,roll,heading}_AHARS_*_{pilot,copilot}` を直接読む。IRU ごとの値の違いは出せず、L/C/R の違いは有効・無効（`laminar/B747/pfd/{capt,fo}/irs`）で表す。
  - X-Plane の受信機割り当て（NAV1/2 = ILS L/R、NAV3/4 = VOR L/R）はパネル定義が前提にしている（`nav_frequency_hz[2]/[3]`、`nav3/4_nav_id`、`nav_dme_distance_nm[2]/[3]`、`nav_relative_bearing_deg[2]/[3]` など）。変えない。中央 ILS が要るなら NAV5（index 4 と推定）を使う手がある（AFDS と相談）。
  - パネルは文字列 dataref を読めない。ND の autotune 時の消去などには数値 dataref が要る。
  - standby 計器と RMI は obj が dataref を読む（Cockpit_Panel.obj:32047-32456）。独立させるには obj の変更（3D は対象外なので承認）が要る。Lua だけなら「Capt と同じ値」のまま。
  - PFD の PULL UP は `sim/cockpit/warnings/annunciators/GPWS`（書込可。ただし DataRefs.txt の説明は「GPWS failed」）、WINDSHEAR は `sim/cockpit2/annunciators/windshear_warning`（読取専用）を表示条件にしている（747-400.acf:87129-87154）。自前の GPWS の出力を出すには前者に書くか、パネルを変える。
  - TCAS の ND メッセージ・シンボル 4 種・データタグ、PFD の RA 領域、GPWS の terrain 表示、LOC/GS の琥珀 scale は、いまのパネルに計器が無い。
- 音声：GPWS の callout と警報は `fmod/747-400.snd` の条件式で鳴る。X-Plane 組込みの音声は `sounds/alert/*.wav`（stall.wav 以外は無音。tcas.wav・te_climb.wav・te_descend.wav も無音）で消している。二重発声を防ぐので無音 wav は残す。TCAS の音声素材は warnings.bank にあるが .snd にイベントが無い。GPWS・TCAS を自前にするなら、出力 dataref（例：`laminar/B747/gpws/*`、名前は案）を作り .snd の条件を付け替える。.snd の変更は音声資産の扱いなので利用者の判断が要る。`747-400_custom.acf` に対応する .snd は無い。
- 時間：アラインなどは `run_after_time` の 1 回タイマーでなく、機器ごとの状態と `simDRTime` で進める（ポーズ、リプレイ、時間加速、電源断の扱いが明確になる）。機体設定 `irs_align_time`（既定 600 秒）は残してよい。
- 省略してよいもの：ARINC の語と SSM、program pin、SSEC、BIT・自己試験、drain、アンテナ切替の実体、ports/SSD の配線、Mode S のデータリンク、suppression 線、GPWS の envelope modulation、GPS の衛星モードと RAIM、DME の 252 チャンネル走査（FMC 側で航法 DB から計算すればよい）。
- 省略してはいけないもの：3 ADC と電源、relay の interlock と C の代替先、Vmo/Mmo の OVERSPEED、altitude alert の閾値と inhibit、disagree の閾値と 5 s 遅延、FCC ごとの ADC 配分、IRS の OFF/ALIGN/NAV/ATT の遷移と ATT のラッチ、位置入力の検査、fast realignment、動きの検知と自動再開、AC→DC 切替と C IRU の 5 分、ILS の同調禁止と PARK/autotune の時期、手動優先と DELETE、ident 音声の受信機対応（乗員手順で ident を確認する。FCOM p.1231 (11.20.7)）、GPWS の alert→warning の二段と mode 3/4 の切替と override 条件、G/S inhibit のラッチ、windshear の最優先と TCAS への inhibit、master WARNING、空地判定、トランスポンダのモードごとの高度報告、TCAS のモードと抑止、TFC・TA ONLY・TRAFFIC の表示。

## 7. 現状実装との比較（GAP 候補）

コードの場所：`B747.60.xt.fltInst02.lua`・`B747.30.xt.fltMgmt.lua`・`B747.70.xt.autopilot.lua`・`B747.90.xt.lighting.lua` は `plugins/xtlua_keysystems/scripts/<モジュール>/`、`B747.68.xt.fms.lua`・`B744.fms.pages.lua`・`irs/*.lua`・`activepages/*`・`refonly/*` は `plugins/xtlua_keysystems/scripts/B747.68.xt.fms/`、`B747.15.xt.com.lua`・`B747.87.xt.warning.lua`・`B747.01.xt.manipulators.lua`・`B747.45.xt.fltCtrls.lua`・`B747.50.xt.antiice.lua` は `plugins/xtlua/scripts/<モジュール>/`、`B747.61.xt.nd.lua` は `plugins/xtlua_nd/scripts/B747.61.xt.nd/`、obj は `objects/747_cockpit/`。

| ID | 種別 | 重要度 | 規模 | 内容 | 根拠 | 該当コード |
|---|---|---|---|---|---|---|
| NAV-01 | 欠落 | 高 | L | ADC が 3 台として存在しない。AIR DATA 選択器は飾り（読む側なし）で、表示と全系統が X-Plane の pilot / copilot 系を固定で使う。C ADC、relay の interlock、電源依存、ADC 故障の扱いが無い。3D ノブとコマンドは 0–1 の 2 位置で、109 の L/C/R と合わない | FCOM p.1044・p.1079、ATA34_1 p.98–114 (34-12) | B747.60.xt.fltInst02.lua:568-577・632-641・3223-3234、Cockpit_Panel.obj:31894・31937 |
| NAV-02 | バグ | 高 | S | OVERSPEED の条件が誤り。(1) Vmo の代わりにフラップ・脚の placard を含む Vmax を使い、placard 超過でも siren が鳴る。(2) 28,620 ft 以下で Mmo = 0.88 としているので、約 26,500–28,620 ft で Vmo 未満でも鳴る（例：27,000 ft・360 kt ≈ M0.88、計算による推定）。資料は Vmo 365 kt / Mmo 0.92 の 1 本 | ATA34_1 p.140–143、FCOM p.1557・p.1605 | B747.60.xt.fltInst02.lua:2946-2983・3156-3164 |
| NAV-03 | 欠落 | 高 | M | ALTITUDE ALERT が無い（表だけ）。判定、beeper、PFD の白枠・琥珀枠が無く、パネルにも枠の要素が無い。EICAS と beeper は Lua で作れ、枠はパネル変更 | FCOM p.992・p.1559・p.1605、ATA34_1 p.178–194 | B747.87.xt.warning.lua:110、747-400.acf:87470-87560 |
| NAV-04 | 欠落 | 中 | S | IAS DISAGREE（≥ 5 kt、5 s）と ALT DISAGREE（> 200 ft、5 s）が無い（表だけ）。pilot / copilot 系は別々に故障させられるので Lua で作れる | FCOM p.1197–1198 | B747.87.xt.warning.lua:109・152 |
| NAV-05 | 欠落 | 中 | M | PFD に SPD・ALT・MACH 旗が無く、Mach は真値（machno）なので ADC・pitot 故障と source 選択が効かない。パネル変更が要る | ATA34_1 p.126–130、FCOM p.999 | 747-400.acf:85995-86000 |
| NAV-06 | 挙動の誤り | 中 | S | BARO STD：STD 押しで preselect を 29.92 に上書きするので、もう一度押しても STD 前の値に戻らない（preselect を回した場合を除く） | FCOM p.1037、ATA34_1 p.135–136 | B747.60.xt.fltInst02.lua:859-871・1030-1042 |
| NAV-07 | バグ | 低 | S | >AOA RIGHT が pilot 側（左）の AOA 故障 `rel_AOA` で出る。右は `rel_cop_AOA` | FCOM p.1198、X-Plane DataRefs.txt | B747.60.xt.fltInst02.lua:163・3176-3182 |
| NAV-08 | 欠落 | 低 | S | gear down / spare engine dispatch の Vmo 曲線（270 kt / M0.73）と VMO GEAR DOWN・VMO SPARE ENGINE メモが無い（整備上の設定。省略可） | ATA34_1 p.142–143、FCOM p.1557 | B747.87.xt.warning.lua:531-532 |
| NAV-09 | バグ | 低 | S | HEAT P/S L AUX・R AUX と TAT heat が無く、HEAT L/R AOA は float の着氷率が 6 のときという成立しない条件（ATA 30 と共有） | FCOM p.635、ATA34_1 p.60・p.164・p.166 | B747.50.xt.antiice.lua:84-85・505-519、B747.87.xt.warning.lua:372-379 |
| NAV-10 | 欠落 | 中 | S | FLT DIR・EIU（左右と中央）の選択器は読む側が無い（quick start とクリック音だけ）。IRS 選択器は PFD/ND の有効旗（`pfd/{capt,fo}/irs`）をどの IRU のアライン状態で決めるかにだけ使われ、姿勢・方位の値は選択によらず AHARS 1/2。EIU AUTO の優先順、中央 EIU の EICAS 切替、IRS 選択の副作用（autobrake の IRU、C IRU の ADC ポート、WXR・失速警報の IRU）が無い | FCOM p.1043–1044・p.1529、ATA34_2 p.278・p.296–300 | B747.60.xt.fltInst02.lua:520-565・584-629・648-656、irs/irs_system.lua:209-212 |
| NAV-11 | 挙動の誤り | 中 | M | NAV 選択器をパネルが ND の基準受信機（APP の ILS L/R、VOR の VOR L/R と周波数・コース・DME・指針）の選択に流用している（Capt：0 = ILS L、1 = ILS R、2 = VOR L、3 = VOR R。F/O：2/3 = ILS L/R、0/1 = VOR）。FCOM の FMC L/R・CDU の意味が無く、通常位置（FMC L）だと VOR モードで基準 VOR の欄とコース指針が出ない側がある。F/O の centered VOR は指針とヘッダの L/R が逆。実機は ILS を EIU 選択と表示器のロジックで決め、VOR は自側（推定）。パネル変更が要る | FCOM p.1038・p.1043–1044・p.1275、ATA34_1 p.474 (34-31)・p.550 (34-55) | 747-400.acf:99323-99497・100141-100315・107005-107438（F/O）、108772-108946・109590-109764・116454-116887（Capt）。カスタム acf も同じ |
| NAV-12 | 挙動の誤り | 中 | S | FMC master 選択器が X-Plane の `autopilot_source`（NAV1/NAV2）を切り替え、パネルでは ILS L/R の DME 表示選択に使われる。A/T 解除の行はコメントアウト。FCOM は誘導指令を出す FMC の選択で、A/T 作動中の切替で A/T 解除（FMC・A/T 担当と共有） | FCOM p.1215・p.666 | B747.60.xt.fltInst02.lua:660-666、747-400.acf:86810-86827 |
| NAV-13 | 欠落 | 低 | S | >SOURCE SEL ADC/EIU/F/D/IRS/NAV、>SNGL SOURCE RA、>EIU LEFT、ALT ALERT SYS は表だけで設定箇所なし。P/S XFR VLV は表にも無い（NAV-01・NAV-10 が前提） | FCOM p.1197・p.1199、ATA34_1 p.58・p.194 | B747.87.xt.warning.lua:190・277・452-457 |
| NAV-14 | 挙動の誤り | 中 | M | standby 計器が独立していない。standby ASI = Capt の速度、standby altimeter = Capt の高度と気圧設定（standby の BARO ノブは `sim/instruments/barometer_up/down` で Capt PFD の気圧を変え、EFIS の STD でも 29.92 になる）、standby attitude = X-Plane の AHRS（GYRO 旗、battery 依存、erect、caging、APP 表示なし）。直すには obj の dataref 変更が要る | ATA34_1 p.76–80、ATA34_2 p.244–252、FCOM p.1053–1056・p.1075 | Cockpit_Panel.obj:32047・32084・32100-32102・32126-32401、747-400_cockpit.obj:23167、B747.60.xt.fltInst02.lua:2389-2392 |
| NAV-15 | 挙動の誤り | 低 | S | RMI は 109 に無い（405 だけ）が 3D にある。heading カードは X-Plane の electric gyro で、405 の「F/O の IRS 選択で右か中央の IRU」と違う。指針は VOR L/R（`nav_relative_bearing_deg[2]/[3]`）と ADF の切替 | FCOM p.1056・p.1074–1075 | Cockpit_Panel.obj:32419-32456、B747.60.xt.fltInst02.lua:2217-2233 |
| NAV-16 | 挙動の誤り | 高 | M | MSU の遷移が実機と違う。(a) ALIGN 位置では何も進まず、アラインは NAV を選んでから 600 秒。(b) NAV→ALIGN でアラインを捨てる。fast realignment（約 30 秒）ができず毎回フル。(c) 高緯度アライン（ALIGN で 17 分）ができない。(d) memo は NAV でアライン中しか出ず、600 秒で消える（位置が未入力でも） | FCOM p.1216・p.1227・p.1430・p.194、ATA34_2 p.335・p.338・p.352 | B747.30.xt.fltMgmt.lua:168-208、irs/irs_system.lua:109-126・215-235 |
| NAV-17 | 欠落 | 中 | M | 位置入力の検査が無い。11 文字以上なら何でも受け付け、値は IRU 位置に使わない（IRU 位置は真位置 + 起動時の乱数 ±0.001°）。最後の位置との 1° 比較、終了時の緯度比較と 2 回失敗での IRU 故障、再アラインの 1/2°・1° 比較が無い。CYCLE IRS OFF-NAV と IRS POS/ORIGIN DISAGREE は定義だけ | ATA34_2 p.342–348・p.352、FCOM p.1287・p.1431・p.1433 | B744.fms.pages.lua:1223-1242、irs/irs_system.lua:29-63、B744.notifications.lua:7・25 |
| NAV-18 | 挙動の誤り | 中 | S | `irsSystem.setPos` を一度 true にすると戻さない（`irsSystem.off` はどこからも呼ばれない）。2 回目以降のフルアラインは位置入力なしで完了する。IRU が OFF でも位置が未入力ならボックスが出る | FCOM p.1286–1287、ATA34_2 p.338 | irs/irs_system.lua:150-156・284-295、activepages/B744.fms.pages.posinit.lua:107-111、B744.fms.pages.lua:1236 |
| NAV-19 | 欠落 | 中 | M | ATT モードが無い。ATT に回しても NAV のまま（位置・GS も有効）。約 30 秒の取り直し、memo、OFF までのラッチ、SET HDG による方位初期化が無い（SET HDG は 2 秒表示するだけ）。NAV デテントも無く NAV↔ATT/ALIGN が自由に動く | FCOM p.1216・p.1227–1228・p.1286、ATA34_2 p.294・p.336・p.354 | irs/irs_system.lua:192-204、B744.fms.pages.lua:1296-1307、B747.30.xt.fltMgmt.lua:168-208 |
| NAV-20 | 欠落 | 中 | M | IRS の電源モデルが無い。更新は `bus_volts[0] > 22` のときだけで、アラインのタイマーは電源と無関係に進む。AC→DC 切替、両方喪失での整列喪失、C IRU の 5 分、>IRS AC/DC、ON BAT 灯とホーンが無い（ON BAT 灯はライトテストでだけ点く）。ATA 24 の bus モデルが前提 | ATA34_2 p.272–275・p.286–287・p.362–363、FCOM p.1217・p.1228・p.1429 | B747.68.xt.fms.lua:1236-1238、irs/irs_system.lua:353-357、B747.90.xt.lighting.lua:1412・1882 |
| NAV-21 | 欠落 | 中 | S | IRS・GPS の EICAS は IRS ALIGN MODE と IRS MOTION 以外出ない。IRS L/C/R、>IRS AC/DC、>ATTITUDE、>HEADING、>TRACK、>GPS、>GPS L/R は表だけで、故障の入口（X-Plane の AHRS/GPS 故障を読む処理）も無い。表の綴りは CENTRE（FCOM は CENTER） | FCOM p.1197–1198・p.1429、ATA34_2 p.288・p.331 | B747.87.xt.warning.lua:111・368-371・411-420・477、irs/irs_system.lua:233-247 |
| NAV-22 | 挙動の誤り | 中 | S | 動きの判定は開始点から 0.0001°（約 11 m）の変位だけで、開始点は 3 台で共有の global。一度 motion になると IRS MOTION のまま止まり、セレクターを回し直すまで再開しない。実機は止まって 30 秒で消え、自動で再開 | ATA34_2 p.350、FCOM p.1227・p.1430 | irs/irs_system.lua:11-12・49-63・160-176・243-260 |
| NAV-23 | バグ | 中 | S | `toDMS` が負の緯度経度で分を誤る（符号付きの値で小数部を取る。W122.31° が W122°41.4 になり、正しくは 18.6）。西経・南緯の LAST POS、REF AIRPORT、GPS POS、POS REF の IRS/GPS 行がすべて誤る。FMC 共通関数なので CDU 担当とも共有 | 数式から（FCOM p.1285 の表示形式） | B747.68.xt.fms.lua:118-139 |
| NAV-24 | 欠落 | 中 | L | 他系統が IRS の有効性を見ていない：AFDS/FCC、yaw damper（最初の IRU のアラインまで INOP）、ブレーキ、失速警報、GPWS、FMC 位置（IRS が 1 台は要る）。IRS 状態を見るのは FMS、ND の地図、TCAS の ND 表示だけ | FCOM p.107・p.1240、ATA34_2 p.281 | B747.90.xt.lighting.lua:1329-1330、B747.61.xt.nd.lua:410-422 |
| NAV-25 | 欠落 | 低 | M | GPS のモデルが無い。`gpsL/gpsR` は常に有効でシムの真位置。電源、初回測位時間、故障が無く、GPS POS は空白にならず UTC は常に GPS。POS REF の GPS NAV INHIBIT と PURGE は文字だけ | ATA34_2 p.378・p.386・p.394・p.396・p.411–412、FCOM p.1225・p.1286 | irs/irs_system.lua:78-83、activepages/B744.fms.pages.posinit.lua:37・70・78・98-100 |
| NAV-26 | 欠落 | 低 | S | IRU 位置にドリフトが無い（乱数のずれが固定）。IRS MONITOR はドリフト率でなく状態文字列。POS REF の IRU の GS はシムの GS | ATA34_2 p.356・p.358 | irs/irs_system.lua:45-52、activepages/B744.fms.pages.maintirsmonitor.lua:1-18 |
| NAV-27 | バグ | 低 | S | ND の更新状態の行：GPS 行はどの IRU もアラインしていないときにだけ「GPS」を入れて消さない（エンジン始動状態で始めると出ない）。全 IRU を OFF にしても IRS 行が残る。IRS (3) から変わったときの 10 秒の緑枠が無い | FCOM p.1150・p.1225 | irs/irs_system.lua:180-190 |
| NAV-28 | 欠落 | 低 | S | HDG REF スイッチはアニメーションだけで真方位がどこにも出ない。高緯度の自動 TRU も無い。表示はパネル変更が要る | ATA34_2 p.302、FCOM p.1242 | B747.01.xt.manipulators.lua:1479-1481 |
| NAV-29 | 欠落 | 低 | S | EFIS の POS スイッチで出る IRU 位置と GPS 位置の記号が無い | FCOM p.1150・p.1225、ATA34_2 p.314・p.392 | B747.60.xt.fltInst02.lua:1204-1209・1365-1370 |
| NAV-30 | バグ | 低 | S | `validate_sethdg` は数字でない入力で Lua エラー（`tonumber(value) >= 0`）。`fmsModules["data"] ~= "---`"` はテーブルと文字列の比較で常に真 | — | B744.fms.pages.lua:720-727・1300 |
| NAV-31 | バグ | 低 | S | 冷えた機体で quick start を使うと status = 2 だけを立てて `irsSystem.align` を通らず、位置入力後に開始点 0 と比べて IRS MOTION で止まる可能性（要シム確認） | — | B747.30.xt.fltMgmt.lua:358-366、irs/irs_system.lua:53-61・163-176 |
| NAV-32 | バグ | 中 | S | ACP で VOR L/R を選ぶと X-Plane の NAV1/NAV2（= ILS L/R）の音声が開く。VOR は NAV3/NAV4。APP L/C/R でも ILS 音声は出ない（MKR だけ）。ダイヤルを回しても前の選択を消さない。VOR の ident が確認できない | ATA34_1 p.348 (34-51)・p.458 (34-31)、FCOM p.1231 | B747.15.xt.com.lua:3632-3668 |
| NAV-33 | バグ | 中 | S | NAV RADIO の VOR 行に識別符号や周波数/コースを入れると `tonumber` が nil になり、DELETE と同じく autotune に戻る。周波数範囲（108.00–117.95、50 kHz）の検査も無い | FCOM p.1304、ATA34_1 p.352 | B744.fms.pages.lua:2512・2555-2563 |
| NAV-34 | バグ | 中 | S | NAV RADIO の RADIAL に `nav_bearing_deg_mag`（局への方位）を出していて radial と 180° 違う。autotune 中は同じ値を OBS に書くので、VOR 偏位は常に TO 側で中立 | FCOM p.1305、ATA34_1 p.368 | B747.68.xt.fms.lua:171、B744.fms.pages.lua:458-459、irs/rnav_system.lua:40-41 |
| NAV-35 | 欠落 | 中 | M | VOR autotune は IRS 位置から最寄りの VOR を 10 s ごとに選ぶだけ（A のみ）。R・P、位置更新に適した局の選択、REF NAV DATA の禁止、2 局手動時の扱い、ヒステリシスが無い。FMC 故障・master 切替とも無関係 | FCOM p.1230・p.1303、ATA34_1 p.350 | irs/rnav_system.lua:24-88、B747.68.xt.fms.lua:1236-1239 |
| NAV-36 | バグ | 低 | S | autotune の「2 番目に近い局」の探索に else 節が無く、1 番目と 2 番目の間の距離の局で更新しない。VOR R が遠い局になるか同調されない | — | irs/rnav_system.lua:65-70・82-86 |
| NAV-37 | 挙動の誤り | 中 | M | ILS autotune は目的地まで 45 NM 以内でだけ同調し、選んだ進入でなく経路点の並びと LOC の向きから ILS を推定する。PARK → 周波数/コース PARK → A の段階が無く、CDU の PARK 表示は T/D までの距離だけで決めていて実際の同調と一致しない | FCOM p.1229・p.1306–1307、ATA34_1 p.540 | B747.70.xt.autopilot.lua:1621-1745、B744.fms.pages.lua:427-452 |
| NAV-38 | 欠落 | 中 | S | ILS の同調禁止（AP の LOC/GS capture、FD だけで capture かつ RA 500 ft 未満、地上の LOC alive・45°・40 kt）と解除（TOGA、AP 解除と両 FD OFF）、離陸後 10 分の autotune 禁止が無い。進入中に NAV RAD 入力や経路変更で NAV1/NAV2 が書き換わる。ILS TUNE INHIBITED - MCP は定義だけ | FCOM p.1229・p.1305・p.1432、ATA34_1 p.440・p.450 | B744.fms.pages.lua:355-410・2549-2553、B747.70.xt.autopilot.lua:1687-1786、B744.notifications.lua:18 |
| NAV-39 | 挙動の誤り | 中 | S | PFD の ILS 表示（approach ref、コース、LOC/GS scale、rising runway）を `ils_dots` で出し入れし、これは目的地まで 50 NM 以内（か LOC 中）でしか 1 にならない。実機は PARK 以外で同調していれば出る（出発時の手動同調も）。APP/LOC は `ils_dots` = 0 だと受け付けず RW/ILS CRS ERROR を出す | FCOM p.987・p.1304・p.1434 | B747.70.xt.autopilot.lua:1635-1637・1792-1797・2397-2398・2430-2431、747-400.acf:84907・84981・86770・87736 |
| NAV-40 | バグ | 低 | S | パネル定義の取り違え：機長 ND の「ILS R 2」の周波数が `nav3_frequency_hz`（VOR L）、ILS 欄の ID/周波数の切替に VOR の ID 有無を使う、機長 ND expanded の GS 指針が `hsi_vdef_dots_copilot`、dataref 名の無い表示条件（`SHOW_GREATER 2.31 [2]`）。両 acf 共通。パネル変更が要る | — | 747-400.acf:116632（カスタム 106343）・116482-116498・110018-110045・99470・100288 |
| NAV-41 | バグ | 中 | S | ACF_DIFF の「ADF 方位針」は実は ND の VOR L/R 指針。カスタム acf の機長 centered map のグループ（Bearing Pointers 2）だけ `nav_relative_bearing_deg[3]/[4]` で、VOR L 指針が VOR R の方位を、VOR R 指針が NAV5（未同調と推定）を指す。VOR L/R は NAV3/NAV4（index 2/3）なので純正の [2]/[3] が正しい。コード（RMI、FMS）は [2]/[3] 前提で、カスタム acf の値には依存しない。ADF 指針は両 acf とも scalar の `adf1/adf2_relative_bearing_deg` に `[10]` を付けて読む（要シム確認） | ACF_DIFF.md §2、X-Plane DataRefs.txt | 747-400_custom.acf:98755・98773、747-400.acf:99595・99613・99631・99649、B747.60.xt.fltInst02.lua:2221・2229 |
| NAV-42 | 欠落 | 中 | M | PFD の LOC/GS 過大偏位警告（scale 琥珀・指針 4 Hz 点滅。GS は RA 100–500 ft で約 5/8 dot 超、LOC は RA 0–500 ft で約 1/4 dot 超が 1 s、LOC capture fail は RA 0–950 ft）が無い。パネルに琥珀の scale も無い | FCOM p.987、ATA34_1 p.468 | なし |
| NAV-43 | 欠落 | 低 | M | autotune 中に ND の VOR 偏位・コース指針・TO/FROM を消す処理、手動 VOR + コースの radial 表示、POS スイッチの radial が無い。`tuningmodes` は文字列でパネルが読めない | ATA34_1 p.362・p.368、FCOM p.1040・p.1145 | B747.68.xt.fms.lua:193、irs/rnav_system.lua:40-41 |
| NAV-44 | 欠落 | 低 | S | ND の地図で同調中の VOR を緑で出すのは STA が ON のときだけ。FCOM は STA に関係なく緑 | FCOM p.1145 | B747.61.xt.nd.lua:293-302 |
| NAV-45 | 欠落 | 低 | S | ADF の ANT/BFO（入力の A/B）と周波数範囲の検査が無い。0.5 kHz は落ちる。小文字欄に FCOM に無い「M」を出す | FCOM p.1304、ATA34_1 p.300・p.312 | B744.fms.pages.lua:492-493・2566-2567 |
| NAV-46 | 欠落 | 低 | M | 受信機ごとの電源が無い（§2.1）。X-Plane の avionics 電源だけで全部動き、「VOR L 故障で MB 表示なし」も無い | ATA34_1 p.283・p.330・p.394・p.435・p.525、FCOM p.987 | なし（xtlua/scripts/Avionics/Avionics.lua:29-38） |
| NAV-47 | 欠落 | 低 | S | ILS ANTENNA と >SNGL SOURCE ILS は表だけ。ILS/G/S/LOC ANTENNA の status も無い。故障モデルと ILS 源の切替が無いので当面は出る条件が無い | FCOM p.1429–1430、ATA34_1 p.478 | B747.87.xt.warning.lua:155・165 |
| NAV-48 | 欠落 | 低 | S | ILS 入力：/コースだけの入力を受け付けない。入れたコースは ILS の選別にしか使わず、DB のコース + 磁差を OBS に書く。中央 ILS が無い | FCOM p.1305・p.1428 | B744.fms.pages.lua:355-410 |
| NAV-49 | 欠落 | 低 | S | FMC 故障時の代替同調（ALTN NAV RADIO）と FMC master による同調元の切替が無い（ALTN ページは雛形）。FMC 故障を作らない限り影響は無い | ATA34_1 p.302・p.354・p.464・p.542、FCOM p.1422・p.1427–1428 | refonly/B744.fms.pages.altnnavradio.lua:1-21 |
| NAV-50 | 欠落 | 低 | S | CDU の display_mode = 1 で出る無線ノブ（`laminar/B747/fms1/radio/*` 15 個）のコマンドがどこにも無い。実機に無い補助機能で、作らないなら INTERFACES の dynamic のまま | INTERFACES.tsv | 747-400_cockpit.obj:24608-24630 |
| NAV-51 | 欠落 | 中 | M | RA が 1 系統：機長側の X-Plane RA を両 PFD と全利用者に使う。L/C/R、電源、RA 旗・NCD、EIU 選択による優先順位、GPWC の比較選択、RADIO ALT L/C/R が無い | ATA34_2 p.70・p.76・p.88–89・p.96・p.99・p.122 | B747.60.xt.fltInst02.lua:112-115・2366-2378、747-400.acf:86916-86922 |
| NAV-52 | バグ | 高 | S | MINS RST が minimums を書き換える：RADIO なら両席の DH を 350 ft、BARO なら両席の baro minimums を 1,000 ft にする。F/O の RST も機長側を押す。CDU の DH RESET も同じコマンド。実機の RST は点滅のリセットだけ | FCOM p.982・p.1036 | B747.60.xt.fltInst02.lua:776-791・949-963、activepages/B744.fms.pages.efisctl.lua:1・50 |
| NAV-53 | 挙動の誤り | 中 | S | DH/RADIO alert は機長側だけで計算し、F/O PFD も同じ `dec_height/display_status` を見る（F/O の設定と無関係に点滅）。比較は生の RA、表示は RA − 8 ft で 8 ft ずれる | FCOM p.981–982、ATA34_2 p.95 | B747.60.xt.fltInst02.lua:2263-2311・2366-2378、747-400.acf:94008-94016 |
| NAV-54 | 挙動の誤り | 低 | S | DH 表示の細部：DH = 0 が非表示（実機は 0 未満で非表示）、点滅 5 s（E&M は 3 s）、arm が「RA > 75 ft」（E&M は DH + 75 ft） | ATA34_2 p.95、FCOM p.981 | 747-400.acf:86841-86843・94008-94010、B747.60.xt.fltInst02.lua:2248-2275 |
| NAV-55 | 欠落 | 高 | L | GPWS mode 1–5 の判定が無い。警報は X-Plane の annunciator と .snd の粗い条件だけ（SINK RATE = VVI < −2,500 fpm かつ RA < 2,500、TOO LOW TERRAIN = VVI < −200・gear down・IAS < 180 kt で普通の最終進入で成立、TOO LOW FLAPS は高度条件なしで終了条件の演算子が `=!`、TOO LOW GEAR = X-Plane の gear 警報音、GLIDE SLOPE = X-Plane の annunciator）。alert→warning の二段、DON'T SINK、mode 3/4 の切替、空地判定が無い | ATA34_2 p.144–178、FCOM p.1574–1577 | fmod/747-400.snd:6052-6095、B747.87.xt.warning.lua（GPWS の処理なし） |
| NAV-56 | バグ | 高 | S | GND PROX パネルの 4 スイッチは `button_switch/position[3]`〜`[6]` を切り替えるだけで、どのロジックも読まない。G/S INHB は alternate 動作（実機は momentary + 30 ft / 1,000 ft で解除されるラッチ） | FCOM p.1537–1538、ATA34_2 p.139・p.174 | B747.01.xt.manipulators.lua:570-584・1579-1582 |
| NAV-57 | 欠落 | 中 | S | CONFIG GR OVRD で CONFIG GEAR を止められない（config warning の担当と調整） | FCOM p.1538、ATA34_2 p.207 | B747.45.xt.fltCtrls.lua:1030-1047 |
| NAV-58 | 欠落 | 高 | S | GND PROX 灯・G/S INHIBIT 灯は常に消灯（TODO のまま）。PULL UP・WINDSHEAR で master WARNING が点かない | FCOM p.1532・p.1538、ATA34_2 p.142 | B747.90.xt.lighting.lua:1059-1064・1721-1724、B747.87.xt.warning.lua:818-833 |
| NAV-59 | 欠落 | 高 | M | mode 7 の論理が無い。PFD WINDSHEAR と siren/voice は X-Plane の `windshear_warning` そのままで、1,500 ft 未満・離陸/進入の限定、最低 5 s、他 GPWS と TCAS の禁止、master WARNING が無い。.snd の終了条件は bus 電圧 < 1 V だけ | ATA34_2 p.186–190、FCOM p.1581–1582 | 747-400.acf:87150-87154、fmod/747-400.snd:6098-6102 |
| NAV-60 | 挙動の誤り | 中 | M | mode 6：callout は生の X-Plane RA の通過で鳴り、「各 1 回、1,000 ft 超でリセット」が無い。400/300/200 は FCOM のどの型にも無い（CDU の設定で切る前提）。.snd は設定 `fmod/options/gpws` を参照しない。BANK ANGLE は 35° 一段で `bus_volts[0] == 28` の等号条件、低高度の規則と 40°/45° の段が無い | FCOM p.1577–1578、ATA34_2 p.180–184 | fmod/747-400.snd:5946-6043、B747.05.xt.simconfig.lua:78・131-145 |
| NAV-61 | バグ | 中 | S | MINIMUMS の FMOD イベントが `laminar/B747/altimeter/ft_adjusted == 1`（Capt 気圧高度 × 0.01 = 1、つまり約 100 ft MSL）で起動する。Lua が計算する `fmod/callouts/DH` は .snd で使われていない | FCOM p.1578 | fmod/747-400.snd:6111-6115・6123-6127、B747.60.xt.fltInst02.lua:2316-2350・2389-2395 |
| NAV-62 | 欠落 | 中 | L | look-ahead と TCF が無い。TERR OVRD は効果なし。ND の TERRAIN/OBSTACLE・TERR OVRD/FAIL/POS/TEST 表示がパネルに無く、警報時の terrain 自動表示も無い。TERR スイッチは外部の Terrain Radar 依存の表示切替だけ | FCOM p.1540–1543・p.1571–1573・p.1585、ATA34_2 p.193–199・p.208–210 | B747.60.xt.fltInst02.lua:1212-1218、B747.61.xt.nd.lua:706-713 |
| NAV-63 | 欠落 | 中 | S | GPWS の EICAS（>ALT CALLOUTS、GND PROX SYS、TERR POS、>TERR OVRD、WINDSHEAR SYS）を誰も立てない。override + 速度条件の GND PROX SYS も無い。表の名前 >WINDSHEAR SYS は FCOM（caret なし）と違う | FCOM p.1538・p.1604–1605 | B747.87.xt.warning.lua:192・367・474-475・484 |
| NAV-64 | バグ | 中 | S | PFD の PULL UP と pull_up の voice が `sim/cockpit/warnings/annunciators/GPWS` に結び付いている。DataRefs.txt ではこれは「GPWS failed」で、PULL UP は `sim/cockpit2/annunciators/GPWS`。誤配線の疑い（要シム確認） | X-Plane DataRefs.txt:968・3884 | 747-400.acf:87129-87133、fmod/747-400.snd:6059-6064、B747.90.xt.lighting.lua:142 |
| NAV-65 | 欠落 | 中 | M | 警報の相互禁止が無い：GPWS warning で TCAS を TA ONLY にしない、windshear で他 GPWS・TCAS・自動表示を止めない、voice の調停が無い（.snd の各イベントが独立に鳴り重なりうる） | FCOM p.1582–1583、ATA34_2 p.17–18・p.130・p.186 | B747.30.xt.fltMgmt.lua:421-433、fmod/747-400.snd:5942-6103 |
| NAV-66 | 挙動の誤り | 中 | S | トランスポンダのモード対応：STBY 以外はすべて X-Plane の mode 2（Mode A、高度報告なし）。ALT ON は 3、TA は 6、TA/RA は 7 にすべき（ALT OFF は 2）。このため X-Plane 内蔵の TCAS も働いていないと推定 | FCOM p.1219・p.1231、ATA34_1 p.632、DataRefs.txt:4692 | B747.30.xt.fltMgmt.lua:216-229 |
| NAV-67 | 挙動の誤り | 低 | S | ATC L/R セレクタは R でコード表示が INOP になる以外何も変わらない。実機は R も同じに動き ATC 1/ATC 2 を表示する（パネル変更が要る） | FCOM p.1219、ATA34_1 p.584・p.590 | B747.30.xt.fltMgmt.lua:234-242、747-400.acf:140892-140913 |
| NAV-68 | 欠落 | 低 | S | TEST 位置（トランスポンダ・TCAS の試験、ND の TCAS TEST、TEST OK/FAIL の音声）が無い。3D ノブに TEST の位置が無い | FCOM p.1219・p.1563、ATA34_2 p.50 | B747.30.xt.fltMgmt.lua:216-229、Cockpit_Pedestal1.obj:40246-40252 |
| NAV-69 | 欠落 | 高 | M | TCAS の TA/RA 判定が無い。X-Plane の threat、tcas_message、vs_bands を一切読まない | ATA34_2 p.37–43、FCOM p.1560–1561 | B747.30.xt.fltMgmt.lua:216-229、B747.61.xt.nd.lua:496-509 |
| NAV-70 | 欠落 | 高 | M | ND の TCAS 表示：全機を白い 1 種類のアイコン（icon 22）で描き、RA/TA/proximate/other の形と色、相対高度、上下矢印、no-bearing が無い。パネルは TFC と TCAS OFF だけで、TRAFFIC、OFFSCALE、TA ONLY、TCAS TEST、TCAS FAIL が無い（パネル変更が要る） | FCOM p.1032・p.1152–1154・p.1534–1535、ATA34_2 p.42–44 | B747.61.xt.nd.lua:274-279・496-509、747-400.acf:106929-106933・116378-116382 |
| NAV-71 | 欠落 | 高 | M | PFD の RA ガイダンス（赤枠の RA pitch region）が無い。パネル変更が要る | FCOM p.1536–1537・p.1562、ATA34_2 p.46 | なし |
| NAV-72 | 欠落 | 高 | S | TCAS の音声が鳴らない。.snd に TCAS のイベントが無く（bank に素材はある）、X-Plane 既定の音声は無音の wav で上書きされている。.snd を変えるかは利用者の判断 | FCOM p.1553・p.1563–1568、ATA34_2 p.49–50 | fmod/747-400.snd、sounds/alert/tcas.wav・te_climb.wav・te_descend.wav |
| NAV-73 | 欠落 | 中 | M | TCAS の高度・機体条件による抑止が無い（INCREASE DESCENT < 1,500 ft、DESCEND < 1,100 ft、全 RA < 1,000 ft で TA ONLY 表示、TA 音声 < 500 ft、48,000 ft で CLIMB 系なし）。X-Plane の TCAS がどこまで持つかは要確認 | FCOM p.1593・p.1600–1601、ATA34_2 p.17–18・p.43 | なし |
| NAV-74 | 欠落 | 中 | S | TFC の自動表示（TA/RA 時、EFIS パネル故障時）と表示モードの制限（VOR CTR、APP CTR、PLN では出さない）が無い。TFC スイッチは単純なトグル | FCOM p.1042・p.1534・p.1560・p.1584 | B747.60.xt.fltInst02.lua:1143-1151・1298-1307・2567-2603 |
| NAV-75 | 挙動の誤り | 低 | S | ND の TCAS OFF が、読み込み後に TA/RA を一度選ぶまで TFC 未選択でも両 ND に出る（`seenRASet`） | FCOM p.1032・p.1154 | B747.60.xt.fltInst02.lua:2566-2590 |
| NAV-76 | 挙動の誤り | 低 | S | >TCAS OFF が地上で IAS < 30 kt なら出る。FCOM は地上〜離陸後 400 ft RA と、進入の 400 ft RA 以下（復行 400 ft まで）で抑止 | FCOM p.1593・p.1601・p.1605 | B747.30.xt.fltMgmt.lua:421-426 |
| NAV-77 | バグ | 低 | S | traffic の高度フィルタ `abs(ele 差) < 2000` の単位は meter（約 6,560 ft）。通常の窓は ±2,700 ft。近い 30 機の制限も無い | ATA34_2 p.24・p.26・p.42、DataRefs.txt:5197 | B747.61.xt.nd.lua:497-498 |
| NAV-78 | 欠落 | 低 | M | 故障系：ATC FAIL 灯、R（応答）表示、>TRANSPONDER L/R、>TCAS SYSTEM、>TCAS RA CAPTAIN/F/O、ND の TCAS FAIL を出す論理が無い（定義だけ） | FCOM p.1219–1220・p.1430・p.1570・p.1605 | B747.87.xt.warning.lua:466-468・478-479、B747.30.xt.fltMgmt.lua:427-433 |
| NAV-79 | 欠落 | 中 | M | WXR パネル（570 型）の論理：LR/T・RR/T、TFR（反対側の表示、両側同時で TEST）、WX と WX+T の自動ゲイン、WX+T で 40 nm 超なら WX。ハンドラは空で、TEST は両側を TEST に固定するだけ、ゲインは 2 を 1 に戻すだけ、LR/T 灯は常時点灯 | FCOM p.1222–1224 | B747.15.xt.com.lua:3022-3041・3602-3607、B747.90.xt.lighting.lua:2125-2126 |
| NAV-80 | 欠落 | 低 | M | WXR の故障・注意表示（WXR FAIL と RT/ANT/CONT/ATT/WEAK、RANGE DISAGREE、RSTR INOP）と、安定化の IRU（IRS source select）・電源との連動が無い。X-Plane のレーダーは IRS や電源と無関係に動く | ATA34_1 p.242・p.246–250・p.263、FCOM p.1155・p.1222 | なし（`EFIS_weather_stab` などを書いていない） |
| NAV-81 | 挙動の誤り | 低 | S | ND の WXR 注記：mode 0 で "RT"（FCOM では R/T 故障の表示）、チルトを "+5.0" の形で出す、ゲイン（CAL/VAR）表示が無い、X-Plane 12.3 未満では空 | FCOM p.1013–1018・p.1155、ATA34_1 p.244 | B747.61.xt.nd.lua:365-395 |

- 件数：高 13（NAV-01・02・03・16・52・55・56・58・59・69・70・71・72）、中 37、低 31、計 81。
- ACF_DIFF の関係：§2 の方位針は NAV-41（カスタム acf の機長 centered map の 2 行を純正の `[2]/[3]` に戻せば直る。コードは依存しない）。この範囲の acf キー（`acf/_has_TCAS 1`、`acf/_wxr_radar/*`、`rel_xpndr`・`rel_wxr_radar` の bus 指定）は純正とカスタムで同じで、コードはどれも読まない（X-Plane 内蔵の TCAS とレーダーが使う）。
- 作り直しでも名前と意味を保つもの（INTERFACES.tsv。`{a,b}` は展開）
  - ソース選択：`laminar/B747/flt_inst/{flt_dir_src,nav_src,eiu_src,irs_src,air_data_src}/{capt,fo}/sel_dial_{up,dn,pos}`、`.../eiu_src/ctr_pnl/sel_dial_{up,dn,pos}`、`.../fmc_master_src/ctr_pnl/sel_dial`・`sel_dial_pos`（nav_src と fmc_master_src はパネルも読む）。
  - エアデータ・BARO：`laminar/B747/gauges/indicators/airspeed_kts_{pilot,copilot}`、`laminar/B747/altimeter/baro_hectopascal`・`ft_adjusted`、`laminar/B747/airspeed/Vmax`・`Vmaxm`、`laminar/B747/efis/baro/{capt,fo}/{preselect,set_dial_pos}`、`laminar/B747/efis/baro_ref/{capt,fo}`・`.../sel_dial_{up,dn,pos}`、`laminar/B747/efis/baro_set/{capt,fo}/sel_dial_{up,dn}`、`laminar/B747/efis/baro_std/{capt,fo}/{switch,switch_pos,show_preselect}`、`laminar/B747/rmi_{left,right}/captain/bearing`、`laminar/B747/light/spill/ratio/mag_compass`。
  - IRS：`laminar/B747/flt_mgmt/iru/mode_sel_dial_pos`（0 OFF、1 ALIGN、2 NAV、3 ATT）、`.../iru/mode_sel_dial_{L,C,R}_{up,dn}`、`laminar/B747/pfd/{capt,fo}/irs`、`laminar/B747/irs/{line1,line2,line3,line4,irs_display_line,gps_display_line}`、`laminar/B747/nd/pos/{capt,fo}/switch[_pos]`、`laminar/B747/toggle_switch/heading_ref`、`laminar/B747/annunciator/brightness_ratio`（[104] ON BAT）。INTERFACES には無いが FMC ページが使う `laminar/B747/flt_mgmt/iru/status` と `irsSystem.*` の API（posinit、maintirsmonitor、ATC の posreport/emergency、rnav_system などが呼ぶ）も形を保つ。
  - 無線：`laminar/B747/ap_{L,C,R}/{vor_adf,app_mkr}/{audio_sel_switch,audio_vol}`、`.../{vor_adf_rcvr,app_rcvr,nav_filter}/sel_dial_{up,dn,pos}`、`laminar/B747/comm/ap_{L,C,R}/{vor_adf_audio,app_mkr_audio}/vol_{up,dn}`、`laminar/B747/autopilot/ils_dots`、`laminar/B747/nd/{vorL,vorR,adfL,adfR}_id_flag/capt`、`laminar/B747/nd/data/{capt,fo}/vor_ndb`、`laminar/B747/fms{1,2,3}/func_key/navrad`、`laminar/B747/fms1/radio/*`（dynamic）。パネルが読む X-Plane 側の `sim/cockpit2/radios/...` と `sim/cockpit2/EFIS/EFIS_{1,2}_selection_{pilot,copilot}` も変えられない。`laminar/B747/radio/tuningmodes`・`ilsData` は INTERFACES に無いので作り直せるが、FMS と autopilot を同時に変える。
  - RA・GPWS：`laminar/B747/button_switch/gnd_prox_{gs_inhibit,flap_ovrd,gear_ovrd,terr_ovrd}`、`laminar/B747/button_switch/position`（[3]〜[6]）、`laminar/B747/annunciator/brightness_ratio`（[1] master WARNING、[2] GND PROX、[3] G/S INHIBIT）、`laminar/B747/efis/radio_altitude`、`laminar/B747/radio_alt/display_status`、`laminar/B747/dec_height/display_status`、`laminar/B747/efis/dh/{capt,fo}/reset_switch`、`laminar/B747/efis/{min_ref_alt,ref_alt}/{capt,fo}/...`、`laminar/B747/nd/terr/{capt,fo}/switch[_pos]`、`laminar/B747/nd/data/{capt,fo}/terr`、`laminar/B747/nd/terr_weather/{capt,fo}`、`laminar/B747/fmod/callouts/{appDH,v1}`、`laminar/B747/warning/master_warning`。G/S INHB の position[3] は「押している間 1」に意味が変わる（3D の見た目への影響は小さい）。
  - 監視：`laminar/B747/flt_mgmt/transponder/{ident_btn_pos,sel_dial_pos}`、`.../transponder/{mode_sel_dial_up,mode_sel_dial_dn,sel_dial}`、`laminar/B747/flt_mgmt/transponder_code/{digts_12_dial_pos,digts_34_dial_pos}`、`laminar/B747/flt_mgmt/txpdr/mode_sel_pos`、`laminar/B747/nd/{capt,fo}/{tcas_off,tfc}`、`laminar/B747/nd/traffic/{capt,fo}/switch`、`laminar/B747/nd/wxr/{capt,fo}/switch[_pos]`、`laminar/B747/nd/{capt,fo}/text/{wxr,tilt}`、`laminar/B747/wxr/buttons/{test,rr,lr,cpt_ftr,fo_ftr}`。3D は X-Plane の `sim/transponder/*`、`sim/instruments/EFIS_wxr_*`、`sim/instruments/barometer_up/down`、`sim/radios/RMI_L_tog/RMI_R_tog` も直接使う。

## 8. 作り直しか部分修正か

| 範囲 | 推奨 | 理由 |
|---|---|---|
| エアデータ・ソース切替・altitude alert | 作り直し（新モジュール） | ADC の実体が無く、選択器 6 種はほぼ飾り。動いている air data 系メッセージは OVERSPEED（誤り）、BARO DISAGREE、AOA RIGHT（側が誤り）だけで、残す価値のあるロジックは fltInst02 の数十行しかない |
| IRS・GPS | 作り直し（1 モジュール。M、他系統への口を含めて L） | `irs_system.lua`（364 行）の状態機械は `status` 0/1/2/4 とセレクター位置の組み合わせに分散し、1 回タイマー、共有 global、FMC ページ処理が絡む。NAV-16〜19・22 はどれもこの欠陥で、継ぎ足すと遷移の抜けが残る |
| 無線の同調 | 作り直し（同調ロジックを 1 モジュールに） | NAV RADIO ページ（B744.fms.pages.lua）、VOR autotune（rnav_system.lua）、ILS autotune と表示の出し入れ（B747.70.xt.autopilot.lua）に分かれ、文字列 dataref 2 本で状態を共有して NAV1/NAV2 を書き合っている。合わせて約 300 行と小さく、受信機ごとの状態（A/M/P/R/PARK、禁止、10 分タイマー、最後の有効周波数）を 1 か所に持てば NAV-33〜39・45・48 がまとめて直る |
| ACP の nav 音声 | 部分修正 | B747.15.xt.com.lua の数行（NAV-32） |
| 電波高度計・DH | 部分修正 | fltInst02 の RA・DH 部分（約 150 行）を 3 台の RA と左右独立の DH alert に置き換える |
| GPWS・windshear | 新規 | 直す対象のロジックが Lua に無い。新モジュール（例：xtlua に `B747.88.xt.gpws`、名前は案）で §4.9 を持ち、出力 dataref を PFD・照明・FMOD・CAS・TCAS が読む |
| トランスポンダ | 部分修正 | 約 40 行（fltMgmt.lua:216-242・421-434）。モード対応、EICAS の抑止、L/R |
| TCAS | 新規 | 白いアイコンと TCAS OFF しかなく土台が無い。X-Plane 12 の TCAS II を判定の核にし、747 固有の層を足す |
| 気象レーダー | 部分修正 | 描画は X-Plane のレーダーのまま、570 型パネルの論理と ND の注記・故障表示を足す |
| スタンバイ計器 | 保留 | Lua だけでは直せない。obj の dataref 変更（承認）と組で決める。→ 2026-12-15 に作った（§27。利用者の「OBJが読むdatarefの変更もやっていいよ」） |

- 全体の推奨：部分修正では足りない。ATA 34 の大半は「X-Plane のセンサーをパネルが直接読む」構造で、資料どおりの冗長構成（ADC・IRS・RA・ILS の 3 台、ソース選択、故障旗、比較警報）を入れる場所が無い。センサー層を新しく作り、機器ごとの状態（電源・故障・モード）と「各席が選んだ源の値」を dataref で出し、表示・AFDS・FMC・警報がそれを読む形にするのが速くて安全。INTERFACES.tsv の名前と意味は保つ。
- すぐ直してよい小さな修正（作り直しを待たない）：NAV-02（OVERSPEED）、NAV-52（MINS RST）、NAV-23（toDMS）、NAV-30（SET HDG の検証）、NAV-32（ACP の nav 音声）、NAV-34（radial）、NAV-66（トランスポンダのモード）、NAV-07（AOA RIGHT）。
- 依存の順：ATA 24 の bus モデル → ADC・IRS・RA・GPS（センサー層）→ ソース選択と比較警報・altitude alert → 無線の同調 → GPWS → TCAS と相互禁止 → .snd の付け替え（利用者の判断）→ パネル表示（カスタム acf、承認）と standby 計器の obj（承認）。
- Lua だけでは届かないもの：PFD の高度・Mach の源と旗、TCAS・terrain・LOC/GS 過大偏位の表示、NAV 選択器の意味の是正、IRU ごとの姿勢値、standby 計器の独立。カスタム acf のパネル変更案としてまとめ、承認を取ってから行う。

## 9. 未確認事項

- effectivity の選択：109（旅客機）に合わせるか、3D の構成（WXR パネル 570 型、TERR OVRD・RADIO/BARO MINS は 405/570、RMI は 405）に合わせるか。GPWS の callout の組（109 の 100/50/30/10 か 405 の 2500〜10・APPROACHING MINIMUMS・BANK ANGLE か）、PWS の有無、TCAS の版（7.0 か 6.04A）も同じく利用者が決める。
- 3D の AIR DATA ノブ（2 位置）の 2 つ目の位置の刻印。NAV 選択器の 3D の目盛と 0–3 の対応、既定位置で ND の VOR モードに基準 VOR の欄が出るか。
- `sim/cockpit2/gauges/indicators/altitude_ft_pilot` などを Lua で書いたとき X-Plane が上書きするか。`rel_adc_comp(_2)` が cockpit2 の速度・高度・Mach にどう効くか。
- MAWEA PSU A の電源の表記「standby bus No. 3」（ATA34_1 p.188）の実体。WXR R/T の給電バス（資料に記載なし）。
- EFIS の BARO ノブの HPA 選択時の刻み（資料に記載なし。現コードは常に 0.01 inHg）。C ADC 選択時の V/S の遅れを再現するか。
- アライン中の PFD：ATA は旗なしで消す（NCD）、FCOM は旗を出す。現状は FCOM と同じ。ND の「TIME TO ALIGN」表示（`irs/line1-4`）が実機にあるか（資料に記載なし）。ON BAT 灯が飛行中に点くか。
- 緯度によるアライン時間、緯度比較の許容差、IRS のドリフト量、ATT での方位ドリフト、GPWS mode 1・2 の warning 曲線、mode 3 の曲線、mode 7 の閾値：資料に記載なし。外部資料を使うか近似で済ますか。
- X-Plane の AHARS：電源喪失・故障時の挙動、`gyr_free_slaved`・`dg_drift_ahars_deg` を ATT の方位に使えるか。XTLua の `run_after_time` がポーズ・時間加速で止まるか。
- NAV-23（toDMS）を西経の空港で、NAV-31（quick start 後の IRS MOTION）を冷えた機体で確かめる。
- パネルの細部：PFD の MB は `SHOW_GREATER 1.0` を 0/1 の dataref に使っている（747-400.acf:84807・84840・84873）。「より大きい」なら MB が出ない。scalar の `adf1/adf2_relative_bearing_deg[10]` を X-Plane がどう読むか（ADF 指針が動くか）。dataref 名の無い表示条件（`SHOW_GREATER 2.31 [2]`、`SHOW_LESS 0 [0]` など）の扱い。`HSI_source_select_copilot` の既定値。
- X-Plane の nav 配列の index 4 が NAV5 か。`navN_nav_id` が受信範囲外でも入るか。ILS コース計算の磁差の符号（B744.fms.pages.lua:390、B747.70.xt.autopilot.lua:1754・1775。片方だけ `int()` で丸める）。
- `sim/cockpit/warnings/annunciators/GPWS` の実際の意味（PULL UP か故障か）と、Lua から書いて上書きされないか。X-Plane の windshear と GPWS がこの acf で立つ条件。接地時の X-Plane RA の読み（−8 ft 補正の根拠）。
- FMOD：bank の中で `fmod/options/gpws` を使っているか、`=!`（.snd:6078）が解釈されるか、TOO LOW FLAPS・TOO LOW TERRAIN が普通の飛行で鳴っているか。カスタム acf で FMOD の音が出るか（`747-400_custom.snd` が無い）。
- XTLua で前方地形の標高と滑走路 DB を取れるか（look-ahead・TCF の可否）。
- X-Plane 12 の TCAS を mode 6/7 で動かしたときの抑止高度、感度、`tcas_message` と Ver 7.0 の文言の対応、TCAS 音声の鳴らし方（`sounds/alert` は無音で上書き済み）。`EFIS_tcas_on = 1` で X-Plane 自身も traffic を描いて二重にならないか。TCAS アイコンが PLN・VOR CTR・APP CTR で出るか。`laminar/B747/pfd/{capt,fo}/irs` を TCAS 表示の条件に使う意図（B747.60.xt.fltInst02.lua:2577-2589）。
- X-Plane のレーダーの PWS 既定値、640 nm 時の探知距離、IDENT の持続時間（実機 18 秒）。オンライン接続で mode 2 と 3 がどう扱われるか。
- GND PROX の OVRD 灯が 3D にあるか（747-400_cockpit.obj は押し込みのアニメーションだけ。22077-22079、23299-23351）。
- 資料の食い違い（本文で FCOM に従ったもの）：ILS autotune の時期（E&M p.460 と p.540・FCOM）、LOC アンテナスイッチの電源（図と本文）、MM の色、塗りつぶしの閾値（PFD 2 1/3 dot、ND 2 1/2 dot）、乱気流の表示レンジ（50 nm と 40 nm）、TCAS の抑止高度（E&M と FCOM）、GPWS mode 3・4 の aural、ON BAT の点灯条件（FCOM は条件を書かない）。
## 10. 段取り（5-1、2026-10-25）

利用者の判断（2026-10-25）：GPWS の音声は 405 の組（2500〜10、APPROACHING MINIMUMS、BANK ANGLE。§3.8 の表）、TCAS は 3D の年式に合う版。3D の構成（TERR OVRD、RADIO/BARO MINS、570 型の WXR パネル）と FMOD の音声素材（7.0 の文言）から Ver 7.0 とする。

1. エアデータ：ADC L/C/R（電源、X-Plane の ADC の故障）、AIR DATA の選択とリレー、各席の速度、OVERSPEED を Vmo/Mmo に（NAV-02）、IAS・ALT DISAGREE（NAV-04）、>SOURCE SEL ADC、ALTITUDE ALERT（NAV-03）、>AOA RIGHT（NAV-07）、BARO の STD（NAV-06）。PFD の高度・昇降率・Mach の源と SPD/ALT/MACH の旗・高度の枠は、パネルが X-Plane の値を直接読むのでパネル変更（承認）が要る。
2. IRS と GPS：MSU（OFF/ALIGN/NAV/ATT）、アライン、電源と ON BAT、C IRU の 5 分、位置の入力、ATT の方位、故障とメッセージ（NAV-16〜22 など）。
3. 無線の同調：VOR・ILS・ADF・DME の同調を 1 つのモジュールに（A/M/P/R/PARK、自動同調の禁止、10 分のタイマー、最後の有効周波数：NAV-33〜39・45・48）。
4. 電波高度計 L/C/R と minimums（405 型の RADIO/BARO）、GPWS（mode 1〜7、405 の音声、BANK ANGLE、TERR OVRD）、windshear、GND PROX パネルのスイッチ（NAV-56 など）。
5. トランスポンダ（モード、故障のメッセージ）、TCAS（Ver 7.0：X-Plane の TCAS を核に、TA・RA の表示と音声、抑止）、WXR（570 型パネルの論理）。

## 11. 実装（5-1 段 1、2026-10-25：エアデータ）

- 新しいモジュール `B747.34.xt.nav`（航法センサー。`plugins/xtlua/scripts/B747.34.xt.nav/`。脚のモジュールと同じく、系統ごとのグルーを本体が読み込む。init `B747.34.nav`）。エアデータはグルー `B747.34.xt.airdata.lua` とモデル `B747.34.airdata_model.lua`、試験 `tests/nav/airdata_model_test.lua`・`airdata_module_test.lua`。段 2 以降の IRS・無線なども同じモジュールにグルーを足す。§3.1〜§3.3・§4.1〜§4.3 をそのまま作った。
- ADC：L は X-Plane の機長側（pitot 1・static 1・ADC 1）、R は副操縦士側（pitot 2・static 2・ADC 2）、C は X-Plane の standby の pitot-static（Mach は速度と気圧高度から、昇降率は高度の変化から計算：推定）。電源は L が standby bus、C が機長の transfer bus、R が副操縦士の transfer bus（FCOM p.800・803）。有効は電源と、X-Plane の ADC の故障（`rel_adc_comp`・`_2`）か `laminar/B747/airdata/fail/adc[3]`。pitot・static の詰まりでは旗を出さず値がずれる（実機どおり DISAGREE で分かる）。
- 選択：3D の AIR DATA ノブは 2 位置（570 の L/R）なので、0 を L、1 を R とした（推定：刻印が分からない）。各席の表示（EIU）は選んだ ADC。リレー（L と C の切り替え、C は先に選んだ側だけ）はモデルにあるが、3D からは C を選べない。各 PFD の速度（`laminar/B747/gauges/indicators/airspeed_kts_pilot`・`_copilot`）は選んだ ADC の値（30 kt が下限）。前は X-Plane の各側をそのまま書いていた（fltInst02）。この速度は EEC・SRM・fltCtrls なども読むので、それらも表示の選択に従う（実機はリレーの側の ADC。各系統を作り直すときに `laminar/B747/airdata` の値へ乗り換える）。
- OVERSPEED：選んだ 2 つの ADC のどちらかが 365 kt か M0.92 を超えたとき（ATA34_1 p.140–143、FCOM p.1557）。前はフラップ・脚の placard を含む Vmax と、28,620 ft 以下の M0.88 で出していた（NAV-02）。PFD の最大速度の帯（placard を含む）は前のまま。
- IAS DISAGREE（両席の速度が 5 kt 以上）・ALT DISAGREE（未補正の高度が 200 ft 超）は 5 秒続いたとき（FCOM p.1197–1198）。>SOURCE SEL ADC は両席が同じ ADC（FCOM p.1197。§4.3 の推定より FCOM を採った）。
- ALTITUDE ALERT：§4.2 のとおり（左右のバスの選び方、900 ft の接近、300 ft の捕捉、逸脱、リセット、GS 捕捉と着陸フラップ・脚 down の抑止、地上でパーキングブレーキなら抑止しない）。選択高度が変わってから 1 秒は判定しない（rate detector の時間：推定）。EICAS の >ALTITUDE ALERT と master caution・beeper は警報の仕組みから。PFD の白枠・琥珀枠のために `laminar/B747/airdata/alt_advise`・`alt_alert` を出す（パネルは未対応）。
- >AOA RIGHT は X-Plane の右の AOA の故障（`rel_cop_AOA`）で（前は左の `rel_AOA`：NAV-07）。
- BARO の STD：STD を押すときの値を preselect に残し、もう一度押すとそこへ戻す（FCOM p.1037。前は preselect を 29.92 で上書きしていた：NAV-06。試験 `tests/nav/baro_std_test.lua`）。
- 段 1b（カスタム acf のパネル、2026-10-25。承認済みの DSP-02・04・12）：PFD（機長と副操縦士、外側と内側の 2 組ずつ）の高度と Mach を、選んだ ADC の値（新設 `airdata/alt_capt`・`alt_fo`：その席の気圧設定で、`mach_capt`・`mach_fo`）に替えた。前は X-Plane の各側の高度と真の Mach（`machno`）で、副操縦士の最初の高度テープは機長の高度で表示されていた。その席のエアデータが無効（`valid_capt`・`valid_fo` が 0）なら、速度表示（テープ・バグ・V 速度・Mach）、高度テープと背景・バグ・現在高度を消し、琥珀の SPD・ALT の旗を出す（FCOM p.1000。MACH の旗は SPD の旗が抑止し、ADC は丸ごと故障するので出さない）。高度警報の枠：選択高度の 900〜300 ft 手前で選択高度と現在高度に白の強調の枠、離れると現在高度に琥珀の枠（FCOM p.992、p.1559）。道具は `docs/overhaul/tools/panel_pfd_airdata.lua` と、旗・枠の画像の `make_pfd_airdata_images.ps1`（ACF_DIFF.md §5）。
- 作らなかったもの：PFD の昇降率の源（実機は IRS：段 2）、P/S XFR VLV、C ADC のリレーの組み替えの細部（3D から選べない）、AOA・TAT の ADC ごとの値。

## 12. 実装（5-1 段 2、2026-10-25：IRS）

- 航法センサーのモジュールに、IRS のモデル `B747.34.irs_model.lua` とグルー `B747.34.xt.irs.lua` を足した（試験 `tests/nav/irs_model_test.lua`・`irs_module_test.lua`、X-Plane の `s42_irs`）。§3.5・§4.5 をもとに作った。FMC の IRS（`irs/irs_system.lua`）は、モジュールの値を読んで CDU と ND に出し、位置と SET HDG の入力をモジュールへ渡すだけにした。
- MSU（OFF・ALIGN・NAV・ATT）：OFF から ALIGN か NAV でフルアライン（地上で止まっているときだけ進む、約 10 分。時間は simconfig の `irs_align_time`）。位置が入っていればアラインの終わりに NAV へ（ALIGN に置いていれば align のまま待ち、NAV で NAV）。10 分たっても位置が無ければ ENTER IRS POSITION（ATA34_2 p.348）。NAV から外すとアラインを失う。地上で止まって NAV→ALIGN なら fast alignment（約 30 秒、位置は任意：FCOM p.1227）。
- 位置の検査：最初の入力は IRU が覚えている位置（フライト開始の位置と、最後に NAV だった位置）と比べ、緯度か経度が 1° 以上違えば ENTER IRS POSITION。同じ位置をもう一度入れれば受け付ける（ATA34_2 p.342）。アラインの終わりに IRU の緯度（X-Plane の真の緯度）と比べ、1° を超えれば ENTER IRS POSITION（許容差は資料に無い：推定）。2 回続けて外れると IRU の故障（IRS L/C/R）で、OFF に 30 秒置くと戻る（p.344・p.346）。fast alignment の入力は緯度 1/2°・経度 1° 以内、2 回外れると CYCLE IRS OFF-NAV（p.352）。
- 動き：アライン中に動く（X-Plane の対地速度 0.5 m/s 超：推定）とアラインが止まり、IRS ALIGN MODE が消えて IRS MOTION。止まると memo が戻り、IRS MOTION は 30 秒後に消え、アラインは止まってから約 10 分で終わる（ATA34_2 p.350、FCOM p.1227）。
- ATT：OFF までラッチ（ATA34_2 p.354）。最初の 30 秒は align mode（IRS ALIGN MODE）、その後は姿勢が有効。方位は CDU の SET HDG（ATT の IRU があるときダッシュ）で入れた値から、機体の向きの変化に合わせて動く（方位のドリフトは資料に無いので無し）。位置と対地速度は出さない。飛行中に NAV を失うと、そのフライトでは戻らない（飛行中はアラインが進まない）。
- 電源（ATA34_2 p.272–275、p.287）：AC（L は AC 3、C は AC 1、R は AC 2）が無ければ APU hot battery bus で動き >IRS AC、hot battery bus が無ければ >IRS DC。両方無ければアラインを失う。C は DC で動いていて DC bus 3 も無いと 5 分で切れる（>IRS DC CENTER）。ON BAT：地上で、どれかの IRU が DC で 10 秒、ground service bus が無いとき（照明のモジュールの灯 104）。
- 出すもの：`flt_mgmt/iru/status`（0 OFF、1 アライン済みで ALIGN、2 NAV、3 ATT、4 アライン中、5 故障。前は 1 が「ALIGN を選んだ」、4 がアライン中、2 が NAV）。新設 `irs/mode`・`time_left`・`att_valid`・`hdg_valid`・`nav_valid`・`lat`・`lon`・`gs`・`hdg`（IRU ごと）、`motion`・`set_pos`・`aligning`・`set_hdg_shown`・`on_bat`。各席の PFD の ATT・HDG の旗（`pfd/capt/irs`・`fo/irs`）はその席の IRS 選択器の IRU の姿勢と方位で（前は FMC が書いていた）。>SOURCE SEL IRS（両席が同じ IRU）。EICAS：IRS ALIGN MODE L/C/R、IRS MOTION、>IRS AC・>IRS DC・IRS の L/C/R。FMC：ENTER IRS POSITION、CYCLE IRS OFF-NAV（`fms/notification` の 12・5）。
- 故障：X-Plane の `rel_lrn1`（L）・`rel_lrn2`（R）と新設 `irs/fail/iru[3]`。直ると地上ではフルアラインから。
- クイックスタート：新設のコマンド `laminar/B747/irs/align_now`（NAV の IRU を次のフレームでアライン済みに）。fltMgmt のエンジン運転中の開始と AI のクイックスタート、FMC の空中開始がこれを使う。エンジン運転中や空中で始まり MSU が NAV なら、最初からアライン済み。
- ほかのモジュール：fltMgmt は MSU の位置だけを書く（IRU の状態を書かない）。ヨーダンパーは IRU の姿勢（`irs/att_valid`：NAV か ATT の 30 秒後）で（前は status 2 と MSU）。照明の ON BAT 灯（前は常に消灯）。FMC：SET IRS POS の箱は IRU が位置を待つとき、入力の後はアライン中だけ入力値、NAV でも OFF でも空白（FCOM p.1286–1287）。SET HDG は ATT のときだけ受け付ける（前は表と文字列を比べて常に真：NAV-30）。数字でない SET HDG で Lua の誤りになっていたのを直した（NAV-30）。toDMS の西経・南緯の分の誤りを直した（NAV-23）。
- GPS：モデル `B747.34.gps_model.lua` とグルー `B747.34.xt.gps.lua`（試験 `tests/nav/gps_model_test.lua`）。L は AC standby bus、R は AC bus 2（ATA34_2 p.379）。電源から 75 秒で初回測位（IRU の位置で初期化した場合：p.378。GPS 自身の最後の位置も初期化になるとして、10 分かかる場合は作らない：推定）。X-Plane の `rel_gps`・`rel_gps2` と新設 `gps/fail[2]` で故障。>GPS LEFT・RIGHT（片方が無効：電源か故障）、>GPS（両方）。新設 `gps/valid[2]`。FMC の GPS の行はこれを読み、POS INIT の GPS POS は L、無ければ R、どちらも無ければ空白（FCOM p.1286）。エンジン運転中・空中の開始では最初から測位済み。
- 作らなかったもの：GPS の RAIM・HIL と FMC の位置への GPS の更新・POS REF の GPS NAV INHIBIT（FMC の作り直しで）、IRU の位置のドリフト（NAV-26。今までどおり整列ごとに 0.001° 以内の小さな誤差）、HDG REF の TRU（NAV-28）、ATT と HDG の別々の旗（パネル）、PFD の昇降率を IRS から（パネル）、NAV デテント（3D は上下のコマンドだけ）、地上員呼び出しのホーン、他系統の IRS の有効の確認（AFDS・失速警報・GPWS：NAV-24 の残り）。

## 13. 段取りの変更と段 4 の計画（2026-10-25 朝）

- 段 3（無線の同調）は後へ回す。自動同調の判断（どの VOR・ILS を、いつ）は FMC の経路と進入の選択によって決まり、NAV RADIO ページも FMC の航法データと結びついている。PLAN では自動同調は 6-1（FMC の中核）、ページは 6-2（CDU）にあるので、その作り直しと一緒に行う。受信機だけで直せる誤り（ACP の音声 NAV-32、RADIAL の 180° NAV-34 など）もそのときに直す。先に、航法センサーのモジュールで完結する段 4・段 5 を進める。
- 段 4 の作り方：
  - 4a 電波高度計：L/C/R。L は X-Plane の機長側の RA、R は副操縦士側。C は機長側を使う（推定：X-Plane の RA は 2 つ）。電源（§2.1）と故障で無効。PFD の RA の源は、EIU の選択で決まる優先順位で選ぶ（§4.8）。GPWC の RA は 500 ft の比較で選ぶ。`laminar/B747/efis/radio_altitude`（PFD の RA、パネルが読む）は名前と意味をそのままにし、源を選んだ RA に替える。
  - 4b GPWS：
    - mode 1〜5 は §4.9 の境界で作る。資料に数値の無い曲線は、示された点の間を直線で結ぶ（推定）。
    - mode 6 は 405 の組：2500・1000・500・100・50・40・30・20・10、APPROACHING MINIMUMS（minimums + 80 ft）、MINIMUMS、BANK ANGLE（35/40/45°、低高度は E&M の式）。
    - mode 7 は X-Plane の windshear を入力にする。1,500 ft 未満、離陸と進入、最低 5 s、他の警報の禁止は推定。
    - 空地判定は §4.9 のとおり。
    - GND PROX パネル：G/S INHB のラッチ、FLAP OVRD、GEAR OVRD、TERR OVRD。
    - 灯と警報：GND PROX 灯、PFD の PULL UP、master WARNING。
    - 声の優先は windshear > PULL UP > そのほかで、一度に 1 つだけ鳴らす。
    - 音は、.snd の GPWS の音を、モデルの出す dataref で鳴らすよう結線し直す（承認済みの警報音の結線。`747-400.snd` と `747-400_custom.snd` を同じにする）。CDU の GPWS の音の設定（`fmod/options/gpws`）は、コールアウトを鳴らすかどうかとして尊重する。
    - look-ahead と TCF は作らない（前方の地形を XTLua から取れない）。
  - 4c minimums（405 の RADIO/BARO）：RST は点滅のリセットだけ（NAV-52）、各席で判定する（NAV-53）、点滅は 3 s、arm は DH + 75 ft（NAV-54）。表示の作り直し（5-2）と重なる部分は最小限にする。

## 14. 実装（5-1 段 4、2026-10-25：電波高度計と GPWS）

- 航法センサーのモジュールに、電波高度計のモデル `B747.34.ra_model.lua` とグルー `B747.34.xt.ra.lua`、GPWS のモデル `B747.34.gpws_model.lua` とグルー `B747.34.xt.gpws.lua` を足した（試験 `tests/nav/ra_model_test.lua`・`gpws_model_test.lua`・`gpws_module_test.lua`、X-Plane の `s43_gpws`）。§3.7・§3.8・§4.8・§4.9 と §13 の計画のとおり。
- 電波高度計：L は X-Plane の機長側の RA、R は副操縦士側、C は機長側（機長側が故障なら副操縦士側：推定。X-Plane の RA は 2 つ）。X-Plane の RA から 8 ft 引く（前の PFD の補正をそのまま：推定。X-Plane の RA は地上で約 8 ft）。電源は L が AC bus 3、C が AC bus 1、R が AC bus 2（ATA34_2 p.70・p.76）。故障は X-Plane の `rel_pil_radalt`（L）・`rel_cop_radalt`（R）と新設 `ra/fail[3]`。−20 ft 未満は −20、2,500 ft 超は no computed data（数字は空白、旗なし：p.95–96）。暖機の 1 分（p.84）は表示への影響が書かれていないので作らない。
- PFD の RA：EIU 選択器の順で、表示中の RA が故障すると次へ（p.88–89）。機長は L・AUTO で L→C→R、C で C→L→R、R で R→L→C。副操縦士は R・AUTO で R→C→L、C で C→R→L、L で L→R→C。選択器の位置は、機長 0 L・1 AUTO・2 C・3 R、副操縦士 0 L・1 C・2 AUTO・3 R とした（既定の位置がどちらも AUTO になる並び：推定）。EIU 自身の故障は作っていないので、AUTO は機長 L・副操縦士 R。どれも使えなければ RA 旗。数字の刻みは 100 ft 未満 2 ft、500 ft 未満 10 ft、以上 20 ft（p.95）。`efis/radio_altitude`（機長の数字。EEC・fltMgmt・fltInst02 も読む）は名前と意味をそのままにし、使える RA が無いときは最後の値を保つ。副操縦士の数字は新設 `efis/radio_altitude_fo`。
- GPWC の RA：L が C か R と 500 ft 以内なら L、だめなら C が R と 500 ft 以内なら C、どれも合わなければ L（p.122）。故障したものは一致しない扱いで、L が故障していれば使えるものの最初（推定：資料は L とだけ書く）。
- minimums（fltInst02 の `B747_minimums()`）：各席の RA と DH で判定する（前は機長だけ：NAV-53）。DH + 75 ft の上昇で arm、DH への降下で警報、最初の 3 秒は 0.5 秒ごとの点滅、その後は琥珀の点灯。リセットは各席の MINS RST、接地、DH + 75 ft への上昇（ATA34_2 p.95、FCOM p.981–982。前は点滅 5 秒で、終わりの状態しだいで DH が消えた：NAV-54）。MINS RST は点滅のリセットだけ（前は両席の DH を 350 ft、BARO を 1,000 ft に書き換え、副操縦士の RST が機長側も押した：NAV-52）。DH 0 ft も表示する（0 ft 未満で消える：FCOM p.981）。パネルは 109 型の DH（緑の DH と数字、警報で大きな琥珀の DH）のまま。405 の RADIO/BARO の表示は表示の作り直し（5-2）で。RA の数字は警報中も白で出す（FCOM p.981 は色を変えない）：前は警報で `radio_alt/display_status` を 1 にし、パネルは 1 で白の RA も琥珀の RA も出さないので、警報中に RA の数字が消えていた（X-Plane で確かめた）。この値は 0 のままにする。
- GPWS（GPWC：AC bus 3。§4.9）：
  - 空地判定：地上から空中へは air/ground relay が空中（または CAS 90 kt 以上）で RA 5 ft 以上、空中から地上へは CAS 60 kt 以下で RA 1 ft 以下。地上では警報なし（p.127・p.205–206）。
  - mode 1：30〜2,450 ft、注意（SINK RATE）は 30 ft で 998 fpm から 2,450 ft で 5,007 fpm への直線（p.144）。警報（PULL UP）の線は資料に数値が無い（「降下率が激しくなると」：FCOM p.1576）ので、30 ft で 1,710 fpm から 2,450 ft で 7,125 fpm への直線とした（推定）。グライドスロープより上では最大 300 fpm（2 dot 上で）緩める（p.144）。
  - mode 2（接近率は RA の変化率、1 秒の平滑：推定）：曲線は接近率と高さで (2,253 fpm, 200 ft)・(3,000, 789)・(5,733, 1,650)・(9,800, 2,450)（p.151・p.154）。30 ft の下限まで 2B の線を延ばした (2,038, 30) と、789 ft より下の 2A を同じ曲線にしたのは推定。2A の上限は 220 kt 以下で 1,650 ft、310 kt 以上で 2,450 ft（間は直線：推定）。2B（フラップ 25 以上か、グライドスロープ 2 dot 以内）の上限 789 ft、下限はフラップ down で降下率 400 fpm 以下 200 ft〜1,000 fpm 以上 600 ft、フラップ up で 30 ft（p.154）。TERRAIN の後、1.6 秒続けば警報（PULL UP：p.153 の図）。着陸形態（脚・フラップ down）では TERRAIN の繰り返しだけ。声は TERRAIN を 2.8 秒（音は 2 秒ごとに繰り返すので 2 回）言ってから PULL UP（推定）。2A の警報が 3 秒を超えた後に接近が止まり脚上げなら、高度回復の機能：GND PROX 灯だけを 300 ft の上昇・45 秒・脚下げまで（p.152）。
  - mode 3（離陸・復行後の高度損失。FCOM の声は DON'T SINK、E&M は SINK RATE）：離陸で arm、進入では着陸形態で 245 ft を下回るか 30 ft で arm、上限（190 kt 以下で約 700 ft、250 kt 以上で約 1,350 ft：p.163。間は直線：推定）を超えると mode 4 へ。着陸形態でないとき、高度損失が RA の約 10 %（p.161。10 ft 未満にはしない：推定）を超えて降下中なら警報、降下が止まると止む。損失は着陸形態のあいだ基準を取り直す（復行の時点から数える：推定）。3B（離陸直後の地表接近）は FCOM 405 の声の表に無いので作らない。
  - mode 4（着陸形態でない地表接近）：4A（脚上げ）500 ft・190 kt まで TOO LOW GEAR、4B（脚下げ）245 ft・159 kt まで TOO LOW FLAPS、それより速いと 250 kt で 1,000 ft まで TOO LOW TERRAIN。4A でフラップ down なら全速度 500 ft。下限 30 ft。過大接近率の後 60 秒は上限 800 ft（mode 2 の注意を「過大接近率の検出」とした：推定）（p.168–172、FCOM p.1577）。
  - mode 5：1,000 ft 未満で脚下げ、500 ft より上で LOC が 2 dot 以内なら arm。30〜1,000 ft でグライドスロープの 1.3 dot より下で GLIDE SLOPE（300 ft 未満 2 dot 超の通常音量と半分の音量の区別は、音のバンクに音量の入力が無いので作らない）。back course（選択した滑走路方位と航跡が 90° 超）では出さない。G/S INHB は 1,000 ft 未満で押すと抑止（鳴っていれば取消）、30 ft 未満か 1,000 ft 超で解除（p.174–178、FCOM p.1537）。
  - mode 6：405 の 2500・1000・500・100・50・40・30・20・10（FCOM p.1578）を降下で通過したとき 1 回ずつ。もう一度鳴るのは max(1,000 ft, その高さ) + 100 ft を超えて上がった後（資料は「1,000 ft を超えて上がると」：p.180・p.183。1,000 ft・2,500 ft 付近の水平飛行で繰り返さないための 100 ft は推定。2026-11-20 に 1,000 ft より下のコールと minimums のコールを資料どおり 1,000 ft に直した：§23）。APPROACHING MINIMUMS は機長の minimums + 80 ft、MINIMUMS は minimums（RADIO は GPWC の RA、BARO は機長の気圧高度と BARO の値：FCOM p.1578）、minimums + 180 ft を超えると再び arm（推定）、minimums が 0 以下なら鳴らない（推定）。BANK ANGLE は 35°・40°・45°（FCOM p.1577）で、150 ft 未満は E&M の線（30 ft で 10°〜150 ft で 40°、p.184）を 35° までの最初の段にした。各段は 5° 下がると再び arm（推定）。mode 6 は GND PROX 灯を点けない（p.183）。
  - mode 7：X-Plane の reactive windshear（`windshear_warning_systems` が 5）を入力に、空中で RA 1,500 ft 未満（離陸と進入の区別はしない：推定）。最低 5 秒（p.186）。stick shaker の AOA の余裕で続ける部分は、その AOA が無いので作らない。windshear の間は他の GPWS の警報・灯・声を禁止（FCOM p.1582）。
  - 声：一度に 1 つ。windshear > PULL UP > TERRAIN > TOO LOW TERRAIN > TOO LOW GEAR > TOO LOW FLAPS > SINK RATE > DON'T SINK > GLIDE SLOPE > BANK ANGLE（windshear が最優先と、警報の声が注意の声を止めることは資料：FCOM p.1582–1583、ATA34_2 p.124。注意どうしの順は推定）。コールアウトは警報の声（PULL UP・WINDSHEAR）の間は出さない（推定）。
  - 入力が無効ならそのモードを止める（FCOM p.1581）：RA（全モード）、昇降率（L IRU の慣性、無ければ L ADC：mode 1・3）、CAS（L か R ADC：mode 4）、LOC・GS（L ILS = X-Plane の NAV 1、AC standby bus）、roll（L IRU：bank angle、mode 7）。X-Plane の GS の偏位（`nav1_vdef_dots_pilot`）はグライドスロープの下で負（はるか下で −2.5 dot：X-Plane で確かめた）なので、符号を返して使う。
  - GND PROX パネル：G/S INHB は押しボタン（前は押すたびに入・切：NAV-56）、押した回数を `gpws/gs_inhb_pushes` で GPWS へ。FLAP OVRD はフラップ 25 扱い、GEAR OVRD は脚下げ扱い（GPWS）。GEAR OVRD は CONFIG GEAR も止める（fltCtrls：NAV-57）。TERR OVRD は >TERR OVRD だけ（look-ahead が無い）。
  - 灯と表示：GND PROX 灯（照明の灯 2 番、前は常に消灯：NAV-58）は mode 1〜5 の注意（警報の間も）と高度回復の機能。405 の G/S INHB スイッチには灯が無い（FCOM p.1537–1539。灯 3 番は消したまま）。PFD の PULL UP・WINDSHEAR は新設 `gpws/pull_up`・`windshear`（パネル：前は X-Plane の annunciator：NAV-64）。master WARNING は警報モデルの入力 `gpws_warning`：立ち上がりで点き、master リセットで消え、警報が止むと消える（FCOM p.1532、p.1555。WARN-19）。
  - EICAS（FCOM p.1538、p.1604–1605）：>ALT CALLOUTS（GPWC の電源か RA が無い）、GND PROX SYS（GPWC の電源・RA・昇降率・CAS が無い（推定の組）、FLAP OVRD で 250 kt 超・GEAR OVRD で 290 kt 超が 60 秒）、>TERR OVRD、TERR POS（GPS が両方使えない）、WINDSHEAR SYS（電源・RA・L IRU の姿勢・CAS が無い：推定の組）。
- 音（`.snd`、承認済みの警報音の結線。`747-400_custom.snd` と手元の `747-400.snd` を同じに）：GPWS の音を `gpws/voice`（繰り返す声。始めと終わりの条件）と `gpws/callout`（1 回の声）で鳴らす（新・OLD の両方）。前は RA の閾値・X-Plane の annunciator・昇降率などで各イベントが勝手に鳴っていた。400・300・200 は 405 の組に無いので結線しない。V1 はそのまま。
- 音のバンク（`fmod/warnings.bank`）の中身を調べた（LuaJIT で RIFF と GUID の参照をたどった）。バンク自身が音量を dataref で変えるので、モデルの声の一部はバンクの側で消える（音は対象外なので直さない）：sinkrate は機長の VSI が 2,500 fpm 以上の降下でないと聞こえず、X-Plane の GPWS annunciator でも消える。too_low_flaps はフラップレバー 0.6 超（フラップ 20 以上）、140 kt 未満、1,000 ft 超、降下 100 fpm 未満、スロットル 0.9 超、X-Plane の脚警報音で消える。terrain は TERR OVRD で消える。各コールアウトは `fmod/options/gpws[n]` で消える。繰り返しの声は 2 秒ごと（terrain_pull_up は 3 秒、windshear は 10 秒）。dontsink（DON'T SINK）は `fmod/GUIDs.txt` の行がコメントアウトされていて X-Plane が見つけられず（読み込みで警告のダイアログ）、結線しない：DON'T SINK は灯だけ。
- CDU の GPWS の音の設定：`fmod/options/gpws[n]` の添字が、CDU（1 MINIMUMS、2 APP MINIMUMS、3 2500、…、15 5）と音のバンク（1 2500、2 1000、…、13 5、14 MINIMUMS、15 APPROACHING MINIMUMS）でずれていた（MINIMUMS を切ると 2500 が消えた）。simconfig と CDU をバンクの順に合わせた（保存の名前は変えていない）。GPWS のモデルも同じ添字でコールアウトを止める。
- カスタム acf のパネル（承認済みの DSP-02・04・10）：各 PFD の RA の数字と立ち上がる滑走路を、その席の RA（`ra/capt`・`fo` の `show`・`value`）に。RA 旗（`ra/*/flag`。絵は `make_pfd_ra_images.ps1`）。副操縦士の PFD の RA と DH の警報をその席の値に。DH 0 ft を表示。PULL UP・WINDSHEAR を GPWS の値に（ACF_DIFF.md §5）。
- X-Plane での確認（カスタム acf）：`s43_gpws`（46/46）で、2,500 ft 以下での RA の表示と RA 旗、1000・500 のコールアウト、TOO LOW GEAR と GND PROX 灯（G/S INHB ボタンの下半分の琥珀の GND PROX）、APPROACHING MINIMUMS・MINIMUMS、各席の DH の点滅と点灯、GEAR OVRD の TOO LOW TERRAIN と CONFIG GEAR の抑止、FLAP OVRD、GLIDE SLOPE と G/S INHB、3 台の RA の故障の RA 旗・>ALT CALLOUTS・GND PROX SYS。mode 1 は AFDS の V/S が約 2,300 fpm より下がらず届かないので、手操縦の降下（`tests/flight/tools/gpws_dive.ps1`）で：SINK RATE は RA 2,367〜2,432 ft で 4,877〜5,053 fpm（線は 4,869〜4,977 fpm）、PULL UP は RA 902〜950 ft で 3,712〜3,823 fpm（線は 3,661〜3,768 fpm）、同時に master WARNING と PFD の赤い PULL UP、止むと master WARNING も消える。その前に mode 2 の TERRAIN も出た。
- 作らなかったもの：look-ahead と TCF（地形のデータが無い。TERR OVRD は >TERR OVRD だけ）、mode 3B、GLIDE SLOPE の音量と繰り返しの速さ（バンク）、GPWC の自己試験（バンクに GPWC_TEST はある）、envelope modulation、RA の暖機、EIU の故障と AUTO の切替、TCAS への抑止（段 5 で `gpws/warning`・`alert` を使う）、405 の RADIO/BARO の minimums の表示（5-2）。

## 15. 段 5 の計画（2026-10-25：トランスポンダと TCAS）

- 3D のトランスポンダのパネルは 570 型（FCOM p.1218、X-Plane で撮って確かめた）：XPDR L/R、モードセレクタ STBY・ALT RPTG OFF・XPDR・TA ONLY・TA/RA（5 位置、TEST なし）、IDENT、コードの 2 つのノブ。3D の文字は「ALT RPTG ON」だが、FCOM の 570 は OFF なので働きは FCOM に従う。§3.9 の推定（0 STBY、1 ALT OFF、2 ALT ON、3 TA、4 TA/RA）は、この 570 の名前に置き換える。570 には TEST 位置・ATC FAIL 灯・R（応答）表示が無い。TCAS の試験は CMC の地上試験と TCAS 計算機の前面のボタン（ATA34_2 p.62・p.64）なので作らない。
- X-Plane 12 の TCAS で確かめたこと（FlyWithLua の試験道具 `tests/flight/fwl/B747_traffic.lua`：X-Plane の AI 機を借り、`override_TCAS` で相手機を決まった経路で飛ばす）：
  - 10,000 ft 付近（SL5）で TA は CPA の約 39 秒前、RA は約 24 秒前（§4.11 の表の TA 40 s・RA 25 s）。1,060 ft RA（SL3）で threat が TA・RA になるのは約 24 秒前・14 秒前（表の TA 25 s・RA 15 s）。1,050 ft でも TA と RA（LEVEL OFF）を出す（§16 の X-Plane での確認。前に「声も advisory も出ない」と見たのは、X-Plane が advisory を出さなくなっていた間だった）。
  - threat は 0 other・1 proximate・2 TA・3/4 RA。`tcas_message` は最後の声を持ち続ける（TA が終わっても 14）。`tcas_active_advisory` は 0/1/2。`tcas_vs_bands` は赤・緑・赤の 6 値（±FLT_MAX は限りなし、上下が同じなら無し）。
  - 上 480 ft の正面機：MONITOR VERTICAL SPEED（10）→ DESCEND（7）→ LEVEL OFF（13）→ CLEAR OF CONFLICT（5）。上と下の 2 機：DESCEND → CLIMB NOW（4、反転）。高度を出さない相手（mode A）は TA だけ。
  - message の crossing の区別が形と合わない：下で水平の相手に「CLIMB, CROSSING CLIMB」（2）、上の相手に「DESCEND, CROSSING DESCEND」（7）、降下して離れる下の相手には「CLIMB, CLIMB」（1）。crossing は自前で決める。
  - X-Plane の transponder_mode が 3（XPDR）でも、X-Plane の TCAS は TA を出す。TCAS を止めるのはこちらで行う。
  - X-Plane の EFIS の地図は TCAS の機影を描かない（ND の機影は Lua のアイコン：B747.61.xt.nd.lua）。
- 作り方：
  - トランスポンダ：L は AC standby bus、R は AC bus 2（§2）。故障は新しい `xpdr/fail[2]`（L は X-Plane の `rel_xpndr` も：推定）。選んだ側が働くとき、X-Plane の transponder_mode を STBY 1、ALT RPTG OFF 2、XPDR 3（地上は 5：高度は空中だけ）、TA ONLY 6、TA/RA 7（RA を抑止している間は 6）に。選んだ側が働かなければ 0。>TRANSPONDER L・R は故障か電源なし（推定）。R を選んだときのコード表示（INOP の絵）はパネルの変更が要り、承認の一覧の外なので残す。
  - TCAS：新しいモデル `B747.34.tcas_model.lua`。X-Plane の TCAS の threat・advisory・message・vs_bands を核に、747 の層を足す。
    - TA ONLY・TA/RA で動く。故障は電源（AC bus 3）、`tcas/fail`、選んだトランスポンダが働かない、L と R の RA が両方働かない（後ろ 2 つは推定）。
    - RA の抑止（FCOM p.1582、p.1593、p.1600–1601）：RA 1,000 ft 未満（地上を含む）、GPWS の警報、windshear で TA ONLY（X-Plane のモード 6）。1,000 ft 未満で TA/RA なら ND に TA ONLY。DESCEND RA（1,100 ft 未満）・INCREASE DESCENT RA（1,500 ft 未満）を X-Plane が出したら、その RA を TA に落とす（推定：実機は別の RA を選ぶ）。両 PFD が RA を出せなければ、TA/RA でも TA で動き、ND に TCAS FAIL（ATA34_2 p.18）。
    - ND の機影の種類：RA（RA の advisory 中の RA 機）、TA（threat 2、または advisory の出ない RA）、proximate（threat 1、または高度の分からない 6 nm 以内）、other。other と proximate は相対高度 ±2,700 ft の内だけ（§3.9）、近い 30 機まで（ATA34_2 p.24）。
    - 声（Ver 7.0）：TRAFFIC, TRAFFIC は新しい TA ごとに 1 回（RA 500 ft 未満では出さない）。RA は始まりと変わり目に、X-Plane の message の種類（上昇・降下・増加・反転・MONITOR・MAINTAIN・LEVEL OFF）から決め、LEVEL OFF（7.1 の声）は ADJUST VERTICAL SPEED, ADJUST に。CROSSING は相手の今の相対高度と RA の向きで決める（推定）。RA が終われば CLEAR OF CONFLICT。windshear の間は声を出さず、GPWS の声の間は TCAS の声を出さない（推定）。
    - ND（FCOM p.1534–1535、p.1560–1563、p.1584）：TFC スイッチを押すごとにその席の表示を入切。新しい TA・RA で、どちらにも TFC が無ければ、MAP・MAP CTR・VOR・APP の ND に自動で出し、そうでない ND は arm（そのモードにした時に出す）。windshear の間は自動にしない（FCOM p.1583）。メッセージは TFC、TRAFFIC（琥珀・赤）、OFFSCALE（琥珀・赤）、TA ONLY、TCAS FAIL、TCAS OFF。
    - EICAS（FCOM p.1605、p.1570）：>TCAS OFF（TA・TA/RA でない。地上と RA 400 ft 未満では出さない：p.1593・p.1601）、>TCAS SYSTEM（故障）、>TCAS RA CAPTAIN・F/O（その PFD に RA を出せない：その PFD の表示の電源）。表の名前 >TCAS RA CAPT を FCOM の名前に。
    - PFD の RA 表示（RA pitch region、570 の VS の赤帯）は、値だけ作る（パネルの変更が承認の一覧の外）。
  - ND の機影とメッセージのパネル（承認済みの DSP-18）は段 5b。気象レーダー（NAV-79〜81）は段 5c。

## 16. 実装（5-1 段 5、2026-10-25：トランスポンダと TCAS）

- 航法センサーのモジュールに、トランスポンダと TCAS のモデル `B747.34.tcas_model.lua` とグルー `B747.34.xt.tcas.lua` を足した（試験 `tests/nav/tcas_model_test.lua`・`tcas_module_test.lua`、X-Plane の `s44_tcas`）。§15 の計画のとおり。X-Plane の TCAS（threat、advisory、message、vs_bands）を核に、747 の層をこちらで作る。
- トランスポンダ（570 のパネル：FCOM p.1218）：モードセレクタは 0 STBY、1 ALT RPTG OFF、2 XPDR、3 TA ONLY、4 TA/RA。L は AC standby bus、R は AC bus 2。故障は新設 `xpdr/fail[2]`（L は X-Plane の `rel_xpndr` も：推定）。X-Plane の transponder_mode は、選んだ側が働くとき STBY 1、ALT RPTG OFF 2、XPDR 3（地上は 5）、TA ONLY 6、TA/RA 7（RA の抑止中は 6）、選んだ側が働かなければ 0。前は STBY 以外がすべて 2 だった（NAV-66）。>TRANSPONDER L・R は故障か電源なし（推定）。ノブ（fltMgmt）は位置だけを持ち、X-Plane のモードは書かない。空中でエンジン運転中に始めたときは TA/RA に置く（推定：飛行中は TA/RA、FCOM p.1570）。
- TCAS：
  - 動くのは TA ONLY・TA/RA。故障は電源（AC bus 3）、新設 `tcas/fail`、選んだトランスポンダが働かない、L と R の RA が両方働かない（後ろ 2 つは推定）。TCAS の RA は L、L が働かなければ R（`B747_ra_tcas()`）。
  - X-Plane の TCAS は、相手の threat を TA・RA に上げても advisory を出さないことがあった（長いセッションで続き、機体の読み直しやモードの切り替えでは戻らず、X-Plane の起動し直しで戻った：PROGRESS.md「気づいたこと」）。advisory の無い TA・RA の相手は TA として出す（RA の値・声は無い）。
  - RA の抑止：地上と RA 1,000 ft 未満、GPWS の警報（`gpws/warning`）、windshear（`gpws/windshear`）で TA ONLY（X-Plane のモード 6）。DESCEND RA（RA 1,100 ft 未満）と INCREASE DESCENT RA（1,500 ft 未満）は、X-Plane が出しても RA にせず TA として表示（推定）。両 PFD が RA を出せない（表示の電源）ときは、TA/RA なら TCAS FAIL で表示も声も無し、TA ONLY なら働く（ATA34_2 p.18）。
  - 機影の種類：RA は RA の advisory 中の threat 3・4、TA は threat 2 と advisory の出ない threat 3・4、proximate は threat 1 と高度の分からない（X-Plane の ssr_mode 2）6 nm 以内、other はその他。トランスポンダの止まっている相手（ssr_mode 0・1）と X-Plane が追わない相手（threat −1）は出さない。other・proximate は相対高度 ±2,700 ft の内だけ、近い 30 機まで（RA・TA を先に）。
  - 声（Ver 7.0、`.snd` の `tcas/voice`：0.5 秒）：TRAFFIC, TRAFFIC は新しい TA ごとに 1 回（RA の間と RA 500 ft 未満・地上は出さない）。RA は始まりと X-Plane の message が変わるたび：上昇 1・2 → CLIMB, CLIMB か CLIMB, CROSSING CLIMB、降下 6・7 → DESCEND, DESCEND か DESCEND, CROSSING DESCEND、3 INCREASE CLIMB、4 CLIMB, CLIMB NOW、8 INCREASE DESCENT、9 DESCEND, DESCEND NOW、10 MONITOR VERTICAL SPEED、11・12 MAINTAIN VERTICAL SPEED（CROSSING 付き）、13 LEVEL OFF → ADJUST VERTICAL SPEED, ADJUST。CROSSING は、RA の向きが相手の今いる側（上昇で相手が上、降下で相手が下）なら付ける（推定：X-Plane の区別は形と合わない）。MAINTAIN は自機の昇降の向きで同じに。RA が X-Plane の側で終わり、2 秒以内に message が 5 になれば CLEAR OF CONFLICT。windshear の間と GPWS の声の間は TCAS の声を出さない（後ろは推定）。
  - ND（FCOM p.1534–1535、p.1153、p.1560–1563、p.1584）：TFC スイッチ（fltInst02）は押した回数を新設 `nd/traffic/capt|fo/pushes` に数え、モデルが各席の TFC を入切する。新しい TA・RA で、どちらの ND にも TFC が出ていなければ、MAP・MAP CTR・VOR・APP（VOR と APP は CTR でない）の ND に自動で出し、ほかの ND は arm（そのモードにしたとき出す）。windshear の間は自動にしない。自動の TFC は TFC スイッチを押すまで残る。メッセージ：TFC（TCAS が動き、TFC が入り、モードが合う）、TRAFFIC（琥珀・赤：全モード）、OFFSCALE（機影の出る ND で、TA・RA がレンジの外）、TA ONLY（RA を出せない：全モード）、TCAS FAIL（TFC が入っていて故障）、TCAS OFF（TFC が入っていてモードが TA ONLY・TA/RA でない、故障でない）。前の TCAS OFF の出し方（読み込みから TA/RA を一度選ぶまで出る：NAV-75）と、X-Plane の地図の TCAS 表示は外した。
  - ND の機影（B747.61.xt.nd.lua、段 5b）：各 ND に 30 のスロット（新設 `nd/capt|fo/tcas/show`・`heading`・`distance`・`sym`・`tag_color`・`tag_dy`・`tag0`〜`29`）を、モデルの機影の種類（新設 `tcas/sym[64]`）と X-Plane の相手の位置から毎フレーム埋める。置き方と見える範囲はアイコンと同じ（`makeIcon` の計算）。絵は 13 コマ（なし、other・proximate・TA・RA × 矢印なし・上・下）。矢印は ±500 fpm 以上。データタグは 100 ft 単位の 2 桁で、相手が上なら + を付けて記号の上、下なら − を付けて下、高度が分からなければ無し、色は記号と同じ（FCOM p.1152、ATA34_2 p.44）。前は全機を白い菱形 1 種で、高度 ±2,000 m の内を全部描いていた（NAV-70・77）。
  - EICAS（FCOM p.1605、p.1570）：>TCAS OFF（TA ONLY・TA/RA でない。地上と RA 400 ft 未満は出さない）、>TCAS SYSTEM（故障、または両 PFD と両 ND が表示できない）、>TCAS RA CAPTAIN・F/O（故障でなく、その PFD に電源が無い）。表の名前 >TCAS RA CAPT を FCOM の >TCAS RA CAPTAIN にした。前の >TCAS OFF（fltMgmt：IAS 30 kt 未満の地上でも出た：NAV-76）は外した。
  - PFD の RA 表示の値（新設 `tcas/pfd/ra`・`lo_on`・`hi_on`・`vs_lo`・`vs_hi`・`pitch_lo`・`pitch_hi`）：X-Plane の vs_bands の赤の範囲（下の赤の上端、上の赤の下端）と、そこから今の速度で換算したピッチの境（今のピッチ + (限界の昇降率 − 今の昇降率) / 真対気速度：推定）。パネルの赤枠と VSI の赤帯は承認の一覧の外だったので、このときは描かなかった（段 5d で、境を機体シンボルからの角度に変えて描いた：§19）。
- 音（`.snd`、承認済みの警報音の結線。`747-400_custom.snd` と手元の `747-400.snd` を同じに）：バンクの TCAS の 14 のイベント（traffic_traffic、climb、crossing_climb、increase_climb、climb_now、descend、crossing_descend、increase_descend、descend now、monitor_vs、maintain_vs、maintain_vs_crossing、adjust_vs、clear_of_conflict）を `tcas/voice` の値で 1 回ずつ。バンクの側の音量は距離だけで変わる（GPWS のような dataref の絞りは無い）。X-Plane 自身の TCAS の音は、機体の無音の wav（`sounds/alert/tcas.wav`・`te_climb.wav`・`te_descend.wav`）のまま。
- カスタム acf のパネル（承認済みの DSP-18）：各 ND の `ND Text Center` の終わりに TCAS のスロット 30、その後に `TCAS Messages`（TA ONLY と、MAP CTR で上へ動く TRAFFIC・OFFSCALE）、TCAS OFF の隣に TCAS FAIL（ACF_DIFF.md §5、道具 `docs/overhaul/tools/panel_nd_tcas.lua`、絵 `make_nd_tcas_images.ps1`）。
- 試験の道具：`tests/flight/fwl/B747_traffic.lua`（FlyWithLua。X-Plane の AI 機を借りて `override_TCAS` で相手機を飛ばす。消すときは書くのをやめ、X-Plane に落とさせる）、シナリオの手順 `traffic`・`traffic_stop`（`run_scenario.ps1`）。TESTING.md。
- 作らなかったもの：TCAS の試験（570 のパネルに TEST が無い。CMC の地上試験は無い）、no-bearing の表示（X-Plane の相手は必ず方位がある）、ABOVE/BELOW の窓（570 に無い）、48,000 ft で CLIMB 系を出さないこと（X-Plane の判定）、EFIS パネルの故障での自動表示、TCAS RA の PFD のパネル（段 5d で作った：§19）、R を選んだときのトランスポンダのコード表示（INOP の絵：承認の一覧の外。段 5d で直した：§20）。
- X-Plane での確認（カスタム acf）：`s44_tcas`。X-Plane を起動し直した後の 11 回目（69/70）で、TA（琥珀の丸、下の相手のデータタグは記号の下、両 ND に TFC が自動で、琥珀の TRAFFIC、TRAFFIC, TRAFFIC）、RA（X-Plane の CLIMB, CROSSING CLIMB に、相手が下なので CLIMB, CLIMB の声、赤の四角と赤のタグ、赤の TRAFFIC、PFD の RA の値：赤は 1,500 fpm 未満）、CLEAR OF CONFLICT、TA ONLY で RA にならない、XPDR で TCAS OFF（ND と EICAS）、TFC スイッチの入切、トランスポンダ L の故障（>TRANSPONDER L、>TCAS SYSTEM、ND の TCAS FAIL）と R への切替、TCAS の故障（>TCAS SYSTEM、X-Plane のモード 3）、1,050 ft の RA（X-Plane の LEVEL OFF に ADJUST VERTICAL SPEED）、900 ft で TA ONLY を確かめた。不合格の 1 つは OFFSCALE で、RA の上昇の後に ALT HOLD を押すと FMA のピッチモードが空になって降下し、相手機が上を通った（AFDS。シナリオは水平を待つようにした）。同じセッションの 12 回目（63/71、注意 2）は、X-Plane が TA・RA の区間で advisory を出さず RA の確認が通らなかったが、OFFSCALE（MAP CTR 10 nm の右上）と 1,048 ft の RA（CLIMB, CROSSING CLIMB）は通った。Log.txt に Lua の誤りなし。

## 17. 段 5c の計画（2026-10-25：気象レーダー）

- 3D のパネルは 570 型（FCOM p.1223–1224 (11.10.17–18)）：左右別の TILT（外側のつまみ）と MAP GAIN（内側、右いっぱいで較正値）、左右別のモードスイッチ TFR・WX・WX+T・MAP と GCS、真ん中に TEST・LR/T・RR/T。3D の操作子は TILT・GAIN・GCS・WX・WX+T・MAP が X-Plane のコマンド（`sim/instruments/EFIS_wxr_*`）、TFR・TEST・LR/T・RR/T がこの機体のコマンド（`laminar/B747/wxr/buttons/*`。いまはハンドラが空）。
- 作り方：新しいモデル `B747.34.wxr_model.lua` とグルー `B747.34.xt.wxr.lua`。パネルの状態（左右のモード・チルト・ゲイン・GCS、R/T の選択、TEST）はモデルが持ち、X-Plane のコマンドは `replace_command` でモデルへ回す。X-Plane のレーダー（左右別の `EFIS_weather_mode`・`_tilt`・`_gain`・`_gcs`・`_stab`）は、各 ND に出す内容としてグルーが書く。描画は X-Plane のまま。
  - R/T：LR/T・RR/T で選ぶ（電源の無いときの導波管スイッチは L：ATA34_1 p.256）。EFIS パネルのどちらかの WXR で選んだ R/T が入る（FCOM p.1040、ATA34_1 p.253）。R/T の電源は各自の遮断器の 115V AC で、バスは資料に無い（ATA34_1 p.210）：L は AC bus 1、R は AC bus 2 とする（推定）。X-Plane の `rel_wxr_radar` の故障でレーダーなし。
  - 安定化：L の R/T は機長の IRS 選択が L なら IRU L、ほかは C。R は副操縦士の選択が R なら IRU R、ほかは C（ATA34_1 p.242）。その IRU の姿勢が無効なら X-Plane の安定化を切る。
  - モード：WX・WX+T はゲイン自動（較正値）、MAP は MAP GAIN のつまみ（右いっぱいが較正値。FCOM p.1223）。WX+T で、その側の ND のレンジが 40 nm より大きいと WX に変わる（FCOM p.1224）。TFR はその側の ND に反対側の表示（モード・チルト・ゲイン・GCS）を出し、両側とも TFR だと TEST（試験の絵）。TEST スイッチは両 ND を TEST にし、その側のモードスイッチを押すか、その側の EFIS の WXR を切ると戻る（FCOM p.1224）。
  - ND の注記（B747.61.xt.nd.lua）：モード（WXR・WX+T・MAP・TEST。レーダーが止まっていれば無し。前は「RT」＝R/T の故障の表示）、チルトを整数で（+5 の形。FCOM p.1013–1018、p.1155。前は +5.0）。TEST の間はチルトの欄を空けて（故障の原因を出す欄：FCOM p.1224）。WXR を出すモード（MAP、MAP CTR、VOR と APP の CTR でないもの：FCOM p.1155、ATA34_1 p.244）の外では出さない。
  - パネルの灯（照明のモジュールの `wxr/left|right/*`・`wxr/test`・`wxr/LR`・`RR`）をモデルの状態に（前は X-Plane のモードで、LR/T は常に点灯）。3D の物体にこれらを読むものは見つからなかった。
  - X-Plane のアンテナの走査を ±90° に（ATA34_1 p.231。X-Plane の初期値は ±50°）。
- 作らないもの：PWS（予測ウインドシア）と TEST の 12 秒の PWS 試験（警報と声の系統が無い）、ND の WXR FAIL と原因（ANT・ATT・WEAK・CONT・RT）、VAR（可変ゲイン）、WXR RANGE DISAGREE、RSTR INOP（パネルの文字が要り、承認の一覧の外）、ND ごとの交互の更新（ATA34_1 p.244）。

## 18. 実装（5-1 段 5c、2026-10-25：気象レーダー）

- 航法センサーのモジュールに、気象レーダーの操作のモデル `B747.34.wxr_model.lua` とグルー `B747.34.xt.wxr.lua` を足した（試験 `tests/nav/wxr_model_test.lua`・`wxr_module_test.lua`、X-Plane の `s45_wxr`）。§17 の計画のとおり。描画は X-Plane のレーダーのまま。
- パネル（570 型：FCOM p.1223–1224）の状態はモデルが持つ。3D の TILT・MAP GAIN・WX・WX+T・MAP・GCS が使う X-Plane のコマンド（`sim/instruments/EFIS_wxr_*`、両席）は `replace_command` でモデルへ。TFR・TEST・LR/T・RR/T のコマンドは通信のモジュールから航法センサーのモジュールへ移した（前はハンドラが空で、TEST は両側を X-Plane の TEST に固定するだけ、ゲインの 2 を 1 に戻すだけだった：NAV-79）。グルーは各 ND の内容を X-Plane の `EFIS_weather_mode`・`_tilt`・`_gain`・`_gcs`・`_stab`（左右）に書く。機体を読んだ直後は、X-Plane のレーダーに残っていたモード・チルト・ゲイン・GCS をパネルの初めの状態にする。
- R/T：EFIS パネルのどちらかの WXR で、LR/T・RR/T で選んだ R/T が入る（電源の無いときは L）。電源は L が AC bus 1、R が AC bus 2（推定）、X-Plane の `rel_wxr_radar` の故障でレーダーなし。安定化は、L の R/T なら機長の IRS 選択が L のとき IRU L、ほかは C、R の R/T なら副操縦士の選択が R のとき IRU R、ほかは C の姿勢（ATA34_1 p.242）。無効なら X-Plane の安定化を切る。
- モード：WX・WX+T・TEST はゲインが較正値、MAP は MAP GAIN のつまみ（右いっぱいが較正値、0 まで：つまみの幅は推定）。WX+T は、その側の ND のレンジが 40 nm より大きいと WX に変わる（戻しても WX のまま）。TFR はその側の ND に反対側のモード・チルト・ゲイン・GCS を出し、両側とも TFR だと TEST。TEST スイッチは R/T が動いていれば両 ND を TEST にし、その側のモードスイッチか EFIS の WXR を切ると戻る（側ごと：推定）。チルト・ゲインの 1 目盛りは X-Plane のコマンドと同じ 0.1（推定）。
- X-Plane のアンテナの走査を左右 90° に（`EFIS_weather_sector_width`・`antenna_limit`。X-Plane の初期値は 50°）。
- ND の注記（B747.61.xt.nd.lua）：WXR・WX+T・MAP・TEST、レーダーが止まっていれば無し（前は「RT」）、チルトは整数で +・−（前は +5.0）、TEST の間はチルトの欄を空ける。MAP・MAP CTR・VOR と APP の CTR でないものだけ（PLN と CTR の VOR・APP では出さない）。
- パネルの灯（照明のモジュールの `wxr/left|right/GCS・TFR・WX・WX_T・MAP`、`wxr/test`・`LR`・`RR`）を、モデルの新設 `wxr/lamp/sel[2]`・`gcs[2]`・`test`・`rt` から（R/T が動いているときだけ：パネルは R/T から給電、ATA34_1 p.210）。前は X-Plane のモードからで、LR/T は常に点灯の扱い。これらの灯を読む 3D の物体は見つからなかった。
- 合わせて、ND の航跡線の判定（fltInst02）を、CTR の押しボタンの位置（押している間だけ 1）から CTR の状態に、副操縦士の側を副操縦士の WXR に（DSP-21 の一部）。
- 作らなかったもの：§17 のとおり（PWS と TEST の PWS 試験、ND の WXR FAIL と原因・VAR・RANGE DISAGREE・RSTR INOP、ND ごとの交互の更新）。WXR FAIL と原因・ゲインの注記は段 5d で作った（§21）。
- X-Plane での確認（カスタム acf）：`s45_wxr` 49/49。EFIS の WXR で R/T が入り（両方切ると X-Plane のレーダーとパネルの灯が止まる）、WX（ゲイン 1.0、安定化、ND に WXR と +3）、チルト 10 目盛りで 1°（ND は整数の +4）、WX+T（40 nm）と 80 nm で WX、MAP と MAP GAIN 0.7（ND に MAP）、WX でゲインが戻る、GCS と灯、副操縦士の MAP を機長の TFR で、両側の TFR で TEST（X-Plane の試験の絵、ND に TEST、チルトの欄は空き）、TEST スイッチで両 ND、機長のモードでその側だけ戻る、RR/T、R の R/T の姿勢（IRS 選択 C で IRU C の故障なら安定化なし、R で戻る）、X-Plane の故障でレーダーなし（ND の注記なし）、PLN で注記なし。WX・MAP・TEST の ND を撮った。Log.txt に Lua の誤りなし。

## 19. 実装（5-1 段 5d、2026-10-25：PFD の TCAS RA の表示）

- パネルの変更が全範囲で承認なしでよくなった（利用者、2026-10-25）ので、値だけ作ってあった PFD の RA の表示（NAV-71）を描いた（FCOM p.1536–1537、p.1562）。
- モデル（`B747.34.tcas_model.lua`）：`pitch_lo`・`pitch_hi` を、今のピッチに足した角度から、機体シンボルからの角度に変えた。限界の昇降率と今の昇降率の経路角（asin(昇降率 / 真対気速度)）の差（推定：ATA34_2 p.46 は「RA のデータの関数」とだけ）。PFD はそれぞれの姿勢の上に描くので、機体シンボルからの差ならどの姿勢の源でも同じに描ける。新設 `tcas/pfd/vs_red`：RA の間、今の昇降率が赤の範囲（`vs_lo` 未満か `vs_hi` 超）にあれば 1（VS ポインタを赤に：FCOM p.1537）。
- パネル（道具 `docs/overhaul/tools/panel_pfd_tcas.lua`、絵 `make_pfd_tcas_images.ps1`。機長と副操縦士の PFD の外側と内側の 4 組。ACF_DIFF.md §5）：
  - 赤枠の RA のピッチ領域：上（下の辺の中ほどが浅く上へ切れ込み、その頂が境）と下（上の辺の頂点が境）。形は FCOM p.1536 の図を純正のピッチ目盛（10° = 68 px）に縮めた（線は 3 px）。その PFD のロールで姿勢と一緒に回るグループの中の pointer で、`pitch_hi`・`pitch_lo` を 613 px / 90°（姿勢の DEFLECT_PIX と同じ）で上下に動かし、±232 px（約 34°）で止める。pointer の CLIP（464 px 四方。回るグループの中では回った四角で切る）で PFD の外へ出さず、窓の外は純正のマスクが隠す。Bank Scale の後（その絵は姿勢表示の上を覆う空色の帯で、前に描くと赤枠の上が隠れた）、バンクの指針・横滑りの指標・機体シンボルの前に描く。
  - VSI の赤の範囲：目盛の刻みの列（幅 7 px）に、`vs_hi` より上と `vs_lo` より下を赤で。位置は目盛の刻み（0・500・1,000・1,500・2,000・4,000・6,000 fpm に 0・38.5・69・94.5・121・133.5・147 px）。選択した昇降率の指標のマスクの後に描くので、目盛の切れ込みの部分にも出る。
  - VS ポインタ：同じ形の赤のポインタを、`vs_red` が 1 のとき白の上に描く。
- 試験：モデル 123 件（相対の境、上下の領域、VS ポインタの赤と白）、モジュール 62 件。X-Plane の新しいシナリオ `s48_pfd_ra`（TESTING.md）。
- X-Plane での確認（カスタム acf）：`s48_pfd_ra`。X-Plane を起動し直した後の 3 回目（24/24、注意 2）で、上昇中の RA（X-Plane の CLIMB 系：赤は 1,500 fpm 未満）に下の赤枠（境は機体シンボルの少し上）、VSI の下の赤の範囲、赤い VS ポインタを機長と副操縦士の PFD で、水平の RA（X-Plane の MONITOR VERTICAL SPEED、DON'T CLIMB の予防 RA：赤は 0 fpm より上）に上の赤枠と上の赤の範囲、降下中の白い VS ポインタを撮った。このとき上の赤枠の上の方が Bank Scale の空色の帯に隠れたので、赤枠を Bank Scale の後に描くようにした。4 回目（18/19、注意 5）は上昇の区間で X-Plane が advisory を出さなかった（不合格の 1 つ）が、水平の RA で上の赤枠が姿勢表示の上端まで届くこと、上昇すると VS ポインタが赤になること、X-Plane が CLIMB に反転すると下の赤枠と下の赤の範囲に替わり、2,650 fpm で VS ポインタが白に戻ることを撮った。窓のマスクを外して赤枠を常に出した試験用の acf で、旋回中（バンク 20〜25°）に赤枠が姿勢と一緒に回ることと、切り抜きが赤枠の座標で ±232 px（PFD の外へ出ない）ことを確かめた。外から見た写真で機体の見た目が変わらないことを確かめた。Log.txt に Lua の誤りなし。

## 20. 実装（5-1 段 5d の続き、2026-10-25：トランスポンダのコード表示）

- 570 の操作盤のコード表示は、選んだトランスポンダ（ATC L・ATC R）とコードを出す（FCOM p.1218）。前のパネルは R を選ぶとコードの代わりに INOP の絵を出していた（NAV-67）。
- モデル（`B747.34.tcas_model.lua`）：操作盤とコード表示の電源 `panel_on`（AC standby bus か AC bus 2：ATA34_1 p.584）。グルーが新設 `laminar/B747/xpdr/panel_on` に書く。
- パネル（道具 `docs/overhaul/tools/panel_xpdr.lua`、絵 `make_xpdr_images.ps1`。ACF_DIFF.md §5）：コードは L・R どちらでも、`panel_on` が 1 のとき出す。INOP の絵の計器を、窓の左上の ATC L・ATC R（`Radios/atc_lr` の 2 コマ、XPDR スイッチで選ぶ。字は純正の無線の表示の橙）に替えた。窓とコードの位置は X-Plane のスクリーンショットで測った。
- 試験：モデル 125 件（電源の 2 本）、モジュール 65 件。X-Plane の新しいシナリオ `s49_xpdr_display`（6/6）：L・R の両方でコードが出て、窓の左上に ATC L・ATC R、R でもトランスポンダが働く（X-Plane のモード 7）。頭を中央の台の上へ動かして表示窓を真上から撮った。外から見た写真で機体の見た目が変わらないことを確かめた。

## 21. 実装（5-1 段 5d の続き、2026-10-25：ND の気象レーダーの故障とゲインの注記）

- 故障（ATA34_1 p.246、FCOM p.1155・p.1224）：モデル（`B747.34.wxr_model.lua`）が、R/T（選んだ R/T の電源なしと X-Plane の `rel_wxr_radar`：推定）、新設の故障 `wxr/fail[3]`（[0] アンテナ、[1] 操作盤、[2] 受信機の校正＝AGC）、安定化の IRU の姿勢から、故障の源を 1 つ選ぶ（RT、ANT、CONT、WEAK、ATT の順：推定）。R/T・アンテナ・操作盤は反射を出さず（X-Plane のモード 0）、その側の WXR が入っていれば ND に WXR FAIL。WEAK・ATT は反射を残す（WEAK が ATT より先）。TEST は R/T が動けば走り、チルトの欄に故障の源を出す（FCOM p.1224）。
- ゲイン（推定）：MAP で、MAP GAIN のつまみが較正の止まりなら CAL（FCOM p.1155 の記号）、それより下なら VAR（ATA34_1 p.244。ただし別の操作盤の型の記述）。WX・WX+T（自動のゲイン）では出さない（FCOM p.1013 の図は WXR とチルトだけ）。
- グルーは各 ND の注記の状態を新設 `wxr/nd_fail[2]`・`nd_fault[2]`・`nd_msg[2]`・`nd_gain[2]` に書き、ND のモジュール（`B747.61.xt.nd.lua`）が 3 行と色を作る：1 行目はモード（青）か WXR（琥珀）、2 行目はチルト（青）、FAIL（琥珀）、TEST の故障の源（琥珀）、3 行目は WEAK・ATT（琥珀）か CAL・VAR（青）。新設 `nd/capt|fo/text/wxr3`（3 行目）と `text/wxr_color[3]`（0 なし、1 青、2 琥珀）。その側の EFIS の WXR が切れていれば何も出さない（WXR FAIL も消える：FCOM p.1040）。
- パネル（道具 `docs/overhaul/tools/panel_nd_wxr.lua`。ACF_DIFF.md §5）：各 ND の 2 行の青の文字の表示条件を `wxr_color[0]`・`[1]` が 1 に、同じ位置に琥珀の写し（`wxr_color` が 2）、チルトの 20 px 下に 3 行目（青と琥珀）。
- 試験：モデル 80 件（故障の源と WXR FAIL、TEST、WEAK と ATT、CAL と VAR）、モジュール 67 件。X-Plane の新しいシナリオ `s50_wxr_faults`（30/30）：WX のモードとチルトの青、MAP の CAL と VAR、アンテナの故障で WXR FAIL（琥珀、反射なし：故障を入れた直後は前の走査の画が少し残る）と TEST の ANT、操作盤の故障で WXR FAIL、ゲイン制御の故障で WEAK、IRU L の故障で ATT（WEAK が先）、X-Plane のレーダーの故障で WXR FAIL とパネルの灯の消灯。ND を撮った。外から見た写真で機体の見た目が変わらないことを確かめた。Log.txt に Lua の誤りなし。
- 残り：WXR RANGE DISAGREE・MAP/WXR RANGE DISAGREE・RSTR INOP（§3.11）、PWS、ND ごとの交互の更新。

## 22. ILS アンテナの切替の故障（2026-11-04：故障の窓のため）

- 新しいモデル `B747.34.ils_ant_model.lua` とグルー `B747.34.xt.ils.lua`（航法のモジュールが読む）。新しい dataref（1 で故障。init `B747.34.nav`）：`laminar/B747/ils/fail/loc_antenna[3]`・`fail/gs_antenna[3]`（受信機 L・C・R の VOR/LOC と G/S の relay が動かない）。
- relay の指令（ATA34_1 p.482–492）：VOR/LOC の relay は、空中で FCC が APP/LOC でないとき尾翼の VOR アンテナ、それ以外は機首の LOC アンテナ。G/S の relay は、前脚が down & locked でないとき capture アンテナ、down & locked で track アンテナ。FCC の APP/LOC は FMA（LOC の arm か engage、ROLLOUT）で、3 台の FCC に同じ（シムの AFDS は 1 つ：推定）。
- EIU は relay の位置と指令を比べ、食い違えば STATUS LOC ANTENNA L/C/R・G/S ANTENNA L/C/R（新しい 148〜153）、同じ種類で 2 つ以上なら ILS ANTENNA（caution 47、beeper）（ATA34_1 p.478、FCOM p.1429）。固着した relay はその位置のままなので、巡航で入れると、進入で LOC を arm するか脚を下ろしたときに出る。
- 受信機はもう一方のアンテナで受け続ける。どれだけ悪くなるかは資料に無いので、信号には何もしない（推定）。
- 試験：新しい回帰 `ils_ant_model_test`（18 件）、`ils_ant_module_test`（21 件）。
- X-Plane（カスタム acf、2026-11-04）：新しい `s248_ils_antenna` 15/15（成田の南東 3,000 ft の空中：G/S の relay L・C と LOC の relay R を固着させても、脚上げのままでは何も出ない。脚を下ろすと前脚の down & locked（16 秒）で STATUS G/S ANTENNA L・C と caution ILS ANTENNA、LOC を押すと STATUS LOC ANTENNA R、直すと消える。主 EICAS の写真）。Log.txt に Lua の誤りなし。

## 23. GPWS の高度コールの再 arm（2026-11-20、利用者の問い）

- 利用者の問い「egpwsの電波高度コールって一回鳴った高度コールはもうならないって仕様なの？」：仕様どおり。資料は「mode 6 のコールは 1 回だけ鳴る。もう一度鳴らすには電波高度 1,000 ft を超えて上がる」（ATA34_2 p.180 の Mode 6 Reset、p.183）。p.180 のコールの一覧には MINIMUMS も入っている。
- コールの組は §14 のとおり 405 の組のまま（2026-10-25 の利用者の決定。EFFECTIVITY_405.md の「もう 405 のもの」）。FCOM では 109 は 100・50・30・10 だけで、minimums の声と BANK ANGLE の記述が無い。570 は 500（G/S か LOC を受けていないか、2 dot より外のときだけ）・100・50・40・30・20・10 と MINIMUMS だけ（FCOM p.1574–1578）。
- 直したこと（利用者の「直す」。`B747.34.gpws_model.lua` の `CALLOUT_RESET_FT`）：
  - 500〜10 ft のコール：前は 1,100 ft（max(1,000 ft, その高さ) + 100 ft）を超えるまで再び鳴らなかった → 1,000 ft を超えたら（資料どおり）。1,000 ft と 2,500 ft のコールは、今までどおりその高さ + 100 ft（水平飛行で繰り返さないため：推定）。
  - APPROACHING MINIMUMS・MINIMUMS：前は minimums + 180 ft を超えると（1,000 ft より下でも）再び arm し、minimums を入れている間だけ arm した → 1,000 ft を超えたら、minimums の有無によらず arm（資料どおり）。minimums を入れているときは、minimums + 180 ft より上であることも要る（高い MDA で繰り返さないため：推定、前の値）。
  - 変わる所：1,000〜1,100 ft までの復行や場周の後も、500 ft から下が鳴る。1,000 ft より下の復行（例 900 ft）の後は minimums のコールが鳴らない（前は minimums + 180 ft で再び arm した）。1,000 ft より上で arm していれば、minimums を下で入れても鳴る（前は minimums + 180 ft より上で入れたときだけ）。
- 試験：`gpws_model_test` に 8 件（900・1,050・1,150 ft の復行、minimums、下で入れた minimums）、計 91 件。`gpws_module_test` 42 件は変わらず。
- X-Plane（カスタム acf、2026-11-20）：新しい `s345_gpws_callout_rearm` 34/0。3,000 ft・230 kt の空中開始からフラップ 30・150 kt で 1,500 ft に降り（TWENTY FIVE HUNDRED）、DH 700 ft（RADIO）。(1) 400 ft まで降りて ONE THOUSAND・APPROACHING MINIMUMS・MINIMUMS・FIVE HUNDRED。(2) 950 ft（DH + 180 より上、1,000 ft より下）へ上がって 400 ft に降りると何も鳴らない（前は minimums が鳴った）。(3) 1,060 ft（1,000 と 1,100 の間）へ上がって降りると APPROACHING MINIMUMS・MINIMUMS・FIVE HUNDRED が鳴り、ONE THOUSAND は鳴らない（前は FIVE HUNDRED も鳴らなかった）。最初の回（160 kt・フラップ上げの空中開始で電波高度 590 ft まで沈んだ、捕捉の 10 秒後に上昇が残っていた）はシナリオの組み方の誤りで、s43 と同じ開始と「昇降率 ±100 fpm まで待つ」に作り直した。`s43_gpws` 47/0（注意 3 件は 11-04 の回と同じ mode 1 の SINK RATE・PULL UP・master WARNING）。

## 24. TCAS の自機の昇降率を IRU の慣性の昇降率に（2026-11-24：段 4 のレビューの NAV-5。利用者の決定「勧めどおり全部」。worktree `D:/b747_cd_fix`）

- 指摘：TCAS の自機の昇降率（`B747.34.xt.tcas.lua` の `own_vs`。PFD の RA の帯で、針を赤にするかどうか）が、X-Plane の `sim/flightmodel/position/vh_ind_fpm` だった。これは機長の静圧系に従うので、静圧孔が詰まると 0 になる。
- 資料：ATA34_2 p.17（34-45 Page 15）の TCAS の入力に、昇降率の源は書いていない。
- 直し（**推定**）：AFDS と同じ IRU の慣性の昇降率（`B747.70.xt.autopilot.lua` の `B747_afds_ivs`、65b5caf7）。
  - X-Plane の local の y の速度に、地球の丸みに沿った水平の速度の項を足す（上向きのベクトル (x/R, 1, z/R) の 1 次）。
  - TCAS は別のプラグイン（xtlua）なので、同じ式を置いた。
- 試験：`tests/nav/tcas_module_test.lua`（67 件）。降下を慣性の速度（`local_vy`）で作り、VSI が 0 でも針が白になる。直す前のコードでは 2 件が落ちる。
- 範囲の外（未確認）：`B747.34.xt.gpws.lua:15` も `vh_ind_fpm` を「inertial」として使っている（読む役の指摘）。→ 2026-12-19 に直した（§32）。

## 25. ADC の気圧補正を X-Plane の高度計の則に（2026-11-24：段 4 のレビューの NAV-4。利用者の決定「勧めどおり全部」＝先に測る。worktree `D:/b747_cd_fix`）

- 指摘：`B747.34.airdata_model.lua` の気圧補正（`baro_alt`・`pressure_alt`）は標準大気の式。資料は無い。X-Plane の高度計の則を先に測り、同じなら指摘なし、違えば合わせる（読み役の勧め、`D:\b747_review\cd_check\memo_fmc.md`）。
- 測り：`tests/flight/measure/nav4_baro_law`（2026-11-24 19:23、RJAA の地上、気圧高度 135.3 ft）。機長・副操縦士の気圧の設定を 10 秒ずつ置いた。
  - 29.92 で 134.2 ft、30.92 で 1,049.2 ft、28.92 で −780.8 ft、31.92 で 1,964.2 ft（機長・副操縦士・ADC の機長の出力とも同じ）。
  - X-Plane の高度計は直線：1 inHg あたり 915 ft、基準は 29.92126 inHg（1013.25 hPa）。標準大気の式なら +905 ft と −943 ft（上下で違う）、上空ではもっと大きい。
- 前の形の誤り：ADC は X-Plane の高度計の値から標準大気の式で気圧高度に戻していた。
  - 設定どおりに戻すので、同じ設定での表示は X-Plane と同じだった。
  - 気圧高度そのものが、地上で 1 inHg 外れると約 +9 ft、2 inHg で約 +53 ft、上空ではもっとずれた。
  - これは、別の ADC を別の設定で出すとき（表示の元の切り替え）と、ADC C のマッハと昇降率に響いていた。
- 直し：`baro_alt` と `pressure_alt` を X-Plane の則（`M.FT_PER_INHG` 915、`M.STD_INHG` からの直線）にした。実機の ADC の補正の式は入力の則とは別のもので、資料も無い。表示は今までどおり、同じ設定なら X-Plane の高度計と同じ。
- 試験：
  - `tests/nav/airdata_model_test.lua`（57 件）：測った 4 点。`baro_alt(135.32, 設定)` が X-Plane の値と ±0.05 ft で合い、そこから気圧高度に戻ることを確かめる。
  - 壊し方の一覧は `tests/tools/mutations/airdata_baro.lua`（5 個）。

## 26. ILS の電波の届く範囲（2026-12-15、利用者の「ILS に進む」）

- 前の形：受信機の信号は X-Plane のまま（§22 はアンテナの切替だけ）。
  - X-Plane の LOC は、コースから約 17.6° の外で信号の印（`navN_display_horizontal`）が 0 になり、偏位も 0 に戻る。扇に戻る所では、印が 1 になってから針が 0 から全振れへ時定数約 0.25 秒で動く（1.1 秒で 2.47 ドット）。測り：`tests/flight/measure/ils_sector_edge`（2026-11-25 00:08。RJAA 16R の中心線の約 15 NM を東へ横切って戻った。2026-12-15 に記録から読み直した）。
  - X-Plane の G/S には方位の制限が無い（s425 で、コースから 24°・3.3 NM の本物の G/S を捕捉した）。
  - そのため s425 の 2 回目の進入（2026-11-24 22:48）で、A/P がコースから 20° の外で LOC を、また外へ出た所で偏位 0 の G/S を捕捉し、滑走路の東 2.2 NM の地面まで降りた（PROGRESS の「まだ」にあった項目）。
- 資料：
  - _ref に ILS の電波の届く範囲は無い（FCOM・ATA34 は受信機と表示だけ）。外部の規格 ICAO Annex 10 Vol I（第 5 版、Amendment 74）を使う。写しはリポジトリの外の `D:\b747_review\ils_build\icao\`（出所 https://antena.fe.uni-lj.si/literatura/Razno/Avionika/ils/ILS_ICAO_Annex10.pdf）。
    - LOC の範囲（3.1.3.3.1）：コースから ±10° で 25 NM、10〜35° で 17 NM、±35° の外は「設けるなら」10 NM。
    - LOC の偏位（3.1.3.7.4）：直線の部分の外から ±10° まで DDM は 0.180 以上、±10〜35° は 0.155（全振れ）以上。
    - G/S の範囲（3.1.5.3.1）：コースの左右 8°、10 NM 以上、高さは 0.45θ〜1.75θ。
  - バックコース：スタンバイの表示の BCRS（B/CRS）は、バックコースの進入で LOC の向きを逆にする（FCOM p.1049、p.1054）。つまり受信機はバックコースの電波を受ける。規格はバックコースの範囲を局に任せている。
  - FCOM p.1241 の FMC の LOC の更新（前のコース 20 NM・後ろ 12 NM・25°）は FMC の使い方で、電波の範囲ではないので使わない。
- 作り：
  - ブリッジ `b747_fms_bridge` の新しい `ils_stn.c`（受信機が同調している局）：
    - X-Plane の航法データの ILS と LOC を、起動の後に一度だけ表に読む（1 フレームに 1,000 件）。
    - 受信機（X-Plane の NAV 1・2）ごとに、周波数が変わった時と 2 秒ごと（1 フレームに 1 台）に局を選ぶ。その周波数で、機体がその前（コースから 90° の内、40 NM の内）にある局のうち一番近いもの、無ければ一番近いもの。`Custom Data/earth_nav.dat` の LOC 4,421 件には、同じ空港で同じ周波数の向かい合う LOC が 278 組ある（KORD 27R/9L 111.75、KMSP 35/17 など）。近さだけでは、進入の向きの局を取り違える。
    - 航法データの LOC の向きの欄は「磁方位 × 360 ＋ 真方位」（RJAA 16R の IKF は 56669.622：157° と 149.622°）なので、360 の余りを真のコースにする。
    - 出力（float の 2 要素、読むだけ）：`laminar/B747/ils/stn/found|freq|lat|lon|crs`。局が変わると Log.txt に 1 行書く。
  - モデル `B747.34.ils_rx_model.lua` とグルー `B747.34.xt.ils.lua`（航法のモジュール）：受信機ごとに、局のアンテナから見た機体の向き（コースからの角度。コースの左が正で、X-Plane の偏位と同じ符号）と距離で決める。
    - アンテナの後ろ（コースから 90° の外）：LOC は X-Plane のまま（バックコース）。G/S は無し（G/S の範囲は前だけ：3.1.5.3.1）。X-Plane の G/S には制限が無く、X-Plane の 1 回目（下）では、AFDS が 16R の LOC のアンテナの 3.3 NM 後ろでそれを捕捉した。
    - コースから 10° の内・25 NM の内：X-Plane の信号と偏位。
    - 10〜35° で 17 NM の内：偏位は全振れ（コースのどちら側かで ±2.5 ドット）で、X-Plane の信号が無くても有効。ただし、受信機に電源（`avionics_on`・`navN_power`）があり、X-Plane の故障（`rel_navN`・`rel_loc`）が無く、同調から 1.5 秒たっているとき。
    - アンテナの前のほか：LOC なし。
    - G/S：アンテナの前では、コースから 8° の内で、X-Plane の G/S があるときだけ。距離と高さは X-Plane のまま。
    - 捉え直し：X-Plane の信号が 1 秒以上消えた後と最初は、信号が戻ってから 1.5 秒待って使う（X-Plane の針が 0 から動く所を使わない）。同調し直すと、LOC・G/S とも 1.5 秒待つ。1 秒より短い消え方（X-Plane の印のちらつき）は待たない。AFDS は、1 秒続いた喪失を LOC の喪失とする（`NCD_CONFIRM_S`）。
    - 局が分からないとき（ブリッジが無い、その周波数に局が無い）：X-Plane のまま。捉え直しは入れる。
    - 出力（init `B747.34.nav`）：`laminar/B747/ils/rx/loc_lost|loc_full|gs_lost|off_deg|dist_nm[2]`。0 は「X-Plane のまま」の意味なので、ブリッジが無いときや起動の途中は前と同じ。
  - 使う所は、X-Plane の信号にこの出力を重ねる。
    - LOC の有効：全振れ、または「同じフレームの X-Plane の印があり、lost でない」。偏位は、全振れなら ±2.5、ほかは X-Plane の値。
    - G/S の有効：X-Plane の `display_vertical` があり、旗が無く、gs_lost でない。
    - AFDS（`B747.70.xt.autopilot.lua`：LOC と G/S の有効、捕捉、偏位、mode の喪失、受信機どうしの比較）、PFD と ND（`B747.60.xt.displays.lua`）、GPWS の mode 5（`B747.34.xt.gpws.lua`）。
    - GPWS は X-Plane の G/S の旗（`nav1_flag_glideslope`）も新しく見る。前は `display_vertical` だけを見ていた。X-Plane は局の無い ILS の周波数でもこれを 1 のままにするので、G/S があることになっていた（前からの穴）。
  - AFDS の LOC の捕捉（`B747.70.afds_roll_model.lua` の `loc_capture`、X-Plane の 1 回目から）：偏位が目盛りの端（2.45 ドット以上）のときは捕捉しない。
    - 端の値は 2 つある。X-Plane の針は 2.5 ドットで止まる（s425 の 2026-11-24 の記録で 6,769 行が 2.5）。モデルは 10〜35° を全振れの 2.5 にする。規格もそこの DDM は「全振れ以上」と下の限りしか決めていない（3.1.3.7.4）。どちらも、ビームまでの距離を持たない。
    - 捕捉の式（ATA22 p.290：対地速度・進入角・偏位から）は、偏位を電波高度からの距離（3° の G/S に乗っていると見る：ATA22 p.358）で横の距離にする。17 NM・1,541 ft では、この距離が 6.5 NM になる。2.5 ドットは 740 m と見え、45°・185 kt の旋回に要る 849 m の内なので捕捉した。そのあと、LOC の法則も同じ 740 m を見て浅い角度で寄せ、コースに入る前にアンテナを越えた。
    - 実機の受信機は DDM を全振れの先まで送る。端で止まった値を測りとして使わないのは、X-Plane とモデルに合わせた推定。最近の 25 本の記録（自動着陸ほか）では、捕捉したときの X-Plane の針はどれも 1.3 ドット以下だった。この直しで、それらの捕捉は変わらない。
  - 他のプラグインの dataref の読みは 1 フレーム遅れる（前のフレームに取った値）。そこで、X-Plane の信号が消えている間もモデルは lost を 1 にし、使う所は同じフレームの X-Plane の印と AND する。これで、信号の出入りのどちらの縁でも遅れが出ない。
- 推定（資料に無い所）：
  - 規格の距離（25 NM・17 NM）は最低の値で、実際の局はもっと遠くまで届くことがある。それを限りにした。
  - コースから 35° の外は届かないとした（規格は「設けるなら」）。
  - X-Plane の信号から全振れに切り替える角度を 10° にした。X-Plane の針は数度の外でもう全振れなので、表示は続く。
  - G/S の 8° は、G/S のアンテナ（滑走路の横）でなく、LOC のアンテナから見た角度にした。G/S のアンテナから見ると、進入端の近くで扇が狭くなりすぎる。
  - アンテナの後ろの G/S は無いとした（規格の範囲の外）。
  - 捉え直しの 1.5 秒と 1 秒。
  - AFDS が目盛りの端（2.45 ドット以上）で LOC を捕捉しないこと。
- 試験（回帰）：
  - C：`ils_stn_test.c` 23 件。静的試験 `bridge_ils_stn_test.lua`（26 件）の中で gcc でビルドして回す。向きの欄の読み方、16R の東西と後ろの幾何、KORD のような同じ周波数の組の選び方、更新の間隔を見る。
  - Lua：
    - 新しい `ils_rx_model_test` 49 件：2026-11-25 の測りの点、距離の限り、捉え直しの時間、同調し直し、s425 の戻り、アンテナの後ろの G/S なし。
    - 新しい `ils_rx_module_test` 26 件：受け渡し、電源と故障、ブリッジが無いとき（XTLua は無い dataref に表でなく 0 を返す。添字を付けるとプラグインが止まるので、型を見る）。
    - `afds_glue_test` 300 件：範囲の外の X-Plane の 0.8 ドットは捕捉しない。s509 の 45°・185 kt・1,541 ft では、全振れでも X-Plane の 2.5 ドットでも捕捉しない。全振れの間は、X-Plane の信号が 2 秒無くても LOC の失敗にならない。
    - `afds_roll_model_test` 111 件：目盛りの端（2.5 ドット）は左右とも捕捉しない。2.44 ドットでは捕捉する。
    - `display_module_test` 264 件、`gpws_module_test` 48 件（G/S の旗、範囲の外で鳴らない、捉え直し）。
  - 壊して確かめた：AFDS が全振れを有効と見ないようにすると、また lost を見ないようにすると、新しい項目が落ちる。目盛りの端の捕捉を前の式に戻すと、結線の試験 2 件とモデルの試験 3 件が落ちる。
  - 全体：構文 746 ファイル、回帰 362 本が合格（`tests/static/sim_datarefs.tsv` に `nav1_power`・`nav2_power` を足した）。
  - ブリッジは警告なしでビルドできる（試しの出力はリポジトリの外）。
- X-Plane（カスタム acf）：新しい `s509_ils_coverage`、`s106_afds_loc`、`s425_ga_reapproach` を回す。
  - s509：RJAA 16R の中心線の東 11 NM・アンテナから 23 NM（コースから 28°）から、コースへ 45° で入る。17 NM の外は LOC なし、17 NM の内・10〜35° は全振れ、10° の内まで LOC を捕捉しない、8° の外は G/S なし、を見る。
  - 1 回目（2026-12-15 11:53〜12:14。利用者の「進めて」「止めて回して」で、NVIDIA Overlay を止め、キットの下限を 5 GB に下げた。ブリッジの `64/win.xpl` は 11:15 に入れた）：
    - ブリッジ：X-Plane から LOC を 4,357 件読んだ（0.2〜0.4 ms。ファイルの数え方の 4,421 とは少し違う）。16R の IKF は 149.62、34L の IYQ は 329.62 の真のコースに読んだ。
    - s509 は 26 合格・6 不合格。局の読み、17 NM の外の LOC なし、全振れ、PFD の 2.5 ドットと中抜きの指針は合った。AFDS は 17 NM に入ったところ（コースから 21°）で、全振れのまま LOC を捕捉した（上の「AFDS の LOC の捕捉」）。浅い角度のまま LOC のアンテナを越え、後ろ 3.3 NM で X-Plane の G/S を捕捉した。
    - s106 は 20 合格・0 不合格。s425 は流していない。XTLua のエラーは無し。
    - → 2 点を直した：目盛りの端で捕捉しない、アンテナの後ろの G/S なし。s509 には「捕捉は針が端から離れてから」の確認を足した。
  - 2 回目（2026-12-15 12:24〜。X-Plane は A330 のセッションの fa3 の後に戻った）：
    - s509 は 33 合格・0 不合格・1 警告。
      - 17 NM の内に入っても、X-Plane の扇の端を越えても、10° の内に入っても、目盛りの端の間は捕捉しなかった。X-Plane の針が 2.31 ドットになったところ（コースから 2.6°）で LOC を捕捉した。
      - 捕捉の後は 25° のバンクで曲がり、反対側へ 0.51 ドット（約 0.7°）行き過ぎてから戻った。45° で入り、針が端から離れてすぐに捕捉したため。
      - G/S は 8° の内に入ってから来た。捕捉したのはコースから 0.16° の所。
      - 警告：コースから 12°（LOC のアンテナから 12.2 NM、1,385 ft）で、X-Plane の G/S の旗が 1 だった。G/S のアンテナから約 10 NM で、仰角は約 1.2°。規格の下の縁 0.45θ（1.35°）より下で、約 8.7 NM（約 1.36°）で旗が 0 になった。X-Plane の G/S は、方位の制限は無いが、下の縁はあるらしい。
    - s106 は 20 合格・0 不合格。
    - s425 は 17 合格・0 不合格。2 回目の進入（16R）は、コースから 7.1° の内（LOC のアンテナから 18.7〜14 NM）で回って入った。ずっと X-Plane の信号の区域だった。X-Plane の針が 1.31 ドットの所（コースから 1.5°、14.1 NM）で LOC を捕捉し、自動着陸まで行った。11-24 に合格した回（1.311 ドット）と同じ。
    - 3 本とも、ブリッジは LOC を 4,357 件読み、XTLua のエラーは無かった。
    - soft ride：A330 の後に 1 だった。切り替えのコマンドを 3 回送っても、書き込める `sim/cockpit/warnings/annunciators/autopilot_soft_ride` に 0 を書いても、1 のままだった。747 を読み込み、キットが 2 回目の空中開始をした後は 0 だった。747 は X-Plane のサーボを使わない（`sim/cockpit2/autopilot/servos_on` は 0）。

## 27. 予備計器の独立（2026-12-15、利用者の「3 つ目に進む」：GAP NAV-14）

- 前の形（§2.3・§7 の NAV-14）：3D の予備計器（`Cockpit_Panel.obj`）が、機長の計器と X-Plane の AHRS を読んでいた。
  - 予備の速度計は機長が選んだ ADC の速度（`laminar/B747/gauges/indicators/airspeed_kts_pilot`）。
  - 予備の高度計は X-Plane の機長側の高度と機長の気圧設定。hPa の窓は機長の気圧の hPa（`laminar/B747/altimeter/baro_hectopascal`）。
  - 予備の気圧ノブ（`747-400_cockpit.obj`）は X-Plane の `sim/instruments/barometer_up/down` で、機長の気圧を変えていた。
  - 予備の姿勢儀は X-Plane の AHRS（`roll_AHARS_deg_pilot`・`pitch_AHARS_deg_pilot`）。電源も旗もケージも無かった。
- 資料：
  - FCOM p.1053–1056 (10.10.91–94)：109・405 の予備計器。
    - 姿勢儀は「独立の姿勢の源」。GYRO 旗、ケージ（引くと水平線を飛行機の印に合わせる）、APP の切り替え（左の ILS、B/CRS）と G/P・LAT の旗。
    - 速度計は AUX 1 のピトーと alternate の静圧。未補正の速度。
    - 高度計は alternate の静圧。未補正の気圧高度。自分の BARO ノブと、hPa・inHg の 2 つの窓。
  - ATA34_1 p.74–80 (34-13)：
    - 速度計は 60〜450 kt。旗なし。電源は照明だけ（p.80）。
    - 高度計は −1,000〜50,000 ft のドラム。針は 20 ft の刻み。BARO は 22.00〜31.99 inHg と 745〜1084 hPa の 2 つの窓。旗なし（p.78）。
    - 高度計の vibrator（28 V DC）が無いと、針が固着して誤った指示になる（p.78）。CB は P7（p.74）。
  - ATA34_2 p.244–252 (34-24)：予備の姿勢儀。
    - 電源は主電池のバス（main battery bus）の 28 V DC（p.244、p.248）。インバータで 20 V AC・400 Hz にしてジャイロのモーターへ。
    - 電流の監視で、ジャイロの電源が正しくないと GYRO 旗が出る（p.252）。
    - 表示はピッチ +107°・−63°、ロール 360°（p.244、p.250）。
    - 立ち直り：電源を入れると自動で毎分 3°（p.250、p.252）。手で：30 秒回してからケージを引いて数秒持つと、ピッチ 0・ロール 0 になる（p.250。p.252 は「数秒で」）。
    - ロータは 18,000 rpm。電源を切ってから止まるまで約 9 分（p.252）。
  - MMEL p.207・p.210：予備の高度計の vibrator、予備の姿勢儀と ILS の表示は別の項目（系統の作りの手がかり）。
  - 570（GE）は予備計器の代わりに ISFD（FCOM p.1049–1052）。この機体の 3D は 109・405 の予備計器なので、エンジンの型式によらずこの予備計器にした（ISFD の 3D は無い）。
- 作り：
  - 3D（2026-12-15 の利用者の「OBJが読むdatarefの変更もやっていいよ」）。形は変えず、読む dataref とコマンドだけを替えた。
    - `objects/747_cockpit/Cockpit_Panel.obj` の 16 行：
      - 32047（気圧ノブの回り）と 32215・32233・32261・32289（inHg の窓）：`barometer_setting_in_hg_pilot` → `barometer_setting_in_hg_stby`。
      - 32084（速度計の針）：`laminar/B747/gauges/indicators/airspeed_kts_pilot` → `sim/cockpit2/gauges/indicators/airspeed_kts_stby`。
      - 32100・32102（姿勢儀の球のロールとピッチ）：X-Plane の AHRS → `laminar/B747/flt_inst/stby/att_roll_deg`・`att_pitch_deg`。
      - 32126・32143・32171・32197（高度計のドラムと針）：`altitude_ft_pilot` → `altitude_ft_stby`。
      - 32317・32345・32373・32401（hPa の窓）：`laminar/B747/altimeter/baro_hectopascal` → `laminar/B747/flt_inst/stby/baro_hpa`。
    - `747-400_cockpit.obj` の 1 行（23167、予備の気圧ノブ）：`sim/instruments/barometer_up/down` → `barometer_stby_up/down`。ノブの位置（−0.202, 2.572, 4.849）が、パネルの気圧ノブの回りの中心（−0.202, 2.570, 4.843）と合うことを確かめた。
    - 変更前は `D:\747-400-local-assets\backup_20261215_stby\`。同じ変更を非公開の `Gakugaku87/747-400-assets` に入れた（この作業ツリーでは 2 つとも skip-worktree で、コミットしない）。
    - 古い 3D のままでも、前と同じに動く（`baro_hectopascal` などは残してある）。新しい 3D は新しいコードが要る（`flt_inst/stby/*` が無いと球が 0 のまま）。
  - 速度計と高度計：X-Plane の予備のピトー静圧（AUX 1 と alternate の代わり）と、X-Plane の予備の気圧設定をそのまま読む。機械式なので、コードは間に入れない（フレームの遅れも無い）。X-Plane の予備のピトー静圧は、§11 のとおり ADC C も使っている（X-Plane には 3 系統しかない：推定）。予備のピトーと静圧の加熱は、防氷の系統が入れている（`B747.50.xt.antiice.lua`）。
  - hPa の窓：予備の気圧の inHg × 33.8639 を整数に丸めて `flt_inst/stby/baro_hpa` に書く（2 つの窓は歯車で一緒に回る：p.78）。
  - 姿勢儀：モデル `B747.34.stby_model.lua` とグルー `B747.34.xt.stby.lua`（航法センサーのモジュール `B747.34.xt.nav`）。
    - 入力：主電池のバス（`laminar/B747/electrical/bus/bat_main`）、故障（`flt_inst/stby/fail/att`）、ケージ（コマンド `flt_inst/stby/att_cage`、押している間）、X-Plane の真の姿勢（`true_theta`・`true_phi`・`true_psi`）、緯度、対地速度と航跡。時間は X-Plane の時計で、一時停止の間は進めない。
    - ジャイロの傾き（真の鉛直からのずれ）を、北と東の軸まわりの 2 つの角で持つ。表示は真の姿勢にこのずれを足したもの（ケースのピッチとロールに分けるのは機首の向きで）。
    - 電源があれば、ずれをピッチとロールそれぞれ毎分 3° で 0 に近づける。30 秒回した後のケージは、球をケースに対して 0・0 へ（毎秒 20°：推定）。
    - 電源が無い（主電池のバスが無い、または故障）と GYRO 旗。ロータは 540 秒で止まる。回っている間は軸を空間に保つので、機体の姿勢に付いていく。ずれは地球の自転（北の軸まわりに最大で毎時約 15°）と移動（480 kt で毎時約 8°）の分だけ増える。
    - ロータが止まると、球はケースの中でその位置のまま（機体と一緒に動く）。次に電源が入ると、そこから毎分 3° で立ち直る。
    - 飛行の始め：エンジンが回っていれば（空中開始も）、回って立ち直った状態から。止まっていれば（cold & dark）、球はケースに対して水平（推定）。
    - 出力：`flt_inst/stby/att_pitch_deg`・`att_roll_deg`（3D の球）、`att_flag`（GYRO 旗：3D に旗は無い）、`att_rotor`（ロータの回転、0〜1）。
  - 故障の窓（`failures.txt` の 34 章、新しい群 STANDBY INSTRUMENTS）：STANDBY ATTITUDE GYRO（私たちの故障）、PITOT STANDBY (AUX) BLOCKED と STATIC STANDBY (ALTERNATE) BLOCKED（X-Plane の `rel_pitot_stby`・`rel_static_stby`。ADC C にも効く）。
  - `INTERFACES.tsv` に、3D が読む新しい 3 つ（`att_pitch_deg`・`att_roll_deg`・`baro_hpa`）を足した。
- 推定（資料に無い）：
  - ロータの回り始めの時間（60 秒。電源を少しだけ入れて切ったときの止まるまでの時間だけに効く）。
  - ケージの速さ（毎秒 20°。資料は「数秒」）。30 秒より前のケージは効かない。
  - 立ち直りは真の鉛直へ（旋回中の誤差も、立ち直りの切り離しも無い）。
  - 回っているロータは、速さによらず軸を保つ。止まった球はケースの中で動かない。cold & dark の球は水平。
  - X-Plane の予備のピトー静圧を、予備計器と ADC C で共用（§11）。
- 作らなかったもの：
  - GYRO 旗、ケージのノブ、APP の切り替えと ILS の指針、G/P・LAT の旗（3D に形が無い。ケージはコマンドだけ）。
  - 高度計の vibrator（どれだけ固着するかの資料が無い）。照明の 5 V AC。
  - 570 の ISFD（3D が無い）。
- 試験：
  - `tests/nav/stby_model_test.lua`（36 項目）：電源と旗、毎分 3° の立ち直り、30 秒の後のケージ、9 分で止まるロータ、見かけのずれ、止まった球、向きを変えたときのずれの分かれ方、ロールの ±180°。
  - `tests/nav/stby_module_test.lua`（24 項目）：主電池のバス、故障、一時停止、ケージのコマンド、hPa の窓、cold & dark。
  - 改変して落ちることを確かめた：故障を見ない（モデル 8 項目・モジュール 2 項目が落ちる）、立ち直りを毎分 6°（7 項目）、ケージを 30 秒より前でも効かせる（1 項目）。
  - `bash tests/run.sh` は 364 本すべて合格（25,214 項目）。構文の検査は 750 ファイルで誤りなし。
- X-Plane（カスタム acf、2026-12-15 17:41〜17:49、利用者の「流して」）：新しい `s510_standby_instruments` は 31 合格・0 不合格。Lua のエラーなし。
  - 前に X-Plane を起動し直した（17:32〜17:40）。commit の空きが 4.9 GB で、キットの下限 8 GB を下回ったため。流したときの下限は 5 GB。
  - 巡航（10,000 ft、250 kt、270 t）：主電池のバス 1、旗 0、ロータ 1。球はピッチ 4.66°（真の 4.66°）、ロール −0.01°。予備の速度計は 250.25 kt（機長も 250.25 kt）。
  - 気圧：
    - 両方 29.92 のとき、hPa の窓は 1013、予備の高度は 9,922 ft（機長と 0.1 ft 差）。
    - 機長だけ 30.42 にすると、予備は 29.92・9,922 ft のまま、機長は 10,357 ft（+434 ft）。
    - 予備のノブを 5 回上げると、予備は 29.97・1015 hPa、機長は 30.42 のまま。
  - 旋回（ロール 23.5°）：球のロール 23.53°、ピッチ 4.79°。どちらも真の値の 0.5° の内。
  - ケージ：押すと球は 0.02°・−0.01°（水平）。20 秒後のピッチは 1.08°（毎分 3° の立ち直り）、さらに 110 秒後は 4.66°（ケージのときの真の 4.61°）。
  - 故障：旗 1。52 秒後もロータは 0.90 で、球は真のピッチの 0.5° の内（9 分で止まるモデルのとおり）。戻すと旗 0。
  - IRU 3 台の故障：PFD は ATT、ND は MAP と TRK の旗。予備の姿勢儀は旗なしで真の姿勢（ピッチ 5.29°、ロール 0.01°）。
  - 写真 6 枚（巡航、気圧、旋回、ケージ、IRU の故障 2 枚）：`tests/flight/runs/20261215_174131_s510_standby_instruments_747-400_custom`（git の外）。針・ドラム・球・窓の動きを画像でも確かめた。

## 28. ND の地形（2026-12-15、利用者の「3 つ目に進む」：GAP DSP-19、NAV-62 の表示の分）

- 前の形（GAP DSP-19・NAV-62、§1 の表）：
  - EFIS の TERR は `nd/data/<側>/terr` を切り替えるだけだった。絵は外部の Terrain Radar プラグイン頼みで、この X-Plane には入っていない。
  - パネルは TERR のとき CRT の背景を消し（ndclip の群）、X-Plane の EFIS の地図（気象レーダーの絵）はそのまま出ていた。
  - TERR の文字、最高と最低の数字、TERR OVRD・FAIL・POS の文字は無かった。
- 型式：FCOM では、TERR のスイッチと地形の表示は 405・570 の装備（p.1038 (10.10.76)、p.1041 (10.10.79)、p.1540 (15.10.14)）。109 の EFIS パネルには TERR が無い（p.1040 (10.10.78)）。
  - 3D のパネルには TERR のボタンがあり（notes/ATA-31.md の 1 章：パネルは 109 と 405・570 の混ざり）、利用者の依頼なので、型式によらず使えるようにした。
- 資料：
  - FCOM p.1540 (15.10.14)：TERR を押すと MAP・MAP CTR・VOR・APP で地形が出る。WXR のスイッチによらず、気象レーダーの表示を外す。もう一度押すと消える。
  - FCOM p.1038 (10.10.76)：APP CTR と VOR CTR では、地形・気象レーダー・PWS・TCAS を出さない。PLN は p.1540 の 4 つのモードに入っていないので出さない。
  - FCOM p.1041 (10.10.79)：WXR は MAP・MAP CTR・VOR・APP で気象レーダー。
  - FCOM p.1541 (15.10.15)：色。
    - 機体が地形より 2,000 ft より上にいるとき：最高の地形は濃い緑（solid）、中ほどは高い密度の緑、低い方は低い密度の緑。
    - それ以外：機体の 2,000〜500 ft 下（脚を下げると 250 ft）は点の緑、500 ft（250 ft）下から 2,000 ft 上は点の琥珀、2,000 ft より上は点の赤。データの無い所は点のマゼンタ。注意と警報の地形は塗りつぶしの琥珀と赤。
  - FCOM p.1542 (15.10.16)：先読みの警報で自動で出る。「気象レーダーに似た掃引」で描く。TERR の文字はシアン。最高と最低の数字は、それぞれの地形の色。
  - FCOM p.1543 (15.10.17)：TERR OVRD・TERR FAIL・TERR POS は琥珀の 2 行（TERR の下に OVRD など）で、ND の左の中ほど。TERR TEST はシアン。
  - FCOM p.1538 (15.10.12)：TERR OVRD は先読みの警報と地形の表示を止める。
  - ATA34_1 p.231：気象レーダーのアンテナは毎分 15 回、±90° を見る（掃引の速さの基にした）。
  - Honeywell の Mark V・Mark VII EGPWS Pilot's Guide 060-4241-000 Rev H（2011-08。_ref の外の、公開されている資料）：
    - p.31：機体より 2,000 ft を超えて低い地形と、最寄りの滑走路の標高から 400 ft 以内の地形は黒。データの無い所は低い密度のマゼンタ。
    - p.32：毎分 1,000 ft より速く降りているときは、色の境を約 30 秒先の高度で決める。
    - p.33：Peaks の数字は、最高と最低の帯の底。平らな地形は最高だけ。
    - p.34：地形の 500 ft（250 ft）より下では、普通の色の決め方に戻る。
    - p.36 の表：
      - 高い密度の赤は 2,000 ft より上。高い密度の黄色は 1,000〜2,000 ft 上。低い密度の黄色は 500 ft（250 ft）下から 1,000 ft 上。
      - 高い密度の緑は 500〜1,000 ft 下。低い密度の緑は 1,000〜2,000 ft 下。
      - Peaks：濃い緑は最高の地形（範囲の上の 5 %）。高い密度の緑は範囲の上の 35 % か、上の 5 パーセンタイル。低い密度の緑は範囲の上の半分か、上の 15 パーセンタイル。
- 作り：
  - 絵（FMS ブリッジの新しい `nd_terr.c`。XTLua では 1 フレームに数百の地形の探りと絵の書き込みができないので、C の FMS ブリッジに置いた：経路の線 `nd_line.c` と同じ）：
    - ND の地図を 8 px 四方のセル（88×60）に分け、表示の中（拡大は機体の前の範囲の弧の内と画面の左右、中心は円の内）だけを使う。
    - セルの中心の地形の高さを X-Plane の地形の探り（`XPLMProbeTerrainXYZ`）で求める。
    - 掃引：拡大は ±90°、中心は 360° を、毎秒 45° で往復（毎分 15 回 ±90°）。掃引が通ったセルを描き直す。
    - 始め（モード・範囲を変えたとき、5 NM より大きく飛んだとき）は、先に見える範囲を全部探って（1 フレームに 600 セルまで）、その統計で最初の掃引を描く。
    - 色はセルごとに上の資料のとおり。最高・最低・パーセンタイルは、直前に終わった一往復の値。点の模様は 2×2 の点の市松（50 %）、4×4 に 1 つ（25 %）、5×5 に 2×2（16 %）。
    - 機体の高度は X-Plane の高度（GPWS の電波・気圧・GPS の混ぜ方は作らない：p.1571 (15.20.25)）。
    - 最寄りの滑走路の標高は、X-Plane の航法データの最寄りの空港の点を探った高さ（10 秒ごと）。
    - X-Plane が読み込んだ地形の外では、探りが外れる（X-Plane 12 で確かめた：下の試験）。これをデータの無い所としてマゼンタにする。SDK の「0 MSL の球」（XPLMScenery.h：ちょうど 0 m で水でない）はデータなしにしない（1 回目の試験で、東京湾の 0 m の埋立地に当たった）。
    - 絵は ND ごとのテクスチャ（1024×512、変わったときに毎秒 15 回まで送る）で、パネルの計器の前に描く（バラ・マスク・文字が上に来る）。電源と明るさは経路の線と同じ。
    - 出力：`laminar/B747/nd/terr/peaks`（[0] 機長の最高（ft）、[1] その色、[2] 最低、[3] その色（0 は出さない）、[4]〜[7] 副操縦士）。
    - 試験と調整の dataref：`nd/terr/phase`（1 計器の前、2 後）、`nodata_rule`（既定の 0 は外れだけ、1 は 0 MSL の球も：試験用）、`sweep_deg_s`、`probe`（緯度・経度を書いて地形を 1 回探る）、`stats`（1 秒の探りの数、1 回の時間、データの無いセル、滑走路の標高、峰の帯か、基準の高度。2026-12-16 から [8]〜[11] に、機長と副操縦士の塗りつぶした赤と琥珀のセルの数：§31）。
  - ND のモジュール（`B747.61.xt.nd.lua`）：
    - `nd/terr/view`（側ごとに 6 個：モード 0 なし・1 拡大・2 中心、緯度、経度、画面の上の方位、1 NM の px）を毎フレーム書く。TERR が入り、モードが MAP・MAP CTR・VOR・APP（VOR CTR・APP CTR・PLN は除く）、IRS の位置があり、GPWS の地形が働くとき。
    - `nd/<側>/terr_sel`：TERR が入っていて、地形のモードのとき 1。パネルは 1 のとき X-Plane の EFIS の地図（気象レーダーの絵）を隠す。
    - WXR の 3 行を、TERR のとき TERR（シアン）、最高、最低（色は 2 琥珀・3 緑・4 赤）に置き換える。WXR を入れていても TERR が勝つ。
    - `nd/<側>/text/terr_msg1`・`terr_msg2`：GPWS の地形の状態が OVRD・FAIL・POS のとき、TERR と OVRD などの 2 行（地形のモードなら TERR を選んでいなくても出す）。
  - GPWS のモデル（`B747.34.gpws_model.lua`）：地形の状態 `laminar/B747/gpws/terr_status`（0 働く、1 TERR OVRD、2 FAIL、3 POS）。電源が無い・故障は FAIL、TERR OVRD は OVRD、位置が無い（TERR POS の EICAS の条件）は POS。
  - カスタム acf のパネル（バックアップ `D:\b747_review\terrain\backup\747-400_custom.acf.pre_terrain`）：
    - X-Plane の EFIS の地図 6 つ（機長と副操縦士の、中心の 2 つと拡大の 1 つ）を、新しい群 `XP Map not TERR`（`SHOW_LESS 0.5 nd/<側>/terr_sel`）で包んだ。
    - WXR の 2・3 行目に緑（`CRT Displays/TEXT/ND/TXT.2.28.green`、色 3）と赤（`CRT Displays/TEXT/TXT.2.28.red`、色 4）の文字を足した（各側 4 つ）。
    - TERR OVRD などの琥珀の 2 行（`text/terr_msg1`・`terr_msg2`、x は WXR の行と同じ、y 150.5・130.5）を足した（各側 2 つ）。
    - 位置・大きさ・ほかの計器は変えていない。`INTERFACES.tsv` に、パネルが読む新しい 6 つ（`terr_sel`、`terr_msg1`・`terr_msg2` の両側）を足した。
- 推定（資料に無い）：
  - 掃引の速さ（毎分 15 回 ±90° の気象レーダーから）と、中心の絵の 360°。セルの大きさ、セルの中心の 1 点の探り、点の模様。
  - Honeywell の表の帯の読み方（パーセンタイルの帯は最低の地形まで下ろさない。最高と最低が同じ 100 ft に入る平らな地形は全部低い密度の緑）。
  - 降下の先読みを 30 秒先の高度に。滑走路の 400 ft の黒は、地形より 2,000 ft より上でないときだけ。
  - 海面の水は黒（FCOM にシアンが無い）。機体の高度は X-Plane の高度。
  - 数字は 100 ft に丸め、最低が最高と同じに読めるときは出さない。
  - 始めに全部を探ってから掃引で描くこと。GPWS の地形の状態の順（電源・故障、OVRD、POS）。
- 作らなかったもの：
  - 先読みの警報（注意と警報の塗りつぶしの琥珀と赤、自動表示、OBSTACLE・TERRAIN の文字、TERR TEST）：NAV-62 の look-ahead と TCF は今も無い。
  - 障害物のデータ。GPWS の高度の混ぜ方。TERR RANGE DISAGREE。
- 試験：
  - `tests/static/bridge_nd_terr_test.lua`（66 項目）：C の単体試験 `nd_terr_test.c`（63 項目）を作って回す。架空の地形（300 m の平地と 20 NM 北の 1,500 m の円錐の山、海、データなし）で、見える範囲、セルの一覧、色の段、Peaks の帯とパーセンタイル、点の模様、始めの全体の探り、掃引（6,000 ft で山は琥珀・平地は黒、最高は琥珀・最低は緑）、15,000 ft の Peaks、降下の先読み、平らな地形、マゼンタ、海の黒、1 フレームの上限、移動とリセット、中心の地図の 8 秒の一往復、数字の丸め。
  - `tests/displays/nd_terrain_test.lua`（54 項目）：ND のモジュールの `nd/terr/view`、`terr_sel`、TERR と数字の色、WXR との関係、モードごとの出る・出ない、IRS が無いとき、TERR OVRD・FAIL・POS の文字。
  - `tests/nav/gpws_model_test.lua`（96 項目）・`gpws_module_test.lua`（52 項目）に、地形の状態（働く・POS・OVRD・FAIL）を足した。
  - `bash tests/run.sh` は 366 本すべて合格（25,351 項目）。構文の検査は 752 ファイルで誤りなし。
- X-Plane（カスタム acf、2026-12-15 18:51〜19:44。A330 のセッションと時間を決めた）：新しい `s511_nd_terrain`。伊豆の東の海上 9,000 ft から真北へ飛び、富士山を左に見る。最後に 15,000 ft へ上がる。
  - 1 回目（18:51）：52 合格・1 不合格。
    - 不合格は、40 NM の中の「データなし」のセル 11 個。東京湾の埋立地の 0 m の陸が「0 MSL の球」の規則に当たり、マゼンタになっていた。
    - 読み込んだ範囲の外では、探りが「外れ」を返す（大阪・名古屋・0N 0E で確かめた）。それで足りるので、球の規則をやめた。
    - シナリオの直し：空中開始では WXR が入っていたので、WXR を状態を見て入れる・切る形に。副操縦士の ND の視点を s219 と同じに。
  - 2 回目（19:15）：空中開始の約 10 秒後に、X-Plane が落ちた（0xc0000374、ntdll のヒープ破損。11-22・12-05 にも読み込みで出た落ち方）。
    - そのとき TERR は入れておらず、地形のコードは自分の配列を消すだけだった。ログの最後は openSAM のジェットウェイの入れ替え。
    - 念のため、配列の dataref の負の位置を断り、テクスチャを送るときの GL の画素の設定を保存して戻す形にした。
  - 3 回目（19:33）：56 合格・0 不合格（警告 1 は空中開始のエンジンの既知のもの）。Lua とパネルの誤りなし。
    - 9,000 ft（8,854 ft）・40 NM：富士山が左前に、赤・琥珀・緑の点で出る。最高 11,830 ft（赤、「118」）、最低 7,066 ft（緑、「071」：機体の 2,000 ft 下の帯の底）。データなしのセルは 0。探りは毎秒約 1,060 回、1 回 4.7 µs。
    - 探りの試験：富士山の頂は 3,734.7 m（実際は 3,776 m）。相模湾は水で 0.0025 m。大阪・名古屋・0N 0E は外れ。
    - 160 NM：X-Plane が読み込んだ範囲の外（機体から北へ約 115 NM、西へ約 108 NM、東へ約 80 NM より先）が、マゼンタ（セル 1,776）。最高は 9,400 ft で琥珀（セルが 2.8 NM と粗く、山頂を外す）。
    - MAP CTR は円の中に出る。中心の地図の最高 10,700 ft は、機体の 1,846 ft 上なので琥珀。VOR と APP は拡大で出て、PLN では出ない。
    - 計器の後に描く形（phase 2）も同じに見えたので、前のまま（計器の前）にした。
    - TERR OVRD と TERR FAIL：絵が消え、琥珀の 2 行が ND の左の中ほどに出る。TERR のシアンも消える（p.1542：表示が働くときの文字）。戻すと絵が戻る。
    - WXR を入れても TERR のまま。TERR を切ると、X-Plane の地図（気象レーダーの絵）と「WXR +3」に戻る。
      - （2026-12-16、§31）WXR を押すと TERR が外れる形に直した（一つの ND に一方だけ：FCOM p.1572、ATA34_2 p.210）。s511 もそれに合わせた。
    - 副操縦士の ND にも同じ絵が出る。両側で描くと、探りは毎秒約 2,560 回、1 回 3.3 µs。
    - 15,000 ft：峰の帯（緑の 3 段）。機長の最高 8,313 ft と最低 3,764 ft は、どちらも緑。
    - 長いフレームは、TERR を入れる前にも同じように出ていた（X-Plane の commit の残りが 5〜6 GB）。地形を入れた時と重なるものは見当たらなかった。
  - 写真 11 枚：`tests/flight/runs/20261215_193346_s511_nd_terrain_747-400_custom`（git の外）。地形の色、数字、文字の位置を画像でも確かめた。
- 残り：
  - 先読みの警報（NAV-62 の look-ahead と TCF）：X-Plane の地形の探りで地形の高さが取れるので、「地形のデータが無い」という前提は変わった。まだ作っていない。
  - 読み込んだ範囲の外のマゼンタ：160 NM より長い範囲では大きく出る（実機の EGPWS は全世界のデータを持つ）。FCOM のとおり「データなし」として出している。

## 29. 気象レーダーの映像（2026-12-15、利用者の「3 つ目に進む」：比べた報告の候補 16）

- 前の形：
  - ND の気象レーダーの絵は、X-Plane 12.3 からのレーダーが ND の EFIS の地図に描いていた。カスタム acf の `_wxr_radar/_radar_installed_pilot`・`_copilot` が 1（Plane Maker の Map Panel の "X-Plane"）。
  - パネルの論理・故障・注記は §17〜§21。WXR のモジュール（`B747.34.xt.wxr.lua`）が X-Plane に書いていたのは、左右のモード・チルト・ゲイン・GCS・安定化と、走査の幅 ±90° だけ。走査の速さ、自動チルト、マルチスキャン、縦の走査、減衰、色は X-Plane の既定のままだった。
- 比べた報告（docs/overhaul/compare/、git の外）：新アドオンはレーダーの絵を自前で描く（±90° を毎秒 45°、ビーム 3.2°、チルトと地球の丸み、利得。減衰と地面の反射は無い）。利用者には「X-Plane の天気の関数で雷雨の塊が分かる細かさの降水が取れるかを先に試し、粗すぎれば絵は X-Plane のままにする」と伝えていた。
- 資料：
  - ATA34_1 p.231：アンテナは中心線から左右 90° を走査、毎分 15 looks。ビームは高さ 3.6°・幅 3.5°。安定化は ±40°（手動のチルト ±15° を含む）。
  - ATA34_1 p.221：WX は降水、WX-T は降水と乱気流（乱気流は 50 nm まで）。WX と WX-T のゲインは自動、WX(VAR) と MAP は手動。GCS は WX のモードで効く。
  - FCOM p.1151 (10.40.43)：いちばん強い所は赤、次は琥珀、いちばん弱い所は緑、乱気流はマゼンタ。
  - FCOM p.1221–1224 (11.10.15–18)：チルトはパネルのつまみで手動（±15°）。自動チルトやマルチスキャンは無い。
  - FCOM p.1231–1232 (11.20.7–8)：PLN・VOR CTR・APP CTR のほかのモードで出る。乱気流は十分な降水があるときだけ映り、晴天乱気流は映らない。
  - 降水の強さの段（dBZ）、減衰とその補正、ビームの式は、どの資料にも無い。
- X-Plane 12.3 からのレーダー（developer.x-plane.com の「Weather Radar for X-Plane 12.3」、2025-07-29。_ref の外の公開資料）：
  - 反射・減衰・距離の感度まで模擬する。WX は、ある大きさになった水滴を映す。ビームは約 3°。
  - GCS を入れなければ地面の反射が出る。乱気流（マゼンタ）は湿りが要り、晴天乱気流は映らない。TEST は色の帯の絵を出す。
  - エンジンを回した開始では、WX+T・安定化・PWS・自動チルトが入るとする。
  - 色は帯の絵 `Resources/bitmaps/world/maps/RADAR.png` から取り、機体の `cockpit/EFIS/RADAR.png`（cockpit_3d ではない）に置けば替えられる。
- 天気の関数で自前の絵を描けるかの下調べ（新しい `s512_wxr_probe` の 1 回目、2026-12-15 20:41、`tests/flight/runs/20261215_204135_s512_wxr_probe_747-400_custom`）：
  - 試験の道具：FlyWithLua の `tests/flight/fwl/B747_wxr_probe.lua`。747 のときだけ動く。コマンド `FlyWithLua/B747_wxr_probe/grid` で、機体を中心に 80 NM 四方を 41×41 点（2 NM おき）、高さ 1,500・3,000・6,000・9,000 m で `XPLMGetWeatherAtLocation` を毎フレーム 20 回ずつ呼び、CSV に書く。`tests/flight/tools/wxr_probe_png.ps1` が CSV を高さごとの絵と数にする。
  - 空中開始は 35.40N 141.30E（銚子の東の海上）、7,000 ft、北向き。X-Plane の天気は「convective」。
  - 6,724 回の呼び出しで平均 197 µs（最大 437 µs）。どの点も詳しい天気を返した。
  - 降水（`precip_rate_alt`、0〜1）は、1,500 m で 1,681 点のうち 23 点（値は 22 通り）、3,000 m で 15 点、6,000 m で 0 点、9,000 m で 1 点。塊は 3 つで、それぞれ 2〜4 点（4〜8 NM）。
  - 塊の位置は、ND の絵の 3 つの雷雨（西 10 NM、030° 40 NM、055° 48 NM）と、外の左に見えた積乱雲に合った。関数はレーダーと同じ天気を読んでいる。
  - ただし粗い。ND の絵は 0.1 NM ほどの細かさで、塊の中の濃淡、地面と海の反射、減衰がある。同じ細かさで ±90°・320 NM まで、ビームの高さごとに読むと、1 回 0.2 ms では 1 枚に何秒もかかる（SDK は「毎フレーム使う前提ではない」とする）。
  - 決めたこと：絵は X-Plane のレーダーのままにし、その設定を 747 に合わせる。利用者に伝えていた「粗すぎれば、映像は X-Plane のまま」にあたる。
- X-Plane の既定（s512 の 1 回目の空中開始。エンジンは回っている。前のモジュールのまま）：
  - `sweeps_per_sec` 2.0、`shadowing_pilot` 0、`auto_tilt` 0、`multiscan` 0、`vertical` 0、`pws` 1、`stab` 1、`gain` 1、`alpha` 1、`alt` −1000。
  - この空中開始では自動チルトは切れていて、パネルのチルトとアンテナのチルト（`tilt_antenna`）は同じ値だった（3.1°、−2.9°）。公開資料のとおり入る開始もあるかもしれないので、モジュールが切る。
- 直したこと（`B747.34.xt.wxr.lua`。左右とも、違うときだけ書く）：
  - 自動チルト（`auto_tilt`）・マルチスキャン（`multiscan`）・縦の走査（`vertical`）を 0 に。チルトはパネルのつまみだけ（FCOM p.1221–1224）。
  - 走査の速さ（`sweeps_per_sec`）を π/4 に。毎分 15 looks（ATA34_1 p.231）の 1 look を片道（180°）と読み、片道 4 秒・毎秒 45° にした（推定）。
    - X-Plane の値の意味は、名前（往復の回数/秒）と違った。アンテナの角度（`sweep`）を Web API で 0.06〜0.4 秒おきに読むと、0.125 で左から右へ毎秒 7.15°、一往復に 50.3 秒（= 2π/0.125）。右から左の戻りの間は角度が 0 と読める。π/4 で片道 3.96 秒（毎秒 45.1°）、一往復 8.0 秒になった。
    - 戻りの間に X-Plane が絵を描き直しているかは分からない（片道ごとなら 4 秒、一往復ごとなら 8 秒で描き直す）。
    - 走査が遅いと、モードやチルトを替えた後の絵がなかなか描き直されない（0.125 にした s45 の 1 回目は、10 秒後の写真の多くが前の絵のままだった）。
  - 減衰（`shadowing_pilot`・`_copilot`）を 1（補正しない減衰）に（推定：X バンドのレーダーの物理。FCOM に減衰の補正やその表示は無い）。2（補正と強調）は FCOM に無い表示を足すので使わない。X-Plane の既定は 0（減衰なし）。
- 色（`cockpit/EFIS/RADAR.png`、256×2。X-Plane の帯から `docs/overhaul/tools/make_radar_png.ps1` で作る。元の帯の 2 行は同じ）：
  - 元の帯：0〜15 シアン、16〜76 緑、77〜127 黄（244,255,0）、128〜215 赤、216〜255 マゼンタ。
  - 新しい帯：77〜127 を ND の琥珀（255,179,0）に、216〜254 を赤に、255 だけを ND のマゼンタ（254,0,204）に。シアン・緑・赤はそのまま。
  - X-Plane の TEST の絵のマゼンタの帯は、新しい帯でもマゼンタで出た（TEST は帯の最後の点を使う）。乱気流も同じ点を使うと読んだ（推定）。
  - 強い雨が帯の最後の点に届くか：s512 の 2 回目で、天気の関数が 3,000 m で上限の 1.0 を返した雷雨の芯は、ND で赤だった。
- **推定**：1 look を片道と読んだこと、減衰を補正しないこと、帯の境目（X-Plane の帯のまま）、乱気流の色を帯の最後の点と読んだこと。
- 作らなかったもの：
  - ビームの幅（X-Plane は約 3°、実機は高さ 3.6°・幅 3.5°）と TEST の絵は X-Plane のまま。
  - PWS は X-Plane の既定（入）のまま。X-Plane の PWS が ND や音に何を出すかは確かめていない（§30 で作った）。
  - 自前の絵（上の下調べのとおり）。
- 試験：
  - `tests/nav/wxr_module_test.lua`（76）：X-Plane がエンジンを回した開始で入れるとされる設定（自動チルト・マルチスキャン・縦の走査が 1、減衰が左 0・右 2、走査 0.5）から始め、新しい値を確かめる。`tests/static/sim_datarefs.tsv` に X-Plane の dataref 9 つ。
  - `bash tests/run.sh` は 366 本すべて合格（25,362 件）。構文の検査は 753 ファイルで誤りなし。
  - 試験の道具：`run_scenario.ps1` の cmd に `repeat`（つまみを n 目盛り回す）。
  - s45 に足したもの：自動チルト・マルチスキャン・縦の走査が 0、走査が π/4、減衰が 1。アンテナのチルトがパネルのチルトで動くこと。チルト −5°（下げ切ってから 10° 上げる）の MAP・WX・WX と GCS の写真。WX+T の写真。モードを替えた後に一往復（8 秒）待つこと。
- X-Plane（2026-12-15 20:32〜21:27、A330 のセッションと時間を決めた。xp_restart.ps1 で 1 回起動し直した）：
  - s512 の 1 回目（前のモジュール）：上の下調べ。
  - s45 の 1 回目（走査 0.125）：59 合格・0 不合格。ただし片道 25 秒の走査で、写真は前の絵のままだった。走査の値の意味を測り直した（上）。
  - s45 の 2 回目（π/4）：59 合格・0 不合格（`tests/flight/runs/20261215_210151_s45_wxr_747-400_custom`）。
    - WX の雷雨が緑・琥珀・赤。MAP（VAR）は緑。TEST は緑・琥珀・赤・マゼンタの帯。
    - チルト −5° の WX は海の反射（ビームが海に当たる 5〜20 NM が琥珀と赤い点、その外は緑）。GCS で消えて雷雨だけになる。
  - s512 の 2 回目（新しいモジュールと色、`tests/flight/runs/20261215_210659_s512_wxr_probe_747-400_custom`）：
    - ND の左下の雷雨の芯は赤で、マゼンタは出なかった。画素を数えると、マゼンタは ND の記号の 30〜50 点だけで、黄は 0〜5 点（元の帯の 1 回目は黄 659 点、マゼンタ 296 点。天気は読み込むたびに変わる）。
    - チルト −3° の WX の海の反射は、元の帯の 1 回目の黄 27,854 点が、琥珀 37,109 点になった。
  - s512 の 3・4 回目：WX+T の写真を足したが、どちらも近くの雨が弱く、乱気流は映らなかった。乱気流の色は X-Plane で確かめられていない。
  - 減衰の 0・1・2 の写真（s512 の 1 回目）は同じに見えた（40 NM の端の雷雨 1 つで、その向こうに何もない）。減衰の見え方も確かめられていない。
  - Lua・FlyWithLua の誤りなし。
- 利用者の目視確認：雷雨の色（琥珀と赤）、WX+T の乱気流がマゼンタで出るか、強い雨の向こうが暗くなるか、チルトのつまみが効くか、走査の速さ。

## 30. 予知型ウインドシア（PWS、2026-12-15、利用者の「PWSから」）

- 前の形：
  - X-Plane 12.3 のレーダーの PWS（`sim/cockpit2/EFIS/EFIS_weather_pws`）は、既定の 1（Auto）のままだった（§29）。型式によらず入っていた。
  - X-Plane が見つけた予知のウインドシア（`sim/cockpit2/annunciators/windshear_warning_systems` の 2〜4）は、何にも使われていなかった。GPWS が読むのは 5（反応型。mode 7 の元）だけ。
  - ND の WINDSHEAR の文字も、PWS の声（.snd）も無かった。
- 資料（FCOM の 570 が GE。P&W・RR の 109 には PWS が無い）：
  - FCOM p.1544 (15.10.18)：PWS の記号（赤と黒）と、琥珀の放射線 2 本。どちらの ND も WXR を選んでいないときの PWS の警報では、MAP・MAP CTR・VOR・APP の ND に、記号・放射線・レーダーの絵が自動で出る。TERR を選んだ ND では、地形の代わりに気象レーダーの絵が出る。琥珀の WINDSHEAR は PWS の注意。
  - FCOM p.1545 (15.10.19)：赤の WINDSHEAR は PWS の警告で、ND のどのモードでも出る。
  - FCOM p.1531：PWS の警告で PFD に赤の WINDSHEAR。ほかの GPWS の警報は止まる。
  - FCOM p.1555：警告の声で master WARNING が点く。MONITOR RADAR DISPLAY では点かない（琥珀の WINDSHEAR だけ）。
  - FCOM p.1579 (15.20.33)：
    - 警報は、走査を始めて約 12 秒から。
    - 地上では、WXR を押すか、推力レバー 2・3 が離陸の範囲で走査を始める。空中では、WXR によらず電波高度 2,300 ft の下で走査し、1,200 ft の下で警報を出す。
    - 570 は PWS の間、アンテナの走査の幅を狭める（値は無い）。
    - 図の警報の範囲：注意は前方 ±25°・0.5〜3 NM。警告は真正面の細い帯で、地上は 0.5〜3 NM、空中は 0.5〜1.5 NM。
  - FCOM p.1580：声は WINDSHEAR AHEAD, WINDSHEAR AHEAD（離陸）、GO AROUND, WINDSHEAR AHEAD（進入）、MONITOR RADAR DISPLAY（注意）。
  - FCOM p.1582：即時のウインドシア（反応型）は、PWS・TCAS・GPWS の警報を止める。GPWS や PWS の警告で、TCAS は TA ONLY になる。
  - FCOM p.1583：即時のウインドシアは、新しい TCAS の警報の自動表示を止める。
  - FCOM p.1224 (11.10.18)：570 では、地上で WXR を入れてから TEST を押すと、12 秒の試験になる。
    1. 琥珀の WINDSHEAR と MONITOR RADAR DISPLAY。
    2. master WARNING と WINDSHEAR SYS。
    3. 赤の WINDSHEAR、GO AROUND, WINDSHEAR AHEAD、WINDSHEAR AHEAD, WINDSHEAR AHEAD。
    - 試験の絵は、WXR を切る・モードを替える・本当の警報まで残る。
  - FCOM p.1222：109 の TEST は絵だけ。
- X-Plane の下調べ（`s513_pws_probe`、2026-12-15 22:04。シナリオは git の外、D:\b747_review\pws）：GE（Saudia）、RJAA 34L の進入、対流性の天気。
  - `EFIS_weather_pws` は 1。`EFIS_weather_pws_mode` は、空中の電波高度 約 2,300 ft の下で 2（APP）、その上で 0、地上で 1（T/O）。
  - 微下降気流の故障（`sim/operation/failures/rel_wind_shear` 6、電波高度 約 1,140 ft）を入れると、`windshear_warning_systems` が変わった。
    - 0.65 秒後に 2（注意）。
    - 約 6 秒後（1,026 ft）に 4（進入の警告）。
    - さらに約 23 秒後（839 ft）に 5（反応型）。
  - 両 EFIS の WXR を切ったまま（`EFIS_weather_on` 0、モード 0）でも、X-Plane は見つけた。ただし ND には何も描かない。
  - WXR を入れると、X-Plane は ND の前方 1〜2 NM に赤と黒の弧の記号を描き、黄の放射線 2 本を添える（FCOM の記号に合う）。WINDSHEAR の文字は描かない。
- 作ったもの：
  - 型式：GE（`engines/type` 1、570）だけ X-Plane の PWS を入れる（`EFIS_weather_pws` 1）。P&W・RR（109）では切る（0）。
  - 気象レーダーのモデル（`B747.34.wxr_model.lua`）：
    - 走査：
      - 地上は、どちらかの EFIS の WXR、または推力レバー 2・3 の離陸の範囲（`flt_ctrls/takeoff_thrust_range`）。
      - 空中は電波高度 2,300 ft の下。
      - 選んだ R/T に電源があり、故障していないときだけ（推定：WXR と同じ）。
    - 警報：走査を始めて 12 秒から、地上か 1,200 ft の下で出す。
      - X-Plane の 2 は注意、3 は離陸の警告、4 は進入の警告。
      - 1（X-Plane の advisory）は出さない（FCOM に無い）。
      - 本当の警報は TEST を終わらせる。
    - 自動の表示（`wxr/pws_show`）：どちらの EFIS も WXR を選んでいないときの警報で、MAP・MAP CTR・VOR・APP の ND に出す。TERR を選んだ ND にも出す（地形の代わり）。
      - （2026-12-16、§31）警報の間だけの保持は FCOM p.1585 と違うので、警報の後も残る WXR の自動の選択に替えた。`wxr/pws_show` は無くなった。
    - 試験：570 が地上で、WXR の後に TEST を押すと 12 秒続く（段の時間は推定。FCOM は順番だけ）。
      - 0 秒：注意。
      - 3 秒：master WARNING と WINDSHEAR SYS。
      - 6 秒：進入の警告（GO AROUND, WINDSHEAR AHEAD）。
      - 8.5 秒：離陸の警告（WINDSHEAR AHEAD, WINDSHEAR AHEAD）。
      - WXR を切る、モードを替える（TEST が終わる）、空中、本当の警報で終わる。
  - 気象レーダーのモジュール（`B747.34.xt.wxr.lua`）：
    - 自動の表示では、その ND の X-Plane の `EFIS_weather_on` を 1 にして、X-Plane のレーダーの絵と PWS の記号を出す。
    - 乗員の WXR の選択は別に持つ。保持の間に乗員が WXR を押すと、X-Plane のスイッチで 0 になる。これを WXR を入れたことと読み、1 に戻す。
    - 書いた後の 1 秒は読まない（推定：XTLua の読みが遅れるため）。
    - （2026-12-16、§31）保持と、乗員の選択を別に持つことは外した。自動の選択は `B747.34.nd_auto_model.lua` に移した。書いた後 1 秒の読み止めは残した。
  - GPWS のモデル（`B747.34.gpws_model.lua`）：
    - 新しい声は 3 つ：11（WINDSHEAR AHEAD ×2）、12（GO AROUND, WINDSHEAR AHEAD）、13（MONITOR RADAR DISPLAY）。
      - どれも警報の始まりに 1 回、録音の長さだけ鳴らす（3.5・2.45・2.45 秒。`fmod/warnings.bank` の録音。推定）。
    - 声の優先：即時の WINDSHEAR、PWS の進入の警告、離陸の警告、PULL UP、…、BANK ANGLE、MONITOR RADAR DISPLAY。
      - 注意の声を最後にした（推定）。
      - MONITOR RADAR DISPLAY は、警報なしから注意になったときだけ鳴らす。警告から注意に下がったときは鳴らさない（推定）。
    - 抑止：
      - 即時のウインドシアは PWS を止める（p.1582）。
      - PWS の警告は、PFD の WINDSHEAR と master WARNING を出し、ほかの GPWS の警報（灯・声・コール）を止める（p.1531）。
    - 出力：`gpws/pws`（ND の WINDSHEAR：0 なし、1 琥珀、2 赤）、`gpws/pws_text`、TEST の master WARNING と WINDSHEAR SYS。
  - TCAS（`B747.34.xt.tcas.lua`）：
    - TA ONLY には、今までどおり GPWS の警告から入る（PWS の警告も含む：p.1582）。
    - 新しい TCAS の警報の自動表示を止めるのは、即時のウインドシアだけにした（p.1583）。PWS の警告の赤の WINDSHEAR では止めない。
  - ND のモジュール（`B747.61.xt.nd.lua`）：`wxr/pws_show` の間は TERR を外し（`terr_sel` 0、地形の絵なし）、X-Plane の地図（気象レーダーの絵）を出す。（2026-12-16、§31 で外した。今は自動の選択が TERR を WXR に替える。）
  - 音（`fmod/747-400_custom.snd`。手元の `747-400.snd` も同じ）：PWS の声 3 つを `gpws/voice` の 11・12・13 に結んだ。音のバンクの `/Boeing/747/-400/Warnings/PWS/wsa`・`ga_wsa`・`mrd` を使う。
  - カスタム acf のパネル（バックアップ `D:\b747_review\pws\acf_backup\747-400_custom.acf`）：
    - 両方の ND に、琥珀と赤の WINDSHEAR を足した（各側 2 つ）。
      - 画像は `CRT Displays/TEXT/TXT.2.28.amber`・`.red`。
      - 文字は `gpws/pws_text`。`gpws/pws` が 1 なら琥珀、2 なら赤（`SHOW_EQUAL`）。
      - 新しい群は `PWS Messages`（副操縦士）と `PWS Messages 2`（機長）。
    - 位置は FCOM p.1544 の図の右上（コンパスの弧の右端のすぐ下）：機長 x 546.5・y 190.5、副操縦士 x 1224.5（推定：図から）。
    - 位置・大きさ・ほかの計器は変えていない。
    - `INTERFACES.tsv` に、パネルが読む新しい 2 つ（`gpws/pws`、`gpws/pws_text`）を足した。
- **推定**：
  - 試験の段の時間。声の長さ（録音の長さ）と、1 回だけ鳴らすこと。
  - R/T の電源と故障で走査を止めること。
  - WINDSHEAR の位置（図から）。
  - MONITOR RADAR DISPLAY を最後の優先にしたことと、警告から下がったときに鳴らさないこと。
  - 書いた後 1 秒の読み止め。
  - 検知そのもの（範囲・強さ・時間）は X-Plane のまま。実機の R/T の検知の値は資料に無い。
- 作らなかったもの：
  - PWS の間にアンテナの走査を狭めること（FCOM p.1579 に値が無い）。
  - FCOM の図の警報の範囲（±25°、3 NM、1.5 NM）に X-Plane の検知が合うかは、確かめていない。
  - TEST の終わりの PWS の記号は、X-Plane の TEST の絵のまま。
- 試験：
  - `tests/nav/wxr_model_test.lua`（134）：型式、走査（地上の WXR と推力レバー、空中の 2,300 ft）、12 秒、1,200 ft、X-Plane の段、TEST の段と終わり方、自動の表示（WXR、TERR、ND のモード）、R/T の電源。
  - `tests/nav/gpws_model_test.lua`（130）：声と優先、MONITOR RADAR DISPLAY の条件、即時のウインドシアによる抑止、PWS の警告による抑止（PULL UP・コール）、TEST の master WARNING と WINDSHEAR SYS。
  - `tests/nav/wxr_module_test.lua`（104）：型式で `EFIS_weather_pws`、X-Plane の注意と警告から `gpws/pws`・声・master WARNING、WXR の保持と乗員の WXR、地上の TEST の段。
  - `tests/nav/tcas_module_test.lua`（74）：PWS の警告で TA ONLY でも新しい TA は自動で出る。即時のウインドシアでは出ない。
  - `tests/displays/nd_terrain_test.lua`（61）：`wxr/pws_show` の間は地形を外す。
  - `tests/static/sim_datarefs.tsv` に `EFIS_weather_pws`。
  - `bash tests/run.sh` は 366 本すべて合格（25,500 件）。構文の検査は 753 ファイルで誤りなし。
- X-Plane（カスタム acf、2026-12-15 22:30〜22:51、A330 のセッションと時間を決めた。xp_restart.ps1 で 1 回起動し直した）：
  - 新しい `s513_pws_approach`（25 合格・0 不合格・0 注意、`tests/flight/runs/20261215_223740_s513_pws_approach_747-400_custom`）：GE（Saudia）、RJAA 34L の進入、対流性の天気。両 EFIS の WXR を切り、副操縦士の ND に TERR、TCAS は TA/RA。
    - 電波高度 1,190 ft の下で微下降気流の故障を入れると、次の読み（0.1 秒）で琥珀の WINDSHEAR（`gpws/pws` 1）と MONITOR RADAR DISPLAY（声 13）。master WARNING と PFD の WINDSHEAR はなし。
    - 両 ND の `EFIS_weather_on` が 1、X-Plane のレーダーは WX、`wxr/pws_show` は両側。副操縦士の地形は気象レーダーに替わった（`terr_sel` 0）。
    - 約 5.6 秒後、X-Plane の 4 で赤の WINDSHEAR（`gpws/pws` 2）と GO AROUND, WINDSHEAR AHEAD（声 12）。PFD の WINDSHEAR、GPWS の警告、master WARNING。電波高度 1,039 ft（1,000 ft の上）で TCAS は TA ONLY になった（警告の前は TA/RA）。
    - さらに約 17 秒後、X-Plane の 5（反応型）で PWS の警報は消え（`gpws/pws` 0）、WINDSHEAR（声 10）。自動の表示も消えた。
    - 写真（機長の ND）：注意で琥珀の WINDSHEAR がコンパスの弧の右端のすぐ下に出た。レーダーの絵（掃引の途中）に、X-Plane の PWS の記号（前方約 1 NM の赤と黒の弧）と放射線が出た。警告では赤の WINDSHEAR、放射線 2 本、左下に TA ONLY（シアン）。反応型では絵が消え、TA ONLY だけが残った。
    - 機長の PFD の写真では、赤の WINDSHEAR が操縦輪の陰（姿勢表示の下の真ん中）で見えなかった（前からの PULL UP と同じ位置。s43 の写真も同じ）。下の s514 で操縦輪を隠して撮った。
    - 誤り：Log.txt に機体の誤りなし。XTLua の誤りのファイルなし。
  - 新しい `s514_pws_test_ge`（20 合格・0 不合格・0 注意、`tests/flight/runs/20261215_224730_s514_pws_test_ge_747-400_custom`）：GE、RJAA 34L でエンジンを回して開始。機長の WXR の後に TEST。
    - 琥珀の WINDSHEAR と MONITOR RADAR DISPLAY（声 13）。X-Plane のレーダーは TEST の絵。
    - 約 3 秒後に master WARNING と WINDSHEAR SYS。PFD の WINDSHEAR はまだなし。
    - 約 6 秒後に赤の WINDSHEAR と GO AROUND, WINDSHEAR AHEAD（声 12）、PFD の赤の WINDSHEAR。続いて WINDSHEAR AHEAD, WINDSHEAR AHEAD（声 11）。
    - 約 12 秒で終わり（WINDSHEAR も PFD の WINDSHEAR も消える）、試験の絵は残った。master WARNING はリセットで消えた。WXR を切ると R/T が切れた。
    - PFD の写真は操縦輪を隠して撮った（`sim/graphics/view/hide_yoke` 0。747 の操縦輪の OBJ は 0 で隠れる。撮った後に 1 に戻した）：赤の WINDSHEAR が姿勢表示のすぐ下の真ん中に出た。
    - ND の写真：琥珀の WINDSHEAR は X-Plane の試験の絵の赤い帯の上でも読めた。赤の WINDSHEAR は赤い帯に重なって見えない（X-Plane の試験の絵の帯の位置による。s513 の本当の警告では、緑の絵の上で読めた）。
    - 外の写真（acf の手順）：パネルの文字だけを足したので、外観は変わらない。写真でも翼・エンジン・脚・胴体に変わりはなかった。
  - 新しい `s515_pws_none_pw`（9 合格・0 不合格・0 注意、`tests/flight/runs/20261215_225024_s515_pws_none_pw_747-400_custom`）：P&W（Northwest N663US）、RJAA 34L でエンジンを回して開始。X-Plane の PWS は 0。WXR の後の TEST は試験の絵だけで、WINDSHEAR・声・master WARNING は出なかった（FCOM p.1222）。
  - 3 本とも、Log.txt に機体の誤りなし、XTLua の誤りのファイルなし。X-Plane は 22:52 に A330 のセッションへ返した。
- 利用者の目視確認：
  - 声 3 つ（WINDSHEAR AHEAD ×2、GO AROUND WINDSHEAR AHEAD、MONITOR RADAR DISPLAY）が、正しい録音で切れずに鳴るか（音は確かめられない）。
  - ND の WINDSHEAR の位置・大きさ・色（FCOM p.1544 の図と比べて）。
  - X-Plane の PWS の記号と放射線（放射線は X-Plane の黄で、FCOM の琥珀と少し違う）。
  - TEST の赤の WINDSHEAR が、X-Plane の試験の絵の赤い帯に重なって読めないこと。

## 31. GPWS の先読みの地形警報と TCF、ND の TERR と WXR の自動の選択（2026-12-15〜16、利用者の「PWSから」の続き：GAP NAV-62）

- 前の形：
  - ND の地形の絵（§28）はあったが、先読みの警報（CAUTION TERRAIN、TERRAIN TERRAIN PULL UP）も、地形クリアランスフロア（TCF、TOO LOW TERRAIN）も無かった。
  - PWS の自動の表示（§30）は、警報の間だけ気象レーダーの絵を出していた（`wxr/pws_show`）。FCOM p.1585 は、WXR を自動で「選ぶ」形（警報の後も残る）。
- 資料：
  - FCOM p.1571 (15.20.25)：先読みの警報は、衝突までの見込みの時間から。見込みは位置・高度・今の航跡・縦の経路・対地速度で（FMC の経路は使わない）。高度は電波高度・気圧高度・GPS・前の経路の重み付き。
  - FCOM p.1573 (15.20.27)：
    - 警告（TERRAIN TERRAIN PULL UP）は衝突の 20〜30 秒前。両 PFD の赤の PULL UP、master WARNING、両 ND の赤の TERRAIN、ND の塗りつぶした赤の地形。
    - 注意（CAUTION TERRAIN）は 40〜60 秒前。両 ND の琥珀の TERRAIN、塗りつぶした琥珀の地形、GND PROX 灯。
    - TOO LOW TERRAIN（TCF）は GND PROX 灯。データベースのどの空港からも遠すぎる所で、危ない高さより下へ降りたとき。
    - どれも TERR OVRD で止む。OBSTACLE（障害物）の警報も同じ形。
  - FCOM p.1541 (15.10.15)：先読みの注意は塗りつぶした琥珀、警告は塗りつぶした赤。
  - FCOM p.1542 (15.10.16) 項目 5：TERRAIN の文字は ND のどのモードでも、PWS の WINDSHEAR と同じ所に出る。
  - FCOM p.1582 (15.20.36)：GPWS の警告で TCAS は TA ONLY。
  - FCOM p.1583 (15.20.37)：即時のウインドシアは、新しい TCAS・先読みの地形・PWS の警報の自動の表示を止める。
  - FCOM p.1585 (15.20.39)：
    - 新しい先読みの警報で、どちらの ND も TERR を選んでいなければ、両方に TERR が入る。
    - 新しい PWS の警報で、どちらも WXR を選んでいなければ、両方に WXR が入る。TERR を選んだ ND にも入る。
    - MAP・MAP CTR・VOR・APP でない ND は arm になり、そのモードにすると選ばれる。その前にもう一方のスイッチを押すと arm が外れる。
  - FCOM p.1540 (15.10.14)：TERR スイッチは気象レーダーの表示を外す。ATA34_2 p.210：WXR を押すと地形の arm が外れ、気象レーダーが arm になる。
  - FCOM p.1572 (15.20.26)：一つの ND に地形と気象レーダーを同時には出せない。片方の操縦士が地形、もう片方が気象レーダーを選ぶと、掃引ごとに交互に更新する。
  - FCOM p.1041 (10.10.79)：WXR スイッチの説明には、地形を外すことは書かれていない。
  - ATA34_2 p.194：注意は約 60 秒前、警告は約 30 秒前。
  - ATA34_2 p.197：TCF は GPWC の滑走路のデータベース（3,500 ft 以上の硬い滑走路）、GPS の位置（だめなら IRS）、電波高度で働く。着陸形態でも鳴る。
  - ATA34_2 p.198：TOO LOW TERRAIN は、電波高度を 20 % 失うごとに繰り返す。灯は床の上に出るまで消えない。TCF の警告は無い。地上、離陸から 20 秒、電波高度 30 ft の下では止まる。
  - Honeywell の MK V・MK VII EGPWS Pilot's Guide 060-4241-000 Rev H（_ref の外。手元は `D:\b747_review\egpws_guide`）：
    - p.26：TCF の床。滑走路の中心から長さの半分と偏りの先から始まり、4 NM で 400 ft、12 NM まで 400 ft、15 NM から 700 ft。
    - p.27：電波高度を 20 % 失うごとに繰り返す。
    - p.29：帯は幅 1/4 NM から左右 3°（旋回では広げる）。look-down の深さは、いちばん近い（か目的地の）滑走路からの機体の高さで決まり、離着陸の誤警報を防ぐ。先読みの距離は、速さといちばん近い滑走路までの距離で決まる。CAUTION TERRAIN は 7 秒ごとに繰り返す。
    - p.30：警告は「30 秒、4 NM まで」（後の版は、高速で 60 秒・8 NM）。
  - TSO-C151 の必要な地形の余裕（RTC）：巡航 700 ft（降下中 500）、ターミナル 350（300）、進入 150（100）。滑走路へ向けて小さくしてよい（注 2）。
- 作ったもの：
  - FMS ブリッジ（C、`plugins/b747_fms_bridge/src/gpws_ta.c`）：
    - 空中では 0.5 秒ごとに、今の航跡の 10 NM 先までを 40 区（1 区 0.25 NM）に分け、区ごとの地形の最高（ft）を測る。旋回中は 90° まで弧に沿う。
    - 帯は幅 1/4 NM から左右 3°。区ごとに前後 2 か所、横は 0.125 NM おきに X-Plane の地形を探る。1 フレームに 80 回まで（1 回 3.3 µs：§28）。
    - 結果は `laminar/B747/gpws/ta/profile`（40）と `geom`（8：作った数、区の長さ、区の数、始まりの緯度・経度、航跡、旋回率、対地速度）に書く。
    - ND の地形（`nd_terr.c`）：`gpws/ta/floor`（83 個：注意の床 40、警告の床 40、警報の段 1、床を決めた探りの番号 2）を読み、地形が床より高い所を、塗りつぶした琥珀か赤で描く。警報が無いときは塗らない（81 番目の段を見る。起動の直後の 0 で全部を塗らないため）。
      - 区の最高の点を含むセル（セルの中心からその点まで、半セルの √2 倍の内）は、その最高の高さで比べる。警報の元の地形を必ず塗るため（セルは中心の 1 点で探るので、細い頂ではセルの中心が床より下になり、警告に赤が出なかった：2026-12-16 の s516）。
      - 床は、それを決めた探り（注意は `floor[81]`、警告は `[82]` の番号）の区と最高の点に当てる。ブリッジは最後の 8 つの探り（4 秒）を持ち、名指しされた探りを写して使う。保ちの間や一時停止の間に新しい探りが来ても、警報を出した地形を塗るため（新しい探りの区の並びでは床を越えず、赤が出なかった：2026-12-16 の s516 の 5 回目）。
      - 塗りつぶした赤と琥珀のセルの数を `nd/terr/stats[8]`〜`[11]`（機長の赤・琥珀、副操縦士の赤・琥珀）に出す（試験用）。
  - 滑走路のデータベース（`B747.34.gpws_rwy.lua`）：
    - X-Plane の航法データ（FMC と同じく、Custom Data があればそれ）の `earth_aptmeta.dat` の空港（この PC の Navigraph 2611 で約 23,500）を、1 フレーム 1,000 行ずつ読む。
    - 10 秒ごと（か 2 NM 動いたら）20 NM の内の空港を探し、その CIFP から滑走路を 1 フレーム 1 ファイルずつ読む。両端を対にし、移設した着陸の端を使い、3,500 ft より短いものは外す。CIFP の無い空港は、基準点を長さの分からない滑走路とする。
    - いちばん近い滑走路の距離・標高・前か後ろか、TCF の距離（中心まで − 長さの半分）を出す。
    - いちばん近い空港（距離によらず）の標高も出す。20 NM の外での look-down の高さの基準にする（Honeywell p.29）。
  - GPWS のモデル（`B747.34.gpws_model.lua`）：
    - 先読み：経路は今の高度と、1 秒でならした縦の傾き。60 秒（8 NM まで）先までに地形が RTC の中に入れば注意、30 秒（4 NM まで）先までに経路に届けば警告。前に滑走路があれば、その 1 NM 手前までしか見ない。経路は見る距離の内だけで見る（ビンの先までではない）。滑走路の上（中心線から 0.05 NM の内）も前に滑走路があるとする（2026-12-16、s114 の着陸の警告から）。
    - RTC：いちばん近い滑走路の距離で決める。
      - 進入（5 NM の内）：150 ft から、1 NM で 0。
      - ターミナル（15 NM の内）：350 ft。
      - 巡航：700 ft。
      - −500 fpm より速い降下中は、それぞれ小さい方（100・300・500 ft）。
      - 滑走路（20 NM の外では、いちばん近い空港）からの高さの半分まで。
    - 警報は 2 秒保つ。保つ間の床は、その警報を最後に出した評価のもの（その探りの番号と一緒に出す）。次のときは出さない：電波高度 30 ft の下、TERR OVRD、TERR POS（GPS なし）、データベースを探す前、ブリッジの帯が 2 秒来ないとき、即時のウインドシアと PWS の警告の間（p.1531、p.1582）。
    - TCF：電波高度が床（Honeywell p.26。20 NM の内に滑走路が無ければ 700 ft）の下に入ると、TOO LOW TERRAIN と GND PROX 灯。その後は、前の声の電波高度の 80 % まで下がるごとにもう一度鳴る。灯は床の上に出るまで消えない。GPS か IRS の位置で働く。地上、離陸から 20 秒、30 ft の下、TERR OVRD、即時のウインドシアと PWS の警告の間では止まる。
    - 灯：先読みの警告は、PFD の PULL UP と master WARNING。GND PROX 灯は点けない（p.1573 の表に無い）。注意と TCF は GND PROX 灯。
    - 声：
      - 警告は TERRAIN TERRAIN（声 3）を 2.8 秒、その後 PULL UP（声 2）。mode 2 と同じ録音。
      - TCF は TOO LOW TERRAIN（声 7）を、録音の長さで 1 回。
      - 注意の CAUTION TERRAIN は、音のバンクに録音が無いので鳴らさない。
    - ND の文字は 1 つだけ出す。順は PWS の赤、先読みの赤の TERRAIN、PWS の琥珀、先読みの琥珀の TERRAIN。
  - グルー（`B747.34.xt.gpws.lua`）：
    - 入力：ブリッジの帯（2 秒より古ければ使わない）、データベースの答え、IRS の位置の有無、対地速度。
    - 出力：
      - `gpws/pws`：ND の文字（1 琥珀、2 赤）。
      - `gpws/pws_text`：TERRAIN か WINDSHEAR。パネルの文字は §30 の WINDSHEAR と同じ所に出る（acf は変えていない）。
      - `gpws/ta/floor`：変わったものだけ書く。
    - ブリッジの帯・番号・始まりの位置は毎フレーム読む（ほかのプラグインの dataref は前の読みの値が返るので、毎フレーム読めば同じ時の組になる。番号が帯を名指すため）。
  - ND の TERR と WXR（新しい `B747.34.nd_auto_model.lua` と、`B747.34.xt.wxr.lua`）：
    - 1 つの ND には、TERR か WXR の一方だけ（FCOM p.1540、p.1572、ATA34_2 p.210）。
    - 新しい先読みの警報（段が上がったとき）で、どちらにも TERR が無ければ両方に TERR を入れる。
    - 新しい PWS の警報で、どちらにも WXR が無ければ両方に WXR を入れる。TERR の ND にも WXR を入れる（p.1544、p.1585）。
    - 選んだものは、警報の後も残る。
    - MAP・MAP CTR・VOR・APP でない ND は、選んでも、そのモードにするまで絵が出ない（ND のモジュールがそのモードでだけ描く）。これが FCOM の arm に当たる。
    - 即時のウインドシアの間は、自動で選ばない（p.1583）。
    - PWS の保持（`wxr/pws_show`）は外した。init、レーダーのモデル、ND のモジュールから消した。
- **推定**：
  - 注意の 8 NM（警告の 4 NM の 2 倍）。進入（5 NM）とターミナル（15 NM）の区切り。降下中を −500 fpm より速いときとすること。
  - RTC を高さの半分までにすること。その高さの基準を、20 NM の外ではいちばん近い空港にすること。
  - 前の滑走路の 1 NM 手前で先読みを止めること。滑走路の上を中心線から 0.05 NM の内とすること。傾きを 1 秒でならすこと。警報を 2 秒保つこと（その間の ND の塗りつぶしは、警報を最後に出した評価の床と探りのまま）。30 ft の下で止めること。
  - 帯の区の長さと探る間隔、旋回の弧を 90° までにすること、0.5 秒ごと、1 フレーム 80 回。
  - 区の最高の点を含むセルを、その点が中心から半セルの √2 倍の内にあるセルとすること（ND の絵は機首方位で回るので、最大 4 セル）。
  - TCF の偏り 0.5 NM（Honeywell は位置の確かさで 1/2〜2 NM）。20 NM の内に滑走路が無いときの 700 ft。
  - CIFP の無い空港を基準点にすること。探す範囲（20 NM）と間隔（10 秒、2 NM）。
  - ND の文字の順。
  - 自動の選択：「新しい警報」の決め方。同じフレームに両方来たら PWS を後にすること。両方のスイッチを同じフレームに押したら TERR を残すこと。
  - 表示中の TERR を WXR を押して外すこと（ATA34_2 p.210 の arm の記述と FCOM p.1572 から。FCOM の WXR スイッチの説明には無い）。
  - 高度は X-Plane の本当の高度（FCOM の重み付きの代わり）。地形は X-Plane の地形（GPWC のデータベースの代わり）。
- 作らなかったもの：
  - CAUTION TERRAIN の声（録音が無い）。
  - OBSTACLE の警報（障害物のデータが無い）。
  - 目的地の滑走路を look-down の基準にすること（FMC から渡す値が無い）。
  - 高速での 60 秒・8 NM の警告（Honeywell の後の版。この機体の版が分からない）。
- 試験（X-Plane の前）：
  - `tests/static/bridge_gpws_ta_test.lua`（46、C）：航跡と旋回の弧、平らな地形、帯の幅、航跡の上と脇の塔、データの無い所、1 フレームの回数と 0.5 秒、床との比べ、ND の塗りつぶしとその数。2026-12-16 に、どのセルの中心も乗らない細い頂（半径 0.01 NM）を足した：区の最高の点とその位置、それを含むセルの比べ、ND の絵の 1〜4 セルの赤（直す前は 2 つが落ちることを確かめた）。同じ日に、床の名指す探りを足した：名指しが無ければ塗らない、0.05 NM 先からの新しい探りは頂を外すので赤なし・名指した探りでは赤、注意と警告が別の探り、8 つ後でも写しは残る、捨てられた後の名指しは塗らない、ND の絵（いちばん新しい探りで塗る前の形では 6 つが落ちる）。
  - `tests/nav/gpws_rwy_test.lua`（43）：CIFP の滑走路（両端、移設の端、3,500 ft より短いもの）、少しずつ読むこと、3 文字の識別子の行（行の頭が空白。前は読み飛ばしていた約 2,700 の空港：この PC の航法データで見つけた）、探す範囲と間隔、CIFP の無い空港、いちばん近い滑走路の距離、いちばん近い空港。
  - `tests/nav/gpws_ta_model_test.lua`（121）：注意と警告、RTC の段と降下、経路の傾き、滑走路の手前で止めること、高さの基準（20 NM の外の空港を含む）、抑止、保持、床、灯と声、ND の文字、TCF の床と繰り返しと抑止。2026-12-16 に、保ちの間の床と探りの番号（警告は出した探りの床のまま、注意は新しい探りのもの、保ちの後と TERR OVRD で名指しなし）を足した。
  - `tests/nav/gpws_ta_module_test.lua`（36）：ブリッジの帯から、注意・警告・床・ND の文字・両 ND の TERR、帯が来なくなったとき、TCF、海の上の 660 ft で注意が出ないこと、最終進入で出ないこと。2026-12-16 に、`floor[81]`・`[82]` の番号を足した。
  - `tests/nav/nd_auto_model_test.lua`（33）：TERR と WXR の一方だけ、自動の選択、arm、即時のウインドシア。
  - 直したもの：`wxr_model_test`（128）、`wxr_module_test`（108）、`nd_terrain_test`（61）は `wxr/pws_show` を外した形に。
- X-Plane（2026-12-16、新しいブリッジで X-Plane を起動し直して）：
  - s516（富士山）の 1 回目（00:53）：36 合格・5 不合格。
    - 注意は頂の 5.3 NM 手前で出た：琥珀の TERRAIN、GND PROX 灯、両 ND に TERR、master WARNING なし、TCAS は TA/RA のまま。ND の塗りつぶした琥珀は、帯の中で 10,550 ft（11,250 ft − 700 ft）より上の所だけ（帯の外の頂は点の琥珀のまま）。TERR OVRD で止み、戻すと再び出た。
    - 警告は出なかった。X-Plane の富士山の付近の偏差は 7.9°W で、MCP 方位 007 では真方位 359.1°。頂の西 0.5 NM を通る線で、飛ぶ道が地形にかからなかった（注意だけで正しい）。
    - 逃げる V/S は上がらなかった：V/S は押した時の昇降率になるのに、目標を押す前に書いていた。一時停止の後の右旋回で頂の方へ曲がり、警告が約 17 秒出て、頂の南 0.3 NM の斜面（11,210 ft）に当たった。警告は当たる約 3 秒前に止んだ（電波高度 30 ft の下で先読みは止める形：推定どおり）。
    - シナリオを直した：MCP 方位 008、警告が出たらすぐ一時停止、V/S は押した後に +4,000 fpm。s517 の V/S の 4 か所も同じ順に直した。
  - s516 の 2 回目（01:13）：44 合格・0 不合格・1 警告。
    - 注意は頂の 5.4 NM 手前（北緯 35.2699°）。警告は頂の 3.0 NM 手前（北緯 35.3109°、30 秒先の経路に頂の手前の 11,250 ft の所がかかる）：ND の赤の TERRAIN、PFD の赤の PULL UP、master WARNING、声 TERRAIN TERRAIN、TCAS の TA ONLY（ND に出る）。ND は帯の中が塗りつぶした琥珀で、30 秒の内の頂の手前が赤。写真で確かめた。
    - 右旋回と V/S で、警告は 11 秒で注意に、15 秒で消えた。TERR は選んだまま、TCAS は TA/RA に戻った。
    - 警告 1 は上がり始めの見込み：AFDS の V/S は 0.05 g で寄せるので（ATA22 p.286）、+1,500 fpm まで約 22 秒かかった。待ちを 30 秒に直した（流し直していない）。
    - Lua とブリッジの誤りなし。
  - s517（房総半島の南の海の上、フラップ 30・脚下げ・150 kt）の 1 回目（01:24、V/S の順を直した後）：31 合格・0 不合格。
    - 3,000 ft から V/S で 1,800・1,200・500 ft へ降りる間、GPWS の警報なし（先読みの注意も出ない）。
    - 電波高度 698 ft（床 700 ft：20 NM の内に滑走路なし）で TOO LOW TERRAIN が 1 回、GND PROX 灯。ND には何も出ず、PULL UP なし。559 ft（最初の 80 %）でもう一度。500 ft で水平の間は声なし、灯は点いたまま。
    - TERR OVRD で灯が消え、戻すと再び TOO LOW TERRAIN。V/S +1,500 fpm で 708 ft に上がると灯が消えた。
    - 灯の写真は向きが違い（機長の前）、灯が写らなかった。dataref では確かめた。s43 と同じ向き（副操縦士側の G/S INHB ボタン）と灯の明るさの確かめを足して、2 回目を流す。
  - s513（RJAA 34L の進入、GE の PWS）の 1 回目（01:33）：7 合格・3 不合格。
    - 空中開始の直後、A/P を入れる前の −2,500 fpm の沈み（電波高度 2,070 ft）で先読みの注意が出て、両 ND に TERR が自動で入った（p.1585 のとおり）。そこへシナリオが副操縦士の TERR を押したので、TERR は切れた（12-15 の形では TERR は自動で入らず、押すと入った）。機長の ND の写真にも TERR の字が出ていた。
    - 微下降気流の故障の後、最初の警報は 10 秒の内に赤（pws 2）になり、X-Plane の注意（pws 1）を待つ手順で止まった。PWS の警告か先読みの警告かは、記録が無く分からなかった。
    - シナリオを直した：A/P の水平で沈みが収まり、先読みの警報が無いのを確かめてから、キットの switch で機長の TERR を切、副操縦士の TERR を入にする。最初の警報の時の値（pws、pws_text、X-Plane の PWS、先読みの段、声、昇降率、電波高度）を記録する。
  - 2 回目の一覧（s517、s511、s45、s43、s114、s514、s515）は、X-Plane を起動し直した後も X-Plane が 13.8〜15.1 GB あり、ほかのプログラム（Discord、Steam など）と合わせて commit の空きが 5 GB を切って、s514 までの 6 本が始まらなかった。空きを待って流し直す。
    - 最後の s515（01:45、P&W）だけは始まり、12-15 と同じく 9 合格・0 不合格（X-Plane の PWS は切れたまま、地上の WXR の TEST で WINDSHEAR・声・master WARNING が出ない）。Log.txt の誤りなし。
  - s513 の 2 回目（01:52、手順を直した後）：33 合格・3 不合格。
    - 空中開始の沈みが収まってから、副操縦士の TERR を入、機長の TERR を切にして進入した。
    - 微下降気流の故障の後、最初の警報は X-Plane の注意（電波高度 1,116 ft、−838 fpm、先読みの警報なし）。琥珀の WINDSHEAR と MONITOR RADAR DISPLAY が出て、両 ND に WXR が自動で入り、副操縦士の TERR は外れた（p.1585）。
    - 続いて進入の警告（GO AROUND, WINDSHEAR AHEAD、赤の WINDSHEAR、master WARNING、TCAS の TA ONLY）、X-Plane の反応型で即時の WINDSHEAR（PWS は止む）。写真で確かめた。
    - 不合格の 3 つ：A/P は G/S のまま沈み続けた。故障を戻した約 10 秒後、34L の入口の 1.9 NM 手前・電波高度 500 ft・−2,300 fpm で先読みの警告が出て、両 ND が TERR に替わり、WXR が外れた（p.1585 のとおり）。
    - 乗員は着陸復行する（FCOM p.674 (4.20.16)：AFDS は TO/GA のモードでウインドシアから回復させる）。シナリオは、即時のウインドシアの後に TO/GA を押し、上がり始めてから故障を戻す形に直した。
    - ND の琥珀の WINDSHEAR は、琥珀のエコーの上では頭の WI が紛れて読みにくい（12-15 の写真も同じ）。文字は気象の絵の上に描かれていて、重なりの順の誤りではない。
  - 3 回目の一覧（02:03 から、キットの commit の空きの基準を 4 GB に下げて。ページファイルは D: で自動、伸びる余地がある）：
    - s517 の 2 回目：32 合格・0 不合格。電波高度 699 ft で TOO LOW TERRAIN、560 ft でもう一度、水平の間は声なしで灯は点いたまま（明るさ 0.8）、TERR OVRD で止み、戻すと再び、700 ft の上で消えた。灯は写真で確かめた（副操縦士側の G/S INHIBIT ボタンの下半分の琥珀の GND PROX）。
    - s511（02:13）：56 合格・0 不合格。TERR で機長の WXR が外れ、WXR を押すと TERR が外れて WXR は入ったまま、ND は気象レーダーの絵に戻った（写真で確かめた）。ほかの地形の確かめ（MAP 40・160 NM、MAP CTR、VOR、TERR OVRD、故障、副操縦士側、頂の高さの数字）は 12-15 と同じく通った。
    - s45（02:23、気象レーダー）：59 合格・0 不合格。両 EFIS の WXR の入り切りと R/T、絵の設定は、新しい一方だけの選択のもとでも 12-15 と同じく通った。
    - s43（02:27）：46 合格・0 不合格・5 警告。うち 3 つ（SINK RATE、PULL UP、master WARNING）は 12-04 と同じ。新しい 2 つは GLIDE SLOPE が出ず灯も点かなかったもので、NAV-62 ではなく 12-15 の ILS の範囲による。
      - その時の機は滑走路の中心の北 3〜5 NM で、遠ざかっていた。34L のローカライザのアンテナの後ろで、グライドスロープの信号はない（範囲は前だけ：ICAO Annex 10 3.1.5.3.1）。12-04 は、X-Plane がアンテナの後ろでもグライドスロープを出していたので通っていた。
      - シナリオを直した。mode 5 は最初の降下（34L のグライドスロープの前、アンテナから 3.6〜2.1 NM、記録ではパスの 0.37〜0.76° 下）で、ONE THOUSAND の後に脚を下げて試し、G/S INHB の後に脚を上げて TOO LOW GEAR へ進む。前の場所は、信号がなく GLIDE SLOPE が出ないことの確かめに替えた。
    - s114（02:38、自動着陸）：23 合格・1 不合格。今回足した「FLARE まで GPWS の警報なし」の見張りが、LAND 3 から FLARE の間に警報を捉えた。記録から候補を絞った。
      - TCF ではない：電波高度は床より十分上。
      - mode 2 ではない：時定数 1 秒でならした接近率は最大 2,174 fpm、2B の境界は約 2,850 fpm。
      - mode 5 ではない：グライドスロープのずれは ±0.12° の内。
      - 残る先読みには誤りが 2 つあった。(b) 見る距離が 0 でも、最初のビン（0.25 NM）の先で経路を見ていた。−306 ft/NM の降下ではそこで約 75 ft 下がり、電波高度 約 70 ft から下では滑走路（140 ft）より下になって警告。(a) 進入端を越えると最寄りの点が真横（進路から 90°）になって「前方」が外れ、滑走路での見る距離の上限がなくなっていた。
      - 直した。(b) 経路は見る距離の内だけで見る。(a) 滑走路の中心線から 0.05 NM の内は前方とする（推定）。模擬試験に着陸（RA 31 ft まで、直す前は 73 ft で警告）と滑走路の上（30 ft・250 ft 横、直す前は前方でない）を足した。
    - s514（02:44）：20 合格・0 不合格。
    - s513 の 3 回目（02:46）：15 合格・1 不合格。X-Plane が注意なしで進入の警告（4）から出した（電波高度 1,122 ft）。シナリオは注意が先と決めて止めていた。注意と警告はシアの位置で決まる（p.1580）ので、注意だけの確かめ（琥珀、声 13、master WARNING なし、PFD の WINDSHEAR なし）と、声 12 の待ちを warn にした。
  - 4 回目の一覧（03:37 から。A330 のセッションの試験の後に X-Plane を起動し直し、先読みの直しと s43・s513 の直しを入れて）：
    - s114（03:37）：24 合格・0 不合格。GPWS の警報は、G/S を捕まえてから LAND 3 まで（181 回読んで）も FLARE まで（316 回）も 0。接地、ROLLOUT、止まるまでは前と同じく通った。
    - s516 の 3 回目（03:45）：45 合格・0 不合格・0 警告（上がり始めの待ちを 30 秒にした後）。注意は頂の 5.4 NM 手前（北緯 35.2702°）、警告は 3.0 NM 手前（35.3115°）で、2 回目と同じ。逃げる上昇は 21.7 秒で +1,500 fpm。
      - ND の警告の写真に、塗りつぶした赤が無かった（2 回目は頂の手前に小さな赤）。床の値は 2 回目と同じ（警告の床は今の高度）。画面の同じセルの下の地形は、頂に 0.03 NM 近いぶん高いはずなので、赤の条件ではなく、塗る時の差と見た：セルは掃引が通る時に塗り直す（180° を 4 秒）。シナリオは警告の出た直後に止めて撮るので、掃引がまだ真ん中を通っていなかった。
      - シナリオを直した：一時停止のまま 4.5 秒待って撮る。ND の掃引の探りの数（`nd/terr/stats[0]`）を待つ前後で記録する。
    - s516 の 4 回目（04:21）：46 合格・0 不合格。一時停止の間も ND の掃引は進んでいた（1 秒に 3,831 回と 4,028 回の探り）のに、4.5 秒待っても赤は出なかった。掃引の時期の見立ては外れ。
      - 原因は探り方の違い。先読みは区（0.25 NM）ごとに約 10 点（2 列 × 横に 5 点）を探ってその最高で警告を出すが、ND のセルは中心の 1 点の標高で塗る。警告の出た瞬間は、地形が経路をわずかに越えた所なので、セルの中心はまだ経路より下にあり得る（2 回目に小さな赤が出たのは、たまたまセルの中心が高かった）。
      - 警告の元の地形は塗りつぶした赤で出す（FCOM p.1541）。区の最高の点を含むセルは、その高さで比べる形に直した（上の「作ったもの」）。
      - シナリオも直した：注意で塗りつぶした琥珀のセル（`stats[9]`）を待ってから撮り、警告では掃引の後に赤のセル（`stats[8]`）があることを確かめる。
    - s43（03:56、mode 5 の場所を直した後）：51 合格・0 不合格・3 警告。警告は 12-04 からの 3 つ（SINK RATE、PULL UP、master WARNING）。
      - 新しい mode 5（最初の降下、34L のグライドスロープの前）：脚を下げて 1.1 秒で GLIDE SLOPE（電波高度 954 ft、パスの 1.54 dot 下、ローカライザから 5.8 NM）、GND PROX 灯。G/S INHB で止み、灯も消えた。
      - アンテナの後ろ（A 滑走路の 16R の端の約 2 NM 先）：`gs_lost` 1、12 秒の降下で GLIDE SLOPE なし。
      - そこで GND PROX 灯が点いていた（声なし、電波高度 811 ft）。先読みの注意と見られる。前に滑走路が無い（B 滑走路の 16L の端は右後ろ：CIFP）ので 60 秒先（2.95 NM）まで見る。−970 fpm・177 kt では、60 秒先の経路は海抜 0 ft の近く（地形は約 150 ft）。02:27 の回は 750 ft で水平になった後に灯を確かめたので、消えていた。記録に先読みの段（`ta/floor[80]`）を足した。
    - s513 の 4 回目（04:07）：34 合格・4 不合格・2 警告。
      - 今回は注意が先（電波高度 1,114 ft、−821 fpm）：琥珀の WINDSHEAR、MONITOR RADAR DISPLAY、両 ND に WXR が自動で入り、副操縦士の TERR が外れた（p.1585）。5 秒後に進入の警告（赤の WINDSHEAR、GO AROUND WINDSHEAR AHEAD、master WARNING、TCAS の TA ONLY）、その 9 秒後に反応型の WINDSHEAR（PWS は止む）。
      - 不合格 1：自動で入った WXR が WX+T（X-Plane のモード 3）だった。パネルは読み込みの時の X-Plane のレーダーのモードから始まる（12-15 の作り）ので、それが WX+T だった（2 回目は WX）。シナリオで両側の WX を押す形に直した。
      - 不合格 2〜4：TO/GA（ピッチ 15°、N1 97 %）でも、X-Plane の微下降気流の故障の中では降下が止まらず、15 秒で −5,000 fpm・85 kt まで落ちて地面に当たった（シナリオは上がり始めてから故障を戻す順だった）。その降下で先読みの警報が出て、両 ND が TERR に替わった（p.1585 のとおり）。シナリオは TO/GA を押してすぐ故障を戻す形に直した。
    - s513 の 5 回目（04:16）：35 合格・3 不合格・1 警告。WX を押した後は、自動の WXR が WX（モード 2）になった。注意が先（電波高度 1,120 ft）で、注意・警告・反応型の流れは 4 回目と同じ。
      - TO/GA の 0.7 秒後に故障を戻しても、下降気流は 25 秒続いた。ピッチ 15°・N1 97 % で一度 −240 fpm まで戻したが、速度が 166 kt から 110 kt に落ち、迎角が増えて機首が下がり、地面に当たった。2 回目（TO/GA なし、G/S のまま）も 500 ft・−2,300 fpm まで沈んで、先読みの警告で TERR に替わっていた。X-Plane のこの故障の微下降気流では、沈みと先読みの警報は避けられない。
      - そこで「警報の後も WXR のまま」（p.1585）は、即時のウインドシアで PWS の警報が止んだ所で確かめる形に直した（即時のウインドシアの間は先読みの警報も止まる）。最後の 3 つは warn にした。
    - s513 の 6 回目（04:32）：38 合格・0 不合格・4 警告。PWS の警報が止んだ所で、両 ND の WXR は入ったまま、副操縦士の TERR は戻らなかった（p.1585）。自動の WXR は WX（モード 2）。警告の 4 つは、上がり始めの待ちと最後の 3 つ（下降気流の沈みで先読みの警報が出て、両 ND が TERR に替わった：p.1585 のとおり）。Lua の誤りなし。X-Plane は 04:38 に A330 のセッションへ返した。
  - 5 回目の一覧（A330 のセッションの試験の後。A330 の読み込みの繰り返しで X-Plane が 13.8 GB になり、commit の空き 3.9 GB でキットが止めたので、05:13 に X-Plane を起動し直した。soft ride は 0）：
    - s516 の 5 回目（05:20、区の最高の点のセルを直したブリッジ）：47 合格・1 不合格。注意では塗りつぶした琥珀が 34 セル（`stats[9]`）出たが、警告で一時停止のまま 4.5 秒待っても、赤（`stats[8]`）は 0 だった。ND の写真も琥珀だけ。
      - 一時停止の間の様子を確かめた（05:45、s511 の後に 20 秒）：X-Plane の時計（`total_running_time_sec`）は止まり、ブリッジの探りは 0.5 秒ごとに作られ続け（9 秒で 1,365 → 1,384）、XTLua はコマンドを受けた（機長の TERR の入り切り）。
      - 原因（見立て）：警告の床が、それを出した探りで塗られていなかった。探りは 0.5 秒ごとに、その時の機の位置から区を並べ直すので、警告の出始めは、並びによって越えたり越えなかったりする（30 秒の内の最後の区に、頂の手前の 11,250 ft より高い所がかかるかどうか）。越えなかった評価でも警告は 2 秒の保ちで残るが、出す床はその評価のもので、どの区も越えていない。XTLua は一時停止の間モジュールを呼ばない（REVIEW_2026-11-12.md の D）ので、GPWS は一時停止の前の最後の評価のまま止まり（警告は 4.5 秒後も 2）、ブリッジはその床を、止まった位置から作り直した探りに当てていた。どちらの形でも赤は出ない。一時停止でなくても、警告の出始めや保ちの間に、同じことが起き得る。
      - 直した（上の「作ったもの」）：GPWS は、警報を最後に出した評価の床とその探りの番号を保ち、警報の間はそれを出す（`gpws/ta/floor` を 81 個から 83 個に）。ブリッジは最後の 8 つの探りを持ち、名指しされた探りを写して、その区と最高の点で塗る。帯と番号は毎フレーム読む。
      - シナリオは、一時停止の前後で `floor[81]`・`[82]`・`geom[0]`・声を記録し、警告の床が探りを名指していること（`floor[82]` が 0 でない）を確かめる形にした。
    - s511（05:33）：56 合格・0 不合格（ND の地形、TERR と WXR の一方だけ）。XTLua の誤りなし。X-Plane は 05:45 に A330 のセッションへ返した。
  - s516 の 6 回目（06:22、床と探りの番号を保つ直しの後。A330 のセッションの回帰の切れ目で X-Plane を借りて）：49 合格・0 不合格・0 警告。
    - 警告は頂の手前（北緯 35.3108°）で出た。床は、注意も警告も探り 975 を名指していた（ブリッジは 976 まで作っていた）。
    - 一時停止のまま 4.5 秒待った後も、名指しは 975 のまま、ブリッジは 986 まで作り、声は TERRAIN TERRAIN（3）のままだった。GPWS は一時停止の間に動かない（上の見立てのとおり）。
    - ND の塗りつぶした赤は 2 セル（`stats[8]`）、琥珀は 30 セル。写真でも、琥珀の帯の手前の端（30 秒の内の頂の手前、航跡の上）に小さな赤が 2 つ出た。
    - 逃げる上昇で警告が止み、注意も止んだ。TERR は選んだまま、TCAS は TA/RA に戻った。XTLua の誤りなし。X-Plane は 06:35 に A330 のセッションへ返した。

## 32. GPWS の昇降率を IRU の慣性の昇降率に（2026-12-19：§24 の「範囲の外」の残り。PROGRESS.md の 2026-11-13 の「新しい発見」の 9。利用者の「僕の許可取らずに勝手に開発続けてていいよ」）

- 前：GPWS のつなぎ（`B747.34.xt.gpws.lua`）は、左の IRU が NAV のときの昇降率を「慣性」として、X-Plane の `sim/flightmodel/position/vh_ind_fpm` から読んでいた。これは機長の静圧系に従うので、機長の静圧口が詰まると 0 になる。IRU が NAV のままでも、mode 1 の SINK RATE と PULL UP（と mode 3）が出なくなっていた。
- 資料：
  - FCOM p.1581：GPWC の入力が無効なら、そのモードを止める。昇降率は左の IRU の慣性、無ければ左の ADC（mode 1・3。§21 の入力の行）。
  - ATA34_2 p.266、p.281（34-21）：IRU の出力は GPWC へも行く（§1 の表）。
- 直したこと：
  - 左の IRU が NAV のときの昇降率は、X-Plane の local の y の速度に、地球の丸みに沿った水平の速度の項を足したもの（上向きのベクトル (x/R, 1, z/R) の 1 次）。TCAS（§24）と AFDS（`B747_afds_ivs`）と同じ式で、**推定**（シムの IRU のモデルには垂直の流れが無い）。
  - 左の IRU が NAV でないときは、今までどおり左の ADC（X-Plane の機長の VSI、`vvi_fpm_pilot`）。
- 残したもの：ACP の呼出のチャイムの抑止（上昇中は 400 ft、降下中は 800 ft 未満：`B747.15.xt.acp.lua`）の上昇・降下の別は、まだ `vh_ind_fpm`。源が資料に無いので変えない。
- 試験：
  - `tests/nav/gpws_module_test.lua` 57 件（+5）：降下を慣性の速度（`local_vy`）で作る。機長の静圧系の昇降率が 0 でも慣性が −3,000 fpm なら SINK RATE、静圧系だけが −3,000 fpm なら出ない、左の IRU を OFF にすると左の ADC の −3,000 fpm で出る。直す前のコードでは 7 件が落ちる。
  - 新しいシナリオ `s540_gpws_static_capt`：s43 と同じ空中開始のあと、ギアを下ろしてフラップ 25・170 kt（着陸の形）、NAV 1 は ILS でない 108.00、TERR OVRD（先読みの地形警報と TCF を止める：FCOM p.1538）の形で、3,000 ft から V/S −2,800 fpm で降りる（MCP は 5,000 ft の上に置く：上の高度へは捕捉しない）。RA 2,000 ft で機長の静圧口を詰まらせ（X-Plane の `rel_static`）、SINK RATE を待つ（mode 1 の境界は −2,800 fpm で RA 約 1,100 ft）。故障を消してから TO/GA で立て直す。
    - 詰まっている間は、機長側の高度が止まり、AFDS の高度の捕捉も止まる。速度計は降下で大きく出すぎる（1,000 ft の降下で静圧の差は約 36 hPa）。
    - AFDS の V/S と ALT は 0.05 g（ATA22 p.286）の中で動くので、立て直しに RA が足りない。G/A は姿勢を 3°/s で上げる。
    - 最初の版（2026-12-19 16:16、クリーンで 5,000 ft から V/S −6,000 fpm）は、3,600 ft で −4,000 fpm のまま ALT の捕捉が始まった。約 −3,900 fpm で、RA 2,450〜2,250 ft の境界（約 4,800〜5,000 fpm）に届かなかった（SINK RATE も誤報も無し）。
    - 2 番目の版（17:45、フラップ 20・ギア上げ）は、詰まった静圧で機長の CAS が出すぎ（241 kt）、mode 4A の TOO LOW TERRAIN（CAS で上限が上がる）が、優先の低い SINK RATE より先に出た。RA 671 ft で mode 2 の PULL UP になった（G/A の立て直しは 5.6 秒で上昇に移った）。ギアを下ろし、着陸のフラップにして mode 4 を外した。NAV 1 も ILS から外した（mode 5 と G/S の緩め）。
    - 3 番目の版（19:14、ギア下げ・フラップ 25）も、RA 607 ft で PULL UP（voice 2）になり、SINK RATE は一度も読めなかった。着陸の形では mode 2 は PULL UP を出さない。SINK RATE より優先の高い先読みの地形警報（TERRAIN、続いて PULL UP）が、急な降下の先の地面で先に出たと見て、TERR OVRD を足した。
    - 4 番目の版（20:49、TERR OVRD）で、SINK RATE が RA 1,179 ft（−2,950 fpm、機長の VSI は詰まって 0）で出た。立て直しは、MCP を 0 ft から 3,000 ft にした直後に故障を消して TO/GA を押したので、MCP のつまみが AFDS の目標に写る前（約 3 秒）に、本当の高度に戻った ADC で 0 ft への捕捉が起きた（RA 800 ft より上の T/O・G/A からの捕捉：ATA22 table p.335）。ALT のまま RA 68 ft まで降りた。5 番目の版で、MCP を降下の前から 3,000 ft に置いた。
    - 5 番目の版（22:23）は、MCP が今の高度（3,000 ft）と同じで、V/S に入ってもすぐ 20 ft 以内の捕捉で ALT に戻り、降りなかった。6 番目の版で、MCP を 5,000 ft（上）にし、A/P の捕捉の目標にも直に入れた。
- X-Plane（カスタム acf、2026-12-19 23:35 の `s540` の 6 番目の版、PASS 11 / FAIL 0、Lua の誤り無し）：
  - RA 2,000 ft で機長の静圧口を詰まらせ、RA 1,190 ft で SINK RATE（voice 1）が出た。慣性の昇降率は −2,960 fpm、機長の VSI は詰まって 0。
  - TO/GA の G/A で 6.1 秒後に上昇に移り、SINK RATE は止んだ。いちばん低くて RA 約 930 ft。
  - WARN 1 件は、キットの空中開始のやり直し（前からときどき出る）。

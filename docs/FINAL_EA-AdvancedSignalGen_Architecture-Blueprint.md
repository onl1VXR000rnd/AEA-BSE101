# [FINAL] EA-AdvancedSignalGen: Architecture Blueprint & Scope Plan

| Atribut | Nilai |
|---|---|
| Status | **FINAL.** Semua keputusan desain terkunci. Coding dimulai setelah pemilik proyek menyetujui dokumen ini |
| Versi dokumen | **2.0** |
| Tanggal | 23 Desember 2026 |
| Menggantikan | 1.0 FINAL dan 0.1 DRAFT (keduanya disimpan di folder `archive/`) |
| Platform | MetaTrader 5 (MQL5), tipe program: Expert Advisor |
| Sifat program | **Signal-only.** Eksekusi order 100% manual oleh trader |
| Kompatibilitas | Semua broker dan semua tipe akun MT5, tanpa nilai khusus broker di kode |
| Cakupan | Seluruh pekerjaan ada di **FASE 1**, dibagi menjadi 13 Part |
| Pair utama untuk pengujian pertama | **XAUUSD** |

**Cara membaca label di dokumen ini**

| Label | Arti |
|---|---|
| `[V]` | **Verified.** Didukung dokumentasi resmi atau sumber di [Referensi](#23-referensi) |
| `[H]` | **Hypothesis.** Nilai awal yang sudah ditetapkan untuk coding, tetapi hanya boleh dianggap terbukti setelah lolos [testing](#18-metodologi-testing) |

> Label `[H]` bukan pertanyaan terbuka. Nilainya sudah diputuskan dan langsung dipakai. Yang boleh mengubahnya hanya hasil testing, dan setiap perubahan dicatat. Belum ada satu pun angka strategi di dokumen ini yang sudah di-backtest, jadi jangan dianggap terbukti profit.

---

## Daftar Isi

1. [Ringkasan Eksekutif](#1-ringkasan-eksekutif)
2. [Requirement dan Traceability](#2-requirement-dan-traceability)
3. [Temuan Riset](#3-temuan-riset)
4. [Keputusan Arsitektur](#4-keputusan-arsitektur)
5. [Arsitektur Sistem](#5-arsitektur-sistem)
6. [Auto Detect dan Kompatibilitas Broker](#6-auto-detect-dan-kompatibilitas-broker)
7. [Struktur Folder dan Modul](#7-struktur-folder-dan-modul)
8. [Pipeline Sinyal](#8-pipeline-sinyal)
9. [Status dan Siklus Hidup Sinyal](#9-status-dan-siklus-hidup-sinyal)
10. [Profile dan Gaya Trading](#10-profile-dan-gaya-trading)
11. [Spesifikasi 5 Strategi](#11-spesifikasi-5-strategi)
12. [Modul SMC/ICT](#12-modul-smcict)
13. [Filter, Scoring, dan Mode Auto](#13-filter-scoring-dan-mode-auto)
14. [Fundamental: News Guard dan Macro Bias](#14-fundamental-news-guard-dan-macro-bias)
15. [Scanner Multi-Symbol](#15-scanner-multi-symbol)
16. [HUD dan Tampilan Chart](#16-hud-dan-tampilan-chart)
17. [Scorecard, Kalkulator Lot, Alert, dan Log](#17-scorecard-kalkulator-lot-alert-dan-log)
18. [Metodologi Testing](#18-metodologi-testing)
19. [Standar Kode](#19-standar-kode)
20. [Rencana Kerja FASE 1](#20-rencana-kerja-fase-1)
21. [Keputusan Final dan Kontrol Perubahan](#21-keputusan-final-dan-kontrol-perubahan)
22. [Risiko](#22-risiko)
23. [Referensi](#23-referensi)
24. [Lampiran](#24-lampiran)

---

## 1. Ringkasan Eksekutif

EA ini menganalisis candle dan data kalender ekonomi, lalu menampilkan sinyal trading lengkap di chart dan HUD. Trader membaca sinyal tersebut dan membuka order sendiri.

### 1.1 Yang dibangun

- HUD datar berlatar `#050508` tanpa `CCanvas`, dengan tab, zoom, dan tombol `START ALGO ENGINE`
- **3 profile karakter trading**: `STANDARD`, `ADAPTIVE`, dan `AGGRESSIVE`
- 5 preset strategi, 4 preset gaya trading, dan mode Auto
- Modul SMC/ICT dengan switch ON/OFF, default OFF
- Filter dan overlay indikator yang bisa dinyalakan lewat checkbox
- Label sinyal lengkap: segitiga arah, pola, entry, SL, TP, R:R, dan skor
- Scanner 11 symbol dalam satu HUD, default OFF
- News guard dan macro bias dari kalender ekonomi MT5
- Scorecard yang mengukur setiap sinyal di ketiga profile sekaligus, kalkulator lot, alert, dan log
- Auto detect untuk symbol, kontrak, biaya, jam server, DPI, dan gaya trading

### 1.2 Empat prinsip yang tidak boleh dilanggar

1. **Tidak ada fungsi order.** EA tidak punya kode untuk membuka, mengubah, atau menutup posisi.
2. **Tidak repaint.** Sinyal hanya dihitung dari candle yang sudah close dan tidak diubah setelah terbit.
3. **Diukur, bukan dikira-kira.** Strategi, profile, dan SMC/ICT baru dianggap layak setelah lolos gate testing di [bab 18](#18-metodologi-testing).
4. **Netral terhadap broker.** Tidak ada nama broker, suffix, ukuran kontrak, atau jam server yang ditulis mati di kode.

### 1.3 Prinsip ketidakpastian

Pemilik proyek menetapkan satu pegangan: market penuh ketidakpastian, prediksi matematis wajar meleset, dan sistem yang dirancang untuk akurasi tetap lebih unggul daripada sistem asal-asalan. Prinsip itu diterjemahkan menjadi perilaku konkret. Istilah fisikanya dipakai sebagai **analogi**, bukan klaim bahwa market mengikuti hukum kuantum.

| Konsep | Padanan di market | Wujudnya di EA |
|---|---|---|
| **Uncertainty** | Hasil satu trade tidak bisa dipastikan. Yang bisa diukur adalah kecenderungan dari banyak trade | Setiap sinyal wajib punya SL. Statistik selalu tampil dengan rentang keyakinan. Skor tidak disebut peluang menang |
| **Superposisi** | Sebelum candle close, skenario naik dan turun sama-sama masih mungkin | Keputusan hanya diambil saat candle close. `UNCERTAIN` adalah jawaban yang sah, bukan error |
| **Entropy** | Keteraturan pasar bisa memudar, begitu juga edge sebuah strategi | Regime dibaca ulang tiap candle. Scorecard memantau 50 sinyal terakhir dan memberi tanda saat performanya melemah |

### 1.4 Risiko terbesar

**Risiko terbesar proyek ini adalah kualitas sinyal, bukan HUD.** Gaya yang paling sering dipakai (scalping dan day trading) justru yang bukti akademisnya paling lemah dan paling sensitif terhadap biaya. Profile `AGGRESSIVE` menambah jumlah sinyal, dan sinyal tambahan itu juga membawa sinyal palsu tambahan. Karena itu cost gate dan scorecard per profile masuk sebagai komponen inti, bukan pelengkap.

---

## 2. Requirement dan Traceability

### 2.1 Daftar requirement

| ID | Requirement | Bab | Part |
|---|---|---|---|
| RQ-01 | EA MT5 pencari sinyal, tanpa auto execution | 4, 5 | 01 |
| RQ-02 | HUD modern dan dinamis tanpa `CCanvas` | 16 | 03 |
| RQ-03 | Status BULLISH/BEARISH, UP/DOWN, UNCERTAIN, BUY/SELL, LONG/SHORT tampil di chart | 9, 16 | 04 |
| RQ-04 | Dropdown preset strategi | 11, 16 | 03, 08 |
| RQ-05 | Dropdown gaya: Scalping, Day, Swing, Position | 10, 16 | 03, 04 |
| RQ-06 | Tombol `START ALGO ENGINE` | 5, 16 | 03 |
| RQ-07 | Log kecil di HUD | 16, 17 | 03, 07 |
| RQ-08 | Indikator tampil instan lewat checkbox | 16 | 06 |
| RQ-09 | Bekerja di semua symbol, broker, dan tipe akun, sekarang maupun nanti | 6 | 02, 13 |
| RQ-10 | Timeframe M1 sampai MN | 10 | 04 |
| RQ-11 | Label lengkap dengan segitiga hijau dan merah | 16 | 04 |
| RQ-12 | Analisis fundamental | 14 | 06, 11 |
| RQ-13 | Filter fleksibel lewat checkbox | 13 | 06 |
| RQ-14 | Scorecard dan kalkulator lot | 17 | 05, 07 |
| RQ-15 | Scanner semua pair dalam satu HUD | 15 | 10 |
| RQ-16 | Mode Auto | 13 | 12 |
| RQ-17 | Alert popup, suara, dan push MT5 | 17 | 07 |
| RQ-18 | Bisa dites di akun demo dan Strategy Tester | 18 | 05, 13 |
| RQ-19 | Fleksibel, scalable, reliable | 4, 5 | Semua |
| RQ-20 | Kode dan UI bahasa Inggris teknis, komentar kode bahasa Indonesia | 19 | Semua |
| RQ-21 | Struktur folder `EA-AdvancedSignalGen`, dengan semua modul di `MQL5_Resources/Signal_Engine/` | 7 | 01 |
| RQ-22 | 3 tombol profile sejajar di bagian paling atas HUD | 10, 16 | 03, 04 |
| RQ-23 | Modul SMC/ICT dengan switch ON/OFF, default OFF | 12 | 09 |
| RQ-24 | Zoom HUD lewat `[-] 100% [+]` di header dan `CTRL` + numpad `+` / `-` | 16 | 03 |
| RQ-25 | Tema gelap kontras tinggi, latar `#050508`, tanpa glow, rounded corner, drop shadow, dan transparansi | 16 | 03 |
| RQ-26 | Setiap aspek engine terdeteksi otomatis kalau memungkinkan | 6 | 02, 07 |
| RQ-27 | Cocok untuk jam trading malam yang melintasi rollover | 3, 13, 17 | 06, 07 |

**Symbol prioritas (11):** XAUUSD, XAGUSD, USTEC, EURUSD, GBPUSD, AUDUSD, NZDUSD, USDCAD, USDJPY, EURJPY, GBPJPY. Symbol lain tetap bisa dipakai.

### 2.2 Pola pemakaian yang menjadi dasar desain

| Kebiasaan trader | Dampak ke desain |
|---|---|
| Kadang trading malam, dari sekitar 15:00 sampai 12:00 WIB besoknya | Engine berjalan 24 jam. Tidak ada jadwal tidur yang ditulis mati. Rollover diberi penanganan khusus ([bab 3.5](#35-jam-pasar-dalam-wib)) |
| Close penuh di TP1 atau TP2, kadang close manual di persen profit tertentu | Scorecard mencatat dua model exit. HUD menampilkan profit berjalan dalam R, persen, dan uang |
| Biasanya 1 chart, maksimal 3 | Scanner opsional, dan alert ganda antar chart dicegah |
| Satu pair pada satu waktu selama saldo masih kecil | Scanner dipakai untuk **memilih** pair, bukan membuka banyak posisi |
| Agresif, suka mengambil risiko berdasarkan data | Profile `AGGRESSIVE` ada sejak Part 04, dan hasil ketiga profile bisa dibandingkan langsung |
| Risiko 0,5% untuk Scalping dan 1% untuk gaya lain | Menjadi default kalkulator lot |

### 2.3 Di luar cakupan

- Eksekusi order dalam bentuk apa pun
- Martingale, grid, dan averaging
- Telegram, dihapus permanen
- Koneksi internet selain yang disediakan MT5
- Machine learning. Struktur strategi berbasis interface tetap memungkinkan penambahan strategi baru

---

## 3. Temuan Riset

### 3.1 Bukti tentang edge

| Temuan | Konsekuensi desain | Ref |
|---|---|---|
| Time-series momentum: return 1–12 bulan terakhir cenderung berlanjut di 58 instrumen futures, termasuk currency dan komoditas | Trend adalah dasar yang paling kuat. Bukti langsungnya untuk horizon bulanan, jadi pemakaian di H4 ke bawah tetap `[H]` | R1 |
| Trading rule intraday forex (data 1996) tidak menghasilkan excess return setelah biaya transaksi | Scalping dan day trading perlu bukti lebih ketat dan cost gate | R2 |
| Rule teknikal sederhana pada kurs dolar profit di era 1970–80-an, lalu return-nya hilang. Rule yang lebih kompleks menghasilkan return lebih kecil | Edge bisa memudar. Scorecard harus terus berjalan setelah EA dipakai live | R3 |
| Pola candle EURUSD di M30, H1, H4, dan D1: tidak ada rata-rata return bersih positif setelah biaya | Pola candle hanya konfirmasi, bukan pemicu tunggal | R4 |
| Reaksi kurs terhadap kejutan data ekonomi terjadi hampir seketika, sedangkan volatilitas baru selesai menyesuaikan setelah sekitar satu jam | Fundamental dipakai sebagai filter dan bias. Sinyal di jam itu diberi tag `NEWS RISK` | R5 |
| Opening Range Breakout 5 menit di QQQ (2016 sampai Februari 2023): win rate 24%, rata-rata +0,13R per trade | Win rate rendah bisa tetap positif. Metrik utama adalah **expectancy**, bukan win rate | R6 |
| Replikasi ORB di futures NQ: rata-rata kotor +0,107R per trade, tetapi drawdown-nya besar | Hasil positif di paper belum tentu nyaman dijalankan. Drawdown wajib dilaporkan | R7 |
| Semakin banyak konfigurasi dites, semakin besar peluang menemukan hasil bagus yang palsu | Jumlah percobaan harus dicatat, dan perlu data holdout | R8, R9 |

**Hitungan peluang palsu di proyek ini.** Kalau semua kombinasi sebenarnya tidak punya edge dan diuji pada tingkat signifikansi 5%, sebagian tetap akan terlihat bagus karena kebetulan:

| Kombinasi | Jumlah | Terlihat bagus karena kebetulan |
|---|---:|---:|
| 5 strategi × 4 gaya × 11 symbol | 220 | 11 |
| Ditambah 3 profile | 660 | 33 |
| Ditambah SMC ON/OFF | 1.320 | 66 |

Karena itu testing dimulai dari 6 kombinasi yang dipilih di awal ([bab 18.2](#182-urutan-kombinasi-yang-dites)), bukan mencari yang terbaik dari 1.320.

### 3.2 Bukti tentang SMC/ICT

| Temuan | Konsekuensi desain | Ref |
|---|---|---|
| Preprint 2026 menguji 6 rule ICT/SMC di EURUSD, GBPUSD, AUDUSD, dan USDJPY. Tidak ada bukti konsep itu bekerja seperti yang diajarkan | Modul default OFF dan berstatus `EXPERIMENTAL` | R30 |
| Di riset yang sama, 65 dari 66 pemilihan fold menyatakan level yang di-sweep **berlanjut**, bukan berbalik | Arah sweep tidak diasumsikan. Bobotnya nol sampai testing menentukan arahnya | R30 |
| CHoCH + FVG justru lebih baik dilawan. Hasil terkuatnya (EURUSD H1, p = 0,0192) tetap gagal di uji Deflated Sharpe | CHoCH juga mulai dari bobot nol | R30 |
| Stop yang terlalu dekat membuat biaya lebih besar daripada edge, dan baru membaik setelah ada jarak stop minimum | Cost gate tetap berlaku di semua profile | R30 |
| Backtest harian di SPY: tidak ada konsep ICT yang mencapai t = 2. Order block yang paling dekat (t = 1,22) | Order block diberi bobot awal kecil | R31 |
| Setup sweep + pergeseran struktur + FVG pada 2,5 juta candle M1 EURUSD: 0 dari 54 variasi profit setelah biaya 0,5 pip | Tidak dibuat sebagai strategi pemicu entry | R32 |
| Order stop-loss mengumpul di level tertentu, dan harga bergerak lebih cepat selama beberapa jam setelah level itu tersentuh | Mekanisme likuiditasnya nyata, dan mendukung kelanjutan, bukan pembalikan | R33 |

R30 belum melewati peer review. R31 dan R32 menguji aturan mekanis, bukan penilaian trader yang membaca chart. Kesimpulannya bukan "SMC pasti gagal", melainkan **SMC harus membuktikan diri di data sendiri dulu**.

### 3.3 Biaya trading menentukan nasib scalping

Win rate minimum untuk impas, dengan `c` adalah biaya dalam satuan R (biaya dibagi jarak SL) dan win rate diukur sebelum biaya:

```text
p_breakeven = (1 + c) / (1 + RR)
```

| R:R | c = 0 | c = 0,05 | c = 0,10 | c = 0,15 | c = 0,20 | c = 0,30 |
|---|---:|---:|---:|---:|---:|---:|
| 1 : 1 | 50,0% | 52,5% | 55,0% | 57,5% | 60,0% | 65,0% |
| 1 : 1,5 | 40,0% | 42,0% | 44,0% | 46,0% | 48,0% | 52,0% |
| 1 : 2 | 33,3% | 35,0% | 36,7% | 38,3% | 40,0% | 43,3% |
| 1 : 3 | 25,0% | 26,2% | 27,5% | 28,7% | 30,0% | 32,5% |

Kolom `0,30` adalah batas Scalping di profile `AGGRESSIVE`. Dengan TP1 1:1, sinyal harus benar 65% hanya untuk impas.

**Jarak SL minimum per batas biaya.** Tabel ini berlaku untuk broker mana pun: cari spread yang sedang tampil di terminal, lalu baca ke kanan.

| Spread | Batas 0,10R | Batas 0,15R | Batas 0,20R | Batas 0,30R |
|---|---:|---:|---:|---:|
| XAUUSD 0,10 USD | 1,00 | 0,67 | 0,50 | 0,33 |
| XAUUSD 0,20 USD | 2,00 | 1,33 | 1,00 | 0,67 |
| XAUUSD 0,30 USD | 3,00 | 2,00 | 1,50 | 1,00 |
| XAUUSD 0,50 USD | 5,00 | 3,33 | 2,50 | 1,67 |
| Forex 0,5 pip | 5,0 | 3,3 | 2,5 | 1,7 |
| Forex 1,0 pip | 10,0 | 6,7 | 5,0 | 3,3 |
| Forex 1,5 pip | 15,0 | 10,0 | 7,5 | 5,0 |
| Forex 2,5 pip | 25,0 | 16,7 | 12,5 | 8,3 |

Angka SL untuk XAUUSD dalam USD, untuk forex dalam pip. Komisi ditambahkan ke spread sebelum dibaca. EA menghitung ini dari data terminal, bukan dari tabel.

### 3.4 Batasan teknis MT5 yang membentuk arsitektur

| Fakta | Konsekuensi | Ref |
|---|---|---|
| Setiap EA berjalan di thread sendiri, sedangkan semua indicator pada satu symbol berbagi satu thread | Scanner multi-symbol lebih aman di EA daripada di indicator | R15 |
| Saat tombol Algo Trading dimatikan, EA tetap menerima tick dan tetap berjalan, hanya permintaan order yang dilarang | EA ini bisa dipakai dengan **Algo Trading OFF** sebagai lapisan pengaman tambahan | R16 |
| Fungsi kalender ekonomi tidak bisa dipakai di Strategy Tester (error 4014) | Data kalender harus diekspor ke file lebih dulu | R17 |
| Waktu kalender mengikuti jam server saat ini, jadi data historis lintas DST perlu dikoreksi sendiri | Ekspor disimpan dalam UTC dengan offset sesuai tanggal kejadian | R17 |
| Event klik, keyboard, dan mouse tidak dikirim ke `OnChartEvent` di tester, termasuk visual mode | Di tester, engine start otomatis dan preset dibaca dari input | R18 |
| Di tester, `TimeGMT()` sama dengan jam server | Offset server tidak dibaca dari `TimeGMT()`, melainkan dari pola close mingguan di histori H1 | R19, R40 |
| Timer tetap jalan di tester. Timer 1 detik pada mode open prices H4 dipanggil 14.400 kali per candle | Timer UI dimatikan di tester | R20 |
| Pada tester non-visual, objek grafis tidak dibuat | Data tidak boleh disimpan di objek chart | R21 |
| `ChartIndicatorAdd` hanya bisa untuk indicator dengan symbol dan timeframe yang sama dengan chart | Overlay indikator mengikuti timeframe chart, bukan timeframe bias | R22 |
| Objek digambar sesuai urutan pembuatan. `OBJPROP_ZORDER` hanya mengatur prioritas klik | Daftar dropdown harus dibuat **terakhir** saat dibuka supaya tampil paling atas | R23 |
| Teks objek terpotong di 63 karakter | Label multi-baris dipecah menjadi beberapa objek | R24 |
| `OBJPROP_FONTSIZE` ikut membesar mengikuti scaling Windows, sedangkan ukuran piksel tidak | Piksel dikali DPI dan zoom, sedangkan font hanya dikali zoom | R25 |
| `SendNotification`: maksimal 255 karakter, 2 kali per detik, dan 10 kali per menit | Alert memakai antrean dan pembatas laju | R26 |
| `WebRequest` tidak bisa dipanggil dari indicator dan tidak jalan di tester | Menjaga program tetap EA membuka jalan untuk fungsi eksternal di masa depan | R27 |
| Pergantian symbol, timeframe, input, atau akun memicu `OnDeinit` lalu `OnInit`. `OnDeinit` dibatasi 2,5 detik | State disimpan ke file, dan proses cleanup harus singkat | R16, R28 |
| Tombol `+` dan `-` adalah hotkey bawaan MT5 untuk zoom **chart** | Kombinasi `CTRL` + numpad bisa ikut mengubah skala chart. EA mengembalikan skala chart ke nilai semula | R34, R35 |
| Status tombol `CTRL` bisa dibaca di event keyboard, tetapi hanya kalau chart sedang aktif | Tombol `[-] 100% [+]` di header menjadi cara utama, hotkey sebagai pelengkap | R36 |
| Panel One Click Trading tampil di kiri atas chart | HUD mendeteksi panel itu dan turun ke bawahnya | R35 |
| Sejak build 5260, method di class turunan menyembunyikan method bernama sama di class induk | Interface strategi tidak memakai overload dengan nama sama | R37 |
| Build 6380 mengubah susunan memori struct turunan yang memakai `pack(N)` | File state dan data memakai format **teks berversi**, bukan dump struct biner | R38 |
| Tidak ada properti symbol untuk komisi, tetapi komisi dan fee tercatat di histori deal | Komisi dideteksi dari histori deal, dengan input manual sebagai cadangan | R41 |

### 3.5 Jam pasar dalam WIB

Jam tersibuk forex adalah 15:00–16:00 waktu London, saat ukuran candle rata-rata 58% lebih besar dari normal (R29). Tabel berikut disusun mengikuti urutan malam trading, dari sore sampai siang besoknya.

| Momen | Jam lokal | WIB musim dingin | WIB musim panas |
|---|---|---|---|
| London buka | 08:00 London | 15:00 | 14:00 |
| Overlap London–New York mulai | 08:00 New York | 20:00 | 19:00 |
| Rilis data AS umum | 08:30 New York | 20:30 | 19:30 |
| Bursa saham AS buka | 09:30 New York | 21:30 | 20:30 |
| **Jam tersibuk** | 15:00–16:00 London | 22:00–23:00 | 21:00–22:00 |
| London tutup, overlap selesai | 17:00 London | 00:00 | 23:00 |
| Keputusan suku bunga The Fed | 14:00 New York | 02:00 | 01:00 |
| Bursa saham AS tutup | 16:00 New York | 04:00 | 03:00 |
| **Rollover** | 17:00 New York | 05:00 | 04:00 |
| Rollover umumnya kembali normal | 18:00 New York | 06:00 | 05:00 |
| Tokyo buka | 09:00 Tokyo | 07:00 | 07:00 |

"Musim" mengikuti belahan bumi utara: musim panas kira-kira pertengahan Maret sampai akhir Oktober.

**Rollover adalah jebakan khusus untuk trading malam.** Pada jam itu penyedia likuiditas menarik diri, sehingga spread melebar. Contoh terukur di satu server MT5: median spread EURUSD naik dari 0,0 menjadi 1,7 pip selama jam rollover, lalu kembali ke 0,0 (R39). Di emas efeknya biasanya lebih kuat, dan sebagian broker berhenti memberi kuotasi sama sekali (R42).

Akibatnya ada dua. Entry baru menjadi mahal, dan SL yang dekat bisa tersentuh **hanya karena spread**, padahal harga tengahnya tidak ke sana. Candle MT5 digambar dari harga Bid, jadi SL posisi SELL yang tersentuh lewat Ask sering tidak terlihat di chart. Penanganannya ada di [bab 13.4](#134-tag-risiko) dan [bab 17.1](#171-kenapa-scorecard-wajib).

> AS dan Eropa mengganti jam musim panas di tanggal berbeda. Selama beberapa minggu di Maret dan sekitar akhir Oktober, selisih London dan New York menjadi 4 jam, bukan 5. EA menghitung ini otomatis lewat Time Service.

---

## 4. Keputusan Arsitektur

Semua keputusan di tabel ini berstatus **final**.

| ID | Keputusan | Alasan |
|---|---|---|
| AD-01 | Program berbentuk EA, bukan indicator | Thread terpisah, timer, scanner, metrik lewat `OnTester`, dan ruang untuk fungsi eksternal di masa depan |
| AD-02 | Tidak ada fungsi order di seluruh kode | Permintaan utama: eksekusi manual |
| AD-03 | Sinyal dihitung di candle close dan bersifat permanen | Mencegah repaint |
| AD-04 | Engine terpisah dari UI. Engine harus bisa jalan tanpa HUD | Bisa dites di tester non-visual |
| AD-05 | Fungsi yang sama dipakai untuk live, replay histori, dan tester | Mencegah hasil backtest berbeda dari live |
| AD-06 | HUD dibuat dari objek native MT5, tanpa `CCanvas` | Cocok dengan tema datar, dan lebih ringan dipelihara |
| AD-07 | Spesifikasi broker dan symbol dibaca saat runtime | Berlaku untuk broker dan tipe akun apa pun |
| AD-08 | Semua jarak memakai ATR atau R, bukan pip tetap | Berlaku untuk forex, metal, dan indeks |
| AD-09 | Strategi memakai interface yang seragam | Menambah strategi tidak mengubah engine |
| AD-10 | Fundamental menjadi gate dan pengubah skor, bukan pemicu entry | Temuan R5 |
| AD-11 | Hanya indikator bawaan MT5 dan objek chart, tanpa custom indicator terpisah | Struktur folder hanya berisi `.mq5` entry point dan `.mqh` |
| AD-12 | Setiap sinyal dicatat, termasuk yang ditolak filter | Bisa mengukur apakah sebuah filter benar-benar membantu |
| AD-13 | HUD memakai tab, posisi kiri atas | Scanner, statistik, dan news muat tanpa menutupi chart |
| AD-14 | Profile adalah **kumpulan angka**, bukan cabang kode | Satu logika strategi dipakai tiga profile, jadi tidak ada tiga versi yang harus dirawat |
| AD-15 | Ketiga profile dihitung **paralel** di setiap candle, tetapi hanya profile aktif yang menerbitkan sinyal | Perbandingan profile terkumpul sekaligus, tanpa menunggu satu per satu |
| AD-16 | Profile hanya mengubah aturan sinyal, tidak pernah menaikkan lot | Agresif dalam frekuensi, bukan dalam ukuran risiko |
| AD-17 | SMC/ICT adalah pengubah skor, bukan gate dan bukan pemicu entry | Temuan R30 sampai R33 |
| AD-18 | Biaya spread dihitung sekali, lewat harga Ask dan Bid | Mengurangkan spread lagi akan menghitung biaya dua kali |
| AD-19 | File state memakai teks berversi | Tahan terhadap perubahan build MT5 (R38) |
| AD-20 | Jam server dideteksi dari close mingguan di histori | Bekerja sama di live dan tester (R40) |
| AD-21 | Sesi hanya memengaruhi skor. Hard gate sesi tersedia sebagai checkbox, default OFF | Trader memakai EA hampir 24 jam |

**Lapisan pengaman AD-02:** tidak ada `#include <Trade/Trade.mqh>`, tidak ada `OrderSend`, `OrderSendAsync`, atau `CTrade`. Setiap Part ditutup dengan pencarian kata kunci tersebut di seluruh source. `OrderCalcProfit` dan `OrderCalcMargin` boleh dipakai karena hanya menghitung. Fungsi `HistoryDeal*` boleh dipakai karena hanya membaca.

---

## 5. Arsitektur Sistem

### 5.1 Komponen dan aliran data

```mermaid
flowchart TB
    T["MT5 Terminal<br/>Ticks, Bars, Calendar, Symbol specs, Deal history"]
    M["Market Layer<br/>SymbolResolver, TimeService, CostModel,<br/>IndicatorPool, PriceStructure, CalendarSource"]
    E["Engine<br/>State machine and orchestration"]
    SC["ScannerEngine<br/>11 symbols, one per turn"]
    P["Signal Pipeline<br/>Context, Strategy or AutoRouter, SmcModule,<br/>TradePlan, FilterChain, ScoreEngine"]
    PR["ProfileRules<br/>STANDARD, ADAPTIVE, AGGRESSIVE"]
    R["SignalRegistry<br/>Published, PARALLEL, and SHADOW signals"]
    SV["Services<br/>Scorecard, LotCalculator, AlertManager, Logger, StateStore"]
    V["Presentation<br/>HudPanel, ChartRenderer, IndicatorOverlay"]
    C["Chart Window"]

    T --> M
    M --> P
    PR --> P
    E --> P
    SC --> P
    E --> SC
    P --> R
    R --> SV
    R --> V
    SV --> V
    V --> C
    C -.->|"Click and key events"| V
    V -.->|"Commands"| E
```

| Layer | Tugas | Boleh diakses oleh |
|---|---|---|
| Market | Membaca harga, indikator, waktu, kalender, biaya, dan spesifikasi symbol | Core |
| Core (Engine, Scanner, Pipeline, Registry) | Menghasilkan dan menyimpan sinyal | Services, Presentation (baca saja) |
| Services | Mengukur, menghitung lot, mengirim alert, mencatat | Presentation (baca saja) |
| Presentation | Menampilkan data dan meneruskan klik | Tidak ada |

### 5.2 Aturan ketergantungan antar layer

- Presentation hanya membaca snapshot dari Core dan mengirim command. Tidak ada perhitungan sinyal di UI.
- Core tidak pernah memanggil fungsi `Object*` atau `Chart*`.
- Strategi hanya menerima `SymbolContext`, `ProfileRules`, dan catatan statusnya sendiri. Strategi tidak boleh memanggil `iMA`, `CopyRates`, atau fungsi waktu secara langsung.
- Strategi tidak boleh tahu nama profile yang sedang berjalan. Strategi hanya membaca angkanya.
- Market Layer adalah satu-satunya tempat yang membaca data terminal.

### 5.3 State machine engine

```mermaid
stateDiagram-v2
    direction LR
    [*] --> STOPPED
    STOPPED --> WARMING_UP: START
    WARMING_UP --> RUNNING: Data ready
    WARMING_UP --> ERROR: Timeout
    ERROR --> WARMING_UP: Retry
    RUNNING --> NEWS_PAUSE: News opens
    NEWS_PAUSE --> RUNNING: News closes
    RUNNING --> DATA_WAIT: Data lost
    DATA_WAIT --> RUNNING: Data restored
```

Tombol `STOP ALGO ENGINE` mengembalikan engine ke `STOPPED` dari state mana pun. Transisi ini tidak digambar supaya diagram tetap terbaca.

| Kejadian | Perilaku |
|---|---|
| Klik START | Cek symbol, sinkronisasi histori, replay histori, lalu masuk RUNNING |
| Pindah symbol atau timeframe | State disimpan, EA init ulang, engine **lanjut otomatis** |
| Pindah profile atau strategi | Berlaku mulai candle berikutnya. Sinyal yang sudah terbit tidak berubah |
| Zoom, pindah tab, dan checkbox indikator | Hanya tampilan. Engine tidak terganggu |
| Terminal ditutup lalu dibuka lagi | Default **STOPPED**. Bisa diubah lewat input `InpAutoResume` |
| Pindah akun | Spesifikasi symbol, biaya, dan jam server dideteksi ulang |
| Berjalan di Strategy Tester | Langsung RUNNING tanpa klik |
| Jendela news aktif | NEWS_PAUSE hanya berlaku untuk symbol yang terdampak, dengan durasi sesuai profile |
| Rollover | Tetap RUNNING. Sinyal diberi tag `ROLLOVER RISK` |
| Koneksi putus | DATA_WAIT. Candle yang terlewat diproses setelah tersambung dan ditandai `LATE`, tanpa alert |

### 5.4 Event MT5 dan pembagian kerja

| Event | Yang dikerjakan | Yang dilarang |
|---|---|---|
| `OnInit` | Muat state, deteksi lingkungan, buat HUD, nyalakan timer | Perhitungan berat. Warm-up dikerjakan bertahap di timer |
| `OnTick` | Deteksi candle baru, perbarui pelacakan sinyal aktif | Menggambar ulang seluruh HUD |
| `OnTimer` (250 ms) | Warm-up, giliran scanner, hitung mundur, antrean alert | Dipakai di tester |
| `OnChartEvent` | Klik, zoom, resize, input risiko | Perhitungan sinyal |
| `OnTester` | Hitung statistik dan ekspor hasil | Fungsi UI |
| `OnDeinit` | Simpan state, hapus objek, lepas handle indikator | Proses yang bisa melewati 2,5 detik |

### 5.5 Anggaran performa

Target `[H]`, diukur dengan `GetMicrosecondCount()` di Part 13.

| Aspek | Target |
|---|---|
| `OnTick` tanpa candle baru | Rata-rata di bawah 1 ms |
| Proses candle baru, 1 symbol, 3 profile | Di bawah 50 ms |
| Pembaruan HUD | Maksimal 4 kali per detik, dan hanya objek yang berubah |
| Jumlah objek chart | Di bawah 800 dengan 100 sinyal lama dan SMC ON |
| Dampak ke chart | Tidak ada jeda yang terasa saat scroll atau zoom |

---

## 6. Auto Detect dan Kompatibilitas Broker

### 6.1 Yang dideteksi otomatis

Urutan umumnya selalu sama: **deteksi otomatis, lalu override manual kalau diisi, lalu peringatan yang jelas kalau keduanya tidak tersedia.** EA tidak pernah menebak diam-diam.

| Aspek | Sumber deteksi | Kalau tidak terdeteksi |
|---|---|---|
| Nama symbol dan suffix | Nama symbol chart dan tabel alias | Symbol tetap jalan dengan nama aslinya, kelas `OTHER` |
| Kelas symbol | Mata uang dasar dan profit, mode perhitungan, tabel alias | `OTHER`: filter news memakai mata uang profit, S4 nonaktif |
| Kontrak, digit, tick, langkah lot | `SymbolInfoDouble` dan `SymbolInfoInteger` | Symbol ditandai `N/A` |
| Mata uang akun, termasuk akun Cent | `ACCOUNT_CURRENCY` dan `OrderCalcProfit` | Lot tampil `--` dengan alasan |
| Spread | Selisih Ask dan Bid saat ini | Sinyal ditahan |
| Komisi | Histori deal ([bab 6.4](#64-deteksi-komisi)) | Input manual. Kalau kosong, HUD menampilkan `COMMISSION UNKNOWN` |
| Jam server dan aturan DST | Close mingguan di histori H1 ([bab 6.3](#63-time-service)) | Input manual. Kalau kosong, HUD menampilkan `SERVER TIME UNSURE` |
| Jam trading symbol | `SymbolInfoSessionTrade` | Dianggap 24 jam pada hari kerja |
| Gaya trading | Timeframe chart ([bab 10.4](#104-preset-gaya-trading)) | Pilihan terakhir pengguna |
| Panjang histori | Jumlah candle per timeframe | Periode EMA diperpendek dengan tag `SHORT HISTORY` |
| DPI dan ukuran chart | `TERMINAL_SCREEN_DPI`, `CHART_WIDTH_IN_PIXELS`, `CHART_HEIGHT_IN_PIXELS` | Skala 100% |
| Panel One Click Trading | `CHART_SHOW_ONE_CLICK` | HUD di posisi normal |
| Warna label chart | Kecerahan `CHART_COLOR_BACKGROUND` | Teks terang |

### 6.2 Symbol Resolver

1. Gunakan override dari input kalau diisi.
2. Ambil nama symbol chart, lalu pisahkan prefix, inti, dan suffix.
3. Cocokkan inti dengan tabel alias.
4. Untuk scanner, cari kandidat dengan prefix dan suffix yang sama seperti symbol chart.
5. Validasi mata uang, digit, tick size, dan status trading. Kalau gagal, symbol ditandai `N/A` dan **tidak** menghentikan engine.

| Canonical | Alias awal |
|---|---|
| `USTEC` | `NAS100`, `US100`, `USTECH`, `NDX100`, `NQ100` |
| `XAUUSD` | `GOLD` |
| `XAGUSD` | `SILVER` |

Contoh hasil pemisahan: `XAUUSD.vx` menjadi `XAUUSD` + `.vx`, `XAUUSDm` menjadi `XAUUSD` + `m`, dan `XAUUSD` tetap tanpa suffix. Alias baru cukup ditambahkan di satu tabel.

### 6.3 Time Service

Semua logika sesi dan news memakai UTC. Pasar forex tutup setiap Jumat pukul 17:00 New York, dan momen itu selalu diketahui dalam UTC. EA membandingkannya dengan jam close terakhir di histori H1 untuk mendapatkan offset server.

```mermaid
flowchart TD
    A["Read last 60 weekly closes on H1<br/>from a major FX symbol"] --> B["Offset per week =<br/>server close time minus 17:00 New York in UTC"]
    B --> C["Test 3 rules for every base offset:<br/>FIXED, US DST, EU DST"]
    C --> D{"Exactly one rule<br/>fits at least 90%?"}
    D -- Yes --> E["Use it: SERVER TIME AUTO"]
    D -- No --> F{"Manual rule in input?"}
    F -- Yes --> G["Use manual rule"]
    F -- No --> H["Use today's offset only<br/>and show SERVER TIME UNSURE"]
```

```text
utc = server_time - offset(date, rule)

rule = AUTO         -> hasil deteksi di atas
       US_DST(base) -> base, ditambah 1 jam selama musim panas Amerika
       EU_DST(base) -> base, ditambah 1 jam selama musim panas Eropa
       FIXED(n)     -> offset tetap sepanjang tahun
```

**Hasil simulasi algoritma.** Diuji pada 6 pola jam server × 12 titik tanggal dengan data ideal:

| Panjang histori H1 | Aturan ditemukan tepat | Masih ambigu | Salah |
|---:|---:|---:|---:|
| 4 minggu | 6 dari 72 | 66 | 0 |
| 12 minggu | 28 dari 72 | 44 | 0 |
| 26 minggu | 62 dari 72 | 10 | 0 |
| **40 minggu atau lebih** | **72 dari 72** | **0** | **0** |

Jadi histori H1 minimal satu tahun sudah cukup. Histori pendek menghasilkan jawaban "ambigu", bukan jawaban salah. Pada data nyata, minggu dengan libur dan close lebih awal akan menurunkan kecocokan, sehingga ambangnya 90% dan bukan 100%.

Di live, hasil ini dicek silang dengan selisih `TimeTradeServer()` dan `TimeGMT()`. Kalau berbeda, penyebab tersering adalah jam komputer yang salah, dan HUD memberi peringatan.

### 6.4 Deteksi komisi

```text
Ambil deal 90 hari terakhir untuk symbol yang sama
Kelompokkan per DEAL_POSITION_ID, ambil posisi yang sudah tertutup penuh
Komisi per lot = |total DEAL_COMMISSION + total DEAL_FEE| / volume yang ditutup
Hasil          = median dari maksimal 20 posisi terakhir (round-turn, mata uang akun)
```

- Input `InpCommissionPerLot` menimpa hasil deteksi kalau diisi.
- Akun tanpa komisi terdeteksi sebagai 0 setelah ada minimal satu posisi yang tertutup.
- Sebelum ada histori deal, biaya dihitung dari spread saja dan HUD menampilkan `COMMISSION UNKNOWN`.
- Komisi yang ditagih sebagai transaksi terpisah (harian atau bulanan) tidak bisa dibagi per posisi. Untuk kasus itu, dipakai input manual.

### 6.5 Kebutuhan histori

| Data | Minimal | Kalau kurang |
|---|---|---|
| Signal TF | 300 candle | Engine tetap `WARMING_UP`, HUD menampilkan kemajuan, contoh `WARMING UP 143/300` |
| Bias TF | 250 candle | Bias memakai EMA20 dan EMA50, bukan EMA50 dan EMA200. Tag `SHORT HISTORY` |
| Bias TF setelah diperpendek | 60 candle | Bias menjadi `UNCERTAIN` |
| H1 untuk Time Service | 40 minggu | Dipakai offset hari ini, dan HUD menampilkan `SERVER TIME UNSURE` |

Baris kedua penting untuk gaya Position. EMA200 di timeframe bulanan butuh lebih dari 16 tahun data, dan banyak broker tidak menyediakannya.

---

## 7. Struktur Folder dan Modul

Lokasi instalasi: `MQL5/Experts/EA-AdvancedSignalGen/`.

```text
EA-AdvancedSignalGen/
├── EA_Signal_Engine.mq5                  # Entry point: event handler saja, tanpa logika
└── MQL5_Resources/                       # Semua resource EA
    └── Signal_Engine/                    # Semua .mqh
        ├── Core/
        │   ├── Defines.mqh               # Versi, prefix objek, konstanta
        │   ├── Enums.mqh                 # Semua enum
        │   ├── Types.mqh                 # Struct: SSignal, SSymbolContext, SProfileRules
        │   ├── Engine.mqh                # Orkestrator dan state machine
        │   ├── Logger.mqh                # Log HUD, Experts tab, dan file
        │   └── StateStore.mqh            # Simpan dan muat state, format teks berversi
        ├── Config/
        │   ├── Inputs.mqh                # Semua input parameter
        │   ├── ProfilePresets.mqh        # Angka untuk 3 profile
        │   ├── StylePresets.mqh          # Preset gaya trading
        │   └── StrategyPresets.mqh       # Parameter default strategi
        ├── Market/
        │   ├── SymbolResolver.mqh        # Alias, prefix, suffix, validasi
        │   ├── SymbolContext.mqh         # Snapshot data per symbol
        │   ├── TimeService.mqh           # UTC, DST, sesi, rollover, akhir pekan
        │   ├── CostModel.mqh             # Spread, deteksi komisi, biaya dalam R
        │   ├── BarDetector.mqh           # Deteksi candle baru
        │   ├── IndicatorPool.mqh         # Handle indikator dipakai bersama
        │   └── PriceStructure.mqh        # Swing, PDH/PDL, support/resistance
        ├── Strategy/
        │   ├── StrategyBase.mqh          # Interface
        │   ├── StrategyFactory.mqh
        │   ├── TrendPullback.mqh         # S1
        │   ├── DonchianBreakout.mqh      # S2
        │   ├── MeanReversion.mqh         # S3
        │   ├── SessionBreakout.mqh       # S4
        │   ├── PriceActionSR.mqh         # S5
        │   ├── CandlePatterns.mqh        # Pinbar, engulfing, star, rejection
        │   ├── Regime.mqh                # TREND, EXPANSION, RANGE, TRANSITION, SHOCK
        │   └── AutoRouter.mqh            # Mode Auto
        ├── Smc/
        │   ├── MarketStructure.mqh       # BOS dan CHoCH
        │   ├── OrderBlocks.mqh
        │   ├── FairValueGaps.mqh
        │   ├── LiquiditySweeps.mqh
        │   └── SmcModule.mqh             # Gabungan dan pengubah skor
        ├── Signal/
        │   ├── TradePlan.mqh             # Entry, SL, TP, R:R
        │   ├── ScoreEngine.mqh           # Skor 0-100
        │   ├── RiskTags.mqh              # COUNTER-TREND, NEWS RISK, dan lainnya
        │   └── SignalRegistry.mqh        # Daftar sinyal, anti duplikat
        ├── Filter/
        │   ├── FilterBase.mqh
        │   ├── FilterChain.mqh
        │   └── Filters.mqh               # Cost, news, session, trend, regime, volatility
        ├── Fundamental/
        │   ├── CalendarSource.mqh        # Live API atau file CSV
        │   ├── CalendarExporter.mqh      # Ekspor kalender untuk tester
        │   └── MacroBias.mqh             # Skor per mata uang
        ├── Scanner/
        │   └── ScannerEngine.mqh
        ├── Tracking/
        │   ├── VirtualTracker.mqh        # Simulasi hasil sinyal
        │   ├── Scorecard.mqh             # Statistik per profile, sesi, dan strategi
        │   └── ReportExporter.mqh        # CSV dan nilai OnTester
        ├── Risk/
        │   └── LotCalculator.mqh
        ├── Alert/
        │   └── AlertManager.mqh
        ├── UI/
        │   ├── Theme.mqh                 # Warna, font, spacing
        │   ├── UiScaler.mqh              # DPI dan zoom
        │   ├── KeyboardHandler.mqh       # Hotkey zoom
        │   ├── Controls.mqh              # Button, segmented, checkbox, dropdown, tab, edit
        │   ├── HudPanel.mqh              # Layout dan routing event
        │   ├── HudTabs.mqh               # Signal, Scanner, Stats, News
        │   ├── ChartRenderer.mqh         # Segitiga, label, level SL/TP
        │   ├── SmcRenderer.mqh           # Kotak OB dan FVG, garis struktur
        │   └── IndicatorOverlay.mqh      # Checkbox indikator
        └── Test/
            └── SelfTest.mqh              # Tes internal
```

**Aturan path**

| Hal | Aturan |
|---|---|
| Entry point ke modul | Path relatif lewat `MQL5_Resources`, contoh `#include "MQL5_Resources/Signal_Engine/Core/Engine.mqh"` |
| Antar modul | Path relatif dari file yang memanggil, contoh `#include "../Core/Types.mqh"` (R43) |
| Kurung siku `#include <...>` | Hanya untuk Standard Library bawaan MT5, karena pencariannya hanya di `MQL5/Include` (R43). Modul EA tidak pernah memakainya |
| Yang di-compile | Hanya `EA_Signal_Engine.mq5`. Hasilnya, `EA_Signal_Engine.ex5`, muncul di folder yang sama (R44) |

Tidak ada modul yang menulis `MQL5_Resources` di dalam path-nya. Hanya entry point yang mengenal nama itu, jadi `Signal_Engine/` bisa dipindah lagi di masa depan dengan mengubah satu file saja.

**File yang dibuat saat runtime**

| Lokasi | Isi |
|---|---|
| `MQL5/Files/AdvancedSignalGen/state_*.txt` | Pilihan HUD dan status engine per chart, format `key=value` dengan nomor versi |
| `MQL5/Files/AdvancedSignalGen/signals_*.csv` | Riwayat sinyal dan hasilnya |
| `MQL5/Files/AdvancedSignalGen/log_*.txt` | Log harian |
| `Common/Files/AdvancedSignalGen/calendar.csv` | Ekspor kalender, dibaca oleh tester |
| `Common/Files/AdvancedSignalGen/tester_*.csv` | Hasil backtest |

Ekspor kalender dijalankan dari tombol di tab NEWS, jadi tidak perlu file script `.mq5` tambahan. Kalau versi file state tidak dikenal, EA memakai default dan mencatatnya di log, bukan berhenti dengan error.

---

## 8. Pipeline Sinyal

### 8.1 Alur per candle close

**Tahap 1: dikerjakan satu kali per candle**

```mermaid
flowchart TD
    A["New bar detected"] --> B{"Data synchronized?"}
    B -- No --> B1["Skip and log DATA_WAIT"]
    B -- Yes --> C["Build SymbolContext from closed bars"]
    C --> D["Compute Bias, Momentum, Regime, SMC facts"]
    D --> E["Run stage 2 three times:<br/>STANDARD, ADAPTIVE, AGGRESSIVE"]
    E --> F["Send snapshot to HUD and Scorecard"]
```

**Tahap 2: diulang untuk setiap profile**

```mermaid
flowchart TD
    G["Pick strategy,<br/>or AutoRouter if Auto"] --> H["Evaluate BUY and SELL rules<br/>with this profile's numbers"]
    H --> I{"Candidate?"}
    I -- No --> I1["No record"]
    I -- Yes --> J["Trade plan: Entry, SL, TP"]
    J --> K{"Gates passed?"}
    K -- No --> K1["SHADOW with reason"]
    K -- Yes --> S["Score, plus macro<br/>and SMC modifiers"]
    S --> M{"Score enough?"}
    M -- No --> K1
    M -- Yes --> X{"Active profile?"}
    X -- No --> X1["PARALLEL, track silently"]
    X -- Yes --> N["Publish: label, alert, tracking"]
```

Bagian yang berat (membaca data dan menghitung indikator) ada di tahap 1, jadi menghitung tiga profile hanya menambah sedikit beban. Untuk scanner, tahap 2 hanya dijalankan untuk profile aktif.

### 8.2 Aturan anti-repaint

1. Keputusan memakai candle dengan indeks 1 atau lebih tua. Candle 0 yang masih berjalan tidak pernah dipakai.
2. Data timeframe besar juga hanya dari candle yang **sudah close pada waktu sinyal**. Saat replay histori, indeksnya dicari berdasarkan waktu, bukan disamakan dengan indeks sekarang.
3. Swing high/low baru dianggap ada setelah candle konfirmasi di kanannya lengkap.
4. Order block baru dianggap ada setelah candle yang menembus struktur close. Kotaknya digambar mundur ke candle asalnya, tetapi waktu konfirmasinya disimpan dan dipakai dalam perhitungan.
5. Entry dicatat di tick pertama candle berikutnya: Ask untuk BUY, Bid untuk SELL.
6. Sinyal yang sudah terbit tidak boleh dihapus atau dipindah. Yang berubah hanya statusnya.

**Parity test:** sinyal dari replay histori harus sama persis dengan sinyal yang terbit live pada periode yang sama, untuk ketiga profile. Perbedaan apa pun dianggap bug.

### 8.3 Pre-alert `SETUP`

Trader butuh waktu untuk bersiap, terutama saat scalping. Karena itu ada status `SETUP`: kondisi awal sudah terpenuhi, tetapi trigger belum muncul.

- Tampil hanya di HUD dan scanner dengan warna kuning
- Tidak digambar sebagai segitiga, tidak masuk scorecard, dan boleh batal
- Alert-nya opsional dan default OFF

---

## 9. Status dan Siklus Hidup Sinyal

### 9.1 Arti setiap status

Banyak istilah yang diminta sebenarnya sinonim. Supaya tidak tumpang tindih, setiap kelompok punya tugas sendiri.

| Kelompok | Nilai | Pertanyaan yang dijawab | Sumber |
|---|---|---|---|
| **Bias** | `BULLISH` / `BEARISH` / `UNCERTAIN` | Arah di timeframe besar? | Bias TF |
| **Momentum** | `UP` / `DOWN` / `UNCERTAIN` | Dorongan harga saat ini? | Signal TF |
| **Signal** | `BUY` / `SELL` / `SETUP` / `WAIT` | Perlu masuk sekarang? | Strategi |
| **Position view** | `LONG` / `SHORT` / `NONE` | Sinyal masih berjalan? | Virtual tracker |

> `LONG` dan `SHORT` adalah status sinyal virtual, **bukan** posisi asli di akun.

### 9.2 Rumus awal `[H]`

```text
BIAS (Bias TF, candle close)
  BULLISH    : EMA50 > EMA200  dan  Close > EMA200
  BEARISH    : EMA50 < EMA200  dan  Close < EMA200
  UNCERTAIN  : selain itu

MOMENTUM (Signal TF, candle close)
  slope      = (EMA20[1] - EMA20[4]) / ATR14[1]
  UP         : Close > EMA20  dan  slope > +0.10
  DOWN       : Close < EMA20  dan  slope < -0.10
  UNCERTAIN  : selain itu
```

### 9.3 Regime pasar `[H]`

Regime dihitung di setiap candle, baik saat mode manual maupun Auto. Pemeriksaan berjalan dari atas, dan yang pertama cocok dipakai.

`SHOCK` diperiksa **per profile** di tahap 2, karena batasnya berbeda: 2,5 di `STANDARD`, 3,0 di `ADAPTIVE`, dan 4,0 di `AGGRESSIVE`. Empat regime lainnya sama untuk semua profile dan dihitung satu kali di tahap 1. HUD menampilkan regime menurut profile yang aktif.

`atrRatio = ATR14[1] / rata-rata ATR14 selama 50 candle`

| Urutan | Regime | Syarat |
|---:|---|---|
| 1 | `SHOCK` | `atrRatio` melewati batas atas filter volatilitas profile |
| 2 | `TREND` | ADX14 ≥ 25 dan Bias bukan `UNCERTAIN` |
| 3 | `EXPANSION` | `atrRatio` ≥ 1,3 dan ADX naik dibanding 3 candle lalu |
| 4 | `RANGE` | ADX14 < 20 dan `atrRatio` < 1,2 |
| 5 | `TRANSITION` | Selain itu |

### 9.4 Siklus hidup

```mermaid
stateDiagram-v2
    [*] --> WAIT
    WAIT --> SETUP: Setup met
    SETUP --> WAIT: Cancelled
    SETUP --> CONFIRMED: Trigger on bar close
    WAIT --> CONFIRMED: Trigger without setup
    CONFIRMED --> ACTIVE: First tick of next bar
    ACTIVE --> TP1_HIT: Price reached TP1
    TP1_HIT --> TP2_HIT: Price reached TP2
    TP1_HIT --> SL_HIT: Price returned to SL
    ACTIVE --> SL_HIT: Price reached SL
    ACTIVE --> TIME_STOP: Max holding bars
    TP1_HIT --> TIME_STOP: Max holding bars
    TP2_HIT --> [*]
    SL_HIT --> [*]
    TIME_STOP --> [*]
```

Sinyal Scalping dan Day Trading yang masih aktif saat pasar tutup di akhir pekan juga diselesaikan sebagai `TIME_STOP` di harga terakhir. Alasannya: gap akhir pekan bukan bagian dari strategi intraday, dan memasukkannya akan mengacaukan statistik.

**Entry window untuk eksekusi manual.** Setelah sinyal terbit, label menampilkan salah satu dari:

| Status | Syarat | Pesan HUD |
|---|---|---|
| `VALID` | Umur ≤ 2 candle dan harga belum lari lebih dari 0,25R dari entry | `ENTRY VALID` |
| `CHASING` | Harga sudah lari lebih dari 0,25R searah sinyal | `DO NOT CHASE` |
| `EXPIRED` | Lewat 2 candle | `ENTRY EXPIRED` |

Alasannya: kalau masuk telat 0,25R pada sinyal dengan target 2R dan SL di harga yang sama, risikonya menjadi 1,25R dan sisa targetnya 1,75R. R:R turun dari 2,0 menjadi 1,4. Batas ini sama di semua profile karena menyangkut matematika entry, bukan karakter trading.

**Sinyal berlawanan arah.** Kalau sinyal SELL terbit saat LONG masih aktif, sinyal lama tetap dilacak sampai selesai. HUD menampilkan `OPPOSITE SIGNAL` supaya trader bisa memutuskan sendiri apakah posisinya ditutup manual.

---

## 10. Profile dan Gaya Trading

Dua pengaturan ini sengaja dipisah karena menjawab pertanyaan berbeda:

- **Gaya (Style)** menjawab *seberapa lama posisi dipegang*. Mengatur timeframe, jarak SL, dan target.
- **Profile** menjawab *seberapa mudah sinyal diterbitkan*. Mengatur kelonggaran aturan.

### 10.1 Tiga profile

| Tombol HUD | Nama lengkap (tooltip) | Karakter |
|---|---|---|
| `STANDARD` | Standard Profile (Default) | Hanya sinyal yang semua syaratnya searah. Jumlah sinyal paling sedikit |
| `ADAPTIVE` | Medium Profile (Adaptive) | Syarat melonggar saat trend jelas, dan mengetat saat pasar tidak jelas |
| `AGGRESSIVE` | Aggressive Profile (Non Conservative Trading) | Masuk lebih awal, boleh melawan arah besar, dan boleh berkali-kali di satu pullback |

Tiga tombol ini adalah *segmented control*: tepat satu yang aktif. Default saat pertama dipasang adalah `STANDARD`. Pilihan terakhir disimpan dan dipulihkan otomatis.

### 10.2 Aturan umum per profile `[H]`

| Aturan | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---|---|---|
| Skor minimum | 65 Scalping, 60 gaya lain | Mengikuti regime, 50–65 | 45 |
| Arah Bias TF | Harus searah | Searah atau `UNCERTAIN` | Bebas. Kalau berlawanan diberi tag `COUNTER-TREND` |
| Sinyal searah per pullback (S1) | 1 | 2 | 3 |
| Jarak minimal antar sinyal searah | Tidak relevan | 3 candle | 3 candle |
| Rentang `atrRatio` yang diterima | 0,6–2,5 | 0,5–3,0 | 0,4–4,0 |
| Tag `HIGH VOLATILITY` | Tidak perlu | `atrRatio` di atas 2,5 | `atrRatio` di atas 2,5 |
| News high impact, sebelum / sesudah | 30 / 60 menit | 15 / 30 menit | 10 / 15 menit |
| Tag `NEWS RISK` | Hanya Swing dan Position | Di dalam 30 / 60 menit | Di dalam 30 / 60 menit |
| Batas biaya | Lihat [bab 10.5](#105-batas-biaya-per-gaya-dan-profile) | Lihat bab 10.5 | Lihat bab 10.5 |

**Skor minimum profile ADAPTIVE**

| Regime | Skor minimum | Alasan |
|---|---:|---|
| `TREND` | 50 | Kondisi yang bukti risetnya paling kuat |
| `EXPANSION` | 55 | Gerakan besar, tetapi sering berbalik |
| `RANGE` | 55 | Hanya cocok untuk S3 dan S5 |
| `TRANSITION` | 65 | Arah belum jelas |
| `SHOCK` | Tidak ada sinyal | Pasar tidak normal |

### 10.3 Yang sama di semua profile

Profile mengubah **syarat masuk**, bukan prinsip pengukuran atau pengamanan:

- Risiko per trade dan ukuran lot
- Rentang SL dan kelipatan TP dari gaya
- Target pertama minimal 1,0R untuk strategi yang targetnya mengikuti level harga
- Batas `DO NOT CHASE`, umur sinyal, dan time stop
- Rumus skor. Skor 70 di `AGGRESSIVE` artinya sama dengan skor 70 di `STANDARD`
- Aturan anti-repaint dan larangan fungsi order

**Kenapa cost gate tidak dihapus di AGGRESSIVE.** Biaya bukan soal gaya. Pada biaya 0,30R dan R:R 1:1,5, sinyal harus benar 52% hanya untuk impas. Di atas itu, sinyal yang bagus pun habis dimakan spread.

**Risiko bertumpuk.** `AGGRESSIVE` bisa menampilkan sampai 3 sinyal aktif searah. Kalau semuanya diambil dengan risiko 1%, total risikonya sekitar 3% untuk **satu** ide trading yang sama. HUD menampilkan `Stack 2/3` dan total risikonya supaya angka ini selalu terlihat.

### 10.4 Preset gaya trading

Semua angka `[H]`. SL dibatasi dalam rentang kelipatan ATR(14) di signal TF.

| Parameter | Scalping | Day Trading | Swing | Position |
|---|---|---|---|---|
| Signal TF utama | M1, M5 | M15, M30, H1 | H4, H8, H12 | D1, W1, MN |
| Signal TF lain yang dikenali | M2, M3, M4 | M6, M10, M12, M20 | H2, H3, H6 | |
| Bias TF | H1 | H4 | D1 | W1 (untuk D1), MN (untuk W1 dan MN) |
| Default TF | M5 | M15 | H4 | D1 |
| Rentang SL | 1,0–1,5 ATR | 1,0–2,0 ATR | 1,5–2,5 ATR | 2,0–3,5 ATR |
| TP1 / TP2 | 1,0R / 1,5R | 1,0R / 2,0R | 1,5R / 3,0R | 2,0R / 4,0R |
| Time stop | 24 candle | 32 candle | 60 candle | 40 candle |
| News guard | Menahan sinyal | Menahan sinyal | Peringatan saja | Peringatan saja |
| Bobot macro bias | 0% | 30% | 70% | 100% |
| Risiko default | 0,5% | 1,0% | 1,0% | 1,0% |

**Default saat pertama dipasang:** Day Trading, M15, Trend Pullback, profile `STANDARD`. Alasannya: gaya ini sering dipakai, tetapi ruang geraknya terhadap spread lebih longgar daripada Scalping.

**Gaya mengikuti timeframe chart.** Saat timeframe diganti, gaya otomatis menyesuaikan. Kalau gaya dipilih manual dan tidak cocok, HUD menampilkan tag `TF MISMATCH` dan tombol `SWITCH TO M15`. Engine tetap memakai timeframe chart supaya label selalu sesuai dengan candle yang terlihat.

### 10.5 Batas biaya per gaya dan profile

`biaya = (spread + komisi + slippage) ÷ jarak SL`. Semua angka `[H]`.

| Gaya | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---:|---:|---:|
| Scalping | 0,15R | 0,20R | 0,30R |
| Day Trading | 0,10R | 0,15R | 0,20R |
| Swing | 0,05R | 0,08R | 0,10R |
| Position | 0,03R | 0,05R | 0,06R |

---

## 11. Spesifikasi 5 Strategi

Aturan di bawah ditulis untuk BUY. SELL adalah kebalikannya. Indeks `[1]` berarti candle terakhir yang sudah close. `ATR` tanpa keterangan berarti ATR(14) di signal TF. Angka di blok aturan memakai nama parameter, dan nilainya ada di tabel profile tepat di bawahnya.

### 11.1 Aturan SL untuk semua strategi

Frasa "dibatasi rentang gaya" berarti:

- SL lebih dekat dari batas bawah: dilebarkan ke batas bawah.
- SL lebih jauh dari batas atas: sinyal **ditolak**, bukan SL-nya dipersempit. SL yang dipaksa masuk ke dalam struktur harga tidak lagi punya dasar.

**SL untuk SELL ditambah spread.** Candle MT5 digambar dari harga Bid, sedangkan SL posisi SELL tersentuh lewat Ask. Tanpa koreksi, SL yang terlihat aman di atas high sebenarnya lebih dekat sebesar satu spread.

```text
SL BUY   = Low acuan  - buffer * ATR
SL SELL  = High acuan + buffer * ATR + spread saat sinyal
```

### 11.2 S1: Trend Pullback (default)

**Ide:** ikut trend besar, masuk setelah koreksi selesai.

```text
Precondition
  Bias sesuai aturan profile
  EMA20[1] > EMA50[1]
  max(ADX14[1..10]) >= ADX_MIN
Setup
  Dalam 5 candle terakhir: Low <= EMA20 + ZONE * ATR
  Tidak ada Close < EMA50 - 0.25 * ATR
Trigger
  Close[1] > EMA20[1]  dan  Close[1] > Open[1]
  Mode STRICT saja: Close[1] > High[2]
Plan
  SL = Low terendah selama pullback - 0.20 * ATR, dibatasi rentang gaya
  TP = kelipatan R dari gaya
Guard
  Maksimal MAX_SIGNAL per pullback
```

| Parameter | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---|---|---|
| `ADX_MIN` | 20 | 18 | 15 |
| `ZONE` | 0 | 0,10 | 0,25 |
| Mode trigger | `STRICT` | `STRICT`, menjadi `EARLY` saat regime `TREND` | `EARLY` |
| `MAX_SIGNAL` | 1 | 2 | 3 |

- `STRICT` menunggu close menembus high candle sebelumnya. `EARLY` cukup close bullish di atas EMA20, sehingga entry lebih awal tetapi lebih sering gagal.
- **Satu pullback** dimulai saat harga pertama kali masuk zona EMA20 setelah 3 candle penuh berada di atasnya. Pullback berakhir saat harga membuat high baru di atas high sebelum pullback, atau saat setup batal.
- ADX dicek dari nilai tertinggi 10 candle terakhir karena ADX biasanya turun saat harga koreksi.

**Lemah saat:** trend sudah tua, atau harga sideways dengan EMA berdekatan.

### 11.3 S2: Donchian Breakout

**Ide:** masuk saat harga keluar dari range dengan volatilitas yang naik.

```text
Level
  Upper = High tertinggi dari N candle sebelum candle sinyal
Precondition
  Bias sesuai aturan profile
  atrRatio > ATR_MIN
Trigger
  Close[1] > Upper
  Body candle >= BODY_MIN dari range candle
  Close[1] - Upper <= CHASE_MAX * ATR            (tidak mengejar harga)
Plan
  SL = Entry - k * ATR, k = nilai tengah rentang gaya
  TP = kelipatan R dari gaya
Guard
  Tidak ada sinyal baru searah sampai harga kembali ke dalam channel
```

| Parameter | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---:|---:|---:|
| `N` | 20 | 20 | 10 |
| `ATR_MIN` | 1,0 | 0,9 | Tidak dicek |
| `BODY_MIN` | 50% | 40% | 30% |
| `CHASE_MAX` | 1,0 | 1,25 | 1,5 |

**Lemah saat:** range sempit yang banyak false breakout. Win rate strategi breakout umumnya rendah, jadi yang dinilai adalah expectancy.

### 11.4 S3: Mean Reversion

**Ide:** saat pasar sideways, harga yang terlalu jauh cenderung kembali ke tengah.

```text
Precondition
  ADX14[1] < ADX_SIG di signal TF
  ADX14[1] < ADX_BIAS di bias TF
  Lebar Bollinger[1] <= WIDEN_MAX * lebar Bollinger[6]   (band tidak sedang melebar)
Setup
  Close[2] < LowerBB(20,2)[2]
  RSI14[2] < RSI_MAX
  Mode WICK juga menerima: Low[1] < LowerBB[1] dan RSI14[1] < RSI_MAX
Trigger
  Close[1] > LowerBB[1]
Plan
  SL  = Low terendah [1..3] - 0.25 * ATR, dibatasi rentang gaya
  TP1 = Middle Bollinger
  TP2 = Upper Bollinger
Guard
  Tolak kalau jarak ke TP1 < 1.0R
  Tidak tersedia untuk gaya Position
```

| Parameter | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---:|---:|---:|
| `ADX_SIG` | 20 | 23 | 25 |
| `ADX_BIAS` | 25 | 28 | 30 |
| `WIDEN_MAX` | 1,2 | 1,3 | 1,5 |
| `RSI_MAX` (BUY), kebalikannya untuk SELL | 30 | 33 | 35 |
| Mode `WICK` | Tidak | Tidak | Ya |

Strategi ini **tidak memakai aturan arah Bias**. Yang menggantikannya adalah batas ADX di dua timeframe.

**Lemah saat:** awal trend baru. Ini strategi yang paling berbahaya kalau filter regime dimatikan, jadi HUD memberi peringatan saat checkbox itu di-uncheck.

### 11.5 S4: Session Breakout

**Ide:** range sesi Asia sering ditembus saat London buka. Untuk indeks AS, yang dipakai adalah range pembukaan New York.

| Item | Forex dan metal | USTEC |
|---|---|---|
| Range | 00:00 UTC sampai 08:00 London | 15 menit pertama sejak 09:30 New York |
| Timeframe | M5, M15, M30 | M5, M15 |

```text
Trigger
  Close[1] > RangeHigh + BUFFER * ATR
  Bias sesuai aturan profile
Plan
  SL = titik tengah range, dibatasi rentang gaya
  TP = kelipatan R dari gaya
Guard
  Maksimal MAX_DAY sinyal per arah per hari
  Sinyal kedua butuh harga kembali ke dalam range lebih dulu
  Tidak tersedia untuk Swing dan Position
```

| Parameter | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---|---|---|
| Jendela forex dan metal (London) | 08:00–11:00 | 08:00–12:00 | 08:00–13:00 |
| Dalam WIB, musim dingin | 15:00–18:00 | 15:00–19:00 | 15:00–20:00 |
| Jendela USTEC (New York) | 09:45–12:00 | 09:45–12:30 | 09:45–13:00 |
| `BUFFER` | 0,10 | 0,05 | 0 |
| Lebar range valid, forex dan metal | 15–60% | 12–70% | 10–80% |
| Lebar range valid, USTEC | 5–40% | 4–50% | 3–60% |
| `MAX_DAY` | 1 | 1 | 2 |

Lebar range dibandingkan dengan rata-rata range harian 14 hari. Range Asia berakhir 07:00 UTC di musim panas dan 08:00 UTC di musim dingin karena mengikuti jam London.

### 11.6 S5: Price Action S/R

**Ide:** pola candle hanya bernilai kalau muncul di level penting.

```text
Level
  Swing high/low (3 candle kiri dan kanan), high/low kemarin, high/low minggu lalu
Precondition
  Bias sesuai aturan profile
  Low[1] berada dalam NEAR * ATR dari support
Trigger (salah satu)
  Bullish pinbar, bullish engulfing, morning star
  Mode LOOSE juga menerima: bullish rejection
Plan
  SL  = Low pola - 0.20 * ATR, dibatasi rentang gaya
  TP  = kelipatan R dari gaya
Guard
  Tolak kalau resistance terdekat < 1.0R dari entry
```

| Parameter | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---:|---:|---:|
| `NEAR` | 0,25 | 0,35 | 0,50 |
| Mode `LOOSE` | Tidak | Tidak | Ya |

**Definisi pola yang bisa dihitung**

| Pola | Aturan |
|---|---|
| Bullish pinbar / hammer | Range ≥ 0,7 ATR. Ekor bawah ≥ 60% range dan ≥ 2× body. Ekor atas ≤ 20% range |
| Bearish pinbar / shooting star | Kebalikannya: ekor **atas** yang dominan |
| Bullish engulfing | Candle [2] turun, candle [1] naik. Body [1] menutup body [2] dengan toleransi 0,05 ATR. Body [1] ≥ 0,5 ATR |
| Morning star | [3] turun dengan body ≥ 0,5 ATR. [2] body ≤ 0,3 ATR. [1] naik dan close di atas titik tengah body [3] |
| Evening star | Kebalikan morning star |
| Bullish rejection (`LOOSE`) | Range ≥ 0,5 ATR. Ekor bawah ≥ 40% range. Close di separuh atas candle |

- **Hammer dan bullish pinbar** adalah bentuk yang sama, jadi dihitung sebagai satu pola. Nama `Hammer` dipakai kalau muncul setelah penurunan.
- Toleransi di engulfing diperlukan karena pasar 24 jam jarang punya gap antar candle.
- Gambar referensi "Candles Signal Marker" hanya dipakai sebagai acuan **gaya label**, bukan acuan pola. Candle berlabel Shooting Star di gambar itu punya ekor bawah panjang, padahal definisinya butuh ekor atas yang dominan.

### 11.7 Matriks kecocokan

| Strategi | Scalping | Day | Swing | Position | Symbol prioritas awal |
|---|:-:|:-:|:-:|:-:|---|
| S1 Trend Pullback | Ya | Ya | Ya | Ya | Semua |
| S2 Donchian Breakout | Uji | Ya | Ya | Ya | XAUUSD, XAGUSD, USTEC |
| S3 Mean Reversion | Uji | Ya | Uji | Tidak | AUDUSD, NZDUSD, USDCAD, EURUSD |
| S4 Session Breakout | M5 saja | M15, M30 | Tidak | Tidak | XAUUSD, GBPUSD, GBPJPY, EURJPY, USTEC |
| S5 Price Action S/R | Uji | Ya | Ya | Ya | Semua |

`Uji` berarti kecocokannya diragukan sejak awal. Kombinasi **apa pun** yang belum lolos gate testing, termasuk yang bertanda `Ya`, tampil dengan tag `EXPERIMENTAL` di HUD.

---

## 12. Modul SMC/ICT

### 12.1 Posisi di dalam engine

SMC/ICT adalah **modul pendukung**, bukan strategi keenam. Modul ini membaca struktur harga, menggambarnya di chart, lalu menambah atau mengurangi skor sinyal dari strategi yang sedang dipakai.

| Switch HUD | Gambar di chart | Pengaruh ke skor | Data |
|---|---|---|---|
| `OFF` (default) | Tidak ada | Tidak ada | Nilai SMC tetap dicatat di CSV untuk perbandingan |
| `ON` | Order block, FVG, sweep, BOS, CHoCH | Maksimal ±10 poin | Dicatat, dan sinyal diberi tag `EXPERIMENTAL` sampai modul lolos testing |

Karena nilai SMC selalu dicatat, pertanyaan "apakah SMC membantu?" bisa dijawab dari satu kumpulan data yang sama, tanpa menjalankan EA dua kali.

### 12.2 Definisi yang bisa dihitung `[H]`

Masalah utama SMC adalah aturannya sering subjektif: dua trader bisa menandai order block yang berbeda di chart yang sama. Definisi berikut dikunci supaya hasilnya selalu sama. Contoh ditulis untuk arah bullish.

| Konsep | Definisi |
|---|---|
| **Swing** | High atau low dengan 3 candle lebih rendah atau lebih tinggi di kiri dan kanannya |
| **BOS** (Break of Structure) | `Close` menembus swing high terakhir saat struktur sudah naik. Tembus dengan ekor saja tidak dihitung. Tembusan pertama saat struktur belum terbentuk juga dihitung sebagai BOS |
| **CHoCH** (Change of Character) | `Close` menembus swing high terakhir saat struktur sebelumnya **turun**. Struktur lalu berubah menjadi naik |
| **Displacement** | Range candle ≥ 1,2 ATR dan body ≥ 60% dari range |
| **Order Block** | Candle turun terakhir sebelum kenaikan yang mengandung displacement dan menghasilkan BOS atau CHoCH, maksimal 10 candle ke belakang. Zonanya dari Low sampai High candle itu |
| **FVG** (Fair Value Gap) | `Low[1] > High[3]`, lebar gap ≥ 0,10 ATR, dan candle [2] adalah displacement |
| **Equal High** | Dua swing high atau lebih dengan selisih ≤ 0,10 ATR |
| **Sweep** | High menembus swing high, equal high, high kemarin, atau high minggu lalu minimal 0,05 ATR, tetapi `Close` kembali di bawah level itu |

### 12.3 Siklus hidup zona

| Zona | Status | Dihapus kalau |
|---|---|---|
| Order Block | `FRESH` → `TESTED` (harga pernah kembali ke zona) → `BROKEN` | `Close` menembus sisi jauh zona, atau umur lebih dari 100 candle |
| FVG | `OPEN` → `PARTIAL` → `FILLED` | Gap tertutup penuh, atau umur lebih dari 50 candle |

Yang digambar maksimal 5 order block dan 5 FVG terdekat dari harga supaya chart tetap terbaca.

### 12.4 Pengaruh ke skor `[H]`

| Konsep | Syarat | Bobot awal | Alasan |
|---|---|---:|---|
| Arah struktur | BOS terakhir searah sinyal | +4, berlawanan −4 | Sejalan dengan bukti bahwa trend adalah dasar terkuat |
| Order Block | Entry berada di zona `FRESH` searah sinyal | +4 | Hasil terbaik di R31, walaupun belum signifikan |
| FVG | FVG `OPEN` searah berada di antara SL dan entry | +2 | Bukti lemah, jadi bobotnya kecil |
| Sweep | Sweep dalam 5 candle terakhir | **0** | Riset menunjuk ke arah berlawanan dari teori populer |
| CHoCH | CHoCH dalam 10 candle terakhir | **0** | Sama seperti sweep |

Totalnya dibatasi ke rentang −10 sampai +10. Sweep dan CHoCH tetap **digambar** saat switch ON, hanya belum memengaruhi skor.

### 12.5 Cara menentukan arah sweep dan CHoCH

```mermaid
flowchart TD
    A["Collect all sweep and CHoCH events<br/>on development data"] --> B["Measure both directions:<br/>continuation and reversal"]
    B --> C{"One direction better<br/>than random entries at 95%?"}
    C -- No --> Z["Weight stays 0<br/>Concept is drawn only"]
    C -- Yes --> D{"Same direction wins<br/>on validation data?"}
    D -- No --> Z
    D -- Yes --> E["Weight +3 or -3<br/>with the direction data supports"]
    E --> F["Confirm once on holdout"]
```

Aturan ini membuat keputusannya otomatis dan tidak bergantung pada selera. Kalau modul SMC tidak membuat expectancy lebih baik daripada mode OFF, bobot seluruhnya menjadi nol dan modul tetap tersedia sebagai **alat bantu gambar**.

---

## 13. Filter, Scoring, dan Mode Auto

### 13.1 Filter

| Filter | Tipe | Default | Aturan awal `[H]` |
|---|---|---|---|
| Data readiness | Wajib | Selalu ON | Histori sinkron dan jumlah candle cukup |
| Duplicate guard | Wajib | Selalu ON | Sesuai guard tiap strategi dan profile |
| Cost Gate | Hard gate | ON | Biaya ≤ batas di [bab 10.5](#105-batas-biaya-per-gaya-dan-profile) |
| News Guard | Hard gate | ON | [Bab 14.2](#142-news-guard) |
| HTF Trend | Hard gate | Ikut strategi | Arah Bias sesuai aturan profile |
| ADX Regime | Hard gate | Ikut strategi | Batas ADX sesuai strategi dan profile |
| Volatility | Hard gate | ON | `atrRatio` di dalam rentang profile |
| Session Gate | Hard gate | **OFF** | Kalau dinyalakan, sinyal hanya terbit saat sesi London atau New York |
| Exposure warning | Peringatan | ON | Menandai sinyal yang menumpuk pada mata uang sama |

Sinyal yang ditolak dicatat sebagai **SHADOW** dengan alasannya, misalnya `REJECTED: COST 0.24R > 0.20R`. Hasil SHADOW tetap dilacak. Kalau sinyal yang ditolak sebuah filter ternyata sama bagusnya dengan yang diloloskan, filter itu tidak berguna dan sebaiknya dibuang.

### 13.2 Skor 0–100

| Komponen | Bobot | Cara hitung `[H]` |
|---|---:|---|
| Bias alignment | 25 | Searah 25, `UNCERTAIN` 10, melawan 0. Khusus S3: 25 kalau ADX bias TF < 20, selain itu 10 |
| Regime fit | 20 | Regime utama strategi 20, regime cadangan 12, selain itu 0 |
| Trigger quality | 20 | 10 × rasio body + 10 × posisi close di dalam range candle |
| Location | 15 | Jarak ke level acuan ≤ 0,25 ATR: 15. ≤ 0,5 ATR: 8. Selain itu 0 |
| Volatility | 10 | `atrRatio` 0,8–1,8: 10. Di luar itu tetapi lolos filter: 5 |
| Session | 10 | Lihat tabel sesi |
| **Total dasar** | **100** | |
| Macro modifier | ±10 | [Bab 14.3](#143-macro-bias) |
| SMC modifier | ±10 | [Bab 12.4](#124-pengaruh-ke-skor-h), hanya kalau switch ON |

Gabungan kedua modifier dibatasi ±15, lalu skor akhir dibatasi ke 0–100. Skor dasar dan setiap modifier disimpan terpisah.

**Acuan per strategi**

| Strategi | Regime utama | Regime cadangan | Level acuan untuk Location |
|---|---|---|---|
| S1 | `TREND` | `EXPANSION` | EMA20, diukur dari Low |
| S2 | `EXPANSION` | `TREND` | Batas channel, diukur dari Close |
| S3 | `RANGE` | Tidak ada | Lower Bollinger, diukur dari Low |
| S4 | `EXPANSION`, `TRANSITION` | `TREND`, `RANGE` | Batas range sesi, diukur dari Close |
| S5 | `TREND`, `TRANSITION` | `RANGE` | Level support, diukur dari Low |

**Poin sesi**

| Sesi | Forex umum dan metal | Pair JPY, AUD, NZD | USTEC |
|---|---:|---:|---:|
| Overlap London–New York | 10 | 10 | 10 |
| London saja | 7 | 7 | 4 |
| New York saja | 7 | 7 | 10 |
| Tokyo | 4 | 7 | 0 |
| Rollover dan awal Sydney | 0 | 0 | 0 |

**Batas sesi.** Lima sesi ini menutup 24 jam tanpa celah, dan dipakai sama persis di skor, HUD, dan statistik.

| Sesi | Mulai | Selesai | WIB musim dingin | WIB musim panas |
|---|---|---|---|---|
| `ASIA` (Tokyo) | 09:00 Tokyo | 08:00 London | 07:00–15:00 | 07:00–14:00 |
| `LONDON` | 08:00 London | 08:00 New York | 15:00–20:00 | 14:00–19:00 |
| `OVERLAP` | 08:00 New York | 17:00 London | 20:00–00:00 | 19:00–23:00 |
| `NEW YORK` | 17:00 London | 17:00 New York | 00:00–05:00 | 23:00–04:00 |
| `ROLLOVER` (dan awal Sydney) | 17:00 New York | 09:00 Tokyo | 05:00–07:00 | 04:00–07:00 |

Tag `ROLLOVER RISK` punya jendela sendiri yang lebih sempit, yaitu 16:45–18:00 New York.

**Grade**

| Grade | Skor | Terbit di |
|---|---|---|
| A | ≥ 75 | Semua profile |
| B | 60–74 | Semua profile. Mulai dari 65 untuk Scalping di `STANDARD` dan regime `TRANSITION` di `ADAPTIVE` |
| C | 45–59 | `ADAPTIVE` sesuai regime, dan `AGGRESSIVE` |
| Tidak terbit | < 45 | Dicatat sebagai SHADOW |

> **Skor bukan peluang menang.** Skor 80 tidak berarti 80% profit. Hubungan skor dan hasil baru bisa dinilai setelah scorecard terkumpul. Kalau grade A tidak lebih baik daripada grade B, bobotnya harus diperbaiki.

### 13.3 Mode Auto

Auto memilih strategi berdasarkan kondisi pasar, bukan berdasarkan strategi mana yang baru saja menang.

```mermaid
flowchart TD
    A["Closed bar context and Regime"] --> B{"SHOCK or news guard?"}
    B -- Yes --> S["No signal"]
    B -- No --> C{"Session breakout<br/>window active?"}
    C -- Yes --> C1["Enable S4, disable S3"]
    C -- No --> D["Route by Regime and Profile"]
    C1 --> D
    D --> E["Keep only strategies<br/>that passed the test gate"]
    E --> F{"Opposite directions<br/>on the same bar?"}
    F -- Yes --> U["UNCERTAIN, no signal"]
    F -- No --> G["Merge into one signal,<br/>best score wins"]
```

| Regime | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---|---|---|
| `TREND` | S1, cadangan S2 dan S5 | S1, cadangan S2 dan S5 | S1, S2, S5 |
| `EXPANSION` | S2 | S2, S1 | S2, S1, S5 |
| `RANGE` | S3 | S3, S5 | S3, S5 |
| `TRANSITION` | S5, wajib grade A | S5, S1 | S5, S1, S2 |
| `SHOCK` | Tidak ada | Tidak ada | Tidak ada |
| Regime baru berlaku setelah | 2 candle | 2 candle | 1 candle |

**Aturan tambahan**

- "Cadangan" baru diperiksa kalau strategi utama tidak memberi kandidat.
- Dua strategi memberi arah **sama**: digabung menjadi satu sinyal, memakai plan dengan skor tertinggi, bonus 5 poin. Bonus ditambahkan setelah batas ±15, disimpan terpisah, dan skor akhir tetap maksimal 100. Bonus sengaja kecil karena strategi trend biasanya saling berkorelasi.
- S3 dimatikan selama jendela S4 karena keduanya bertaruh ke arah berlawanan pada range yang sama.
- Hanya strategi yang **sudah lolos gate testing** untuk profile, gaya, dan kelompok symbol tersebut yang boleh dipakai Auto. Kalau belum ada yang lolos, HUD menampilkan `AUTO: NO APPROVED STRATEGY`.
- Auto tidak menyesuaikan bobot dari hasil terbaru. Sampel kecil akan membuatnya mengejar keberuntungan.

### 13.4 Tag risiko

Tag memberi tahu trader **apa yang berbeda** dari sinyal ini, tanpa melarangnya. Label menampilkan maksimal 3 tag sesuai urutan prioritas.

| Prioritas | Tag | Muncul kalau |
|---:|---|---|
| 1 | `ROLLOVER RISK` | Sinyal terbit antara 16:45 dan 18:00 New York |
| 2 | `NEWS RISK` | Berada di dalam 30 menit sebelum sampai 60 menit sesudah news high impact |
| 3 | `COUNTER-TREND` | Arah sinyal melawan Bias TF |
| 4 | `HIGH VOLATILITY` | `atrRatio` di atas 2,5 |
| 5 | `WEEKEND RISK` | Sinyal Scalping atau Day di 2 jam terakhir sebelum pasar tutup akhir pekan |
| 6 | `OPPOSITE SIGNAL` | Ada sinyal aktif yang berlawanan arah |
| 7 | `TF MISMATCH` | Gaya tidak cocok dengan timeframe |
| 8 | `SHORT HISTORY` | Bias dihitung dengan EMA yang diperpendek |
| 9 | `LATE` | Diproses setelah koneksi pulih |
| 10 | `EXPERIMENTAL` | Kombinasi belum lolos gate testing |

Dalam WIB, jendela `ROLLOVER RISK` adalah 04:45–06:00 di musim dingin dan 03:45–05:00 di musim panas. HUD menampilkan hitung mundur ke rollover, sehingga posisi dengan SL dekat bisa ditutup manual lebih dulu.

Setiap tag juga dicatat di CSV. Dengan begitu, setelah data terkumpul bisa dilihat apakah `COUNTER-TREND` atau `NEWS RISK` benar-benar merugikan, atau justru layak diambil.

---

## 14. Fundamental: News Guard dan Macro Bias

### 14.1 Alur data

```mermaid
flowchart TD
    API["MT5 Calendar API"] -->|"Live"| SRC["CalendarSource"]
    API -->|"Export button"| EXP["CalendarExporter"]
    EXP -->|"UTC corrected per event date"| CSV["calendar.csv in Common Files"]
    CSV -->|"Tester"| SRC
    SRC --> NG["News Guard"]
    SRC --> MB["Macro Bias"]
    NG --> GATE["Hard gate, window per profile"]
    MB --> MOD["Score modifier max 10"]
```

### 14.2 News Guard

- Hanya memakai mata uang yang relevan dengan symbol. XAUUSD, XAGUSD, dan USTEC memakai **USD**.
- Event **high impact** menahan sinyal Scalping dan Day Trading. Durasinya mengikuti profile:

| | STANDARD | ADAPTIVE | AGGRESSIVE |
|---|---:|---:|---:|
| Sebelum rilis | 30 menit | 15 menit | 10 menit |
| Sesudah rilis | 60 menit | 30 menit | 15 menit |

- Angka 60 menit mengikuti temuan bahwa volatilitas butuh sekitar satu jam untuk selesai menyesuaikan (R5). `ADAPTIVE` dan `AGGRESSIVE` masuk lebih cepat, dan sinyalnya diberi tag `NEWS RISK`.
- Untuk Swing dan Position, news hanya menjadi peringatan di semua profile.
- Event **medium impact:** peringatan di HUD, tanpa menahan sinyal.
- HUD menampilkan event berikutnya dan hitung mundurnya.
- Kalau kalender tidak bisa dibaca, HUD menampilkan `CALENDAR UNAVAILABLE` dengan jelas. EA tidak boleh diam-diam menganggap tidak ada news.

### 14.3 Macro Bias

Setiap rilis dengan `impact_type` positif atau negatif memberi nilai ke mata uangnya, lalu melemah seiring waktu.

```text
S_ccy    = jumlah dari ( w * s * 0.5 ^ (umur / H) )
           s = +1 dampak positif, -1 dampak negatif, 0 tidak diketahui
           w = 1.0 high impact, 0.4 medium impact, 0 low impact
           H = waktu paruh: Day 1 hari, Swing 5 hari, Position 20 hari

N_ccy    = batasi( S_ccy / 3, -1, +1 )

PairBias = batasi( N_base - N_quote, -1, +1 )
           XAUUSD, XAGUSD = -N_USD
           USTEC          = 0  (efek data ekonomi ke indeks tidak searah)

Modifier = bulatkan( 10 * PairBias * arah * bobot_gaya )
```

| Gaya | Modifier maksimum |
|---|---:|
| Scalping | 0 |
| Day Trading | ±3 |
| Swing | ±7 |
| Position | ±10 |

**Batasan yang perlu disadari:** kalender hanya mencakup data terjadwal. Pidato mendadak, geopolitik, dan perubahan ekspektasi suku bunga tidak terbaca. Macro bias adalah pelengkap, bukan analisis fundamental penuh.

---

## 15. Scanner Multi-Symbol

### 15.1 Fungsi

Scanner dipakai untuk memilih pair dengan sinyal paling jelas saat memulai sesi, bukan untuk membuka banyak posisi. Switch-nya **default OFF** supaya EA tetap ringan saat dipakai di satu chart.

### 15.2 Cara kerja

```mermaid
sequenceDiagram
    participant T as Timer
    participant S as ScannerEngine
    participant M as Market Layer
    participant E as Signal Pipeline
    participant H as HUD
    T->>S: Tick every 250 ms
    S->>S: Pick next symbol
    S->>M: New closed bar and data ready?
    alt Data not ready
        M-->>S: Not ready
        S->>H: Mark row SYNC
    else No new bar
        M-->>S: No change
        S->>H: Refresh spread only
    else New closed bar
        M-->>S: Context
        S->>E: Run same pipeline as chart
        E-->>S: Status, signal, score
        S->>H: Update row
    end
```

- Satu symbol per giliran. Dengan 11 symbol dan timer 250 ms, satu putaran sekitar 2,75 detik kalau setiap giliran selesai tepat waktu.
- Memakai **pipeline yang sama** dengan chart, jadi hasil scanner dan chart tidak mungkin berbeda. Bedanya, scanner hanya menghitung profile aktif.
- Symbol yang gagal ditandai `N/A` dan dilewati.
- Klik baris untuk memindahkan chart ke symbol tersebut.
- Baris diurutkan: sinyal aktif dengan skor tertinggi di atas, lalu `SETUP`, lalu sisanya.

### 15.3 Exposure warning

BUY EURUSD, GBPUSD, AUDUSD, dan NZDUSD secara bersamaan pada dasarnya adalah **satu** taruhan bahwa USD melemah. Scanner menghitung jumlah arah per mata uang dan menampilkan, misalnya, `USD SHORT x4`. Ini peringatan, bukan larangan.

### 15.4 Beberapa chart sekaligus

EA boleh dipasang di beberapa chart. Hanya satu yang menjadi pemilik scanner, dan penandanya disimpan di global variable terminal supaya alert tidak terkirim dobel. Kalau pemiliknya ditutup, chart lain mengambil alih.

---

## 16. HUD dan Tampilan Chart

### 16.1 Mockup tab SIGNAL

Semua angka di mockup hanya ilustrasi.

```text
┌──────────────────────────────────────────────────────────────┐
│ [     STANDARD     ][     ADAPTIVE     ][### AGGRESSIVE ###] │
├──────────────────────────────────────────────────────────────┤
│ ADVANCED SIGNAL GEN  v1.00   * RUNNING    [-] 100% [+]   [_] │
├──────────────────────────────────────────────────────────────┤
│ [ SIGNAL ]     SCANNER       STATS         NEWS              │
├──────────────────────────────────────────────────────────────┤
│ Strategy   [ Trend Pullback                              v ] │
│ Style      [ Day Trading                                 v ] │
│ SMC / ICT  [ OFF ]                Push [ ON ]   Sound [ ON ] │
│ [                    STOP ALGO ENGINE                      ] │
├──────────────────────────────────────────────────────────────┤
│ XAUUSD  M15     Spread 0.20           Candle closes in 08:24 │
│ Bias  BULLISH       Momentum  UP         Regime  TREND       │
│ WIB 21:36   Server 16:36          Session  LONDON-NY OVERLAP │
├──────────────────────────────────────────────────────────────┤
│ ▲ BUY   (LONG ACTIVE)                     Score 82   Grade A │
│ Trend Pullback | Bullish Engulfing               ENTRY VALID │
│ Entry 2650.40   SL 2646.20   TP1 2654.60   TP2 2658.80       │
│ R:R 1:2.0       Cost 0.05R   Age 6 min     Stack 1/3         │
│ Running  +0.18R   +0.15%   +1.51 USD        Typical peak  -- │
│ Risk [ 1.0 ] %  Lot 0.02     Actual risk 8.40 USD            │
│ Tags     none                                                │
├──────────────────────────────────────────────────────────────┤
│ FILTERS                                                      │
│ [x] HTF Trend     [x] ADX Regime     [x] Volatility          │
│ [ ] Session Gate  [x] Cost Gate      [x] News Guard          │
│ INDICATORS                                                   │
│ [x] EMA 20/50/200 [ ] Bollinger      [ ] Donchian            │
│ [ ] RSI           [ ] MACD           [ ] ADX                 │
│ [x] Prev Day H/L  [ ] Sessions       [ ] S/R Levels          │
├──────────────────────────────────────────────────────────────┤
│ Next  USD FOMC Statement (HIGH)                     04:23:24 │
│ Rollover                                            07:23:24 │
├──────────────────────────────────────────────────────────────┤
│ LOG (WIB)                                                    │
│ 21:30  BUY #0142 S1 score 82                                 │
│ 21:15  REJECTED S1: COST 0.24R > 0.20R                       │
│ 21:00  SETUP S1 BUY forming                                  │
│ 20:45  INFO Regime changed: TRANSITION > TREND               │
│ 20:30  INFO Engine started, AGGRESSIVE                       │
└──────────────────────────────────────────────────────────────┘
```

### 16.2 Mockup tab SCANNER

```text
┌──────────────────────────────────────────────────────────────┐
│ SCANNER [ ON ]   M15   Day Trading   AGGRESSIVE USD SHORT x2 │
├──────────────────────────────────────────────────────────────┤
│ Symbol     Bias        Mom         Signal   Score   Cost     │
│ XAUUSD     BULLISH     UP          BUY      82      0.05R    │
│ XAGUSD     BULLISH     UP          SETUP    -       0.08R    │
│ USTEC      UNCERTAIN   DOWN        WAIT     -       0.06R    │
│ EURUSD     BULLISH     UP          BUY      68      0.09R    │
│ GBPUSD     BULLISH     UNCERTAIN   WAIT     -       0.09R    │
│ AUDUSD     UNCERTAIN   UNCERTAIN   WAIT     -       0.11R    │
│ NZDUSD     BEARISH     DOWN        WAIT     -       0.14R    │
│ USDCAD     BEARISH     DOWN        SETUP    -       0.09R    │
│ USDJPY     BULLISH     UP          WAIT     -       0.08R    │
│ EURJPY     BULLISH     UP          WAIT     -       0.09R    │
│ GBPJPY     SYNC        SYNC        SYNC     -       -        │
└──────────────────────────────────────────────────────────────┘
```

### 16.3 Mockup tab STATS

Statistik sengaja ditampilkan kosong. Angka baru muncul setelah ada sinyal yang selesai.

```text
┌──────────────────────────────────────────────────────────────┐
│ STATS   S1 Trend Pullback   Day Trading           XAUUSD M15 │
├──────────────────────────────────────────────────────────────┤
│ View  [ LIVE ]   HIST   SHADOW        Exit  [ TP1 ]   TP2    │
│ Profile       N     Win%    PF     Exp(R)   MaxDD   Status   │
│ STANDARD      0     --      --     --       --      NO DATA  │
│ ADAPTIVE      0     --      --     --       --      NO DATA  │
│ AGGRESSIVE    0     --      --     --       --      NO DATA  │
├──────────────────────────────────────────────────────────────┤
│ BY SESSION (active profile)                                  │
│ Session       N     Win%    PF     Exp(R)                    │
│ ASIA          0     --      --     --                        │
│ LONDON        0     --      --     --                        │
│ OVERLAP       0     --      --     --                        │
│ NEW YORK      0     --      --     --                        │
│ ROLLOVER      0     --      --     --                        │
├──────────────────────────────────────────────────────────────┤
│ SMC / ICT ON vs OFF     Exp(R)  --  vs  --      EXPERIMENTAL │
└──────────────────────────────────────────────────────────────┘
```

### 16.4 Mockup tab NEWS

```text
┌──────────────────────────────────────────────────────────────┐
│ NEWS   Calendar OK                       [ EXPORT CALENDAR ] │
├──────────────────────────────────────────────────────────────┤
│ Time (WIB)   Ccy   Impact   Event                  In        │
│ 02:00        USD   HIGH     FOMC Statement         04:23:24  │
│ 02:30        USD   HIGH     FOMC Press Conference  04:53:24  │
├──────────────────────────────────────────────────────────────┤
│ MACRO BIAS     USD  --    EUR  --    GBP  --    JPY  --      │
│                AUD  --    NZD  --    CAD  --                 │
│ XAUUSD bias    --         Weight for Day Trading  30%        │
└──────────────────────────────────────────────────────────────┘
```

### 16.5 Isi HUD

| Area | Isi | Terlihat di |
|---|---|---|
| Baris profile | 3 tombol profile, paling atas | Semua tab |
| Header | Nama, status engine, zoom `[-] 100% [+]`, tombol lipat `[_]` | Semua tab |
| Tab **SIGNAL** | Preset, switch SMC/ICT, sinyal aktif, lot, checkbox filter dan indikator | Tab ini |
| Tab **SCANNER** | 11 symbol, exposure warning, klik untuk pindah chart | Tab ini |
| Tab **STATS** | Perbandingan 3 profile, hasil per sesi, SMC ON dan OFF, pilihan data `LIVE`, `HIST`, `SHADOW` | Tab ini |
| Tab **NEWS** | Event mendatang, status kalender, macro bias, tombol `EXPORT CALENDAR` | Tab ini |
| Log | 5 baris terakhir | Semua tab |

**Baris yang membantu keputusan close manual**

| Baris | Arti |
|---|---|
| `Running +0.18R +0.15% +1.51 USD` | Profit sinyal virtual saat ini. Persen dan uang dihitung dari lot yang disarankan |
| `Typical peak 1.3R` | Median gerak menguntungkan terjauh dari sinyal sejenis sebelum berakhir. Tampil kalau data sudah minimal 30 sinyal, sebelum itu `--` |
| `Stack 2/3` | Jumlah sinyal aktif searah dibanding batas profile, beserta total risikonya |
| `Rollover 07:23:24` | Hitung mundur ke jam spread melebar |

Angka `Running` mengikuti harga entry **sinyal**. Kalau order dibuka lebih lambat, profit aslinya berbeda.

### 16.6 Tema visual

Latar utama `#050508` dengan kontras tinggi. Rasio kontras dihitung dengan rumus WCAG terhadap latar itu, dan standar WCAG AA untuk teks biasa adalah 4,5.

| Token | Nilai | Kontras | Dipakai untuk |
|---|---|---:|---|
| `Surface` | `#050508` | | Latar panel |
| `SurfaceAlt` | `#101018` | | Baris selang-seling dan kartu |
| `Control` | `#1B1B27` | | Latar tombol dan dropdown |
| `Border` | `#2E2E3D` | | Garis pemisah 1 px |
| `BorderStrong` | `#5C5C75` | 3,1 | Tepi checkbox dan input |
| `TextPrimary` | `#F5F5FA` | 18,7 | Nilai utama |
| `TextMuted` | `#A3A3B8` | 8,2 | Label |
| `Accent` | `#00D4FF` | 11,5 | Tab aktif, profile aktif, checkbox aktif |
| `Bull` | `#00E676` | 12,2 | BUY, BULLISH, UP, profit |
| `Bear` | `#FF4D5E` | 6,3 | SELL, BEARISH, DOWN, loss |
| `Warn` | `#FFC400` | 12,7 | SETUP, UNCERTAIN |
| `Risk` | `#FF8A1F` | 8,6 | Tag risiko |
| `Smc` | `#B794FF` | 8,4 | Elemen SMC/ICT |

**Yang tidak dipakai:** glow, rounded corner, drop shadow, dan transparansi.

**Yang membuat HUD terasa modern dan dinamis:**

- Angka hidup: harga, spread, profit berjalan, dan hitung mundur
- Warna status berubah langsung saat bias, momentum, atau sinyal berubah
- Tombol aktif diisi warna penuh dengan teks gelap, bukan hanya diberi garis tepi
- Grid 4 px dan jarak yang konsisten, sehingga hierarki terbaca tanpa hiasan
- Font `Segoe UI` untuk teks dan `Consolas` untuk angka supaya kolom sejajar dan tidak bergoyang saat nilainya berubah
- Warna selalu ditemani teks, jadi status tetap terbaca tanpa mengandalkan warna

### 16.7 Zoom dan ukuran

```text
skala_piksel = (DPI layar / 96) * zoom
skala_font   = zoom                       (Windows sudah membesarkan font sesuai DPI)
```

Langkah zoom: 70, 80, 90, **100**, 110, 125, 150, 175, 200 persen. Lebar panel dasar 440 px dan tinggi baris dasar 22 px.

| Zoom | Lebar panel di scaling 100% | Bagian dari layar 2560 px |
|---:|---:|---:|
| 70% | 308 px | 12,0% |
| 100% | 440 px | 17,2% |
| 125% | 550 px | 21,5% |
| 150% | 660 px | 25,8% |
| 200% | 880 px | 34,4% |

| Cara zoom | Perilaku |
|---|---|
| Klik `[-]` atau `[+]` di header | Cara utama, selalu bekerja |
| Klik angka persen | Kembali ke 100% |
| `CTRL` + numpad `+` / `-` | Bekerja kalau chart sedang aktif. Tombol `+` / `-` di baris angka juga dikenali |

- **Mencegah tabrakan dengan hotkey MT5.** `+` dan `-` adalah hotkey bawaan untuk zoom chart. EA menyimpan nilai `CHART_SCALE`, dan mengembalikannya kalau chart ikut berubah saat `CTRL` ditekan. Tanpa `CTRL`, zoom chart bawaan MT5 bekerja seperti biasa.
- **Ukuran tersimpan** per chart dan dipulihkan setelah ganti timeframe atau restart.
- **Kalau HUD tidak muat**, bagian INDICATORS dilipat lebih dulu, lalu FILTERS, lalu LOG. Kalau masih tidak muat, `[+]` nonaktif dan HUD menampilkan `MAX SIZE`.

### 16.8 Teknik implementasi HUD

| Komponen | Objek MT5 | Catatan |
|---|---|---|
| Panel, kartu | `OBJ_RECTANGLE_LABEL` | `BORDER_FLAT` |
| Teks | `OBJ_LABEL` | Maksimal 63 karakter per objek |
| Tombol, tab, checkbox, switch | `OBJ_BUTTON` | State dikembalikan setiap klik, state asli disimpan di engine |
| Segmented control profile | 3 `OBJ_BUTTON` | Klik salah satu mematikan dua lainnya |
| Input risiko | `OBJ_EDIT` | Divalidasi saat `CHARTEVENT_OBJECT_ENDEDIT` |
| Dropdown | Gabungan `OBJ_BUTTON` | MT5 tidak punya objek dropdown. Daftar dibuat saat dibuka dan dihapus saat ditutup |

- `CHART_FOREGROUND` dimatikan supaya candle tidak menimpa HUD. Pengaturan chart asli dikembalikan saat EA dilepas.
- Semua objek memakai prefix `ASG_<chart id>_`, jadi cleanup cukup satu perintah.
- HUD hanya memperbarui objek yang nilainya berubah, maksimal 4 kali per detik.
- Posisi dan ukuran dihitung ulang saat chart di-resize.
- HUD berada di kiri atas. Kalau panel One Click Trading atau baris OHLC tampil di sana, HUD otomatis turun ke bawahnya. Ini penting karena order dibuka manual, dan panel itu mungkin dipakai.

### 16.9 Label di chart

```text
 BUY #0139   B 64   AGGRESSIVE
 Trend Pullback | Bullish Engulfing
 Entry 2641.30   SL 2637.10
 TP1 2645.50   TP2 2649.70   R:R 1:2.0
 COUNTER-TREND | NEWS RISK
      ▲
```

- BUY memakai `▲` hijau di bawah candle, SELL memakai `▼` merah di atas candle.
- Segitiga dibuat dari `OBJ_TEXT` dengan karakter Unicode, bukan `OBJ_ARROW`, supaya bentuknya benar-benar segitiga penuh.
- Baris tag hanya muncul kalau ada tag.
- Sinyal aktif juga menggambar garis Entry, SL, TP1, TP2, dan kotak highlight di candle pola.
- Warna teks label menyesuaikan kecerahan latar chart, sehingga tetap terbaca di chart terang maupun gelap.

**Kepadatan tampilan**

| Mode | Sinyal terbaru | Sinyal lama |
|---|---|---|
| `MINIMAL` | Segitiga dan kata BUY/SELL | Segitiga |
| `STANDARD` (default) | Label lengkap dan garis level | Segitiga, detail muncul di tooltip |
| `FULL` | Label lengkap dan garis level | Label ringkas untuk 5 sinyal terakhir, sisanya segitiga |

Jumlah sinyal lama yang digambar dibatasi (default 100) supaya chart tetap ringan.

### 16.10 Overlay indikator dan SMC

| Jenis | Isi | Cara |
|---|---|---|
| Bawaan MT5 | EMA 20/50/200, Bollinger, RSI, MACD, ADX, ATR | `ChartIndicatorAdd` dan `ChartIndicatorDelete` |
| Digambar EA | Donchian, high/low kemarin, kotak sesi, level S/R | Objek chart, dibatasi ke candle terakhir |
| SMC/ICT | Kotak order block dan FVG, garis BOS dan CHoCH, tanda sweep | Objek chart, hanya saat switch ON |

- Checkbox hanya mengatur **tampilan**. Mematikan EMA di chart tidak mengubah perhitungan strategi.
- Kotak SMC digambar dengan garis tepi tanpa isian, supaya candle tetap terlihat tanpa memakai transparansi.
- EA hanya menghapus indikator yang ditambahkannya sendiri, bukan indikator yang dipasang manual.
- Indikator di jendela bawah dibatasi 2 sekaligus supaya chart utama tidak menyempit.

### 16.11 Monitor

HUD dirancang untuk monitor 2K 27 inci dan 2K 30 inci. Ukurannya dihitung dari DPI, zoom, dan tinggi chart yang sebenarnya, bukan dari resolusi yang ditulis mati. Karena itu scaling Windows berapa pun tetap didukung, begitu juga memindahkan terminal ke monitor lain.

---

## 17. Scorecard, Kalkulator Lot, Alert, dan Log

### 17.1 Kenapa scorecard wajib

EA tidak membuka order, jadi laporan Strategy Tester akan menunjukkan **0 trade**. Tanpa scorecard, kualitas sinyal tidak bisa diukur sama sekali.

**Aturan simulasi**

| Aspek | Aturan |
|---|---|
| Entry | Tick pertama candle berikutnya. BUY di Ask, SELL di Bid |
| Exit | BUY dipantau dengan Bid, SELL dengan Ask |
| Spread | Sudah termasuk lewat selisih Ask dan Bid. **Tidak dikurangkan lagi** |
| Komisi dan slippage | Dikurangkan dari hasil, dalam satuan R |
| SL dan TP tersentuh di candle yang sama | Diperiksa dengan data M1 atau tick. Kalau tetap ambigu, dihitung **SL lebih dulu** |
| Time stop dan akhir pekan | Ditutup di harga saat itu, hasil bisa plus atau minus |
| SL tersentuh karena spread | Dihitung sebagai loss, tetapi ditandai `SPREAD STOP` |

Baris spread sudah diperiksa lewat simulasi harga acak tanpa edge. Dengan entry di Ask dan exit di Bid, rata-rata hasilnya sudah turun sebesar biaya spread: −0,10R untuk spread 0,10R, dan −0,31R untuk spread 0,30R. Mengurangkannya sekali lagi akan membuat strategi terlihat lebih buruk dari kenyataan.

Tanda `SPREAD STOP` diberikan kalau SL tersentuh, tetapi harga tengah tidak pernah sampai ke sana. Jumlahnya menunjukkan seberapa sering rollover merugikan trading malam, dan apakah SL perlu dilebarkan pada jam itu.

**Dua model exit dicatat sekaligus untuk setiap sinyal**

- **Model TP1:** seluruh posisi ditutup di TP1
- **Model TP2:** seluruh posisi ditutup di TP2

Dengan begitu data yang menjawab target mana yang lebih baik, bukan perkiraan. Keduanya hanya perhitungan statistik. EA tidak menutup posisi apa pun.

**Metrik**

| Metrik | Fungsi |
|---|---|
| **Expectancy (R)** | Metrik utama: rata-rata hasil per sinyal setelah biaya |
| Win rate dan interval kepercayaan 95% | Menunjukkan seberapa pasti angkanya |
| Profit factor | Total profit dibagi total loss |
| Max drawdown (R) dan loss beruntun | Seberapa berat dijalani |
| MFE dan MAE | Dasar mengevaluasi jarak SL dan TP, serta sumber `Typical peak` |
| Rata-rata biaya (R) | Memantau dampak spread |
| Expectancy 50 sinyal terakhir | Mendeteksi edge yang memudar. Kalau negatif, HUD menampilkan `WEAK LAST 50` |

**Sampel kecil menipu.** Rentang 95% (metode Wilson) untuk win rate yang terlihat 50%:

| Jumlah sinyal | Win rate sebenarnya bisa berada di antara |
|---:|---|
| 30 | 33% dan 67% |
| 100 | 40% dan 60% |
| 200 | 43% dan 57% |
| 400 | 45% dan 55% |
| 1.000 | 47% dan 53% |

HUD memberi tanda `LOW SAMPLE` kalau jumlah sinyal di bawah 100.

### 17.2 Pemisahan data

| Asal data | Arti | Digambar di chart |
|---|---|---|
| `LIVE` | Terbit saat EA berjalan, dari profile aktif | Ya |
| `PARALLEL` | Memenuhi syarat profile lain yang sedang tidak aktif | Tidak |
| `HIST` | Hasil replay histori | Ya |
| `SHADOW` | Ditolak filter atau skornya kurang | Tidak |

- `HIST` dan `SHADOW` tidak pernah dijumlahkan dengan data live.
- `LIVE` dan `PARALLEL` sama-sama dihitung secara real time dengan aturan yang sama, jadi keduanya membentuk statistik live per profile. Satu malam trading menghasilkan data untuk **ketiga profile**.
- Statistik disimpan terpisah menurut profile, strategi, gaya, symbol, timeframe, dan sesi.
- Ringkasan harian memakai 24 jam terakhir, bukan tanggal kalender, supaya sesi malam yang melewati tengah malam tidak terbelah.

**Hasil per sesi** menjawab pertanyaan yang penting untuk trading panjang dari sore sampai siang: di jam mana sinyal benar-benar bekerja, dan di jam mana sebaiknya istirahat.

### 17.3 Kalkulator lot

```text
risk_money   = equity * risk_percent / 100
loss_per_lot = abs( OrderCalcProfit(type, symbol, 1.0, entry, sl) ) + komisi per lot
raw_lot      = risk_money / loss_per_lot
lot          = pembulatan KE BAWAH ke SYMBOL_VOLUME_STEP
```

**Contoh:** ekuitas setara 1.000 USD, risiko 1%, XAUUSD dengan SL sejauh 5,00 USD, tanpa komisi.

| | Kontrak 100 oz, akun USD | Kontrak 1 oz, akun Cent |
|---|---|---|
| Ekuitas yang tampil | 1.000 USD | 100.000 USC |
| Rugi per 1 lot | 500 USD | 500 USC |
| Lot | **0,02** | **2,00** |

Risikonya sama, tetapi angka lotnya berbeda 100 kali lipat. Inilah alasan perhitungan memakai `OrderCalcProfit` dan bukan rumus pip manual.

- Risiko default mengikuti gaya: 0,5% Scalping, 1% gaya lain. Bisa diubah di HUD.
- Profile **tidak** mengubah lot.
- Kalau hasilnya di bawah lot minimum, HUD menampilkan `BELOW MIN LOT` beserta risiko nyata kalau memakai lot minimum. Lot tidak dinaikkan diam-diam.
- Margin dicek dengan `OrderCalcMargin`.

### 17.4 Alert

| Kejadian | Popup | Suara | Push HP |
|---|:-:|:-:|:-:|
| BUY/SELL grade A | ON | ON | ON |
| BUY/SELL grade B | ON | ON | OFF |
| BUY/SELL grade C | OFF | ON | OFF |
| SETUP | OFF | OFF | OFF |
| TP1, TP2, SL tersentuh | OFF | ON | OFF |
| News high impact 30 menit lagi | OFF | ON | OFF |
| Rollover 15 menit lagi dan ada sinyal aktif | OFF | ON | OFF |
| Koneksi atau data bermasalah | ON | ON | OFF |

- Tabel di atas adalah default. Setiap baris bisa diubah lewat input grup Alert ([bab 24.1](#241-input-parameter-utama)).
- Tombol `Push [ON]` dan `Sound [ON]` di HUD mematikan channel itu seketika. **Tidak ada jam tenang yang dijadwalkan**, karena jam tidurnya tidak tetap. Matikan sebelum tidur, nyalakan saat mulai trading.
- Satu sinyal hanya mengirim satu alert.
- Kalau banyak symbol memberi sinyal bersamaan, push digabung menjadi satu pesan karena batasnya 10 per menit.
- Contoh push: `BUY XAUUSD M15 | A82 | E 2650.40 SL 2646.20 TP 2654.60/2658.80 | Trend Pullback`

### 17.5 Log

| Level | Contoh | HUD | File |
|---|---|:-:|:-:|
| `INFO` | `Engine started, AGGRESSIVE` | Ya | Ya |
| `SIGNAL` | `BUY #0142 S1 score 82` | Ya | Ya |
| `REJECT` | `S1: COST 0.24R > 0.20R` | Ya | Ya |
| `WARN` | `Calendar unavailable` | Ya | Ya |
| `ERROR` | `CopyBuffer failed, code 4806` | Ya | Ya |
| `DEBUG` | Detail perhitungan | Tidak | Opsional |

HUD menampilkan 5 baris terakhir, maksimal 60 karakter per baris, dengan jam lokal komputer. File mencatat jam lokal, jam server, dan UTC sekaligus.

---

## 18. Metodologi Testing

### 18.1 Urutan pengujian

```mermaid
flowchart TD
    A["Self test and parity test"] --> B["Development data 60%"]
    B --> C["Validation data 20%"]
    C --> D{"Gate passed?"}
    D -- No --> E["Revise hypothesis and log trial"]
    E --> B
    D -- Yes --> F["Holdout 20%, used once"]
    F --> G{"Still positive?"}
    G -- No --> H["Stays EXPERIMENTAL"]
    G -- Yes --> I["Forward test on demo"]
    I --> J["Approved for Auto"]
```

Pembagian data berurutan menurut waktu, tidak diacak. Holdout paling baru dan hanya dipakai satu kali per strategi. Target panjang data adalah 3 tahun, minimal 2 tahun.

### 18.2 Urutan kombinasi yang dites

| Tahap | Strategi | Symbol | Gaya | Profile | Kombinasi baru |
|---:|---|---|---|---|---:|
| T1 | S1 | **XAUUSD** | Day M15 | Ketiganya | 3 |
| T2 | S1 | **XAUUSD** | Scalping M5 | Ketiganya | 3 |
| T3 | S1 | EURUSD, GBPJPY, USTEC | Day M15, Scalping M5 | Ketiganya | 18 |
| T4 | S2 sampai S5, satu per satu | XAUUSD | Sesuai [matriks](#117-matriks-kecocokan) | Ketiganya | Dicatat per strategi |
| T5 | SMC ON dibanding OFF | XAUUSD | Mengikuti strategi yang lolos | Ketiganya | Dicatat per strategi |
| T6 | Strategi yang lolos di T1–T4 | 11 symbol | Mengikuti hasil sebelumnya | Ketiganya | Dicatat per strategi |

Karena tiga profile dihitung paralel, satu kali menjalankan tester menghasilkan data ketiganya. Untuk pengukuran statistik, setiap profile tetap dihitung sebagai percobaan terpisah.

### 18.3 Aturan supaya tidak menipu diri sendiri

1. **Setiap percobaan dicatat**, termasuk yang gagal: parameter, periode, profile, versi EA, dan hasil.
2. **Mulai kecil.** T1 dan T2 selesai dulu sebelum diperluas.
3. **Maksimal 3 parameter dioptimasi** per strategi. Sisanya dibiarkan pada nilai awal.
4. **Cek tetangga.** Kalau hasil runtuh saat satu parameter digeser ±20%, hasil itu kemungkinan overfit.
5. **Harus mengalahkan entry acak** yang memakai SL, TP, sesi, dan jumlah sinyal yang sama.
6. **Tes filter satu per satu** memakai data SHADOW, dan **tag satu per satu** memakai kolom tag di CSV.
7. **Profile dinilai dari expectancy dan drawdown**, bukan dari jumlah sinyal atau total profit saja. Profile dengan sinyal terbanyak hampir selalu punya loss beruntun terpanjang.

### 18.4 Gate kelulusan `[H]`

Berlaku untuk setiap kombinasi strategi, profile, gaya, dan kelompok symbol.

| Kriteria | Batas |
|---|---|
| Jumlah sinyal di validation | ≥ 100 |
| Expectancy setelah biaya | > 0 di development dan validation |
| Profit factor di validation | ≥ 1,15 |
| Dibanding entry acak | Lebih baik dari 95% simulasi |
| Konsentrasi | Tetap positif kalau bulan terbaiknya dibuang |
| Biaya dinaikkan 1,5× | Expectancy tidak negatif |
| Forward demo | ≥ 50 sinyal, hasil masih di dalam rentang backtest |

| Hasil | Status di HUD | Dipakai Auto |
|---|---|:-:|
| Lolos semua | Tanpa tag | Ya |
| Belum lengkap atau belum lolos | `EXPERIMENTAL` | Tidak |

Strategi yang tidak lolos **tetap ada di dropdown** dan tetap bisa dipakai manual. Kalau Scalping tidak lolos untuk symbol tertentu, itu temuan yang berguna, bukan kegagalan proyek.

Kelompok symbol: metal (XAUUSD, XAGUSD), forex utama (EURUSD, GBPUSD, AUDUSD, NZDUSD, USDCAD), pair JPY (USDJPY, EURJPY, GBPJPY), dan indeks (USTEC).

### 18.5 Teknis tester

| Kebutuhan | Pengaturan |
|---|---|
| Iterasi cepat | `1 minute OHLC` |
| Hasil resmi | `Every tick based on real ticks` |
| Kriteria optimasi | `Custom max` dari `OnTester()` |
| Rumus awal `OnTester` | `expectancy * sqrt(jumlah sinyal)` dari profile di input, bernilai 0 kalau sinyal < 100 |
| News di tester | Ekspor `calendar.csv` lebih dulu, optimasi memakai agen lokal |
| Jam server | Terdeteksi otomatis dari histori, dengan override di input |
| Komisi | Diisi lewat input, karena tester tidak punya histori deal akun |

### 18.6 Tes fungsional

| Tes | Lulus kalau |
|---|---|
| Kompilasi | 0 error, 0 warning |
| Larangan order | Tidak ada fungsi order di source |
| Parity | Sinyal replay = sinyal live = sinyal tester, di ketiga profile |
| Ganti timeframe 20 kali | Tidak ada objek tertinggal, pilihan HUD, profile, dan zoom tetap |
| Ganti profile saat sinyal aktif | Sinyal lama tidak berubah, sinyal baru mengikuti profile baru |
| Koneksi putus | Pulih tanpa sinyal dobel |
| Lintas rollover | Tag `ROLLOVER RISK` muncul di jam yang benar pada musim dingin dan musim panas |
| Netral terhadap broker | Jalan di minimal 2 broker dan 3 tipe akun dengan suffix, kontrak, dan jam server berbeda, tanpa mengubah kode |
| DPI dan zoom | Tidak ada teks terpotong di scaling 100%, 125%, dan 150%, pada zoom 70% sampai 200% |
| Hotkey | `CTRL` + numpad mengubah HUD dan tidak mengubah skala chart |
| SMC OFF | Skor dan sinyal sama persis dengan EA tanpa modul SMC |
| Beban | 11 symbol berjalan tanpa membuat chart tersendat |

---

## 19. Standar Kode

### 19.1 Bahasa

| Elemen | Bahasa |
|---|---|
| Nama file, class, fungsi, variabel | Inggris teknis |
| Teks HUD, label, alert, log | Inggris teknis |
| Komentar di dalam kode | **Indonesia** |

### 19.2 Konvensi

| Elemen | Pola | Contoh |
|---|---|---|
| Class | `C` + PascalCase | `CTrendPullback` |
| Struct | `S` + PascalCase | `STradePlan` |
| Enum | `ENUM_ASG_` | `ENUM_ASG_PROFILE` |
| Input | `Inp` + PascalCase | `InpRiskPercent` |
| Member | `m_` + snake_case | `m_last_bar_time` |
| Konstanta | `ASG_` + UPPER_CASE | `ASG_MAX_SYMBOLS` |

- Setiap `.mqh` punya include guard dan header singkat berisi tujuan file.
- Setiap `CopyBuffer`, `CopyRates`, dan `iXXX` diperiksa hasilnya. Kegagalan masuk log, bukan diabaikan.
- Tidak ada angka parameter di dalam logika. Semua berasal dari preset atau konstanta.
- Tidak ada `if(profile == AGGRESSIVE)` di dalam strategi. Perbedaan profile hanya boleh berupa angka atau flag di `ProfilePresets.mqh`.
- Tidak ada nama broker, suffix, atau jam server di dalam kode. Pencarian kata kuncinya menjadi bagian dari pemeriksaan tiap Part.
- Setiap handle indikator dilepas lewat `IndicatorPool`.
- Method di class turunan memakai nama yang sama persis dengan `virtual` di induknya dan ditandai `override`. Overload dengan nama sama dihindari karena aturan *method hiding* sejak build 5260 (R37).
- Tidak ada `FileWriteStruct` untuk data permanen (R38).
- Komentar menjelaskan **alasan**, bukan mengulang isi kode.

### 19.3 Contoh gaya

Potongan ini hanya menunjukkan gaya penulisan, bukan implementasi final.

```cpp
//+------------------------------------------------------------------+
//| StrategyBase.mqh                                                 |
//| Kontrak yang wajib dipenuhi oleh semua strategi                  |
//+------------------------------------------------------------------+
#ifndef ASG_STRATEGY_BASE_MQH
#define ASG_STRATEGY_BASE_MQH

#include "../Core/Types.mqh"

class CStrategyBase
  {
public:
   virtual          ~CStrategyBase(void) {}

   virtual string   Name(void) const = 0;

   // Strategi hanya membaca context, sehingga hasilnya sama di live dan tester.
   // Rules berisi angka profile, jadi strategi tidak perlu tahu profile mana yang aktif.
   virtual bool     Evaluate(const SSymbolContext &context,
                             const SProfileRules  &rules,
                             SStrategyState       &state,
                             SSignalCandidate     &candidate) = 0;

   // Dipakai HUD untuk menandai kombinasi yang belum didukung
   virtual bool     IsStyleSupported(const ENUM_ASG_STYLE style) const = 0;
  };

#endif // ASG_STRATEGY_BASE_MQH
```

`SStrategyState` disimpan terpisah untuk setiap profile. Contohnya penghitung sinyal per pullback, yang nilainya berbeda di `STANDARD` dan `AGGRESSIVE`.

### 19.4 Data sinyal

| Field | Tipe | Keterangan |
|---|---|---|
| `id` | `ulong` | Nomor unik |
| `symbol`, `timeframe` | `string`, `ENUM_TIMEFRAMES` | |
| `bar_time`, `bar_time_utc` | `datetime` | Waktu candle sinyal, jam server dan UTC |
| `profile` | enum | `STANDARD`, `ADAPTIVE`, `AGGRESSIVE` |
| `strategy`, `style`, `direction` | enum | |
| `pattern` | enum | `NONE` kalau tidak ada pola |
| `entry`, `sl`, `tp1`, `tp2` | `double` | |
| `atr`, `spread`, `cost_r` | `double` | Kondisi saat terbit |
| `score_base`, `mod_macro`, `mod_smc`, `bonus_auto`, `score`, `grade` | `int`, enum | Setiap komponen disimpan terpisah |
| `smc_enabled` | `bool` | Status switch saat sinyal terbit |
| `bias`, `momentum`, `regime`, `session` | enum | |
| `tags` | `int` | Gabungan bit dari tag di [bab 13.4](#134-tag-risiko) |
| `origin` | enum | `LIVE`, `PARALLEL`, `HIST`, `SHADOW` |
| `reject_reason` | enum | Hanya untuk SHADOW |
| `status` | enum | Mengikuti [bab 9.4](#94-siklus-hidup) |
| `spread_stop` | `bool` | SL tersentuh hanya karena spread |
| `result_tp1_r`, `result_tp2_r`, `mfe_r`, `mae_r` | `double` | Hasil dalam R |
| `ea_version` | `string` | Supaya hasil versi lama tidak tercampur |

---

## 20. Rencana Kerja FASE 1

### 20.1 Peta Part

```mermaid
flowchart TD
    P01["Part 01<br/>Foundation"] --> P02["Part 02<br/>Market Layer"]
    P01 --> P03["Part 03<br/>HUD Shell"]
    P02 --> P04["Part 04<br/>Signal Core, S1, Profiles"]
    P03 --> P04
    P04 --> P05["Part 05<br/>Scorecard and Tester"]
    P05 --> P06["Part 06<br/>Filters, News, Overlays"]
    P04 --> P07["Part 07<br/>Lot, Alert, Log"]
    P06 --> P08["Part 08<br/>S2 to S5"]
    P06 --> P09["Part 09<br/>SMC/ICT"]
    P06 --> P10["Part 10<br/>Scanner"]
    P07 --> P10
    P06 --> P11["Part 11<br/>Macro Bias"]
    P08 --> P12["Part 12<br/>Mode Auto"]
    P11 --> P12
    P09 --> P13["Part 13<br/>Hardening"]
    P10 --> P13
    P12 --> P13
```

Part dikerjakan berurutan sesuai nomor. Panah menunjukkan mana yang wajib selesai lebih dulu.

### 20.2 Milestone

| Milestone | Setelah | Yang sudah bisa dilakukan |
|---|---|---|
| **M1: Sinyal pertama** | Part 04 | Sinyal S1 tampil di chart XAUUSD, ketiga profile bisa dipilih |
| **M2: Siap dipakai harian** | Part 07 | S1 lengkap dengan filter, news guard, lot, dan alert. Cocok untuk forward test di demo |
| **M3: Fitur lengkap** | Part 12 | Semua strategi, SMC/ICT, scanner, macro bias, dan Auto |
| **M4: Rilis 1.00** | Part 13 | Lolos semua tes fungsional |

Lot, alert, dan log sengaja dikerjakan sebelum S2–S5 supaya EA sudah nyaman dipakai di demo sejak M2, dan data forward test mulai terkumpul lebih awal.

### 20.3 Detail

| Part | Isi | Selesai kalau |
|---|---|---|
| **01 Foundation** | Folder, enum, struct, input, logger, state store teks berversi | Kompilasi bersih, state tersimpan dan terbaca lagi |
| **02 Market Layer** | Symbol resolver, time service, cost model, indicator pool, bar detector | Semua baris di [bab 6.1](#61-yang-dideteksi-otomatis) terdeteksi benar atau memberi peringatan yang tepat |
| **03 HUD Shell** | Tema `#050508`, 3 tombol profile, zoom dan hotkey, dropdown, tab, switch SMC, START/STOP, log | Semua kontrol merespons, pilihan bertahan saat ganti timeframe, zoom 70–200% rapi |
| **04 Signal Core, S1, Profiles** | Context, regime, Trend Pullback, 3 profile paralel, filter inti (cost, HTF trend, ADX, volatility), trade plan, skor, label chart | Parity test lolos di ketiga profile |
| **05 Scorecard + Tester** | Virtual tracker, pencatatan SHADOW, statistik per profile dan sesi, ekspor, `OnTester` | Hasil 20 sinyal cocok dengan pengecekan manual. Laporan **awal** T1 dan T2 tersedia, tanpa news guard |
| **06 Filter, News, Overlay** | Checkbox untuk semua filter, session gate, tag risiko, news guard per profile, ekspor kalender, checkbox indikator | Setiap filter bisa dimatikan sendiri dan alasannya tercatat. T1 dan T2 diulang dengan news guard, lalu T3 dijalankan |
| **07 Lot, Alert, Log** | Kalkulator lot, deteksi komisi, popup, suara, push, file log | Lot cocok dengan perhitungan manual di akun kontrak standar dan akun Cent |
| **08 Strategi S2–S5** | Dibuat dan dites satu per satu | Tiap strategi punya laporan testing |
| **09 SMC/ICT** | Struktur, order block, FVG, sweep, renderer, pengubah skor | Mode OFF identik dengan EA tanpa modul. Laporan arah sweep dan CHoCH tersedia |
| **10 Scanner** | 11 symbol, exposure warning, klik pindah chart | Hasil sama dengan chart tunggal |
| **11 Macro Bias** | Skor mata uang dan modifier | Hasil cocok dengan contoh hitung manual |
| **12 Mode Auto** | Routing per profile, penyelesaian konflik | Hanya memakai strategi yang lolos gate |
| **13 Hardening** | Uji beban, DPI, zoom, broker, dokumentasi pengguna | Semua tes di [bab 18.6](#186-tes-fungsional) lolos |

Forward test demo butuh waktu nyata. Kalau saat Part 12 selesai belum ada strategi yang lolos, Auto tetap dirilis dan menampilkan `AUTO: NO APPROVED STRATEGY` sampai ada yang lolos.

Part 08, 09, dan 12 bergantung pada hasil testing, jadi angka di dalamnya bisa berubah setelah data keluar. Perubahan itu mengikuti aturan di [bab 21.2](#212-aturan-perubahan-setelah-final).

### 20.4 Cara kerja tiap Part

```mermaid
sequenceDiagram
    participant D as Developer
    participant O as Pemilik proyek
    D->>D: Tulis kode dan pemeriksaan statis
    D->>O: Kirim ZIP lengkap, catatan perubahan, langkah tes
    O->>O: Ekstrak, buka di MetaEditor, tekan F7
    alt Ada error atau warning
        O->>D: Tempel teks dari tab Errors
        D->>O: Kirim ZIP perbaikan
    else Bersih
        O->>O: Jalankan langkah tes di demo XAUUSD
        O->>D: Hasil tes, screenshot, isi log
        D->>O: Tutup Part, lanjut Part berikutnya
    end
```

| Aspek | Aturan |
|---|---|
| Isi paket | Selalu **seluruh folder** `EA-AdvancedSignalGen/`, bukan potongan file, supaya tidak ada versi yang tercampur |
| Nama ZIP | `EA-AdvancedSignalGen_v0.04_r1.zip`: angka tengah adalah nomor Part, `r1` adalah revisi. Rilis akhir memakai `v1.00` |
| Lokasi ekstrak | `MQL5/Experts/`, dibuka lewat menu `File` → `Open Data Folder` |
| Yang dikirim balik saat error | Teks dari tab **Errors**, disalin langsung. Screenshot hanya untuk masalah tampilan |
| Pemeriksaan sebelum dikirim | Kurung seimbang, semua `#include` ada, tidak ada fungsi order, tidak ada nama broker, penamaan sesuai standar |
| Syarat lanjut | Part berikutnya tidak dimulai sebelum kriteria Part sebelumnya terpenuhi |

**Batasan yang perlu diketahui:** kompilasi MQL5 hanya bisa dilakukan di MetaEditor milik pemilik proyek. Pemeriksaan statis menangkap sebagian kesalahan, tetapi tidak menggantikan compiler. Putaran perbaikan error di awal setiap Part adalah hal yang wajar.

---

## 21. Keputusan Final dan Kontrol Perubahan

### 21.1 Keputusan final

Semua pertanyaan dari versi DRAFT sudah ditutup. Sebagian besar dijawab langsung oleh pemilik proyek. Panjang data testing dan gate testing memakai rekomendasi developer.

| Topik | Keputusan |
|---|---|
| Broker dan tipe akun | Semua didukung. Tidak ada yang diutamakan di desain maupun kode |
| Jam server dan DST | Dideteksi dari histori H1, dengan override manual |
| Komisi | Dideteksi dari histori deal, dengan input manual |
| Monitor dan scaling | Dideteksi dari DPI dan ukuran chart, ditambah zoom |
| Karakter trading | 3 profile, default `STANDARD`, pilihan terakhir tersimpan |
| Model exit | Scorecard menghitung TP1 penuh dan TP2 penuh. EA tidak menutup posisi |
| Risiko per trade | 0,5% Scalping, 1% gaya lain |
| Telegram | Dihapus permanen |
| Posisi HUD | Kiri atas, memakai tab |
| Tema HUD | `#050508`, kontras tinggi, datar |
| Jam trading | Engine 24 jam. Sesi hanya memengaruhi skor. Push dimatikan manual lewat HUD |
| SMC/ICT | Masuk FASE 1 sebagai Part 09, switch default OFF |
| Scanner | Masuk FASE 1 sebagai Part 10, default OFF |
| Panjang data testing | Target 3 tahun, minimal 2 tahun |
| Gate testing | Memakai angka di [bab 18.4](#184-gate-kelulusan-h) |
| Pair utama untuk tes | XAUUSD |
| Kompilasi | Dilakukan pemilik proyek di MetaEditor, error dikirim balik |
| Struktur folder | Semua modul ada di `MQL5_Resources/Signal_Engine/`. Root folder hanya berisi `EA_Signal_Engine.mq5` dan hasil compile-nya |
| Kepadatan label | Default `STANDARD`, tersedia `MINIMAL` dan `FULL` |

### 21.2 Aturan perubahan setelah FINAL

Dokumen ini adalah acuan utama. Kalau kode dan dokumen berbeda, salah satunya harus diperbaiki, tidak dibiarkan.

| Jenis perubahan | Contoh | Prosedur |
|---|---|---|
| Kalibrasi angka `[H]` | `ADX_MIN` dari 15 menjadi 17 | Didukung laporan testing, dicatat di riwayat, versi naik 2.0 → 2.1 |
| Perbaikan teknis | Mengganti cara MT5 dipanggil karena batasan build | Dicatat di riwayat, tidak mengubah perilaku |
| Fitur baru, perubahan perilaku, atau perubahan struktur folder | Menambah strategi, mengubah arti profile, memindahkan modul | Butuh persetujuan pemilik proyek **sebelum** dikerjakan, versi naik 2.0 → 3.0 |
| Yang tidak boleh berubah | 4 prinsip di [bab 1.2](#12-empat-prinsip-yang-tidak-boleh-dilanggar) | Tidak ada prosedur |

### 21.3 Titik mulai development

Coding dimulai setelah pemilik proyek menyatakan dokumen ini disetujui. Pekerjaan pertama adalah **Part 01 Foundation**.

---

## 22. Risiko

| Risiko | Dampak | Penanganan |
|---|---|---|
| Strategi scalping tidak punya edge setelah biaya | Tinggi | Cost gate, gate testing, tag `EXPERIMENTAL` |
| `AGGRESSIVE` menghasilkan banyak sinyal palsu | Tinggi | Scorecard paralel, batas biaya tetap ada, `Stack` dan total risiko tampil |
| Overfitting karena terlalu banyak kombinasi | Tinggi | Catatan percobaan, holdout, batas parameter, mulai dari 6 kombinasi |
| Repaint tersembunyi lewat timeframe besar atau order block | Tinggi | Aturan [8.2](#82-aturan-anti-repaint) dan parity test |
| SL tersentuh karena spread rollover saat trading malam | Tinggi | Tag `ROLLOVER RISK`, hitung mundur, `SPREAD STOP`, SL SELL ditambah spread |
| Kelelahan saat sesi panjang | Sedang | Statistik per sesi menunjukkan jam yang paling berguna |
| Eksekusi manual terlambat, hasil berbeda dari scorecard | Sedang | Status `DO NOT CHASE` dan `ENTRY EXPIRED` |
| Skor disalahartikan sebagai peluang menang | Sedang | Penjelasan di tooltip, evaluasi antar grade |
| SMC/ICT tidak terbukti membantu | Sedang | Default OFF, bobot bisa menjadi nol, tetap berguna sebagai alat gambar |
| Jam server salah, sesi bergeser satu jam | Sedang | Deteksi otomatis dengan cek silang, UTC dicatat di log |
| Kalender kosong atau gagal dibaca | Sedang | Peringatan jelas, tidak dianggap aman |
| Update MT5 mengubah perilaku | Sedang | Data berformat teks, pencatatan nomor build di log |
| Spread tester berbeda dari live | Sedang | Real ticks dan uji biaya 1,5× |
| HUD terlalu padat | Rendah | Tab, lipat otomatis, zoom, mode kepadatan |
| Cakupan melebar di tengah jalan | Sedang | Aturan [21.2](#212-aturan-perubahan-setelah-final) |

> EA ini alat bantu analisis, bukan jaminan profit. Hasil backtest dan demo tidak menjamin hasil di akun real. Leverage tinggi memperbesar kerugian sama cepatnya dengan keuntungan.

---

## 23. Referensi

Diakses 23 Desember 2026. R8 dan R9 adalah ringkasan sekunder, bukan paper aslinya. R5 dibaca dari ringkasan resmi universitas penulisnya. R30 adalah preprint yang belum melewati peer review, dan dibaca dari abstraknya.

**Riset pasar**

| ID | Sumber |
|---|---|
| R1 | [Moskowitz, Ooi, Pedersen: Time Series Momentum](https://papers.ssrn.com/sol3/papers.cfm?abstract_id=2089463) |
| R2 | [Neely, Weller: Intraday Technical Trading in the Foreign Exchange Market](https://dx.doi.org/10.2139/ssrn.189495) |
| R3 | [Neely, Weller: Technical Analysis in the Foreign Exchange Market](https://papers.ssrn.com/sol3/papers.cfm?abstract_id=1734836) |
| R4 | [Predictive Power of Adaptive Candlestick Patterns in Forex Market, EURUSD Case](https://www.mdpi.com/2227-7390/8/5/802) |
| R5 | [Kellogg Insight: Currency Exchange Rates (Andersen, Bollerslev, Diebold, Vega)](https://insight.kellogg.northwestern.edu/article/currency_exchange_rates) |
| R6 | [Zarattini, Aziz: Can Day Trading Really Be Profitable?](https://static1.squarespace.com/static/5983d931579fb366729580d8/t/643ed6765176b45506e41a01/1681839734183/SSRN-id4416622.pdf) |
| R7 | [Replikasi ORB 5 menit di futures NQ](https://ripbacktest.com/posts/opening-range-breakout-nq-futures/) |
| R8 | [Ringkasan overfitting dan deflated Sharpe ratio](https://hmaquant.substack.com/p/the-backtest-that-lied-overfitting) |
| R9 | [Ringkasan Probability of Backtest Overfitting](https://uzunews.com/markets/what-is-probability-of-backtest-overfitting-and-how-is-it-actually-measured.html) |
| R29 | [Volatilitas per jam di 28 pair forex](https://forexsignals.io/blog/the-most-volatile-hours-in-forex) |
| R30 | [Mahadzva: Smart Money or Costly Folklore? (2026, preprint)](https://papers.ssrn.com/sol3/papers.cfm?abstract_id=7430998) |
| R31 | [StatOasis: ICT / Smart Money Concepts, What Survives](https://statoasis.com/overfit/research/ict-backtest-what-survives) |
| R32 | [IndicatorEdge: Smart Money Concepts Research](https://indicatoredge.io/smart-money-research) |
| R33 | [Osler: Stop-Loss Orders and Price Cascades in Currency Markets](https://www.newyorkfed.org/research/staff_reports/sr150.html) |
| R39 | [Fintrix: Why do forex spreads widen at rollover?](https://fintrixmarkets.com/en/trading-academy/behind-the-screen/why-spreads-widen-at-rollover/) |
| R42 | [JP Trading Capital: Gold Trading Sessions](https://www.jptradingcapital.com/blog/en/gold-sessions-explained) |

**Spesifikasi broker (contoh pengujian)**

| ID | Sumber |
|---|---|
| R10 | [Valetax: Metals](https://valetax.com/trading-instruments/metals/) |
| R11 | [Valetax: Currency Pairs](https://valetax.com/trading-instruments/currency-pairs/) |
| R12 | [Valetax: Indices](https://valetax.com/trading-instruments/indices/) |
| R13 | [Exness: Account type suffixes](https://get.exness.help/hc/en-us/articles/360014560220-Account-type-suffixes) |
| R14 | [USTEC di Exness, zona waktu server UTC+0 (pihak ketiga)](https://wuback.com/nas100-on-exness.html) |

**Dokumentasi MetaTrader 5 dan MQL5**

| ID | Topik |
|---|---|
| R15 | [Program Running](https://www.mql5.com/en/docs/runtime/running) |
| R16 | [Client Terminal Events](https://www.mql5.com/en/docs/runtime/event_fire) |
| R17 | [Economic calendar](https://www.mql5.com/en/book/advanced/calendar) |
| R18 | [Limitations of functions in the tester](https://www.mql5.com/en/book/automation/tester/tester_limitations) |
| R19 | [TimeGMT](https://www.mql5.com/en/docs/dateandtime/timegmt) |
| R20 | [Time management in the tester](https://www.mql5.com/en/book/automation/tester/tester_time) |
| R21 | [Testing visualization](https://www.mql5.com/en/book/automation/tester/tester_chart_limits) |
| R22 | [ChartIndicatorAdd](https://www.mql5.com/en/docs/chart_operations/chartindicatoradd) |
| R23 | [Priority of objects (Z-Order)](https://www.mql5.com/en/book/applications/objects/objects_z_order) |
| R24 | [Batas 63 karakter pada teks objek](https://www.mql5.com/en/articles/25236) |
| R25 | [Diskusi DPI pada panel MQL5](https://www.mql5.com/en/forum/522144) |
| R26 | [SendNotification](https://www.mql5.com/en/docs/network/sendnotification) |
| R27 | [WebRequest](https://www.mql5.com/en/docs/network/webrequest) |
| R28 | [Uninitialization Reason Codes](https://www.mql5.com/en/docs/constants/namedconstants/uninit) |
| R34 | [Daftar hotkey MetaTrader 5](https://www.metatrader5.com/en/terminal/help/start_advanced/hotkeys) |
| R35 | [Chart Properties: CHART_KEYBOARD_CONTROL, CHART_SCALE, CHART_SHOW_ONE_CLICK](https://www.mql5.com/en/docs/constants/chartconstants/enum_chart_property) |
| R36 | [Checking keyboard status](https://www.mql5.com/en/book/common/environment/env_keyboard) |
| R37 | [Build 5260: aturan method hiding](https://www.metatrader5.com/en/releasenotes/terminal/2403) |
| R38 | [Build 6380: perubahan susunan struct pack(N)](https://www.metatrader5.com/en/releasenotes/terminal/2492) |
| R40 | [Mendeteksi offset GMT dan aturan DST broker dari histori harga](https://www.mql5.com/en/blogs/post/778462) |
| R41 | [Deal Properties](https://www.mql5.com/en/docs/constants/tradingconstants/dealproperties) |
| R43 | [Including source files (#include)](https://www.mql5.com/en/book/basis/preprocessor/preprocessor_include) |
| R44 | [MetaEditor: susunan folder dan lokasi hasil compile](https://www.metatrader5.com/en/metaeditor/help/structure) |

---

## 24. Lampiran

### 24.1 Input parameter utama

Pilihan di HUD menimpa nilai input saat EA berjalan. Di tester, nilai input yang dipakai.

| Grup | Input | Default |
|---|---|---|
| General | `InpProfile` | `STANDARD` |
| General | `InpStrategy`, `InpStyle` | Trend Pullback, Day Trading |
| General | `InpAutoResume` | `false` |
| SMC | `InpSmcEnabled` | `false` |
| Symbols | `InpScannerEnabled` | `false` |
| Symbols | `InpScannerSymbols` | 11 symbol prioritas |
| Symbols | `InpSymbolOverride` | Kosong. Format: `CANONICAL=NAMA_DI_BROKER`, dipisah koma |
| Time | `InpServerTimeRule` | `AUTO` |
| Time | `InpServerBaseOffset` | 0, dipakai kalau aturannya manual |
| Risk | `InpRiskPercent` | 0, artinya mengikuti gaya |
| Cost | `InpCommissionPerLot` | −1, artinya deteksi otomatis. Nilai 0 ke atas adalah komisi round-turn dalam mata uang akun |
| Cost | `InpSlippagePoints` | 0 |
| News | `InpNewsBeforeMin`, `InpNewsAfterMin` | −1, artinya mengikuti profile |
| History | `InpReplayBars` | 500 |
| Alert | `InpAlertGradeA`, `InpAlertGradeB`, `InpAlertGradeC`, `InpAlertSetup`, `InpAlertExit`, `InpAlertNews`, `InpAlertRollover`, `InpAlertData` | Kombinasi popup, suara, dan push sesuai [bab 17.4](#174-alert) |
| Display | `InpLabelDensity` | `STANDARD` |
| Display | `InpHudZoom` | 100 |
| Debug | `InpRunSelfTest`, `InpDebugLog` | `false`, `false` |

### 24.2 Contoh spesifikasi broker

Data ini **hanya contoh** untuk menguji Symbol Resolver dan Cost Model. Tidak ada nilainya yang masuk ke kode.

| Topik | Contoh A: Valetax | Contoh B: Exness |
|---|---|---|
| Suffix symbol | `.vx` Standard, `.vxc` Cent, `.vcn` ECN, `.vxx` Booster, `.vxp` PRO, `.vxb` Bonus | `m` Standard, `c` Standard Cent, tanpa suffix untuk Pro, tanpa suffix atau `r` untuk Raw Spread, tanpa suffix atau `z` untuk Zero |
| Nasdaq 100 | `NAS100.vx` | `USTEC`, `USTECm` |
| Kontrak XAUUSD | 100 oz (Standard), 1 oz (Cent) | Dibaca dari spesifikasi symbol |
| Indeks di akun Cent | Tidak tercantum di halaman indeks | Dibaca dari Market Watch |
| Referensi | R10, R11, R12 | R13, R14 |

**Contoh dampak spread terhadap SL minimum**, memakai spread rata-rata yang tercantum untuk akun Standard Valetax:

| Symbol | Spread | Batas 0,10R | Batas 0,15R | Batas 0,20R | Batas 0,30R |
|---|---:|---:|---:|---:|---:|
| XAUUSD (USD) | 0,30 | 3,00 | 2,00 | 1,50 | 1,00 |
| XAGUSD (USD) | 0,030 | 0,300 | 0,200 | 0,150 | 0,100 |
| NAS100 (poin indeks) | 3,2 | 32,0 | 21,3 | 16,0 | 10,7 |
| EURUSD (pip) | 1,4 | 14,0 | 9,3 | 7,0 | 4,7 |
| AUDUSD (pip) | 1,5 | 15,0 | 10,0 | 7,5 | 5,0 |
| GBPUSD (pip) | 1,8 | 18,0 | 12,0 | 9,0 | 6,0 |
| USDCAD (pip) | 1,9 | 19,0 | 12,7 | 9,5 | 6,3 |
| NZDUSD (pip) | 2,0 | 20,0 | 13,3 | 10,0 | 6,7 |
| USDJPY (pip) | 2,6 | 26,0 | 17,3 | 13,0 | 8,7 |
| EURJPY, GBPJPY (pip) | 2,9 | 29,0 | 19,3 | 14,5 | 9,7 |

Spread di atas adalah angka situs broker, bukan hasil ukur, dan dikonversi dengan asumsi 1 poin = 1 tick size.

### 24.3 Glosarium

| Istilah | Arti |
|---|---|
| **R** | Satuan risiko. 1R = jarak dari entry ke SL |
| **ATR** | Rata-rata rentang gerak candle, ukuran volatilitas |
| **Expectancy** | Rata-rata hasil per sinyal dalam R |
| **Profile** | Kumpulan aturan yang menentukan seberapa mudah sinyal diterbitkan |
| **Style (Gaya)** | Scalping, Day, Swing, atau Position. Menentukan timeframe, SL, dan target |
| **Bias TF / Signal TF** | Timeframe besar untuk arah / timeframe untuk entry |
| **Regime** | Kondisi pasar: trend, ekspansi, range, transisi, atau shock |
| **PARALLEL** | Sinyal dari profile yang sedang tidak aktif, hanya dicatat |
| **SHADOW** | Sinyal yang ditolak filter, tetapi hasilnya tetap dicatat |
| **Stack** | Jumlah sinyal searah yang masih aktif |
| **Rollover** | Pergantian hari trading di 17:00 New York, saat spread melebar |
| **BOS / CHoCH** | Struktur harga berlanjut / struktur harga berganti arah |
| **Order Block / FVG** | Candle asal dorongan kuat / celah harga di antara tiga candle |
| **Sweep** | Harga menembus level likuiditas, lalu close kembali di dalamnya |
| **Holdout** | Data yang disimpan dan hanya dipakai sekali di akhir |
| **Parity test** | Pembuktian bahwa sinyal histori, live, dan tester identik |
| **MFE / MAE** | Gerak terjauh ke arah untung / rugi selama sinyal berjalan |

### 24.4 Riwayat dokumen

| Versi | Tanggal | Perubahan |
|---|---|---|
| 0.1 DRAFT | 23 Desember 2026 | Dokumen pertama dari hasil brainstorming dan riset |
| 1.0 FINAL | 23 Desember 2026 | Hasil diskusi babak kedua. Rinciannya di bawah |
| **2.0 FINAL** | 23 Desember 2026 | Revisi struktur folder. Rinciannya di bawah |

**Yang berubah dari 1.0 ke 2.0**

| Area | Perubahan |
|---|---|
| Struktur folder ([bab 7](#7-struktur-folder-dan-modul)) | `Signal_Engine/` beserta seluruh isinya dipindah ke dalam `MQL5_Resources/`. Nama dan jumlah file tidak berubah |
| Aturan path ([bab 7](#7-struktur-folder-dan-modul)) | Baru: cara menulis `#include` dari entry point dan antar modul |
| Kontrol perubahan ([bab 21.2](#212-aturan-perubahan-setelah-final)) | Perubahan struktur folder masuk kategori yang butuh persetujuan, dan aturan nomor versinya ditulis jelas |

Strategi, profile, filter, HUD, testing, dan urutan 13 Part sama persis dengan versi 1.0.

**Yang berubah dari 0.1 ke 1.0**

| Area | Perubahan |
|---|---|
| Profile | Baru: 3 profile dengan aturan lengkap untuk 5 strategi, dihitung paralel |
| SMC/ICT | Baru: modul dengan switch, definisi yang bisa dihitung, dan cara menguji arahnya |
| Broker | Semua data khusus broker dipindahkan ke lampiran. Deteksi otomatis untuk jam server dan komisi |
| HUD | Baris profile di paling atas, zoom, tema `#050508`, profit berjalan, hitung mundur rollover, tab STATS per profile |
| Trading malam | Tag `ROLLOVER RISK`, tanda `SPREAD STOP`, statistik per sesi, dan tombol push manual |
| Arah Bias | S2 dan S4 di `STANDARD` sekarang wajib searah Bias, mengikuti tabel profile yang disetujui. Di 0.1 `UNCERTAIN` masih diizinkan |
| Sesi | Dari hard gate menjadi komponen skor. Hard gate tersedia sebagai checkbox, default OFF |
| Koreksi biaya | Spread tidak lagi berisiko dihitung dua kali di scorecard |
| Koreksi SL | SL untuk SELL ditambah spread karena tersentuh lewat Ask |
| Koreksi histori | EMA diperpendek otomatis kalau data timeframe besar tidak cukup |
| Penyimpanan | Format biner diganti teks berversi karena perubahan di MT5 build 6380 |
| Gate testing | Kriteria konsentrasi memakai "tanpa bulan terbaik", supaya bisa dipakai saat hanya XAUUSD yang dites |
| Rencana kerja | 12 Part menjadi 13. Lot, alert, dan log dimajukan ke Part 07 |
| Open items | Seluruhnya ditutup dan diganti [bab 21](#21-keputusan-final-dan-kontrol-perubahan) |

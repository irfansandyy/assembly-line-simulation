# Audit fidelitas lini Gizmo

Catatan ini merekam pemeriksaan implementasi sebelum migrasi. [Bukti model SimEvents dan perbandingan hasil](../outputs/simevents_migration/README.md).

## Titik awal

- Revisi awal **e980a348e7915c679b9b6464a9ae31e0f06a6380**. Status Git dan kedua diff kosong sebelum pekerjaan. Model Workspace bersih (Dirty=off) dan memuat preset 1, seed 13519, replikasi 1, kapasitas S1–S6 [4 2 2 2 1 2], satu operator otomatis, serta horizon 439.200 s. Konfigurasi lengkap Model Workspace dan konfigurasi replikasi ada di [arsip baseline sebelum edit](../results/gizmo_audit/pre_edit_baseline_trace.mat).
- Model berasal dari **C:/Users/Sandy/Documents/MATLAB/FP-PEMSIM/assembly_line.slx**. Solver VariableStepDiscrete dengan StopTime=cfg.stopTime. Blok **Discrete Event Calendar** menjalankan Level-2 MATLAB S-Function assemblySFunction. Sinyal **Assembly Snapshot** masuk ke **Event Log** dalam format *Structure With Time*, serta ke Selector untuk selesai total (1), selesai terukur (21), isi rak (2–7), dan status (8–13). runAssemblyModel mengirim cfg ke Model Workspace melalui Simulink.SimulationInput dan membaca out.assemblyLog.
- SHA-256 awal model **089d9aec13d7a63210df282d20b97d13e7f4b0dd3da083279d2ca5ccf731afd1**. SHA-256 replay historis **5861c48d69a9b80bd6d1ed7c40594dbf9bc2e6798a6a21c4032a5df1c3be0b00**. [Data historis](../results/experiments/).
- verifyAssemblyModel() lulus sebelum perubahan. Replikasi pertama menghasilkan **5.910 selesai total**, **5.814 sesudah warm-up**, atau **387,60 per shift**. Seluruh **106.257 × 100** nilai snapshot dan vektor waktu sama persis dengan replay historis.

## Putusan sebelum perubahan

Parameter dan aliran kerja utama cocok dengan teks dan tabel Banks. Replikasi internal terhadap replay bersifat eksak. Kesetaraan keluaran dengan publikasi belum tercapai. Selisih throughput baseline sebesar **+21,33 Gizmo per shift** dan pola penundaan berbeda di S3–S5. Bagian 13.5 menyisakan detail implementasi kalender, disiplin operator, dan pengukuran waktu rusak.

| Halaman cetak atau tabel | Aturan Banks | Implementasi awal | Perilaku yang diamati | Bukti untuk menutup audit |
| --- | --- | --- | --- | --- |
| 519–520, Tabel 2 | S1–S3 perakitan manual, S4 perakitan otomatis, S5 uji otomatis, S6 pengemasan manual. Rak S1 selalu berisi empat Gizmo. | assemblyConfig.capacity serta initialize, startLoading, dan settle di assemblyEngine. | Produk pertama selesai pada 316 s pada fixture. Rak S1 konstan. | Audit rute dan konservasi lulus. |
| 520, Tabel 2 dan 522 | Rak hilir terbatas. Stasiun terhalang setelah menyelesaikan pekerjaannya apabila rak berikut penuh. Rak kosong menyebabkan kekurangan Gizmo. | finishWork menetapkan fase blokir setelah unload. settle memindahkan dan mengeluarkan ID secara FIFO, hilir didahulukan. | Produk tertahan di stasiun sampai slot tersedia. Urutan ID dan kapasitas diuji. | FIFO dan urutan stabilisasi adalah pilihan proyek. Buku menjelaskan perpindahan dan kapasitas. |
| 520–521, Tabel 3 | Rata-rata proses [40 38 38 35 35 40] s, uniform ±2 s di manual dan 35 s tetap di otomatis. Load 10 s dan unload 5 s. | processMean, processSpread, loadTime, unloadTime, drawUniform. | Penyelesaian deterministik 316 s sama dengan jumlah siklus tanpa resupply. | Data observasi lini untuk menguji distribusi tidak dilaporkan. |
| 521, Tabel 3 | A/B di S1, C/D di S2, E di S3 dan F di S6. Ukuran batch [15 10 8 14 25 32], waktu pasok [10 15 20 15 30 30] s. S4/S5 tanpa part. | partStation, batchSize, resupplyTime. Konsumsi setelah proses dan isi ulang saat stasiun bebas. | Fixture mencatat pengisian semua jenis A–F. Batch kosong diisi secara serial. | Waktu persis konsumsi dan urutan pengisian bersamaan adalah detail proyek. |
| 520, 522, 524–526 | Satu operator per stasiun manual. S4/S5 berbagi satu operator untuk load, unload, dan repair. Alternatif memakai dua operator otomatis. | requestAt, autoOwns, settle. FIFO nonpreemptif, seri ke S4. Dengan dua operator, kedua permintaan bisa langsung dilayani. | Eksklusivitas operator diuji pada status 4, 7, 8. Jejak memuat permintaan yang tertunda. | Disiplin pemilihan tugas, ikatan seri, dan waktu perpindahan operator tidak dilaporkan. |
| 521, Tabel 4 | Waktu kerja atau proses memajukan TTF. MTTF eksponensial [36 4,5 27 9 18 Inf] menit. TTR uniform [4 0,5 3 1 2] ± [1 0,1 1 0,5 1] menit. S6 bebas gagal. | failurePhase, failureClock, workLeft, repairLeft. Jam manual pada load, proses, unload, resupply. Jam otomatis pada proses. | Kerusakan memicu repair ketika operator tersedia. Sisa fase dan ID dipertahankan. | Fase otomatis saat load/unload serta perlakuan produk setelah gagal belum tegas di teks. |
| 520–522, 524 | Istirahat 30 menit serentak dalam shift 8 jam. Kerja operator, resupply dan repair ditunda dan dilanjutkan. Mesin otomatis tetap memproses. | breakAt, onBreak, schedule. Jeda mulai pada 14.400 s tiap shift. | Fixture memberi penyelesaian pertama pada 2.090 s ketika jeda memotong jalur dan S4 tetap berproses selama jeda. | Offset empat jam adalah konvensi proyek. Awal istirahat spesifik tidak dilaporkan. |
| 523–525 | Warm-up dua jam, lalu lima hari 24 jam. Sepuluh replikasi. | Rak hilir awal kosong, stok part awal satu batch. Warm-up 7.200 s, pengamatan 432.000 s. Seed 13519, 18 stream dan substream menurut replikasi. | Horizon pengamatan mencakup 15 shift dan 15 jeda. Diagnostik Welch memakai konfigurasi dingin. | Kondisi awal part, WIP, seed dan algoritme RNG publikasi tidak dilaporkan. |
| 520–523 | Aturan umum penyelesaian, blokir, kerusakan, dan jeda. | step menyelesaikan repair dahulu, menuntaskan fase sebelum failure pada waktu identik, lalu mengubah keadaan jeda. settle menstabilkan transfer dan grant. | Baris log mewakili keadaan sesudah aksi pada waktu itu. | Urutan kejadian simultan dan penanganan penyelesaian tepat di batas warm-up adalah konvensi proyek. |

## Pemeriksaan pra-simulasi

Waktu siklus nominal adalah waktu load + rata-rata proses + unload + jumlah waktu pasok per unit batch. Hasil [57,1667 56,5714 54,2 50 50 55,9375] s/Gizmo memberikan [57,2 56,6 54,2 50,0 50,0 55,9], sama dengan Tabel 5 (halaman cetak 523). Untuk S1–S5, ketersediaan terisolasi MTTF/(MTTF+MTTR) sebesar 90% memberi anggaran 0,9 × 7,5 × 3600 / 390 = 62,31 s/Gizmo. Untuk S6 tanpa kegagalan, anggarannya 69,23 s/Gizmo. S1 dan S2 mempunyai siklus nominal terbesar di antara stasiun yang dapat gagal. Interaksi antarstasiun menjelaskan mengapa perkiraan terisolasi dapat lebih tinggi dari throughput simulasi.

## Definisi hasil dan Tabel 6

**Busy** menjumlahkan proses (1), load (7), unload (8), dan resupply (9). **Blocked** (2) dimulai sesudah unload saat rak tujuan penuh. **Starved** (3) berarti stasiun menganggur dengan rak masuk kosong. **Repair** (4) berarti operator sedang memperbaiki. **WaitingForOperator** (5) mencakup antrean load, unload, atau memulai repair. **Break** (6) berlaku jika stasiun tidak bekerja selama jeda. Mesin otomatis yang masih berjalan dicatat sebagai proses. Keenam status akumulasi pada kolom 29–64 saling eksklusif dan berjumlah 432.000 s di setiap stasiun. WIP mencakup produk di stasiun dan rak S2–S6. Integral WIP memegang snapshot sebelumnya hingga kejadian berikutnya dan memotong interval pada warm-up. Throughput membagi kolom 21 dengan 15.

Tabel 6 (halaman cetak 524) memberi interval persen untuk *Down*, *Blocked*, *Starved* dan *Wait for Operator* di S1–S5. Buku juga menyebut jeda sebagai 6,25% dari shift. Persentase kalender selaras dengan neraca kasar S1–S3. Contohnya, 365,7 × 57,1667 / 28.800 ≈ 72,59% sibuk di S1 dan sisa dari titik tengah rentang *Down*, *Blocked* dan jeda adalah 72,60%. Untuk S4, 365,7 × 50 / 28.800 ≈ 63,49% sibuk. Mengurangkan empat batas bawah Tabel 6 dan 6,25% jeda menyisakan 62,25%. Proses otomatis yang berlanjut selama jeda hanya dapat menambah hingga 35 / 28.800 ≈ 0,12 poin persentase per shift. Angka S4 sulit diperlakukan sebagai kategori eksklusif dengan denominator yang sama. Waktu menunggu perbaikan adalah salah satu kemungkinan tumpang tindih, sedangkan pengodean dan denominator tiap kategori belum dapat diverifikasi dari publikasi.

Denominator jam kerja terjadwal menaikkan 5,66% tunggu S4 menjadi sekitar 6,04% dan 2,00% blokir S3 menjadi sekitar 2,13%. Jika seluruh durasi jeda dimasukkan ke kategori tersebut, batas waktu kalender hanya sekitar 11,89% untuk tunggu S4 dan 8,25% untuk blokir S3. Angka itu tetap di bawah rentang Banks.

Pada replikasi pertama, 5,28% waktu tunggu S4 terbagi menjadi **3,06% unload**, **1,89% load**, dan **0,33% repair**. Menghitung waktu menunggu perbaikan sebagai *down* tumpang tindih menaikkan 5,28% waktu perbaikan aktif S4 menjadi 5,60% waktu *down* atau 5,98% jika denominator hanya jam kerja. Jika memakai rata-rata sepuluh replikasi, S3 kekurangan Gizmo 11,03% waktu, sedangkan S3 terhalang hanya 2,00%. Pola lokal ini mengarahkan eksperimen ke aliran pasokan dari stasiun hulu. [Diagnostik jejak](../results/gizmo_audit/pre_edit_01_trace_diagnostics.csv) dan [status sepuluh replikasi](../results/gizmo_audit/pre_edit_station_durations.csv).

Jejak memperlihatkan **847** grant yang jelas bersaing dalam replikasi pertama, terdiri dari 796 load–load, 37 repair–load, 10 unload–load, dan 4 unload–unload, dengan urutan grant lalu tugas yang tertunda. Prioritas kelas akan mengubah nol dari 847 keputusan yang teridentifikasi. Klasifikasi ini konservatif saat menilai grant setelah jeda. Repair didahulukan untuk mengembalikan kapasitas mesin, lalu unload untuk melepaskan Gizmo sebelum menerima produk baru. Fixture menggunakan kompetisi yang ada secara mekanis, termasuk pelepasan setelah jeda. [Daftar waktu model dan tugas yang bersaing](../results/gizmo_audit/pre_edit_01_contests.csv).

## Replikasi sebelum perubahan

Ketiga preset cocok dengan keluaran historis. Semua baris berikut memakai 10 replikasi, seed 13519, substream 1–10, dan 15 shift pengamatan. Angka kenaikan dihitung dari pasangan Simulink. Interval Banks memakai eksperimen publikasi tersendiri.

| Kasus | Operator S4/S5 | Kapasitas rak S2–S6 | Gizmo per shift (IK 95%) | WIP (Gizmo) | Kenaikan berpasangan (IK 95%) |
| --- | ---: | --- | --- | ---: | --- |
| Banks baseline, hal. 523 | 1 | [2 2 2 1 2] | 365,70 [364,50–366,80] | tidak dilaporkan | — |
| Simulink sebelum edit, preset 1 | 1 | [2 2 2 1 2] | 387,03 [385,33–388,72] | 8,10 | — |
| Simulink sebelum edit, preset 4 | 1 | [3 3 2 1 2] | 396,24 [394,48–398,00] | 9,25 | +9,21 [8,98–9,45] |
| Simulink sebelum edit, preset 44 | 2 | [3 3 2 2 2] | 398,36 [396,48–400,24] | 8,86 | +11,33 [11,00–11,66] |
| Banks, Tabel 7 baris 5 | 2 | [3 3 2 2 2] | tidak dilaporkan | tidak dilaporkan | +29,70 [28,10–31,30] |

Walaupun preset 4 lokal memiliki batas bawah IK di atas 390, Banks melaporkan seluruh konfigurasi satu operator yang ditelitinya berada di bawah sasaran. Untuk baris 5, selisih antara kenaikan yang dipublikasikan dan kenaikan Simulink setara **18,37 Gizmo per shift**. Angka ini adalah perbandingan dua estimasi, dengan pasangan diterapkan di dalam studi masing-masing. [Ringkasan sebelum edit](../results/gizmo_audit/pre_edit_summary.csv) dan [selisih berpasangan](../results/gizmo_audit/pre_edit_paired_gains.csv).

## Uji kepekaan satu faktor

Setiap baris mengubah satu pengaturan dengan seed dan substream yang sama dengan preset kontrolnya. Tahap ini menggunakan snapshot akhir. WIP berbobot waktu dilaporkan dari run berjejak penuh.

| Perubahan | Preset | Pasangan | Gizmo per shift | Selisih pasangan dari preset awal (IK 95%) |
| --- | ---: | ---: | ---: | --- |
| TTF otomatis pada load, proses dan unload | 1 | 5 | 382,01 | −5,15 [−6,11 hingga −4,18] |
| TTF otomatis pada load, proses dan unload | 4 | 5 | 390,49 | −5,88 [−7,32 hingga −4,44] |
| Jeda dimajukan dari 14.400 menjadi 13.500 s setelah awal shift | 1 | 3 | 386,78 | 0,00 [0,00 hingga 0,00] |
| Stok part mulai kosong | 1 | 3 | 387,00 | +0,22 [+0,03 hingga +0,41] |
| Semua rak hilir mulai terisi sesuai kapasitas | 1 | 3 | 387,02 | +0,24 [−0,82 hingga +1,31] |

Pada lima replikasi TTF alternatif, waktu perbaikan aktif S4 mencapai 7,71%, waktu tunggu operator S4 7,74%, dan blokir S3 4,69%. Ketiganya bergerak ke arah rentang Tabel 6. Selisih throughput terhadap publikasi masih **+16,31** pada uji kecil ini. Batas bawah IK throughput preset 4 turun ke 388,74, di bawah 390. Bukti ini mendorong penggunaan load, proses, dan unload sebagai fase aktif otomatis pada skenario audit, sesuai arahan untuk mengambil interpretasi terdekat dengan analisis Banks. Pemilihan ini adalah asumsi audit yang ditopang uji satu faktor. Definisi persis model publikasi tetap belum dapat ditentukan. [Selisih sensitivitas](../results/gizmo_audit/sensitivity_paired_gains.csv) dan [durasi stasiun](../results/gizmo_audit/sensitivity_station_durations.csv).

## Kontrol setelah penetapan asumsi audit

Hasil sepuluh replikasi seed 13519, substream 1–10, dengan TTF otomatis pada load, proses dan unload.

| Preset | Gizmo per shift (IK 95%) | Selisih dari preset historis pada sepuluh pasangan | Selisih dari baseline audit (IK 95%) |
| --- | --- | --- | --- |
| 1 | 382,01 [380,38–383,64] | −5,02 [−5,55 hingga −4,49] | — |
| 4 | 390,47 [388,83–392,11] | −5,77 [−6,53 hingga −5,02] | +8,46 [8,09–8,83] |
| 44 | 396,63 [394,92–398,33] | −1,73 [−2,29 hingga −1,18] | +14,62 [14,30–14,94] |

Preset 4 lokal kini berada di sekitar target. Batas bawah 388,83 membuat bukti pencapaian 390 lebih lemah dibanding hasil historis. Preset 44 melampaui target pada batas bawah, tetapi kenaikannya masih 15,08 Gizmo per shift di bawah estimasi +29,70 pada Tabel 7 baris 5. Pada baseline audit, rata-rata blokir S3 **4,52%**, perbaikan aktif S4 **7,58%**, dan tunggu operator S4 **7,57%**. Rentang Tabel 6 tetap lebih tinggi pada ketiga ukuran tersebut. [Perbandingan fase TTF](../results/gizmo_audit/failure_scope_audit_paired_gains.csv), [perbandingan preset audit](../results/gizmo_audit/audited_screening_paired_gains.csv), dan [durasi stasiun](../results/gizmo_audit/audited_screening_station_durations.csv).

Di replikasi audit 101, **870** grant teridentifikasi bersaing dan nol akan dibalik oleh urutan kelas. Waktu tunggu S4 mencakup 5,19% kalender untuk unload, 2,55% untuk load, dan 0,33% untuk mulai repair. Waktu repair ditambah tunggu memulai repair untuk S4 adalah 7,41% kalender atau 7,91% dari jam di luar istirahat. Diagnostik ini memberi satu contoh bagaimana definisi down tumpang tindih dapat dihitung pada jejak proyek. [Daftar kompetisi audit](../results/gizmo_audit/confirm_audited_fifo_contests.csv) dan [diagnostik status replikasi 101](../results/gizmo_audit/confirm_audited_fifo_trace_diagnostics.csv).

## Sumber

- Banks, J., Carson, J. S. II, Nelson, B. L., dan Nicol, D. M. *Discrete-Event System Simulation* ed. 5, Bab 13 §13.5, halaman cetak 519–526, halaman PDF 524–531. Tabel 2–7 dan uraian eksperimen menetapkan pembanding.
- *FP PEMSIM_KELOMPOK 3*, slide 3–15, menjadi contoh alur kasus, diagram, implementasi, hasil, dan kesimpulan. Parameter Case A berlaku untuk antrean satu mesin di contoh tersebut.
- Foto daftar isi laporan, 11 Desember 2026, menjadi acuan urutan BAB I–VIII.

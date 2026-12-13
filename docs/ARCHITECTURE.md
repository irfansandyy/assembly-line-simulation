# Arsitektur simulasi lini perakitan Gizmo

FP-PEMSIM adalah simulasi kejadian diskret untuk memperkirakan jumlah Gizmo selesai per shift 8 jam, menjelaskan kemacetan lini, dan menguji kebijakan kapasitas rak serta jumlah operator. Target desain adalah 390 Gizmo per shift. [Perintah dan verifikasi agen](../AGENTS.md).

## Sumber model

- Jerry Banks, John S. Carson II, Barry L. Nelson, dan David M. Nicol, *Discrete-Event System Simulation*, edisi ke-5, Bab 13 Bagian 13.5. Di `Jerry Banks - Discrete Event System Simulation 5th Edition.pdf`, gunakan halaman PDF 524–531 (halaman cetak 519–526). Tabel 2 memuat kapasitas rak, Tabel 3 waktu proses dan part, Tabel 4 kerusakan, Tabel 5 perhitungan awal siklus, Tabel 6 status baseline, dan Tabel 7 peningkatan throughput. Rekomendasi kandidat buku ada di halaman cetak 526.
- `FP PEMSIM_KELOMPOK 3.pdf` memberi contoh alur presentasi Arena untuk antrean satu mesin Case A. Gunakan struktur kasus, diagram, implementasi, hasil, dan kesimpulan, serta cara memperlihatkan histogram, warm-up, dan interval kepercayaan pada slide 10–15.
- `WhatsApp Image 2026-12-11 at 21.16.22.jpeg` memberi contoh BAB laporan. Sesuaikan subbab, aplikasi, jumlah skenario, dan metrik dengan studi Gizmo. Kedua lampiran penyajian berada di luar repositori dan berfungsi sebagai referensi penulisan.

## Aliran proses dan data

Aliran fisik adalah S1 perakitan awal → S2 perakitan manual → S3 perakitan manual → S4 perakitan otomatis → S5 uji otomatis → S6 pengemasan → keluar. Rak FIFO terbatas mendahului setiap stasiun. Rak sumber S1 selalu penuh. Kekurangan produk membuat stasiun menunggu. Sesudah pembongkaran, produk tetap berada di stasiun bila rak berikutnya penuh. Empat stasiun manual punya operator sendiri. S4 dan S5 berbagi satu operator pada baseline untuk pemuatan, pembongkaran, dan perbaikan.

```mermaid
flowchart LR
    C["assemblyConfig / editor parameter"] --> M["assembly_line.slx / Model Workspace cfg"]
    M --> S["Stateflow / izin produksi dan operator S4–S5"]
    S --> E["SimEvents / Entity Server, Queue dan Gate"]
    E --> K["Pemeriksaan hunian dan urutan ID keluar"]
    S --> L["Event Logger / waktu dan snapshot"]
    L --> D["Selector dan Display"]
    M --> P["AssemblyPlayback live / Simulink.Simulation"]
    S --> P
    L --> R["AssemblyPlayback replay"]
    P --> W["showAssembly3D / updateAssemblyScene"]
    R --> W
    W --> A["sim3d.World + panel dan grafik playback"]
    L --> X["Replikasi dan diagnostik"]
    X --> O["Analisis output / CSV dan PNG"]
    C --> I["Analisis input / CSV dan PNG"]
```

| Bagian | Sumber dan tanggung jawab |
| --- | --- |
| Launcher dan konfigurasi | [`startAssemblyProject.m`](../startAssemblyProject.m) membuka alat Desktop. `src/assemblyConfig.m` membentuk `cfg`. `editAssemblyParameters.m` memuat preset dan menerapkan masukan ke launcher. `validateAssemblyConfig.m` memeriksa tipe, batas, stok, fase, dan kalender, serta menghitung kembali `stopTime`. |
| Lokasi berkas | `src/assemblyProjectRoot.m` mengambil root relatif terhadap lokasi kode. Hasil analisis dan replay dibaca dari root tersebut. |
| Penjadwalan dan produksi | SimEvents menjadwalkan bangun chart dan memindahkan entitas melalui server S1–S6, gerbang pelepas, serta rak FIFO S2–S6. Stateflow mempertahankan fase, tenggat, stok komponen, dan alokasi operator. `assemblyNativeEpoch.m` berisi aksi yang dikompilasi oleh chart. `assemblySimEventsRandom.m` memasok variat dengan 18 stream. |
| Model dan runner | [`assembly_line.slx`](../assembly_line.slx) menyimpan `cfg` pada Model Workspace. `buildAssemblyModel.m` membangun diagram SimEvents dan chart lewat `buildAssemblySimEvents.m`. `runAssemblyModel.m` menyuntikkan `cfg` melalui `Simulink.SimulationInput` dan mengembalikan `[trace, output]`. |
| Viewer | `src/showAssembly3D.m` menghubungkan `AssemblyPlayback.m`, `createAssemblyScene.m`, `updateAssemblyScene.m`, dan `AssemblyLivePlots.m`. |
| Eksperimen | `src/runExperiments.m` menjalankan pasangan replikasi. `runWarmupDiagnostics.m` membentuk seri per menit. `analyzeWelchWarmup.m` menghaluskan rata-rata antar-replikasi dan mencatat sensitivitas. |
| Analisis | `src/runInputAnalysis.m` mengambil `cfg` dan menghasilkan tabel sumber serta sampel ilustratif. `runOutputAnalysis.m` membaca replikasi dan diagnostik yang sudah ada. `showAnalysisPlots.m` membaca CSV ringkasan untuk grafik interaktif. |
| Pemeriksaan | `scripts/agent_verify_env.m` memeriksa instalasi, path, data pendukung, SATK, serta run 900 detik. `verifyAssemblyModel` dan `verifyAssemblyDispatch` memeriksa fixture. `verifyAssemblyViewer` menggunakan kontrol dan aktor Simulation 3D Viewer. |

### SimEvents, Stateflow, dan log

Chart `Line_Control` memakai transisi temporal untuk menunggu tenggat kerja, perbaikan, kegagalan, jeda, dan akhir run. Chart melepas produk dari hilir ke hulu pada perpindahan serentak, lalu menerbitkan izin muat. SimEvents menahan entitas di server saat rak tujuan penuh dan meneruskan pelepasan begitu slot tersedia. S1 menerima entitas baru ketika chart memulai pemuatan. Chart `Completed` memeriksa urutan ID entitas yang tiba.

Model menggunakan `VariableStepDiscrete` dan `StopTime = cfg.stopTime`. Pesan setelah aksi serentak selesai memicu `Event_Logger`, yang menulis `out.assemblyLog` dengan format *Structure With Time*. Empat indikator di subsistem membaca total selesai (1), selesai terukur (21), isi rak (2–7), dan kode status (8–13). Runner mencocokkan hunian fisik SimEvents dan ID keluar dengan log publik.

| Tanggung jawab sebelumnya | Jalur SimEvents dan Stateflow |
| --- | --- |
| `initialize` | Pemicu satu kali pada t = 0 mengaktifkan chart dan menyemai rak hilir dari urutan S6 ke S2. Aksi chart menetapkan fase, stok part, dan stream per stasiun. |
| `step` dan `schedule` | Transisi `after(Delay,sec)` dijadwalkan oleh SimEvents. Aksi chart menghitung tenggat berikutnya dan memajukan jam kerja, kerusakan, dan perbaikan sampai waktu kejadian. |
| `finishWork` | Aksi chart mengakhiri fase muat, proses, bongkar, atau pasok dan mempertahankan sisa durasi saat ada interupsi. |
| `settle` dan `startLoading` | Chart menentukan izin pemindahan, izin pemuatan, dan penugasan operator sampai keadaan pada waktu yang sama stabil. Entity Server dan Entity Queue menjalankan pergerakan dan penyimpanan produk. |

### Dunia 3D

- `showAssembly3D` membuat `sim3d.World` bernama `Gizmo Assembly Line`. Callback `Output` membaca jam dinding dan memperbarui snapshot, panel, dan grafik. Dunia memakai interval frame 0,05 detik dan pacing 1. Pengali `Speed` menentukan detik model per detik nyata.
- `AssemblyPlayback` live melangkahkan simulasi SimEvents melalui `Simulink.Simulation`. Chart menerbitkan snapshot untuk viewer yang terhubung. Replay membaca keadaan pada atau sebelum waktu yang dipilih dan keadaan berikutnya untuk interpolasi. Sumber replay dapat berupa struct, `Simulink.SimulationOutput`, atau MAT yang memuat `trace`. **Restart** mengulang live dan replay mendukung pencarian maju dan mundur.
- `createAssemblyScene` membuat mesh prosedural untuk lantai, jalur pemindahan, meja, mesin, rak, operator, lampu, perkakas, produk, dan pengiriman. Aktor mencakup `Station1`–`Station6`, `Status1`–`Status6`, `Tool1`–`Tool6`, `Rack1`–`Rack6`, `Gizmo1` dan seterusnya, serta `SharedOperator` pada baseline. Viewpoint `AssemblyOverview` dan `AssemblyClose` menampilkan seluruh lini atau S4/S5. Geometri dibuat saat runtime dari kapasitas dan jumlah operator.
- `updateAssemblyScene` menetapkan warna status dan posisi aktor dari snapshot. Gerakan antarsnapshot menggambarkan perpindahan. Waktu kejadian, identitas produk, dan kapasitas tetap berasal dari mesin.
- [Demo interaktif](live_demo_guide.md) memisahkan slot presentasi di `assemblyScenario` dari nomor kebijakan. `AssemblyExperiment` mengelola satu `AssemblyPlayback` dan mengganti substream setelah replikasi tuntas. Perubahan di editor berlaku pada peluncuran berikutnya.
- `AssemblyLivePlots` membaca riwayat kejadian sampai jam playback. `assemblyMetrics` menghitung WIP dari durasi keadaan sebelumnya dan membaca akumulator status. Pengurangan titik untuk tampilan tidak mengubah hasil. Rekaman angka acak hanya menyalin nilai yang sudah diambil pada sesi live.
- Ekspor demo masuk ke `outputs/live_demo/`. Gunakan `scripts/testAssemblyDemo.m` dahulu, kemudian `scripts/verifyDemoDesktop.m` untuk menguji pembanding hasil replikasi.

## Parameter dan konvensi waktu

| Parameter baseline di `assemblyConfig.m` | Nilai |
| --- | --- |
| `capacity` S1–S6 | `[4 2 2 2 1 2]`, dalam unit Gizmo. Pada awal run, rak S2–S6 kosong. |
| `processMean` dan `processSpread` | Rata-rata `[40 38 38 35 35 40]` detik. Sebaran uniform ±2 detik di S1, S2, S3, S6. S4/S5 tetap 35 detik. |
| `loadTime`, `unloadTime` | 10 dan 5 detik per stasiun. |
| Part A–F | `partStation = [1 1 2 2 3 6]`, `batchSize = [15 10 8 14 25 32]`, `resupplyTime = [10 15 20 15 30 30]` detik per batch. Stok awal satu batch penuh per part. |
| TTF eksponensial S1–S6 | MTTF `[36 4.5 27 9 18 Inf]` menit. `Inf` menonaktifkan kegagalan S6. |
| TTR uniform S1–S6 | Rata-rata `[4 0.5 3 1 2 0]` menit dengan setengah rentang `[1 0.1 1 0.5 1 0]` menit. |
| Kalender | Shift 8 jam dan istirahat serentak 30 menit yang mulai pada jam keempat. Satuan internal seluruh waktu adalah detik. TTF dan TTR dikonversi dari menit. |
| Eksperimen utama | Warm-up 7.200 detik, observasi 432.000 detik (5 hari, 15 shift), total 439.200 detik (122 jam), 10 replikasi untuk masing-masing dari 64 konfigurasi. |
| ID konfigurasi dan acak | Bit 1–5 pada `policy-1` menambah satu slot rak S2–S6. Bit 6 menambah operator otomatis kedua. `RandStream` bertipe `mrg32k3a`, 18 stream proses/TTF/TTR, seed 13519, dan substream menurut `replication` untuk *common random numbers*. |

Aturan implementasi yang perlu dicatat saat mereplikasi Banks mencakup waktu mulai istirahat dalam shift, kondisi awal, dan urutan permintaan operator. Permintaan bagi operator otomatis diurutkan menurut waktu tiba, dengan S4 lebih dahulu saat seri. Tugas operator berhenti selama istirahat dan melanjutkan sisa waktu sesudahnya. Mesin otomatis yang sedang memproses terus bekerja selama istirahat. Jam kegagalan manual baseline bertambah saat pemuatan, proses, pembongkaran, dan pengisian part. Jam kegagalan otomatis bertambah saat proses mesin. Setelah perbaikan, Gizmo dan sisa fase yang sama dilanjutkan. Periksa definisi *down* dan *waiting for operator* ketika membandingkan status dengan Tabel 6.

## Kontrak jejak

`trace.time` berisi waktu kejadian dalam detik. Baris yang sejajar di `trace.signals.values` mewakili keadaan setelah penyelesaian kejadian pada waktu itu. `outputInterval = 0` menghasilkan hit per kejadian. `runAssemblyModel(cfg,false)` menyimpan satu snapshot akhir untuk eksperimen ringkas. Pengukuran jumlah selesai memakai kejadian dengan waktu `> cfg.warmup`.

| Kolom | Isi |
| --- | --- |
| 1, 21, 28 | Jumlah selesai total, jumlah selesai sesudah warm-up, dan jumlah masuk (termasuk isi awal rak hilir). |
| 2–7 | Isi rak sebelum S1–S6. |
| 8–13 | Status S1–S6. |
| 14–20 | Kapasitas rak S1–S6 dan jumlah operator otomatis. |
| 22–27 | ID Gizmo pada stasiun. Nol berarti kosong. |
| 29–64 | Detik sesudah warm-up untuk enam kelompok status. `reshape(v(29:64),6,6)` menghasilkan baris stasiun dan kolom kelompok. |
| 65–70, 71–76 | Jumlah kegagalan S1–S6 dan pengisian ulang A–F. |
| 77 ke akhir | `max([4 cfg.capacity])` slot ID per rak secara berurutan. Slot FIFO terpakai mendahului slot nol. Rak sumber S1 direpresentasikan oleh hitungannya. |

Kode status `1:9` adalah proses, terhalang, menunggu Gizmo, perbaikan, menunggu operator, istirahat, pemuatan, pembongkaran, dan pengisian ulang. Untuk statistik durasi, pemuatan, pembongkaran, dan pengisian ulang termasuk **Busy**. Lima kategori lainnya ialah **Blocked**, **Starved**, **Repair**, **WaitingForOperator**, dan **Break**. WIP adalah isi rak S2–S6 ditambah produk pada stasiun. Konservasi diperiksa sebagai jumlah masuk = jumlah selesai + WIP. Jejak baseline mempunyai 100 kolom. Rak yang melebihi empat slot meningkatkan lebar dengan rumus `76 + 6*max([4 cfg.capacity])`. Playback juga menerima jejak lama 76 kolom dan menyusun posisi rak untuk kebutuhan visual.

## Dependensi dan batas verifikasi

| Keperluan | Dependensi |
| --- | --- |
| Versi yang diuji | MATLAB R2026a Update 5 di Windows. `winopen` pada launcher adalah jalur Windows untuk membuka folder dokumentasi. |
| Simulasi dan analisis | MATLAB, Simulink, SimEvents, dan Stateflow. MATLAB menyediakan `RandStream`, tabel dan grafik untuk analisis. |
| Viewer 3D | Simulink 3D Animation, lisensi fitur `Virtual_Reality_Toolbox`, serta sesi desktop dan grafis yang dapat menjalankan Simulation 3D Viewer. Aset dibentuk oleh `sim3d.Actor`, `sim3d.World`, dan geometri MATLAB saat run. |
| Verifikasi agen | MATLAB MCP untuk menjalankan perintah dan Simulink Agentic Toolkit untuk `satk_doctor` serta pemeriksaan struktur. Simulink Test adalah tambahan bila mengerjakan suite dengan skill pengujian tersebut. |

- Model Workspace dapat memuat konfigurasi sementara dari launcher. Periksa model terbuka serta `cfg` sebelum memakai tombol **Run**. Pilih `runAssemblyModel(cfg)` untuk run dengan konfigurasi eksplisit. Pertahankan relasi `stopTime = warmup + measurement` saat menyiapkan demo dengan `validateAssemblyConfig`.
- `verifyAssemblyModel.m` mencakup produk pertama 316 detik, kelanjutan mesin otomatis saat jeda dengan produk pertama 2.090 detik, konservasi, operator bersama, perbaikan, dan kesetaraan replay. Asersi lebar 100 kolom pada fungsi itu khusus fixture bawaannya. Untuk rak yang lebih besar, gunakan rumus lebar dan batas kapasitas aktual.
- `verifyAssemblyViewer` memakai tag, `ButtonPushedFcn`, dan `ValueChangedFcn` untuk memeriksa jeda, kecepatan, sudut pandang, restart, dan pencarian waktu. Renderer memerlukan sesi desktop. [Panduan agen](../AGENTS.md).
- Input distribusi berasal dari parameter yang ditentukan buku. Histogram `runInputAnalysis` berisi sampel sintetis (seed 13520 dan 1.000 draw per kombinasi input stokastik secara default). Validasi distribusi terhadap lini riil memerlukan observasi lapangan.
- `runOutputAnalysis` mengharapkan kesepuluh ID replikasi untuk tiap konfigurasi 1–64 dan diagnostik Welch. Pemetaan faktor konfigurasi juga dipakai saat merangkum Tabel 7. Jika meneliti kapasitas di luar preset atau memodifikasi aturan, catat konfigurasi dan perubahan faktor yang sebenarnya. Statistik baru memerlukan run ulang yang cocok dengan rancangan tersebut.

## Artefak dan keluaran pembanding

| Lokasi | Isi dan penghasil |
| --- | --- |
| `results/experiments/` | Arsip pembanding 640 replikasi serta jejak preset 1, seed 13519, substream 1. Launcher dapat memakai jejak ini untuk putar ulang. |
| `results/diagnostics/warmup_diagnostics.mat` | `runWarmupDiagnostics` menyimpan hitungan selesai dan rata-rata WIP berbobot waktu per menit selama satu shift. Default 20 replikasi dan seed terpisah 470019. |
| `results/analysis/input/` dan `img/input/` | `runInputAnalysis` menyimpan parameter, part, sampel sintetis, ringkasan diagnostik, catatan sumber, serta histogram proses, TTF, dan TTR. |
| `results/analysis/output/` dan `img/output/` | `runOutputAnalysis` menyimpan baseline, status stasiun, selisih berpasangan, dan keluaran Welch. Plot mencakup baseline, status stasiun, pasangan konfigurasi, dan warm-up. |
| `img/assembly_3d_preview.png` | Pratinjau lini 3D yang tersimpan. |
| `results/verification/` dan `results/archive/` | Log verifikasi lama dan ZIP generasi sebelumnya. Perintah aktif memakai berkas root, `src/`, dan data saat ini. |
| `outputs/simevents_migration/` | Bukti migrasi, replikasi baru, diagnostik, PNG asli, dan artefak laporan. Verifikasi historis menulis ke `historical/`. Perintah normal `runExperiments` menulis ke `experiments/`. |

Throughput eksperimen adalah jumlah selesai sesudah warm-up dibagi 15 shift. Persentase status memakai 120 jam waktu observasi per stasiun. Interval t 95% dihitung dari 10 ringkasan replikasi. Untuk alternatif, interval 95% dihitung dari 10 selisih pada nomor replikasi yang sama. Analisis Welch menggunakan jendela 11, 31, dan 61 menit untuk throughput dan WIP. Ketiga jendela pada data tersimpan berada dalam toleransi diagnostik 5% pada menit 120 terhadap referensi praistirahat. [Analisis proyek](analysis.md).

| Pembanding | Hasil |
| --- | --- |
| Banks untuk baseline | 365,7 Gizmo per shift, interval 95% 364,5–366,8. |
| Baseline Simulink tersimpan | 387,03 Gizmo per shift, interval 95% 385,33–388,72. Selisih dari buku +21,33 Gizmo per shift. [Ringkasan baseline](../results/analysis/output/baseline_throughput.csv). |
| Kandidat Banks, Tabel 7 baris 5 | Dua operator otomatis, rak S2–S6 `[3 3 2 2 2]`. Rata-rata kenaikan 29,7 Gizmo per shift, interval berpasangan 28,1–31,3. |
| Kandidat yang sama di Simulink (konfigurasi 44) | 398,36 Gizmo per shift. Rata-rata kenaikan +11,33 dari baseline Simulink, interval berpasangan 11,00–11,66. [Ringkasan konfigurasi](../results/analysis/output/paired_configurations.csv). |

Penyetaraan hasil dengan buku masih terbuka. Pada data baseline tersimpan, S4 menunggu operator 5,66% (buku 13,1–14,4%) dan S3 terhalang 2,00% (buku 9,9–10,4%). Disiplin operator, fase jam kegagalan, dan aturan setelah perbaikan perlu diuji sebelum mengatribusikan penyebab selisih. Gunakan versi model, konfigurasi, seed, horizon, dan hasil verifikasi yang dapat ditelusuri saat melaporkan usaha replikasi persis. [Ringkasan status baseline](../results/analysis/output/baseline_station_status.csv).

## Bahan laporan dan PowerPoint

Laporan analisis berbahasa Indonesia mengikuti BAB utama di gambar referensi. Subbab dapat disesuaikan. Gunakan nama aplikasi dan jumlah eksperimen yang didukung berkas serta run proyek.

| BAB | Isi untuk studi Gizmo |
| --- | --- |
| I. Pendahuluan | Latar belakang, sasaran 390 Gizmo per shift, pertanyaan studi, dan ruang lingkup replikasi serta perbaikan. |
| II. Proses Bisnis | Diagram S1–S6, aliran WIP dan part, operator, serta metrik kinerja. |
| III. Analisis Input | Tabel parameter buku, distribusi, stok dan kalender, sampel ilustratif, serta pemeriksaan siklus dan kapasitas awal. |
| IV. Model Simulasi | Model kejadian, aturan stasiun, desain replikasi, warm-up, verifikasi, dan status validasi terhadap Banks. |
| V. Aplikasi yang Digunakan | MATLAB, SimEvents, Stateflow, Simulation 3D Viewer, dan langkah menjalankan model. |
| VI. Analisis Output | Hasil Banks, hasil upaya replikasi baseline Simulink dan selisihnya, serta hasil skenario perbaikan proyek. Tampilkan estimasi, interval, WIP, dan status stasiun yang relevan. Kaitkan setiap skenario dengan konfigurasi dan run. |
| VII. Rekomendasi Kebijakan | Pilihan kebijakan berdasarkan bukti simulasi, kebutuhan kapasitas atau operator, dan usulan yang masih memerlukan uji. |
| VIII. Kesimpulan dan Saran | Ringkasan target, validasi, hasil perbaikan, keterbatasan, dan tindak lanjut. Akhiri dengan daftar pustaka dan lampiran data replikasi serta verifikasi. |

PowerPoint mengikuti alur kasus dan target → diagram proses → implementasi MATLAB/Simulink dan visual 3D → rancangan eksperimen dan warm-up → temuan buku, hasil replikasi, dan perbaikan proyek → rekomendasi dan kesimpulan. Ambil angka dari CSV atau run terverifikasi dan tampilkan satuan, interval, serta sumber pada slide hasil. Kandidat Banks dan konfigurasi 44 adalah pembanding yang sudah tersedia. Mintakan keputusan pengguna bila skenario perbaikan tambahan belum ditentukan.

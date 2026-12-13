# Model kejadian diskret dan struktur kode

## Sumber dan cakupan

Sumber parameter adalah *Discrete-Event System Simulation* edisi kelima karya Banks, Carson, Nelson, dan Nicol. Bagian *An Assembly-line Simulation* berada di halaman cetak 519 sampai 526, atau halaman 524 sampai 531 pada pembaca PDF. Tabel 2 memberi kapasitas rak. Tabel 3 memberi waktu dan jumlah part per batch. Tabel 4 memberi distribusi dan parameter kerusakan. Tabel 5 memberi estimasi waktu siklus. Tabel 6 dan 7 memberi hasil pembanding.

`FP PEMSIM_KELOMPOK 3.pdf` adalah contoh penyajian proyek kelompok untuk antrean satu mesin dengan *Case A Ignore the Breakdowns*. Histogram, grafik warmup dan interval kepercayaan dari presentasi membantu menentukan penyajian. Parameter kedatangan, durasi servis, dan warmup dari kasus antrean tersebut tidak digunakan sebagai input Gizmo.

## Aliran dan aturan

1. S1 memulai perakitan manual dan selalu memiliki persediaan Gizmo pada rak masuk. S2 dan S3 meneruskan perakitan manual.
2. S4 merakit otomatis, S5 menguji otomatis, dan S6 mengemas produk. Pemuatan memakan 10 detik dan pembongkaran 5 detik di semua stasiun. Buku menentukan durasi proses utama per stasiun.
3. Rak FIFO sebelum S1 sampai S6 berkapasitas 4, 2, 2, 2, 1, dan 2 pada baseline. Setelah pembongkaran, produk tertahan di stasiun jika rak tujuan penuh. Stasiun menunggu Gizmo jika rak masuk kosong.
4. Stasiun manual memiliki operator masing-masing. S4 dan S5 berbagi satu operator pada baseline untuk pemuatan, pembongkaran, dan perbaikan. Konfigurasi dua operator memberi masing-masing stasiun otomatis operator sendiri.
5. Operator mengisi ulang part A sampai F setelah batch habis. Semua operator beristirahat serentak selama 30 menit. Aktivitas operator berlanjut dari sisa waktunya setelah istirahat. Mesin otomatis yang masih bisa memproses tetap berjalan.
6. Kerusakan memakai waktu aktif eksponensial. Perbaikan memakai durasi uniform. S6 bebas kerusakan. Waktu menunggu operator untuk memulai perbaikan dicatat sebagai waktu menunggu operator.

Model dimulai pada awal shift. Rak S2 sampai S6 kosong dan stok part penuh. Istirahat dimulai empat jam setelah awal shift. Permintaan operator bersama dilayani sesuai waktu tiba. Jika waktunya sama, S4 didahulukan. Tugas operator aktif dituntaskan sebelum tugas berikutnya. Penghitung kerusakan manual berjalan saat pemuatan, proses, pembongkaran, dan pengisian ulang. Penghitung kerusakan otomatis berjalan saat proses mesin. Setelah perbaikan, sisa tugas dilanjutkan pada Gizmo yang sama. Rincian terakhir ini merupakan asumsi implementasi.

## Tanggung jawab modul

| Modul | Tanggung jawab |
| --- | --- |
| `src/assemblyConfig.m` | Satu sumber nilai parameter, kalender, seed dan konfigurasi. Bit 1 sampai 5 menambah kapasitas masing-masing rak S2 sampai S6. Bit 6 menambah operator. |
| `assembly_line.slx` | Menjalankan Entity Server S1–S6, Entity Queue FIFO S2–S6 dan Entity Gate. Chart Stateflow memberi izin produksi dan mengelola operator bersama. |
| `src/assemblyNativeEpoch.m` | Aksi chart yang menginisialisasi fase dan stok, memproses tenggat, mempertahankan sisa kerja atau perbaikan, dan menghitung snapshot setelah perpindahan serentak selesai. |
| `src/buildAssemblyModel.m` dan `src/runAssemblyModel.m` | Membangun `.slx` serta menjalankan Simulink dengan konfigurasi per run tanpa menyimpan konfigurasi sementara ke model. |
| `src/runExperiments.m` | Menjalankan 10 replikasi per konfigurasi, memeriksa konservasi entitas dan menyimpan data. |
| `src/AssemblyPlayback.m` | Mode live melangkahkan model SimEvents melalui `Simulink.Simulation`. Mode replay membaca jejak tersimpan. Keduanya menyediakan keadaan terakhir dan berikutnya untuk gambar 3D. |
| `src/createAssemblyScene.m` dan `src/updateAssemblyScene.m` | Membuat dan memperbarui aset 3D, termasuk rak, operator, bangku, mesin, dan produk. |
| `src/showAssembly3D.m` | Menghubungkan jam dan kontrol pengguna ke callback `Output` pada `sim3d.World`. |
| `src/runInputAnalysis.m`, `src/runWarmupDiagnostics.m` dan `src/runOutputAnalysis.m` | Menghasilkan data serta grafik analisis dari parameter atau hasil run. |
| `src/verifyAssemblyModel.m` | Memeriksa urutan proses, kapasitas, konservasi, penanganan operator dan istirahat, serta kesetaraan live dan replay. |

## Penjadwalan dan perpindahan produk

SimEvents mengelola kalender kejadian, entitas, dan antrean. Pada model ini, waktu layanan internal setiap Entity Server adalah nol. Waktu tinggal Gizmo di stasiun ditentukan oleh izin keluar dari Stateflow dan ketersediaan tempat di rak berikutnya. Dengan demikian, kerusakan atau istirahat dapat menyela satu fase tanpa melepas produk dari stasiun.

| Tindakan | Pelaksana di model |
| --- | --- |
| Inisialisasi | Satu pesan awal mengaktifkan `Line_Control`. Bagan mengisi rak awal dari hilir, lalu menyiapkan stok komponen dan 18 aliran acak. Pesan awal ini tidak membangkitkan kedatangan produk secara periodik. |
| Kemajuan waktu | Aksi `updateStatus` menghitung tenggat terdekat dari sisa kerja, kerusakan, perbaikan, jeda, dan batas akhir. Transisi `after(Delay,sec)` pada Discrete-Event Chart meminta SimEvents mengaktifkan bagan pada tenggat atau waktu pencatatan berikutnya. |
| Penyelesaian fase | `applyElapsed` dan `finishPhase` memperbarui waktu aktif, akhir perbaikan, pekerjaan, kerusakan, serta jadwal jeda. Pekerjaan yang tersela mempertahankan sisa durasi. |
| Izin operator dan pemuatan | `settle` dan `chooseOperatorRequest` memeriksa permintaan S4 dan S5. `startLoad` menghitung kebutuhan produk. Bagan mengirim ID baru ke S1 atau izin untuk mengambil produk terdepan dari rak FIFO. |
| Pemindahan | Bagan mengirim izin pelepasan dari S6 menuju S1. Setiap gerbang hanya menerima satu izin per pembongkaran. Jika rak penuh, permintaan tetap tertahan sampai SimEvents dapat memindahkan entitas. |
| Pemeriksaan | Bagan menyimpan hitungan reservasi untuk keputusan serentak. Urutan rute tetap dan FIFO memungkinkan perhitungan ID pada rekaman dari jumlah produk keluar dan urutan posisi yang terisi. Bagan `Completed` memeriksa ID entitas yang benar-benar tiba dari S6. `runAssemblySimEvents` membandingkan hunian asli tiap stasiun dan rak serta jumlah keluar dengan rekaman pada setiap waktu yang dicatat. |

Perintah `exportAssemblyFlowchart()` mengekspor diagram alir pemindahan setelah pembongkaran. `exportAssemblyMigrationCharts()` memakai data konfirmasi dan diagnostik Welch dalam folder bukti migrasi. Untuk mengulang pembandingan per kejadian, gunakan `run(fullfile('scripts','verifyAssemblySimEventsControls.m'))` dengan berkas kontrol 900 detik dari folder bukti.

## Kontrak jejak

Satu baris `out.assemblyLog.signals.values` mewakili keadaan setelah semua kejadian pada waktu yang tercatat pada `out.assemblyLog.time`. Keadaan produk tetap berlaku sampai waktu berikutnya.

| Kolom | Isi |
| --- | --- |
| 1, 21 dan 28 | Jumlah jadi total, jumlah jadi setelah warmup, dan jumlah masuk |
| 2 sampai 7 | Isi enam rak sebelum masing-masing stasiun |
| 8 sampai 13 | Status tiap stasiun, dari S1 sampai S6 |
| 14 sampai 20 | Enam kapasitas rak dan jumlah operator stasiun otomatis |
| 22 sampai 27 | ID Gizmo pada tiap stasiun atau 0 bila kosong |
| 29 sampai 64 | Akumulasi detik setelah warmup pada enam kelas status, masing-masing berurutan S1 sampai S6 |
| 65 sampai 76 | Jumlah kerusakan per stasiun dan pengisian ulang per part |
| 77 sampai akhir | `max([4 cfg.capacity])` slot ID FIFO per rak. Rak sumber S1 memakai hitungan persediaan dan slot ID-nya nol. |

Kode status 1 sampai 9 berturut-turut adalah proses utama, terhalang, menunggu Gizmo, perbaikan, menunggu operator, istirahat, pemuatan, pembongkaran, dan pengisian ulang. Untuk utilisasi, pemuatan, proses utama, pembongkaran, dan pengisian ulang digabung sebagai waktu sibuk. Jumlah seluruh kategori setiap stasiun sama dengan lama pengamatan.

Model menggunakan 18 aliran acak untuk proses, kegagalan dan perbaikan di enam stasiun. Pada eksperimen inti, seed 13519 dan substream per replikasi dipakai ulang antara konfigurasi pada nomor replikasi yang sama. Renderer membaca keadaan mesin secara satu arah, sehingga kecepatan 3D tidak mengubah urutan kejadian dan aliran acak. Pergantian *viewpoint*, gerak aktor, dan geometri rak tetap terpisah dari model produksi. Ukuran dan wujud aset fisik bersifat skematis karena buku menentukan proses dan kapasitas, tanpa gambar teknik lini.

## Verifikasi

`verifyAssemblyModel()` menjalankan contoh deterministik dengan produk pertama pada detik 316. Contoh istirahat memeriksa S4 tetap memproses dan produk pertama selesai pada detik 2090. Uji lain memeriksa ID unik, kekekalan jumlah produk, batas kapasitas, satu operator bersama, pengisian ulang A sampai F, dan kelanjutan setelah perbaikan. Mode live dan replay mengembalikan keadaan yang sama pada waktu uji. [Log pengujian model](../results/verification/reproducibility.txt).

`verifyAssemblyViewer()` membuka Simulation 3D Viewer untuk memeriksa jeda, kecepatan 1×, dua sudut pandang, restart, serta pencarian waktu pada replay. [Bukti pemeriksaan model dan viewer](../outputs/simevents_migration/README.md).

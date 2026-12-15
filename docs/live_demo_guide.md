# Demo Gizmo Assembly Line

## A. Sebelum kelas

Buka MATLAB Desktop dari menu Start. Pastikan Simulink, SimEvents, Stateflow dan Simulink 3D Animation tersedia. Uji ini memakai R2026a Update 5. Ketik di Command Window.

```matlab
cd('C:\Users\Sandy\Documents\MATLAB\FP-PEMSIM')
addpath(genpath(pwd))
run(fullfile('scripts','agent_verify_env.m'))
startAssemblyProject
```

Tunggu hasil **PASS** dan 7 Gizmo pada 900 detik. Helper juga memeriksa SATK. Saat presentasi, cukup jalankan `startAssemblyProject` dari folder proyek. Buka viewer sebelum mulai menghitung waktu presentasi karena pemuatan pertama dapat memakan waktu. Pastikan lantai pabrik, keenam stasiun, dan panel **Assembly playback controls** muncul. Jam model harus bergerak. Tekan **Pause**.

Tempatkan viewer di kanan dan panel di kiri. Buka **Live dashboard** di depan saat menjelaskan grafik. Di layar kecil gunakan Alt+Tab. Siapkan [grafik konfirmasi](../outputs/live_demo/verification/index.md) bila proyektor atau renderer lambat.

## B. Baseline Jerry Banks

1. Klik **Restore all defaults**. Periksa **01 Baseline SimEvents**, **Quick Demo**, seed 13519, **Starting ID** 1, **Replications** 1, dan **Speed (×)** 15.
2. Klik **Parameters**. Di **Run settings** tunjukkan satu operator bersama dan FIFO. Pada **Stations** tunjukkan kapasitas [4 2 2 2 1 2], sebaran waktu proses, serta jam kegagalan otomatis yang menghitung fase proses saja. Di **Components**, tunjukkan ukuran batch dan waktu isi ulang. Klik **Cancel** untuk kembali.
3. Untuk mengubah parameter, klik **Apply parameters**. Label **Customized** menandai perubahan parameter model. **Load preset** memuat ulang rancangan pilihan sambil mempertahankan seed, ID, horizon, jumlah replikasi dan kecepatan. **Load book defaults** di editor selalu memuat kebijakan buku sesuai **Book preset**. Jangan gunakan itu untuk memulihkan slot 2. **Restore all defaults** mengembalikan seluruh pengaturan ke demo awal.
4. Klik **Start live 3D**. Jelaskan bahwa Gizmo melewati S1–S6. S1, S2, S3 dan S6 manual. Di S4 dan S5, pemrosesan otomatis dapat berlangsung saat operator melayani stasiun lain. Pilih **S4 and S5 detail** lalu **Line overview**.
5. Klik **Pause**, isi kecepatan 1 dan tekan Enter. Klik **Play**, perhatikan gerak alat dan kembalikan ke 15 atau 30. Angka itu adalah permintaan detik model per detik nyata. Komputer yang sibuk dapat berjalan lebih lambat.

> “Dalam 900 detik contoh ini, 7 Gizmo selesai dan 6 masih berada di lini. Periode pendek ini memperlihatkan aliran barang. Kesimpulan produksi per shift memakai eksperimen panjang.”

## C. Grafik langsung

Klik **Live dashboard**. Gunakan menu di bagian atas.

| Menu | Narasi saat menunjuk grafik |
| --- | --- |
| **Live / Production & WIP** | “Tangga naik saat S6 menyelesaikan Gizmo. Garis total dan sesudah warm-up berhimpit bila warm-up nol. Laju dihitung dari jumlah terukur dibagi lama observasi yang telah berlalu, lalu dikonversi ke shift.” |
| **Live / Production & WIP**, bagian WIP | “Gizmo aktif ditambah yang mengantre merupakan WIP. Rak sumber S1 selalu penuh sehingga dikeluarkan. Nilai rata-rata memperhitungkan berapa lama tiap kondisi berlangsung.” |
| **Live / Racks** | “Garis putus-putus menunjukkan kapasitas masing-masing rak. Angka max adalah puncak sejak awal run. FULL berarti rak sedang penuh. Perhatikan S2 yang berwarna hijau.” |
| **Live / Stations** | “Blocked berarti hasil belum dapat diteruskan. Starved berarti stasiun kekurangan masukan. Operator wait menunjukkan persaingan untuk operator. Stasiun dengan porsi sibuk tertinggi perlu dicek bersama antrean dan blocking.” |

Tabel menampilkan sembilan keadaan sesaat. Grafik durasi menggabungkan loading, processing, unloading, dan resupply sebagai **Busy**. Lima kelompok lain adalah **Blocked**, **Starved**, **Repair**, **Operator wait**, dan **Break**. Waktu observasi baru dihitung sesudah warm-up. Jumlah kegagalan per stasiun dan pengisian A–F terakumulasi sejak awal. Arahkan penunjuk ke axes untuk zoom, pan, dan data tip.

## D. Analisis input

Klik **Input analysis** lalu ganti menu. Batang biru memakai 1.000 sampel sintetis per input acak dengan stream lokal seed 13520. Garis menunjukkan densitas teoretis. Tanda merah berasal dari angka acak yang benar-benar dipakai SimEvents pada replikasi live, termasuk umur awal peralatan. Ini bukan data lapangan. Nilai tetap tidak memerlukan angka acak. Replay tanpa data pengambilan sampel tidak menampilkan observasi live.

- **Input / Processing** — “S1 misalnya mempunyai rentang uniform 38–42 detik. S4 dan S5 memerlukan 35 detik secara tetap.”
- **Input / Failures** — “Umur kerja sampai gagal bersifat eksponensial dalam menit. S6 tidak mengalami kegagalan acak pada preset ini.”
- **Input / Repairs** — “Lama perbaikan memakai uniform dalam menit. Bandingkan rentang parameter dengan rata-rata dan simpangan baku sampel.”
- **Input / Components** — “Stok awal dan ukuran batch menentukan kapan stasiun perlu mengisi ulang. Waktu pasok di atas tiap panel dalam detik.”

## E. Replikasi dan kontrol

1. Tutup **Assembly playback controls** untuk melepas model. Pilih **Quick Demo**, lalu ubah **Replications** menjadi 3 dan **Speed (×)** menjadi 60. **Starting ID** 1 berarti substream 1, 2, 3 pada seed sama di 18 stream. **Start live 3D** menjalankan setiap ID secara berurutan dalam satu dunia.
2. Klik **Replications**. “Setiap batang mewakili satu run selesai. Garis memperbarui rata-rata, dan interval t 95% mulai tersedia setelah dua run. Interval awal bisa sangat lebar.” NaN di kolom statistik pertama berarti nilai belum dapat ditaksir. Gulir tabel ke kanan untuk rentang dan pencapaian target.
3. **Restart run** mengulang ID aktif. **Restart all** memulai seri baru dari ID pertama. Jika dijeda, tekan **Play** untuk melanjutkan. **Stop** membuang run yang belum selesai. Hanya replikasi yang tuntas masuk ke interval. **Complete** menahan hasil akhir sampai pengguna memulai ulang atau menutup panel.
4. **Parameters · next run** menyiapkan konfigurasi berikutnya di launcher. Tutup panel lama dan klik **Start live 3D** lagi untuk menerapkannya. Mengganti kapasitas atau operator membuat geometri baru.
5. Pilih **Full Experiment** untuk 10 replikasi dengan warm-up 7.200 detik dan pengamatan 432.000 detik, setara 15 shift delapan jam. Total tiap run 439.200 detik. Pilih **Custom** untuk mengisi durasi lain di editor dalam jam. Atur jumlah, seed, ID dan kecepatan di launcher. Jangan menunggu seri penuh di depan kelas.

## F. Rak S2, S3 dan S4

Pilih **02 Improvement S2, S3, S4**. Periksa kapasitas [4 3 3 3 1 2] dan satu operator bersama. Slot 01 adalah baseline. Slot 03–08 memuat konfigurasi 2–7, sisanya sesuai nomor konfigurasi. Klik **Replay improvement** untuk melihat ketiga rak terisi penuh pada detik 24.933,055 di replikasi 101.

## G. Hasil eksperimen tersimpan

Tampilkan grafik 64 konfigurasi untuk penyaringan ID 1–10. Garis 390 menandai target produksi setiap delapan jam. Beralih ke konfirmasi ID 101–110 untuk menjelaskan kenaikan dari 382,78 menjadi 394,39 Gizmo per shift. Tunjukkan penurunan blocking S1 dan starvation S4 serta kenaikan WIP dari 8,57 ke 10,01. Lihat [analisis](analysis.md) untuk interval dan alternatif.


## H. Ekspor dan penutupan

- **Export current** menulis grafik terpilih. **Export all** menelusuri grafik yang memiliki data, termasuk menu tersembunyi. Jeda dulu agar waktu dan ID tetap selama ekspor. Tunggu hingga proses selesai. Ekspor berulang pada ID yang sama memperbarui PNG sesi tersebut.
- **Export results** menulis data konfigurasi MAT, CSV replikasi, durasi status dalam detik, dan perbandingan bila ada. Setiap run yang selesai otomatis menyimpan replay MAT. Folder berada di `outputs/live_demo/<waktu>_slot.../`. PNG dikelompokkan di `live`, `replications`, `input_analysis`, `output_analysis`, dan `comparisons`. Pada CSV observasi, Kind 1, 2, 3 berarti proses, umur sampai gagal, dan perbaikan. Nilai mentah dalam detik.
- **Save preset** membuat MAT baru di `outputs/live_demo/presets`. **Open preset** memuatnya kembali. Pengaturan **Output interval** berlaku pada model. Viewer selalu menggunakan setiap kejadian untuk integrasi.
- Tutup dashboard, lalu panel playback dan launcher. Tutup **Assembly playback controls** juga bila viewer masih berjalan di belakang launcher.

## Urutan enam menit

| Waktu | Klik dan fokus |
| --- | --- |
| 0:00–0:45 | Tunjukkan slot 01 dan parameter, jelaskan target 390 |
| 0:45–1:45 | **Start live 3D**, **Pause**, **S4 and S5 detail**, **Play** |
| 1:45–2:40 | **Live dashboard**, produksi, WIP, rak dan status |
| 2:40–3:20 | **Input analysis**, jelaskan tiga sumber data |
| 3:20–4:00 | **Replications**, jelaskan tiga run dan cara memilih sepuluh |
| 4:00–4:50 | Tutup panel, tunjukkan slot 02, buka **Replay improvement** |
| 4:50–5:45 | **Output analysis**, Welch, Banks, **Gain & WIP** dan target |
| 5:45–6:00 | **Export current**, sebutkan folder dan tutup panel |

## Bila ada kendala

- **Launcher tidak terlihat** — Gunakan MATLAB Desktop, cek `pwd`, `which startAssemblyProject -all` dan Alt+Tab. Jalankan helper sebelum membuka viewer.
- **Lisensi atau model sibuk** — Periksa `ver` dan `get_param('assembly_line','SimulationStatus')`. Tutup panel playback yang masih ada atau hentikan run Anda di Simulink. Jangan membuang model yang belum disimpan.
- **Renderer lambat** — Tutup jendela 3D sebelumnya, kurangi beban grafik, dan coba **Replay baseline** atau **Replay improvement**. Replay melewati komputasi model tetapi tetap memerlukan renderer. Bila renderer sama sekali tidak berfungsi, gunakan **Output analysis** dari launcher, cuplikan native dan grafik yang sudah diekspor.
- **Data tidak tersedia** — Periksa folder `results/audited` dan ikuti [reproduksi](analysis.md).
- **Replay dari Command Window** — Jalankan satu per satu dan tutup panel sebelum membuka yang lain.

```matlab
showAssembly3D(fullfile(pwd,'results','audited','screening','baseline_trace.mat'),Speed=15,LivePlots=false)
showAssembly3D(fullfile(pwd,'results','audited','confirmation','improvement_first_trace.mat'),Slot=2,Fixture=true,LivePlots=false)
```

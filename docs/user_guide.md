# Panduan proyek Gizmo

Gunakan MATLAB Desktop dengan Simulink, SimEvents, Stateflow, dan Simulink 3D Animation. Model dan viewer diuji pada MATLAB R2026a Update 5 di Windows. SimEvents menjalankan aliran produk, Stateflow menentukan izin proses, dan `sim3d.World` menampilkan keadaan lini.

## Buka proyek

Di MATLAB, jadikan folder yang berisi `assembly_line.slx` sebagai *Current Folder*. Ketik perintah berikut pada *Command Window*.

```matlab
startAssemblyProject
```

| Tombol | Fungsi |
| --- | --- |
| **Start live 3D** | Menjalankan satu atau beberapa replikasi SimEvents beserta viewer. Quick Demo memakai 900 detik. |
| **Replay baseline** | Memutar jejak baseline 122 jam. |
| **Replay S2 · 6/6** | Membuka rekaman audit pada saat rak S2 penuh. |
| **Open Simulink** | Menerapkan konfigurasi launcher ke Model Workspace dan membuka diagram. |
| **Input analysis** | Membuka grafik parameter dan sampel sintetis konfigurasi pilihan. |
| **Output analysis** | Membuka grafik eksperimen tersimpan dan pembanding Banks. |

Ikuti [panduan demo enam menit](live_demo_guide.md) untuk langkah presentasi dan perbandingan. Hasil demo disimpan terpisah di `outputs/live_demo/`.

Jika model versi lama masih terbuka di MATLAB, tutup model itu dan buka kembali `assembly_line.slx` dari folder proyek.

## Kendali tampilan 3D

Tampilan 3D tampil di jendela **Simulation 3D Viewer**. Jendela **Assembly playback controls** memuat jam model, jumlah Gizmo selesai, enam status stasiun, serta isi dan kapasitas setiap rak. Kotak **speed** memakai satuan detik simulasi per detik nyata. Isi `1` untuk waktu nyata, `0.5` untuk setengah kecepatan, atau `15` untuk mempercepat demo, lalu tekan Enter. **Pause** menahan waktu model, **Play** melanjutkan, dan **Restart run** mengulang urutan yang sama. Gunakan **Line overview** untuk melihat seluruh lini atau **S4 and S5 detail** untuk mendekati kedua stasiun otomatis. Mode replay juga memiliki penggeser untuk berpindah waktu.

Produk aktif, isi rak, dan indikator stasiun mengikuti keadaan model. Pergeseran produk sepanjang rak dan alat bantu serta gerak alat merupakan interpolasi tampilan. Perpindahan logis tetap dihitung pada waktu kejadian yang tersimpan. Menutup jendela pengendali menghentikan tampilan 3D.

## Perintah langsung

Pilih `Configuration=1` untuk baseline. Contoh berikut membuka demo satu jam pada 30 detik simulasi per detik nyata.

```matlab
addpath('src')
showAssembly3D("live", Configuration=1, Duration=3600, Speed=30);
```

Contoh ini menjalankan ulang konfigurasi 44 dalam Simulink, membatasi demo menjadi 900 detik, lalu memutar jejaknya. Konfigurasi 44 memiliki dua operator otomatis dan susunan rak dari baris kelima Tabel 7 pada buku.

```matlab
addpath('src')
config = assemblyConfig(44);
config.warmup = 0;
config.measurement = 900;
config = validateAssemblyConfig(config);
[trace, output] = runAssemblyModel(config);
showAssembly3D(trace, Speed=15);
```

Gunakan `open_system('assembly_line')` dan tombol **Run** untuk menjalankan satu replikasi baseline lengkap di Simulink. Setelah selesai, gunakan `showAssembly3D(out)` untuk membuka jejak dari variabel `out`. Tombol **Simulation Pacing** di menu **Run** juga dapat memperlambat perubahan indikator di diagram Simulink.

## Analisis yang dapat dijalankan ulang

Data dan PNG baru ditulis ke `outputs/simevents_migration/`. Launcher dapat membaca grafik dan jejak pembanding dari arsip proyek. Jalankan perintah berikut untuk membuat data dan analisis baru.

```matlab
addpath('src')
runInputAnalysis();
runWarmupDiagnostics();
runExperiments();
runOutputAnalysis();
```

`runWarmupDiagnostics()` menjalankan 20 replikasi satu shift. `runExperiments(1)` mengulang sepuluh replikasi baseline. `runExperiments()` mengulang 640 replikasi sebelum dirangkum oleh `runOutputAnalysis()`. Gunakan `buildAssemblyModel()` saat model tertutup untuk membangun ulang diagram serta chart dengan Simulink Agentic Toolkit.

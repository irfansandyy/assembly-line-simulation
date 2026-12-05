# Panduan proyek Gizmo

Gunakan MATLAB Desktop dengan Simulink dan Simulink 3D Animation. Proyek diuji pada MATLAB R2026a di Windows. Simulink diperlukan untuk menjalankan berkas `.slx`. Tampilan 3D menggunakan `sim3d.World` dan mesin render bawaan Simulink 3D Animation. Geometri lini dibuat di MATLAB, sehingga cukup memakai runtime yang sudah disediakan MathWorks.

## Buka proyek

Di MATLAB, jadikan folder yang berisi `assembly_line.slx` sebagai *Current Folder*. Ketik perintah berikut pada *Command Window*.

```matlab
startAssemblyProject
```

| Tombol | Fungsi |
| --- | --- |
| **Run live in 3D** | Menghitung kejadian model selama tampilan 3D berjalan. Demo awal memakai konfigurasi baseline selama 900 detik waktu model. |
| **Replay the saved baseline in 3D** | Memutar jejak satu replikasi Simulink selama 122 jam waktu model. |
| **Open the Simulink model** | Membuka diagram, penghitung keluaran, isi rak, dan status S1 sampai S6. |
| **View input analysis plots** | Membuka penampil grafik distribusi input yang sudah diekspor. |
| **View output analysis plots** | Membuka penampil grafik Welch, interval throughput, utilisasi, dan perbandingan konfigurasi. |

Jika model versi lama masih terbuka di MATLAB, tutup model itu dan buka kembali `assembly_line.slx` dari folder proyek.

## Kendali tampilan 3D

Tampilan 3D tampil di jendela **Simulation 3D Viewer**. Jendela **Assembly playback controls** memuat jam model, jumlah Gizmo selesai, enam status stasiun, serta isi dan kapasitas setiap rak. Kotak **speed** memakai satuan detik simulasi per detik nyata. Isi `1` untuk waktu nyata, `0.5` untuk setengah kecepatan, atau `15` untuk mempercepat demo, lalu tekan Enter. **Pause** menahan waktu model, **Play** melanjutkan, dan **Restart** mengulang urutan yang sama. Gunakan **Line overview** untuk melihat seluruh lini atau **S4 and S5 detail** untuk mendekati kedua stasiun otomatis. Mode replay juga memiliki penggeser untuk berpindah waktu.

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
config.stopTime = 900;
[trace, output] = runAssemblyModel(config);
showAssembly3D(trace, Speed=15);
```

Gunakan `open_system('assembly_line')` dan tombol **Run** untuk menjalankan satu replikasi baseline lengkap di Simulink. Setelah selesai, gunakan `showAssembly3D(out)` untuk membuka jejak dari variabel `out`. Tombol **Simulation Pacing** di menu **Run** juga dapat memperlambat perubahan indikator di diagram Simulink.

## Analisis yang dapat dijalankan ulang

Plot tersimpan dalam `img/input` dan `img/output`. PNG dapat dibuka langsung atau dipilih melalui launcher. Data tabel dan observasi diagnostik ada di `results`.

```matlab
addpath('src')
runInputAnalysis();
runOutputAnalysis();
```

`runWarmupDiagnostics()` menghasilkan ulang 20 replikasi satu shift untuk grafik Welch. `runExperiments(1)` mengulang sepuluh replikasi baseline. `runExperiments()` mengulang 640 run untuk semua konfigurasi. Setelah mengulang eksperimen atau diagnostik, jalankan kembali `runOutputAnalysis()` untuk menyegarkan grafik dan tabel. Berkas `.slx`, kode `src`, dan data analisis dapat digunakan dari satu salinan folder proyek.

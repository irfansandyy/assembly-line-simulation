# Analisis input dan output

Penyapuan ulang SimEvents mencocokkan 640 baris replikasi historis. Pada sepuluh pasangan konfirmasi audit, desain awal mencapai 382,78 Gizmo per shift dengan IK 95% 381,45–384,11 dan rak S2 enam slot mencapai 394,03 dengan IK 393,02–395,03. Gain berpasangan 11,25 Gizmo per shift memiliki IK 10,56–11,93. WIP berbobot waktu naik dari 8,57 ke 11,64. Selisih baseline audit terhadap Banks adalah +17,08 Gizmo per shift. [Bukti migrasi](../outputs/simevents_migration/README.md).

## Analisis input

Bab 9 Banks membedakan pemodelan dari data pengamatan dan pemilihan model ketika data mentah tidak tersedia. Kasus Gizmo sudah menetapkan distribusi. Karena kedua PDF tidak memuat sampel pengamatan lini tersebut, analisis ini menggunakan parameter yang ditetapkan di Tabel 2 sampai 4 dan menunjukkan implikasinya dengan grafik. Sampel yang dibangkitkan bersama grafik adalah data ilustratif dari distribusi yang ditentukan. Data tersebut tidak dapat dipakai untuk menguji apakah lini pabrik riil mengikuti distribusinya.

Waktu utama stasiun manual memakai distribusi uniform dengan rentang dua detik di kedua sisi nilai nominal. Pemrosesan otomatis, pemuatan, pembongkaran dan pengisian ulang batch memiliki waktu tetap. Umur aktif peralatan sampai gagal bersifat eksponensial, dan waktu perbaikan uniform. Satuan internal simulasi adalah detik. Tabel sumber menyatakan MTTF dan TTR dalam menit, sehingga data tersebut dikalikan 60 di konfigurasi.

## Diagnostik awal dengan metode Welch

Pada dua skenario audit SimEvents, deviasi WIP menit 120 untuk jendela 11 menit adalah −5,69% dan −5,97%. Jendela 31 dan 61 menit memenuhi kriteria 5%. Angka pada tabel berikut memakai diagnostik preset 1 historis dengan fase kegagalan otomatis saat proses saja.

Prinsip grafik Welch mengikuti *ensemble average* yang dijelaskan Banks pada halaman cetak 435 sampai 438, khususnya Contoh 14 dan Persamaan 21 pada halaman 436. Dua puluh replikasi diagnostik baseline dimulai dari kondisi awal yang sama dan memakai substream independen dengan seed 470019. Setiap replikasi diamati selama satu shift tanpa menghapus data awal. Observasi berukuran 60 detik mencakup jumlah selesai per interval dan WIP rata-rata berbobot waktu. WIP meliputi Gizmo yang berada di S1 sampai S6 dan rak S2 sampai S6. Stok sumber yang selalu tersedia dikeluarkan dari WIP.

Observasi pada menit yang sama dirata-ratakan lintas replikasi. Kurva diperhalus dengan jendela terpusat 11, 31, dan 61 menit. Sebagai pemeriksaan sensitivitas, kedua kurva harus berada dalam 5 persen dari nilai referensi selama 15 menit berturut-turut. Nilai referensi dihitung pada menit 181 sampai 210, yaitu 51,90 Gizmo per jam dan WIP 8,48 Gizmo. Ambang, durasi berturut-turut, dan tiga lebar jendela adalah pilihan diagnostik proyek.

| Jendela | Rentang pertama yang memenuhi tolok ukur | Deviasi throughput pada menit 120 | Deviasi WIP pada menit 120 |
| --- | --- | --- | --- |
| 11 menit | 33 sampai 47 | −1,21 persen | −4,63 persen |
| 31 menit | 82 sampai 96 | −2,48 persen | −2,85 persen |
| 61 menit | 68 sampai 82 | −1,54 persen | −2,63 persen |

Ketiga jendela berada dalam toleransi pada menit 120. Eksperimen utama menggunakan warmup dua jam sebagaimana rancangan buku. Grafik satu shift juga menandai istirahat yang dimulai empat jam setelah awal shift. Penilaian transien awal berfokus pada segmen sebelum istirahat karena kalender menyebabkan perubahan periodik. [Grafik Welch](../img/output/welch_warmup.png) dan [tabel sensitivitas](../results/analysis/output/welch_sensitivity.csv).

## Eksperimen dan interval

Eksperimen utama terdiri dari 64 konfigurasi buku, 10 replikasi untuk setiap konfigurasi, dan dua jam warmup diikuti pengamatan lima hari penuh. Throughput per shift adalah jumlah produk yang selesai selama pengamatan dibagi 15 shift. Persentase status stasiun dihitung dari total durasi status dibagi 120 jam. Kelas status mencakup sibuk, terhalang, menunggu Gizmo, perbaikan, menunggu operator, dan istirahat.

Interval kepercayaan rata-rata mengikuti metode replikasi independen Bab 11. Simpangan baku yang digunakan berasal dari 10 nilai ringkas per replikasi. Interval selisih konfigurasi terhadap baseline memakai 10 selisih berpasangan, sesuai metode *common random numbers* di Bab 12 halaman cetak 466 sampai 468 dan rancangan kasus pada halaman 524 sampai 525. Replikasi dengan nomor yang sama menggunakan substream yang sama. Interval 95 persen yang dilaporkan berlaku secara individual untuk setiap ukuran atau konfigurasi.

## Hasil yang perlu diperhatikan

Baseline pada Simulink menghasilkan 387,03 Gizmo per shift dengan interval 95 persen 385,33 sampai 388,72. Buku melaporkan rata-rata 365,7 dan interval 364,5 sampai 366,8 pada halaman cetak 523. Selisih 21,33 Gizmo per shift juga tampak pada utilisasi. Model ini mencatat S4 menunggu operator 5,66 persen dari waktu pengamatan, sedangkan interval pembanding di Tabel 6 adalah 13,1 sampai 14,4 persen. S3 terhalang 2,00 persen, dibanding interval buku 9,9 sampai 10,4 persen.

Pada konfigurasi dengan dua operator dan kapasitas rak 3, 3, 2, 2, dan 2 untuk S2 sampai S6, throughput adalah 398,36 per shift. Kenaikan berpasangan dari baseline adalah 11,33 dengan interval 11,00 sampai 11,66. Buku melaporkan kenaikan 29,7 untuk konfigurasi ini di Tabel 7. Antrean operator, fase yang menghitung TTF, serta perlakuan terhadap Gizmo saat perbaikan adalah detail yang memengaruhi perbandingan. Kontribusi masing-masing terhadap selisih belum diisolasi. Hasil menggambarkan implementasi yang didokumentasikan dalam [penjelasan model](model_and_code.md).

Ringkasan historis memakai 640 replikasi tersimpan. Pemeriksaan migrasi mencocokkan jejak baseline pertama pada seluruh 106.257 waktu dan snapshot dengan 100 kolom, termasuk posisi ID di rak.

## Berkas plot dan data

| Ukuran | Grafik | Data |
| --- | --- | --- |
| Waktu proses | [Histogram proses manual](../img/input/processingTimes.png) | [Parameter distribusi](../results/analysis/input/distributionParameters.csv) |
| Waktu aktif hingga gagal | [Histogram TTF](../img/input/failureTimes.png) | [Sampel sintetis](../results/analysis/input/syntheticInputSamples.csv) |
| Waktu perbaikan | [Histogram TTR](../img/input/repairTimes.png) | [Ringkasan diagnostik input](../results/analysis/input/inputDiagnostics.csv) |
| Warmup | [Grafik Welch](../img/output/welch_warmup.png) | [Kurva lintas replikasi](../results/analysis/output/welch_curves.csv) |
| Throughput baseline | [Replikasi dan interval](../img/output/baseline_throughput.png) | [Ringkasan baseline](../results/analysis/output/baseline_throughput.csv) |
| Status stasiun | [Utilisasi baseline](../img/output/baseline_station_status.png) | [Ringkasan status per stasiun](../results/analysis/output/baseline_station_status.csv) |
| Perubahan konfigurasi | [Selisih berpasangan](../img/output/paired_configurations.png) | [Hasil 64 konfigurasi](../results/analysis/output/paired_configurations.csv) |

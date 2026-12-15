# Analisis lini perakitan Gizmo

## Rancangan dan hasil konfirmasi

Banks dkk. (2014, hlm. 519–526) mengizinkan tambahan paling banyak satu tempat per rak S2–S6 dan satu atau dua operator bersama. Sumber S1 selalu berisi empat unit dan tidak dihitung dalam kapasitas hilir. Pada awal simulasi WIP nol. S4 dan S5 berbagi satu operator FIFO pada kedua rancangan. Jam kegagalan otomatis berjalan saat pemuatan, pemrosesan dan pembongkaran.

| Rancangan | Rak S2–S6 | Gizmo per shift (IK 95%) | WIP rata-rata (IK 95%) |
|---|---|---|---|
| Baseline Banks, hlm. 523 | 2/2/2/1/2 | 365,70 (364,50–366,80) | Tidak dilaporkan |
| Baseline SimEvents | 2/2/2/1/2 | 382,78 (381,45–384,11) | 8,57 (8,49–8,65) |
| Improvement | 3/3/3/1/2 | 394,39 (393,46–395,33) | 10,01 (9,86–10,15) |

Sepuluh pasangan independen dari penyaringan memakai seed 13519 dan substream 101–110. Tiap replikasi mencakup dua jam pemanasan dan 15 shift delapan jam pengamatan. Dari 58.348 dan 60.110 penyelesaian, masing-masing 57.417 dan 59.159 masuk pengukuran. Selisih rata-rata 1.742/150 = 11,61 Gizmo per shift (IK 95% berpasangan 10,82–12,40), atau 3,03% terhadap baseline SimEvents. Batas bawah improvement melampaui target rata-rata 390. Hasil ini tidak menjamin setiap shift mencapai target. Selisih baseline terhadap buku sebesar 17,08 belum terjelaskan. Banks melaporkan satu operator belum mencapai target dalam eksperimennya.

Blocking S1, S2, S3 turun dari 9,03%, 5,00%, 4,01% menjadi 6,39%, 3,38%, 3,01%. Rak tambahan memberi tempat bagi hasil stasiun hulu ketika stasiun berikutnya masih sibuk. Utilization S1 naik dari 75,98% ke 78,28%. Pasokan ke S4 lebih lancar, dengan starvation turun dari 12,55% ke 10,15%. Waktu menunggu operator di S4 dan S5 naik dari 7,34% dan 7,36% ke 7,48% dan 7,45%. WIP berbobot waktu naik 1,43 unit berdasarkan nilai sebelum pembulatan.

## Penyaringan dan batas interpretasi

Dalam 64 konfigurasi pada ID 1–10, baseline menghasilkan 382,01 dan improvement 393,47 Gizmo per shift. Empat dari 32 konfigurasi satu operator memiliki batas bawah IK 95% minimal 390. Tambahan satu slot di masing-masing rak S2–S4 memakai kapasitas terkecil di antara keempatnya. Dua operator dan 11 slot (tambahan di S2 serta S3) memberi 394,81 dengan WIP 9,44. Rata-rata tertinggi 397,76 memakai dua operator. Interval penyaringan berlaku per konfigurasi. Data biaya tidak tersedia untuk menentukan pilihan ekonomis.

Penyaringan memakai fungsi kejadian yang sama dengan model dan pemeriksaan ulang 640 hasil. Sebanyak 24 replikasi juga dijalankan langsung melalui SimEvents, mencakup seluruh pasangan baseline dan improvement serta ID 1 dan 10 konfigurasi 44 dan 64. Jumlah selesai dan rentang rak cocok, selisih absolut WIP di bawah 2 × 10⁻¹³. Seluruh replikasi konfirmasi berasal langsung dari SimEvents.

## Input dan Welch

Sampel distribusi input bersifat sintetis. Untuk Welch, 20 replikasi per rancangan memakai seed 470019, satu menit per sampel selama 480 menit. Tidak ada penyelesaian selama istirahat menit 240–270. Pada menit ke-120 deviasi WIP terhadap acuan adalah −4,76% dan −4,58% untuk jendela 31 menit. Jendela 61 menit juga memenuhi toleransi ±5%, sedangkan 11 menit melampauinya. Pemanasan dua jam layak untuk perbandingan, dengan hasil yang sensitif terhadap penghalusan.

## Reproduksi dari root MATLAB

```matlab
addpath(genpath(pwd))
runInputAnalysis()
runExperiments()
folder = fullfile(pwd,'results','audited');
labels = ["baseline","improvement"];
policies = [1 8];
for i = 1:2
    name = labels(i);
    runGizmoAuditCase(name,assemblyConfig(policies(i),13519),101:110, ...
        DataFolder=fullfile(folder,'confirmation'),SaveFirstTrace=true);
    file = fullfile(folder,'welch',name+".mat");
    runWarmupDiagnostics(20,assemblyConfig(policies(i),470019),file);
    [curves,sensitivity] = analyzeWelchWarmup(file,"",150,name);
    writetable(curves,fullfile(folder,'welch',name+"_curves.csv"),'Delimiter',',')
    writetable(sensitivity,fullfile(folder,'welch',name+"_sensitivity.csv"),'Delimiter',',')
end
summarizeGizmoAudit(labels,["baseline","baseline"],"confirmation", ...
    DataFolder=fullfile(folder,'confirmation'));
runOutputAnalysis()
verifyAssemblySimEventsExperiments("screeningSummary")
exportAssemblyMigrationCharts("results")
exportGizmoAuditCharts("baseline","improvement")
exportAssemblySlides()
```

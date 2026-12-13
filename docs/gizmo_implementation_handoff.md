# Serah terima implementasi lini Gizmo

Dokumen ini merekam keputusan dan perintah dari audit sebelum migrasi. Gunakan panduan proyek dan bukti migrasi untuk menjalankan analisis baru. [Panduan](user_guide.md) · [Verifikasi SimEvents](../outputs/simevents_migration/README.md).

## Putusan dan keputusan

Aliran enam stasiun dan input Tabel 2–5 Banks terverifikasi di Simulink. Baseline historis direproduksi persis pada 106.257 snapshot dengan 100 kolom. Hasil utama dalam skema historis adalah **387,03** dibanding **365,70 Gizmo per shift** dalam publikasi. Selisih **+21,33 Gizmo per shift** serta perbedaan tunggu S4 dan blokir S3 membatasi klaim replikasi Banks. [Audit aturan, status, dan hasil publikasi](gizmo_fidelity_audit.md).

Kebijakan opsional **repair → unload → load** terverifikasi. Tugas yang sudah dipegang operator selesai lebih dulu. Permintaan dalam kelas yang sama diurutkan berdasarkan waktu dan nomor stasiun. Pada 10 pasangan preset 1 dan 10 pasangan preset 4 historis, serta 10 pasangan baseline audit, perubahan throughput adalah 0,00 Gizmo per shift. Preset 44 berfungsi sebagai kontrol dua operator.

Setelah uji kepekaan dan arahan untuk memakai interpretasi yang paling mendekati Banks, baseline audit memakai jam kegagalan otomatis pada **load, proses, dan unload**. Tabel 4 memberi distribusi TTF aktif. Di antara interpretasi yang diuji, pilihan tersebut mendekatkan throughput dan pola penundaan ke publikasi. Preset historis masih menggunakan fase proses otomatis sebagai pembanding sebelum audit. [Uji kepekaan](../results/gizmo_audit/sensitivity_paired_gains.csv).

Penyaringan awal dengan TTF otomatis saat proses saja memberi batas bawah 393,54 untuk rak S2 dari dua menjadi empat slot, dan 392,66 untuk rak S3 dengan penambahan yang sama. Pada definisi TTF audit, empat slot S2 mencapai 389,46 [387,94–390,98], lima slot 391,62 [390,03–393,21], dan enam slot 393,04 [391,52–394,56]. Penambahan slot keenam memberi **+1,42 [1,21–1,63] Gizmo per shift** dibanding lima slot. Kapasitas **[6 2 2 1 2] untuk rak S2–S6** dipilih karena memberikan margin target yang lebih besar dengan perubahan pada satu rak dan satu operator bersama S4/S5. Pemilihan dilakukan dari substream 1–10. Skenario ini memakai 13 slot hilir dan lima operator total per shift. [Penyaringan awal](../results/gizmo_audit/screening_summary.csv), [penyaringan audit](../results/gizmo_audit/audited_screening_summary.csv), dan [efek slot keenam](../results/gizmo_audit/capacity_step_s2_paired_gains.csv).

## Perbandingan utama

Hasil konfirmasi memakai seed **13519**, substream **101–110**, warm-up **7.200 s**, observasi **432.000 s** atau 15 shift, dan horizon total **439.200 s**. Kelompok substream ini dipilih sebelum melihat hasil penyaringan dan terpisah dari 1–10. Half-width IK 95% dihitung sebagai t(0,975, n−1) × s/√n. Untuk IK berpasangan, s adalah simpangan baku selisih skenario pada seed dan ID yang sama. Angka Banks memakai metode dan sampel publikasinya sendiri. Kriteria bukti target adalah batas bawah IK throughput ≥390.

| Kasus | Operator S4/S5 | Rak S2–S6 | Mean Gizmo per shift | IK 95% | Half-width | Mean WIP (Gizmo) | Batas bawah ≥390 |
| --- | ---: | --- | ---: | --- | ---: | ---: | --- |
| **Banks, baseline publikasi** | 1 | [2 2 2 1 2] | **365,70** | [364,50–366,80] | 1,14 | tidak dilaporkan | Belum |
| Simulink sebelum audit, substream 1–10 | 1 | [2 2 2 1 2] | 387,03 | [385,33–388,72] | 1,70 | 8,10 | Belum |
| **Simulink, baseline audit** | 1 | [2 2 2 1 2] | **382,78** | [381,45–384,11] | 1,33 | 8,57 | Belum |
| **Simulink, perbaikan rak S2** | 1 | [6 2 2 1 2] | **394,03** | [393,02–395,03] | 1,00 | 11,64 | Ya |

Kenaikan berpasangan pada konfirmasi adalah **+11,25 Gizmo per shift** dengan IK 95% **[10,56–11,93]** dan half-width 0,69. Batas bawah throughput perbaikan memiliki selisih **+3,02** terhadap target. WIP berbobot waktu bertambah **3,06 Gizmo**, dengan IK marginal WIP [8,49–8,65] pada baseline audit dan [11,46–11,81] pada perbaikan. Baseline audit konfirmasi masih **17,08 Gizmo per shift** di atas Banks. [Tabel tiga arah](../results/gizmo_audit/three_way_comparison.csv) dan [hasil konfirmasi berpasangan](../results/gizmo_audit/confirmation_paired_gains.csv).

| Status yang berkaitan dengan keputusan | Baseline audit | Perbaikan rak S2 |
| --- | ---: | ---: |
| S1 terhalang | 9,03% | 6,47% |
| S2 kekurangan Gizmo | 5,24% | 1,92% |
| S3 terhalang | 4,01% | 4,70% |
| S3 kekurangan Gizmo | 9,57% | 6,55% |
| S4 kekurangan Gizmo | 12,55% | 10,22% |
| S4 menunggu operator | 7,34% | 7,49% |
| S6 kekurangan Gizmo | 19,41% | 17,23% |

Tambahan slot di antara S1 dan S2 mengurangi waktu tertahan di S1 dan menjaga pasokan S2 saat hulu terhambat. Blokir S3 meningkat 0,69 poin persentase dan tunggu S4 berada di sekitar 7,5%. Biaya sumber dayanya berupa empat slot tambahan di satu rak dan kenaikan WIP. Preset 44 audit memakai satu operator tambahan dan 12 slot hilir. Pada penyaringan, mean preset itu sebesar 396,63 [394,92–398,33], sedangkan enam slot di S2 dengan satu operator bersama mencapai 393,04 [391,52–394,56]. Pemilihan operasional perlu mempertimbangkan ruang, biaya WIP, dan biaya operator. [Status konfirmasi](../results/gizmo_audit/confirmation_station_durations.csv) dan [sumber daya penyaringan](../results/gizmo_audit/audited_screening_summary.csv).

Welch memakai referensi sebelum jeda pada menit 181–210. Pada menit 120, throughput kedua kasus berada dalam 5% dari referensi untuk semua jendela. WIP pada jendela 31 dan 61 menit juga berada dalam 5%. Jendela 11 menit memberi deviasi WIP −5,69% pada baseline audit dan −5,97% pada perbaikan. Warm-up 120 menit dipakai sesuai desain Banks dengan sensitivitas WIP jangka pendek tersebut. [Kurva baseline](../results/gizmo_audit/welch_baseline_curves.csv) dan [kurva perbaikan](../results/gizmo_audit/welch_perbaikan_curves.csv).

## Menjalankan ulang

Dari root checkout, jalankan perintah berikut di sesi MATLAB MCP dengan project_path menunjuk ke root proyek. Pada Desktop, perintah yang sama juga memakai entry point MATLAB/Simulink biasa. Tiap perintah replikasi dapat dijalankan dalam panggilan tersendiri.

```matlab
addpath(genpath(pwd));
run(fullfile('scripts','agent_verify_env.m'));
verifyAssemblyModel();
[fixtureTrace,fixtureCfg] = verifyAssemblyDispatch();

cfg = assemblyConfig(1,13519,1);
[trace,out] = runAssemblyModel(cfg);
saved = load(fullfile('results','experiments','baseline_trace.mat'),'trace');
assert(isequal(trace.time,saved.trace.time));
assert(isequal(trace.signals.values,saved.trace.signals.values));
```

Run historis yang dicatat sebelum edit menggunakan preset 1, 4, dan 44 pada substream 1–10. Gunakan nama recheck di bawah untuk menyimpan pemeriksaan ulang di lokasi bukti tanpa menimpa berkas sebelum edit.

```matlab
for preset = [1 4 44]
    label = string(sprintf('recheck_fifo_%02d',preset));
    runGizmoAuditCase(label,assemblyConfig(preset,13519),1:10);
end
```

Penyaringan kebijakan dan kapasitas memakai replikasi yang sama dan menyimpan snapshot akhir. Gunakan RecordEvents=true atau nilai bawaannya untuk jejak lengkap, WIP berbobot waktu, dan pemeriksaan setiap interval.

```matlab
fifo = assemblyConfig(1,13519);
priority = fifo;
priority.dispatchPolicy = "repair-unload-load";
runGizmoAuditCase("priority_01",priority,1:10,RecordEvents=false);
priority = assemblyConfig(4,13519);
priority.dispatchPolicy = "repair-unload-load";
runGizmoAuditCase("priority_04",priority,1:10,RecordEvents=false);
priority = assemblyConfig(44,13519);
priority.dispatchPolicy = "repair-unload-load";
runGizmoAuditCase("priority_44",priority,1,RecordEvents=false);

improved = fifo; improved.capacity(2) = 4;
otherRack = fifo; otherRack.capacity(3) = 4;
runGizmoAuditCase("buffer_s2_4",improved,1:10,RecordEvents=false);
runGizmoAuditCase("buffer_s3_4",otherRack,1:10,RecordEvents=false);
labels = ["pre_edit_01","pre_edit_04","pre_edit_44","priority_01","priority_04","buffer_s2_4","buffer_s3_4"];
references = repmat("pre_edit_01",size(labels)); references(5) = "pre_edit_04";
summarizeGizmoAudit(labels,references,"screening");
```

Seluruh penyaringan audit memakai fase aktif otomatis yang sama, termasuk kontrol preset 4 dan 44. Konfirmasi memakai log lengkap pada baseline dan skenario yang dipilih.

```matlab
audited = assemblyConfig(1,13519);
audited.autoFailurePhases = [1 2 3];
for preset = [1 4 44]
    control = assemblyConfig(preset,13519);
    control.autoFailurePhases = [1 2 3];
    runGizmoAuditCase(string(sprintf('audited_%02d',preset)),control,1:10,RecordEvents=false);
end
priority = audited;
priority.dispatchPolicy = "repair-unload-load";
runGizmoAuditCase("audited_priority_01",priority,1:10,RecordEvents=false);
for slots = [4 5 6]
    candidate = audited; candidate.capacity(2) = slots;
    runGizmoAuditCase("audited_buffer_s2_"+slots,candidate,1:10,RecordEvents=false);
end
candidate = audited; candidate.capacity(3) = 4;
runGizmoAuditCase("audited_buffer_s3_4",candidate,1:10,RecordEvents=false);
labels = ["audited_01","audited_04","audited_44","audited_priority_01","audited_buffer_s2_4", ...
    "audited_buffer_s2_5","audited_buffer_s2_6","audited_buffer_s3_4"];
summarizeGizmoAudit(labels,repmat("audited_01",size(labels)),"audited_screening");

improved = audited;
improved.capacity(2) = 6;
runGizmoAuditCase("confirm_audited_fifo",audited,101:110,SaveFirstTrace=true);
runGizmoAuditCase("confirm_improved",improved,101:110,SaveFirstTrace=true);
summarizeGizmoAudit(["confirm_audited_fifo","confirm_improved"],repmat("confirm_audited_fifo",1,2),"confirmation");
exportGizmoAuditCharts("confirm_audited_fifo","confirm_improved");
```

Diagnostik satu-faktor memakai preset 1 dan mempertahankan parameter lainnya. Jam kegagalan alternatif juga diuji pada preset 4.

```matlab
cfg = assemblyConfig(1,13519); cfg.autoFailurePhases = [1 2 3];
runGizmoAuditCase("sensitivity_auto_ttf",cfg,1:5,RecordEvents=false);
cfg = assemblyConfig(4,13519); cfg.autoFailurePhases = [1 2 3];
runGizmoAuditCase("sensitivity_auto_ttf_04",cfg,1:5,RecordEvents=false);
cfg = assemblyConfig(1,13519); cfg.breakOffset = (cfg.shiftTime-cfg.breakLength)/2;
runGizmoAuditCase("sensitivity_break_center",cfg,1:3,RecordEvents=false);
cfg = assemblyConfig(1,13519); cfg.initialParts(:) = 0;
runGizmoAuditCase("sensitivity_start_parts",cfg,1:3,RecordEvents=false);
cfg = assemblyConfig(1,13519); cfg.initialBuffer = cfg.capacity(2:6);
runGizmoAuditCase("sensitivity_start_wip",cfg,1:3,RecordEvents=false);
labels = ["sensitivity_auto_ttf","sensitivity_auto_ttf_04","sensitivity_break_center","sensitivity_start_parts","sensitivity_start_wip"];
references = ["pre_edit_01","pre_edit_04","pre_edit_01","pre_edit_01","pre_edit_01"];
summarizeGizmoAudit(labels,references,"sensitivity");
```

Untuk menyiapkan bahan grafik input dan Welch, gunakan lokasi bukti terpisah. Plot input memakai 1.000 sampel setiap distribusi stokastik per stasiun. Diagnostik Welch memakai 20 replikasi satu shift per kasus, seed 470019, bin 60 s, serta jendela 11, 31, dan 61 menit.

```matlab
dataDir = fullfile(pwd,'results','gizmo_audit');
imageDir = fullfile(pwd,'outputs','gizmo_audit');
runInputAnalysis(1000,13520,DataFolder=fullfile(dataDir,'input'),ImageFolder=imageDir,Resolution=150);
welch = audited;
welch.seed = 470019;
for label = ["baseline","perbaikan"]
    if label == "perbaikan", welch.capacity = improved.capacity; end
    raw = fullfile(dataDir,"welch_"+label+".mat");
    runWarmupDiagnostics(20,welch,raw);
    welchLabel = "audited";
    if label == "perbaikan", welchLabel = "improved scenario"; end
    [curves,sensitivity] = analyzeWelchWarmup(raw,fullfile(imageDir,"welch_"+label+".png"),150,welchLabel);
    writetable(curves,fullfile(dataDir,"welch_"+label+"_curves.csv"));
    writetable(sensitivity,fullfile(dataDir,"welch_"+label+"_sensitivity.csv"));
end
```

Pada launcher Desktop, editor parameter membuka dropdown **S4/S5 dispatch** pada tab **Run settings**. Pilih FIFO atau **Repair, unload, then load**. Untuk menerapkan skenario audit, mulai dari preset 1 dan aktifkan **Loading**, **Processing**, dan **Unloading** untuk jam kegagalan otomatis pada tab **Stations**. Untuk skenario perbaikan, terapkan pula kapasitas 6 pada rak S2. Perubahan kapasitas di luar sweep dicatat dengan label custom.

## Peta bukti untuk laporan Bahasa Indonesia

| BAB utama | Subbab yang disarankan dan bahan |
| --- | --- |
| I. Pendahuluan | Latar belakang desain, sasaran 390 Gizmo per shift, pertanyaan fidelitas serta peningkatan, unit analisis, dan batas studi. |
| II. Proses Bisnis | Rute S1–S6, empat stasiun manual dan dua otomatis, aliran komponen A–F, FIFO, peran operator, kondisi blokir dan kekurangan. |
| III. Analisis Input | Sumber Banks Tabel 2–4, asumsi kalender dan kondisi awal, histogram sintetis dan parameter distribusi, cek siklus nominal Tabel 5. |
| IV. Model Simulasi | Diagram konseptual, kalender kejadian Simulink, S-Function dan kontrak snapshot, skema warm-up/CRN, fixture, sensitivitas, batas validasi eksternal. |
| V. Aplikasi yang Digunakan | MATLAB R2026a, Simulink, Simulink 3D Animation, launcher dan Model Workspace, langkah menjalankan serta membaca out.assemblyLog. |
| VI. Analisis Output | Throughput, IK dan half-width, WIP dan status, audit Tabel 6, dua kontrol Banks, gain berpasangan, penyaringan dan konfirmasi terpisah. |
| VII. Rekomendasi Kebijakan | Kapasitas rak S2, kebutuhan orang dan ruang, biaya WIP, perbandingan preset 4/44 serta keterbatasan asumsi TTF. |
| VIII. Kesimpulan dan Saran | Putusan fidelitas, bukti target internal, batas penerapan lapangan, dan data yang perlu diverifikasi. |

Daftar pustaka memakai Banks dkk., edisi kelima, Bab 13 §13.5, halaman cetak 519–526. Lampiran mencakup matriks audit, daftar replikasi dan konfigurasi, status dalam detik/persen, perhitungan IK, hasil uji serta PNG. [Audit dan referensi](gizmo_fidelity_audit.md).

```mermaid
flowchart LR
    R1["Rak sumber selalu penuh"] --> S1["S1 · Perakitan manual A/B"]
    S1 --> R2["Rak S2"] --> S2["S2 · Perakitan manual C/D"]
    S2 --> R3["Rak S3"] --> S3["S3 · Perakitan manual E"]
    S3 --> R4["Rak S4"] --> S4["S4 · Perakitan otomatis"]
    S4 --> R5["Rak S5"] --> S5["S5 · Uji otomatis"]
    S5 --> R6["Rak S6"] --> S6["S6 · Pengemasan F"]
    S6 --> Out["Gizmo selesai"]
    Op["Operator bersama"] -. "Load, unload, repair" .-> S4
    Op -. "Load, unload, repair" .-> S5
```

### Kerangka PowerPoint

1. **Kasus dan target** — enam stasiun, pembanding Banks, dan target 390 per shift.
2. **Diagram proses** — S1 → S2 → S3 → S4 → S5 → S6, rak di antaranya, operator bersama dan input part.
3. **Implementasi dan verifikasi** — aliran cfg → S-Function → Event Log serta satu gambar dari Simulation 3D Viewer.
4. **Input dan warm-up** — parameter Banks, histogram ilustratif, grafik Welch throughput dan WIP serta pemotongan 120 menit.
5. **Temuan tiga arah** — throughput dengan IK 95% dan garis 390, selisih terhadap Banks, serta pembacaan status S3–S5.
6. **Perbandingan kebijakan** — hasil prioritas, dampak tambahan dua slot, gain berpasangan, dan WIP.
7. **Rekomendasi dan batas** — konfigurasi rak S2, sumber daya, asumsi yang masih perlu validasi, dan kesimpulan.

## Bukti dan verifikasi

| Bukti | Berkas |
| --- | --- |
| Sebelum edit dan penyetaraan historis | [Konfigurasi Model Workspace dan jejak replikasi 1](../results/gizmo_audit/pre_edit_baseline_trace.mat), [preset 1](../results/gizmo_audit/pre_edit_01.csv), [preset 4](../results/gizmo_audit/pre_edit_04.csv), [preset 44](../results/gizmo_audit/pre_edit_44.csv) |
| Audit, penyaringan, dan kontrol | [Sensitivitas](../results/gizmo_audit/sensitivity_paired_gains.csv), [fase TTF per preset](../results/gizmo_audit/failure_scope_audit_paired_gains.csv), [ringkasan penyaringan](../results/gizmo_audit/audited_screening_summary.csv), [kenaikan penyaringan](../results/gizmo_audit/audited_screening_paired_gains.csv), [durasi stasiun penyaringan](../results/gizmo_audit/audited_screening_station_durations.csv) |
| Konfirmasi per replikasi dan konfigurasi | [Baseline CSV](../results/gizmo_audit/confirm_audited_fifo.csv), [perbaikan CSV](../results/gizmo_audit/confirm_improved.csv), [baseline MAT](../results/gizmo_audit/confirm_audited_fifo_configs.mat), [perbaikan MAT](../results/gizmo_audit/confirm_improved_configs.mat) |
| Jejak konfirmasi replikasi 101 | [Baseline audit](../results/gizmo_audit/confirm_audited_fifo_first_trace.mat), [perbaikan](../results/gizmo_audit/confirm_improved_first_trace.mat) |
| Interval, status, dan keluaran publikasi | [Perbandingan tiga arah](../results/gizmo_audit/three_way_comparison.csv), [IK output dan WIP](../results/gizmo_audit/confirmation_summary.csv), [IK kenaikan](../results/gizmo_audit/confirmation_paired_gains.csv), [durasi dalam detik dan persen](../results/gizmo_audit/confirmation_station_durations.csv), [cek Tabel 5](../results/gizmo_audit/banks_table5_check.csv), [interval Tabel 6](../results/gizmo_audit/banks_table6_intervals.csv) |
| Grafik input | [Proses manual](../outputs/gizmo_audit/processingTimes.png), [TTF](../outputs/gizmo_audit/failureTimes.png), [TTR](../outputs/gizmo_audit/repairTimes.png) |
| Grafik Welch dan tabel | [Baseline audit](../outputs/gizmo_audit/welch_baseline.png), [perbaikan](../outputs/gizmo_audit/welch_perbaikan.png), [sensitivitas baseline](../results/gizmo_audit/welch_baseline_sensitivity.csv), [sensitivitas perbaikan](../results/gizmo_audit/welch_perbaikan_sensitivity.csv) |
| Grafik analisis output | [Throughput dengan target](../outputs/gizmo_audit/throughput_tiga_arah.png), [status bottleneck](../outputs/gizmo_audit/status_bottleneck.png), [kenaikan berpasangan](../outputs/gizmo_audit/kenaikan_berpasangan.png) |
| Bukti Simulation 3D Viewer | [Fixture dispatch pada 90 s](../outputs/gizmo_audit/viewer_dispatch_fixture.png), [rak S2 terisi enam pada 3.833,176 s](../outputs/gizmo_audit/viewer_s2_six_slots.png), [plot posisi operator](../outputs/gizmo_audit/operator_3d_translation.png), [koordinat dispatch](../results/gizmo_audit/viewer_dispatch_translation.csv), [koordinat Gizmo pada rak S2](../results/gizmo_audit/viewer_s2_translation.csv) |

### Berkas kode dan dokumentasi

- Pengaturan dispatch dan kompatibilitas cfg ada di [assemblyConfig](../src/assemblyConfig.m), [validateAssemblyConfig](../src/validateAssemblyConfig.m), [assemblyDispatchPolicy](../src/assemblyDispatchPolicy.m), dan [editor parameter](../src/editAssemblyParameters.m). Implementasi saat audit tersedia pada revisi Git `b5319d5`. Model saat ini memakai [aksi bagan Stateflow](../src/assemblyNativeEpoch.m).
- Jalur bukti terpisah memakai [runGizmoAuditCase](../src/runGizmoAuditCase.m), [summarizeGizmoAudit](../src/summarizeGizmoAudit.m), [auditGizmoDispatch](../src/auditGizmoDispatch.m), dan [exportGizmoAuditCharts](../src/exportGizmoAuditCharts.m). [runInputAnalysis](../src/runInputAnalysis.m), [runWarmupDiagnostics](../src/runWarmupDiagnostics.m), dan [analyzeWelchWarmup](../src/analyzeWelchWarmup.m) menerima tujuan bukti atau resolusi tambahan.
- [verifyAssemblyDispatch](../src/verifyAssemblyDispatch.m) memuat fixture pembeda FIFO dan prioritas, perbaikan, dan istirahat. [Audit fidelitas](gizmo_fidelity_audit.md) merinci aturan, hasil, dan sumber.

### Status verifikasi

- MATLAB R2026a Update 5 melalui MCP, lisensi Simulink dan Simulink 3D Animation aktif, satk_doctor **PASS**. model_read mengonfirmasi jalur S-Function → Event Log dan empat Selector. model_check **healthy** untuk port dan garis yang tidak tersambung. Model pada sesi berasal dari checkout ini.
- verifyAssemblyModel() dan verifyAssemblyDispatch() lulus. Fixture menemukan penyelesaian pertama pada 316 s, atau 2.090 s dengan jeda. Kebijakan prioritas memilih unload S5 pada t=90 s dan repair S5 pada t=85 s di fixture lain. Pemuatan yang terputus dilanjutkan dari sisa 7 s. Fixture TTF otomatis memicu repair S4 pada 5 s saat load dan 47 s saat unload, lalu melanjutkan ID Gizmo yang sama. Editor parameter meneruskan kebijakan, kapasitas, dan fase TTF dengan benar.
- Ke-20 log lengkap konfirmasi lulus uji waktu meningkat, horizon 439.200 s, jumlah selesai monoton, status legal, ID aktif unik, batas rak, dan penjumlahan status 432.000 s per stasiun. Galat konservasi nol di semua log. Replikasi 101 selesai dengan 5.725 Gizmo terukur pada baseline audit dan 5.910 pada perbaikan. Jejak legacy 76 kolom diuji pada t=900 s dan jejak 112 kolom perbaikan cocok antara live dan replay pada empat waktu uji.
- Model, replay, 64 CSV historis dan keluaran analisis historis dicocokkan dengan titik awal. Sembilan grafik MATLAB dibuka dan diperiksa pada 150 dpi untuk skala, unit, label, dan kesesuaian dengan CSV.

Simulation 3D Viewer mengonfirmasi **Pause**, kecepatan 1×, serta sudut pandang overview dan detail melalui kontrol aktif. Pada fixture, live dan replay memberikan Translation operator bersama yang sama pada 55 s **[4,50 −2,00 0,07]**, 90 s **[6,75 −1,50 0,07]**, dan 95 s **[2,25 −1,50 0,07]**. Pada replay skenario perbaikan, tepat di 3.833,175921 s rak S2 berisi 6 dari 6 Gizmo. ID 54 pada slot keenam ditampilkan sebagai aktor Gizmo13 dengan Translation **[−9,2700 0,3800 1,1470]** dalam koordinat adegan.

Untuk mengulang cuplikan enam slot di Desktop, buka jejak konfirmasi pertama dengan showAssembly3D, gunakan slider **AssemblyReplaySeek** untuk menjeda di waktu model, dan baca Translation setelah satu frame.

```matlab
example = load(fullfile('results','gizmo_audit','confirm_improved_first_trace.mat'));
row = find(example.trace.signals.values(:,3) == 6 & example.trace.time > 60 & example.trace.time < 7200,1);
t = example.trace.time(row);
[world,panel,playback] = showAssembly3D(example.trace,Speed=1,LivePlots=false);
slider = findobj(panel,'Tag','AssemblyReplaySeek');
slider.Value = t;
feval(slider.ValueChangedFcn,slider,struct('Value',t));
pause(0.25);
disp([playback.Time playback.Snapshot(3) world.Actors.Gizmo13.Translation]);
close(panel);
```

Fidelitas numerik eksternal masih terbuka. Definisi sumber untuk down dan permintaan operator serta fase kegagalan otomatis perlu data proses atau model asli untuk konfirmasi. Rekomendasi enam slot didasarkan pada aturan audit, dua kelompok substream dan model enam stasiun. Biaya ruang, WIP, dan operator di fasilitas belum diukur.

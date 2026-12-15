%AGENT_VERIFY_ENV Periksa kesiapan proyek dan jalankan simulasi singkat.
verifyProjectEnvironment(fileparts(fileparts(mfilename('fullpath'))));

function verifyProjectEnvironment(projectRoot)
fprintf('FP-PEMSIM | MATLAB %s\n',version);
fprintf('Root proyek: %s\n',projectRoot);
addpath(projectRoot,fullfile(projectRoot,'src'),'-begin');

sources = ["startAssemblyProject"; "src/" + [ ...
    "assemblyProjectRoot"; "assemblyConfig"; "validateAssemblyConfig"; ...
    "buildAssemblyModel"; "buildAssemblySimEvents"; "runAssemblyModel"; ...
    "runAssemblySimEvents"; "assemblySimEventsInput"; "assemblyNativeEpoch"; ...
    "assemblyNativeRuntime"; "assemblySimEventsParameters"; "assemblySimEventsRandom"; ...
    "assemblyDispatchPolicy"; "verifyAssemblyDispatch"; ...
    "runExperiments"; "runWarmupDiagnostics"; "AssemblySimEventsLiveRun"; ...
    "analyzeWelchWarmup"; "runInputAnalysis"; "runOutputAnalysis"; ...
    "showAnalysisPlots"; "AssemblyPlayback"; "AssemblyLivePlots"; ...
    "createAssemblyScene"; "updateAssemblyScene"; "showAssembly3D"; ...
    "editAssemblyParameters"; "verifyAssemblyModel"; "verifyAssemblyViewer"]];
model = 'assembly_line';
modelFile = fullfile(projectRoot,[model '.slx']);
required = [sources + ".m"; string(model) + ".slx"];
missing = required(~isfile(fullfile(projectRoot,required)));
if ~isempty(missing)
    error('Assembly:MissingProjectFiles', ...
        'Berkas proyek yang diperlukan belum tersedia:\n%s',char(join(missing,newline)));
end

samePath = @strcmp;
if ispc
    samePath = @strcmpi;
end
for source = sources.'
    [~,name] = fileparts(source);
    resolved = which(name);
    expected = fullfile(projectRoot,source + ".m");
    assert(samePath(resolved,expected),'Assembly:ProjectPathMismatch', ...
        '%s mengarah ke "%s". Jalur yang diperlukan: "%s".',name,resolved,expected);
end
fprintf('PASS %d berkas kode dan model ditemukan. Kode memakai jalur proyek ini.\n',numel(required));
checkSavedData(projectRoot);

products = ver;
productNames = {'Simulink','SimEvents','Stateflow','Simulink 3D Animation'};
features = {'Simulink','SimEvents','Stateflow','Virtual_Reality_Toolbox'};
for k = 1:numel(productNames)
    installed = products(strcmp({products.Name},productNames{k}));
    assert(~isempty(installed),'Assembly:MissingToolbox', ...
        'Pasang %s untuk menjalankan entri proyek yang memerlukannya.',productNames{k});
    assert(license('test',features{k}) == 1,'Assembly:MissingLicense', ...
        'Lisensi %s tidak terdeteksi.',productNames{k});
    fprintf('PASS %s %s terpasang dan lisensinya terdeteksi.\n', ...
        productNames{k},installed(1).Version);
end
apis = {'simevents','sfroot','sim3d.World','sfprint','exportgraphics','exportapp','model_read','model_edit','model_check'};
assert(all(~cellfun(@(name) isempty(which(name)),apis)), ...
    'Assembly:MissingProductAPI','Periksa jalur API SimEvents, Stateflow, Simulink 3D dan SATK.');

assert(~isempty(which('satk_doctor')),'Assembly:MissingSATK', ...
    'Daftarkan Simulink Agentic Toolkit agar satk_doctor tersedia di sesi ini.');
health = satk_doctor;
assert(~isempty(regexp(health,'(?m)^status:[ \t]*pass[ \t]*\r?$','once')), ...
    'Assembly:SATKHealthCheck','Periksa hasil satk_doctor untuk sesi ini:\n%s',health);

if bdIsLoaded(model)
    assert(samePath(get_param(model,'FileName'),modelFile),'Assembly:DifferentModelOpen', ...
        'Model assembly_line dari folder lain sedang terbuka. Berkas proyek ini: %s.',modelFile);
    assert(strcmp(get_param(model,'SimulationStatus'),'stopped'), ...
        'Assembly:ModelBusy','Hentikan simulasi assembly_line sebelum menjalankan pemeriksaan.');
    if strcmp(get_param(model,'Dirty'),'on')
        warning('Assembly:UnsavedModel','Uji singkat menggunakan model terbuka yang belum disimpan.');
    end
else
    load_system(modelFile);
    closeModel = onCleanup(@() close_system(model,0));
end

cfg = assemblyConfig(1);
cfg.warmup = 0;
cfg.measurement = 900;
cfg = validateAssemblyConfig(cfg);
trace = runAssemblyModel(cfg);
time = trace.time(:);
snapshots = trace.signals.values;
slotWidth = max([4 cfg.capacity]);
assert(size(snapshots,1) == numel(time) && size(snapshots,2) == 76 + 6*slotWidth ...
    && all(isfinite(snapshots),'all') && time(1) == 0 && all(diff(time) > 0), ...
    'Assembly:InvalidSmokeTrace','Periksa ukuran, nilai, dan urutan waktu jejak Simulink.');

completed = snapshots(:,1);
racks = snapshots(:,2:7);
status = snapshots(:,8:13);
active = sum(snapshots(:,22:27) > 0,2);
wip = sum(racks(:,2:6),2) + active;
balanceError = max(abs(snapshots(:,28) - completed - wip));
assert(completed(end) == 7 && wip(end) == 6 && isequal(max(racks),[4 1 1 2 1 1]) ...
    && all(diff(completed) >= 0) && balanceError == 0 ...
    && all(racks >= 0 & racks <= cfg.capacity,'all') ...
    && all(racks(:,1) == cfg.capacity(1)) && all(ismember(status,1:9),'all'), ...
    'Assembly:InvalidSmokeMetrics','Periksa produksi, konservasi Gizmo, batas rak, atau kode status.');
fprintf('PASS Simulink hingga %.0f s | %d snapshot | %d Gizmo selesai | WIP akhir %d.\n', ...
    time(end),numel(time),completed(end),wip(end));
fprintf('Puncak isi rak S1-S6 %s | kapasitas %s | galat konservasi %g.\n', ...
    mat2str(max(racks,[],1)),mat2str(cfg.capacity),balanceError);
fprintf('Siap menjalankan simulasi inti. Uji renderer 3D menggunakan prosedur di AGENTS.md.\n');
end

function checkSavedData(projectRoot)
files = ["results/audited/confirmation/" + ["baseline_first_trace.mat"; "improvement_first_trace.mat"; ...
        "baseline.csv"; "improvement.csv"]; ...
    "results/audited/welch/" + ["baseline.mat"; "improvement.mat"]; ...
    compose("results/audited/screening/replications/replication_%02d.csv",(1:64)'); ...
    "results/audited/input/" + ["distributionParameters.csv"; ...
        "syntheticInputSamples.csv"; "systemParameters.csv"]; ...
    "results/audited/analysis/" + ["welch_curves.csv"; "welch_sensitivity.csv"; ...
        "baseline_throughput.csv"; "baseline_station_status.csv"; "paired_configurations.csv"]];
missing = files(~isfile(fullfile(projectRoot,files)));
if isempty(missing)
    fprintf('PASS Data tersimpan untuk replay, diagnostik, dan analisis ditemukan.\n');
else
    warning('Assembly:MissingSavedData', ...
        'Buat ulang data berikut dengan perintah di AGENTS.md sebelum memakai entri terkait:\n%s', ...
        char(join(missing,newline)));
end
end

function verifyAssemblySimEventsExperiments(check,configurations,options)
%VERIFYASSEMBLYSIMEVENTSEXPERIMENTS Re-run and compare archived experiments.
arguments
    check (1,1) string {mustBeMember(check,["historical","confirmation","screening", ...
        "screeningSummary","dispatch","welch"])}
    configurations (1,:) double {mustBeInteger,mustBeInRange(configurations,1,64)} = 1:64
    options.RunModel (1,1) function_handle = @runAssemblySimEvents
    options.ScreeningCases (1,:) double {mustBeInteger,mustBeInRange(options.ScreeningCases,1,8)} = 1:8
end
root = assemblyProjectRoot();
evidence = fullfile(root,'outputs','simevents_migration');
audit = fullfile(root,'results','gizmo_audit');
baseline = assemblyConfig(1,13519);
baseline.autoFailurePhases = [1 2 3];
improved = baseline;
improved.capacity(2) = 6;
switch check
    case "historical"
        verifyPresets();
        destination = fullfile(evidence,'historical');
        archive = fullfile(root,'results','experiments','replications');
        for preset = configurations
            runExperiments(preset,DataFolder=destination,RunModel=options.RunModel);
            file = sprintf('replication_%02d.csv',preset);
            compareCsv(fullfile(destination,'replications',file),fullfile(archive,file), ...
                ["Configuration","Replication","GizmosPerShift"]);
            fprintf('PASS ten historical replications matched the archived CSV for preset %d.\n',preset);
        end
    case "confirmation"
        verifyConfirmation(baseline,improved,fullfile(evidence,'audit'),audit,options.RunModel);
    case "screening"
        verifyScreening(baseline,fullfile(evidence,'audit'),audit,options.RunModel,options.ScreeningCases);
    case "screeningSummary"
        verifyScreeningSummary(fullfile(evidence,'audit'),audit);
    case "dispatch"
        verifyDispatch(fullfile(evidence,'audit'),audit,options.RunModel);
    case "welch"
        verifyWelch(baseline,improved,fullfile(evidence,'welch'),audit,options.RunModel);
end
end

function verifyPresets()
for preset = 1:64
    cfg = assemblyConfig(preset);
    bits = mod(floor((preset-1)./2.^(0:5)),2);
    assert(isequal(cfg.capacity,[4 2 2 2 1 2]+[0 bits(1:5)]) && cfg.operatorCount == 1+bits(6));
end
fprintf('PASS all 64 preset mappings.\n');
end

function verifyConfirmation(base,improved,destination,archive,runModel)
labels = ["confirm_audited_fifo","confirm_improved"];
cases = [base improved];
for k = 1:numel(labels)
    runGizmoAuditCase(labels(k),cases(k),101:110,SaveFirstTrace=true, ...
        DataFolder=destination,RunModel=runModel);
    compareAuditCase(labels(k),destination,archive);
end
[summary,pairs,duration] = summarizeGizmoAudit(labels,repmat(labels(1),1,2), ...
    "confirmation",DataFolder=destination);
for file = ["confirmation_summary.csv","confirmation_paired_gains.csv","confirmation_station_durations.csv"]
    compareCsv(fullfile(destination,file),fullfile(archive,file),"Scenario");
end
fprintf(['PASS all ten confirmation pairs, matching seed 13519 and substreams 101–110.\n' ...
    'Audit baseline %.2f [%.2f, %.2f], WIP %.2f; S2 six-slot %.2f [%.2f, %.2f], WIP %.2f.\n' ...
    'Paired gain %+.2f [%.2f, %.2f] Gizmo/shift; lower bound is %.2f above 390.\n'], ...
    summary{1,["MeanGizmosPerShift","Lower95","Upper95","MeanWipGizmos"]}, ...
    summary{2,["MeanGizmosPerShift","Lower95","Upper95","MeanWipGizmos"]}, ...
    pairs{2,["GainGizmosPerShift","Lower95","Upper95"]},summary.Lower95(2)-390);
assert(height(duration)==72 && summary.Lower95(2)>=390 && summary.Upper95(1)<390);
end

function labels = screeningLabels()
labels = ["audited_01","audited_04","audited_44","audited_priority_01", ...
    "audited_buffer_s2_4","audited_buffer_s2_5","audited_buffer_s2_6","audited_buffer_s3_4"];
end

function verifyScreening(baseline,destination,archive,runModel,indices)
labels = screeningLabels();
cases = repmat(baseline,1,numel(labels));
cases(2:3) = [assemblyConfig(4,13519),assemblyConfig(44,13519)];
for k = 2:3, cases(k).autoFailurePhases = baseline.autoFailurePhases; end
cases(4).dispatchPolicy = "repair-unload-load";
for k = 5:7, cases(k).capacity(2) = k-1; end
cases(8).capacity(3) = 4;
for k = indices
    runGizmoAuditCase(labels(k),cases(k),1:10,RecordEvents=false, ...
        DataFolder=destination,RunModel=runModel);
    compareAuditCase(labels(k),destination,archive);
end
if isequal(indices,1:numel(labels))
    verifyScreeningSummary(destination,archive);
end
end

function verifyScreeningSummary(destination,archive)
labels = screeningLabels();
summarizeGizmoAudit(labels,repmat(labels(1),size(labels)),"audited_screening",DataFolder=destination);
summarizeGizmoAudit(labels(7),labels(6),"capacity_step_s2",DataFolder=destination);
for group = ["audited_screening","capacity_step_s2"]
    for tableName = ["summary","paired_gains","station_durations"]
        file = group+"_"+tableName+".csv";
        compareCsv(fullfile(destination,file),fullfile(archive,file),"Scenario");
    end
end
fprintf('PASS audited screening and priority dispatch on substreams 1–10.\n');
end

function verifyDispatch(destination,archive,runModel)
for preset = [1 4]
    cfg = assemblyConfig(preset,13519);
    cfg.dispatchPolicy = "repair-unload-load";
    label = sprintf('priority_%02d',preset);
    runGizmoAuditCase(string(label),cfg,1:10,RecordEvents=false, ...
        DataFolder=destination,RunModel=runModel);
    compareAuditCase(string(label),destination,archive);
end
fprintf('PASS historical dispatch priority comparison in presets 1 and 4.\n');
end

function verifyWelch(base,improved,destination,archive,runModel)
base.seed = 470019;
improved.seed = 470019;
cases = [base improved];
for k = 1:2
    labels = ["baseline","perbaikan"];
    label = labels(k);
    stem = "welch_"+label;
    file = fullfile(destination,stem+".mat");
    data = runWarmupDiagnostics(20,cases(k),file,RunModel=runModel);
    saved = load(fullfile(archive,stem+".mat"));
    assert(isequaln(data,saved),'Assembly:WelchArchiveMismatch','Raw Welch data differ for %s.',label);
    [curves,sensitivity] = analyzeWelchWarmup(file,"",150,label);
    assert(isequal(sensitivity.FullWindowMinutes,[11;31;61]) && ...
        isequal(logical(sensitivity.BothWithinToleranceAtBookWarmup),[false;true;true]));
    for tableName = ["curves","sensitivity"]
        if tableName == "curves", result = curves; else, result = sensitivity; end
        csv = stem+"_"+tableName+".csv";
        writetable(result,fullfile(destination,csv),'Delimiter',',');
        compareCsv(fullfile(destination,csv),fullfile(archive,csv),string(result.Properties.VariableNames{1}));
    end
    fprintf('%s | WIP deviations at minute 120 for 11, 31, and 61 minutes: %s percent.\n', ...
        label,mat2str(sensitivity.WipDeviationAtWarmupPercent',6));
end
end

function compareAuditCase(label,destination,archive)
compareCsv(fullfile(destination,label+".csv"),fullfile(archive,label+".csv"), ...
    ["Seed","Replication","Completed","MeasuredCompleted","GizmosPerShift"]);
actual = load(fullfile(destination,label+"_configs.mat"),'statusSeconds');
reference = load(fullfile(archive,label+"_configs.mat"),'statusSeconds');
assert(isequal(actual.statusSeconds,reference.statusSeconds), ...
    'Assembly:NativeStatusSeconds','Status durations in seconds differ for %s.',label);
fprintf('PASS %s matches archived replication CSV and raw status seconds.\n',label);
end

function compareCsv(actual,reference,required)
files = [string(actual),string(reference)];
tables = cell(1,2);
for k = 1:2
    tables{k} = readtable(files(k),'Delimiter',',','TextType','string','VariableNamingRule','preserve');
    assert(all(ismember(required,string(tables{k}.Properties.VariableNames))), ...
        'Assembly:MigrationCsvColumns','Expected columns are missing from %s.',files(k));
end
assert(isequaln(tables{1},tables{2}),'Assembly:MigrationCsvMismatch', ...
    'The two CSVs differ: %s and %s.',files(1),files(2));
end

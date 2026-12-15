function verifyAssemblySimEventsExperiments(check,configurations,options)
%VERIFYASSEMBLYSIMEVENTSEXPERIMENTS Re-run and compare archived experiments.
arguments
    check (1,1) string {mustBeMember(check,["historical","confirmation","screening", ...
        "screeningSummary","dispatch","welch"])}
    configurations (1,:) double {mustBeInteger,mustBeInRange(configurations,1,64)} = 1:64
    options.RunModel (1,1) function_handle = @runAssemblySimEvents
    options.ScreeningCases (1,:) double {mustBeInteger,mustBeInRange(options.ScreeningCases,1,64)} = 1:64
end
root = assemblyProjectRoot();
evidence = fullfile(root,'outputs','verification','retest');
audit = fullfile(root,'results','audited');
baseline = assemblyConfig(1,13519);
improved = assemblyConfig(8,13519);
switch check
    case "historical"
        verifyPresets();
        destination = fullfile(evidence,'historical');
        archive = fullfile(root,'results','experiments','replications');
        for preset = configurations
            cfg = assemblyConfig(preset);
            cfg.autoFailurePhases = 2;
            runs = runGizmoAuditCase("archive",cfg,1:10,DataFolder=destination,RunModel=options.RunModel);
            file = sprintf('replication_%02d.csv',preset);
            reference = readtable(fullfile(archive,file),'Delimiter',',');
            actual = assemblyScreeningTable(runs);
            assert(isequaln(reference,actual(:,reference.Properties.VariableNames)));
            fprintf('PASS ten historical replications matched the archived CSV for preset %d.\n',preset);
        end
    case "confirmation"
        verifyConfirmation(baseline,improved,fullfile(evidence,'confirmation'),fullfile(audit,'confirmation'),options.RunModel);
    case "screening"
        verifyScreening(fullfile(evidence,'screening'),audit,options.RunModel,options.ScreeningCases);
    case "screeningSummary"
        verifyScreeningSummary(audit);
    case "dispatch"
        verifyDispatch(fullfile(evidence,'dispatch'),fullfile(root,'results','gizmo_audit'),options.RunModel);
    case "welch"
        verifyWelch(baseline,improved,fullfile(evidence,'welch'),fullfile(audit,'welch'),options.RunModel);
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
labels = ["baseline","improvement"];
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
    'Audit baseline %.2f [%.2f, %.2f], WIP %.2f; Improvement %.2f [%.2f, %.2f], WIP %.2f.\n' ...
    'Paired gain %+.2f [%.2f, %.2f] Gizmo/shift; lower bound is %.2f above 390.\n'], ...
    summary{1,["MeanGizmosPerShift","Lower95","Upper95","MeanWipGizmos"]}, ...
    summary{2,["MeanGizmosPerShift","Lower95","Upper95","MeanWipGizmos"]}, ...
    pairs{2,["GainGizmosPerShift","Lower95","Upper95"]},summary.Lower95(2)-390);
assert(height(duration)==72 && summary.Lower95(2)>=390 && summary.Upper95(1)<390);
end

function verifyScreening(destination,archive,runModel,indices)
verifyPresets();
runExperiments(indices,DataFolder=destination,RunModel=runModel);
for k = indices
    file = fullfile('replications',sprintf('replication_%02d.csv',k));
    actual = readtable(fullfile(destination,file),'Delimiter',',');
    saved = readtable(fullfile(archive,'screening',file),'Delimiter',',');
    assert(isequal(actual.Properties.VariableNames,saved.Properties.VariableNames));
    assert(isequal(size(actual),size(saved)) && max(abs(actual{:,:}-saved{:,:}),[],'all')<1e-9);
    fprintf('PASS configuration %d, ten SimEvents replications.\n',k);
end
verifyScreeningSummary(archive);
end

function verifyScreeningSummary(archive)
verifyPresets();
allRuns = readtable(fullfile(archive,'analysis','throughput_64.csv'),'Delimiter',',');
summary = readtable(fullfile(archive,'analysis','paired_configurations.csv'),'Delimiter',',');
assert(height(allRuns)==640 && isequal(summary.Configuration,(1:64)'));
critical = sqrt(9*(1/betaincinv(.05,4.5,.5)-1));
for k = 1:64
    cfg = assemblyConfig(k);
    file = fullfile(archive,'screening','replications',sprintf('replication_%02d.csv',k));
    t = readtable(file,'Delimiter',',');
    assert(isequaln(t,allRuns(allRuns.Configuration==k,:)) && isequal(t.Replication,(1:10)'));
    assert(all(t.AutoOperators==cfg.operatorCount & t.Seed==13519 & t.WarmupSeconds==7200 & ...
        t.ObservationSeconds==432000 & t.ConservationError==0 & t.MeasuredCompleted<=t.Completed));
    assert(all(t{:,["S1_Capacity","Buffer"+(2:6)]}==cfg.capacity,'all'));
    assert(all(t{:,"S"+(1:6)+"_Max"}<=cfg.capacity,'all') && all(t{:,"S"+(1:6)+"_Min"}>=0,'all'));
    assert(max(abs(sum(reshape(t{:,33:end},10,6,6),3)-100),[],'all')<1e-9);
    x = t.MeasuredCompleted/15;
    assert(max(abs(x-t.GizmosPerShift))<1e-9);
    if k==1, reference=x; end
    m = [x x-reference t.MeanWip];
    half = critical*std(m)/sqrt(10);
    s = summary(k,:);
    assert(max(abs([mean(m) mean(m)-half mean(m)+half]- ...
        [s.MeanThroughput s.MeanPairedDifference s.MeanWip ...
         s.ThroughputLower95 s.PairedLower95 s.WipLower95 ...
         s.ThroughputUpper95 s.PairedUpper95 s.WipUpper95]))<1e-9);
end
fprintf('PASS 640 runs with matching occupancy, status, WIP, throughput and paired intervals.\n');
end

function verifyDispatch(destination,archive,runModel)
for preset = [1 4]
    cfg = assemblyConfig(preset,13519);
    cfg.autoFailurePhases = 2;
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
    labels = ["baseline","improvement"];
    label = labels(k);
    stem = label;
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

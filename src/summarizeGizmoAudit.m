function [scenarios, pairs, duration] = summarizeGizmoAudit(labels, references, group, options)
%SUMMARIZEGIZMOAUDIT Form marginal t intervals and CRN-matched gain intervals.
arguments
    labels (1,:) string {mustBeNonempty}
    references (1,:) string {mustBeNonempty}
    group (1,1) string
    options.DataFolder (1,1) string = fullfile(assemblyProjectRoot(),'outputs','simevents_migration','audit_runs')
end
assert(numel(labels) == numel(references),'Provide one paired reference for each case.');
folder = options.DataFolder;
scenarios = table();
pairs = table();
duration = table();
categories = ["Busy","Blocked","Starved","Repair","WaitingForOperator","Break"];
for k = 1:numel(labels)
    label = labels(k);
    reference = references(k);
    run = readtable(fullfile(folder,label+".csv"),'Delimiter',',','VariableNamingRule','preserve');
    base = readtable(fullfile(folder,reference+".csv"),'Delimiter',',','VariableNamingRule','preserve');
    saved = load(fullfile(folder,label+"_configs.mat"),'configs','statusSeconds','statusColumns');
    assert(isequal(run.Replication,[saved.configs.replication]') && ...
        all(abs(run{:,saved.statusColumns}-100*saved.statusSeconds./run.ObservationSeconds) < 1e-8,'all'), ...
        'Gizmo:AuditDataMismatch','Scenario CSV and MAT evidence must describe the same replications.');
    cfg = saved.configs(1);
    resources = run(1,["Preset","Seed","AutoOperators","S1_Capacity","S2_Capacity", ...
        "S3_Capacity","S4_Capacity","S5_Capacity","S6_Capacity"]);
    resources.DispatchPolicy = "fifo";
    if isfield(cfg,'dispatchPolicy')
        resources.DispatchPolicy = string(cfg.dispatchPolicy);
    end
    throughput = stats95(run.GizmosPerShift);
    wip = stats95(run.MeanWip(isfinite(run.MeanWip)));
    marginal = table(label,height(run), ...
        'VariableNames',{'Scenario','Replications'});
    estimates = array2table([throughput wip], 'VariableNames', ...
        {'MeanGizmosPerShift','Lower95','Upper95','HalfWidth','MeanWipGizmos', ...
        'WipLower95','WipUpper95','WipHalfWidth'});
    estimates.ReplicationsWithWip = nnz(isfinite(run.MeanWip));
    estimates.LowerBoundMeets390 = throughput(2) >= 390;
    scenarios = [scenarios; marginal resources estimates]; %#ok<AGROW>

    [ids, candidateRow, baselineRow] = intersect(run.Replication,base.Replication);
    assert(~isempty(ids) && isequal(run{candidateRow,["Seed","WarmupSeconds","ObservationSeconds","ShiftsObserved"]}, ...
        base{baselineRow,["Seed","WarmupSeconds","ObservationSeconds","ShiftsObserved"]}), ...
        'Gizmo:UnmatchedCRN','Pair by seed, substream ID and observation window.');
    gain = stats95(run.GizmosPerShift(candidateRow)-base.GizmosPerShift(baselineRow));
    pairs = [pairs; table(label,reference,numel(ids),join(string(ids')," "), ...
        gain(1),gain(2),gain(3),gain(4),'VariableNames',{'Scenario','ComparedWith', ...
        'Pairs','MatchedReplications','GainGizmosPerShift','Lower95','Upper95','HalfWidth'})]; %#ok<AGROW>

    station = repmat((1:6)',6,1);
    category = repelem(categories',6);
    seconds = mean(saved.statusSeconds,1)';
    statusStats = zeros(36,4);
    for col = 1:36
        statusStats(col,:) = stats95(run.(saved.statusColumns(col)));
    end
    duration = [duration; table(repmat(label,36,1),station,category,seconds, ...
        statusStats(:,1),statusStats(:,2),statusStats(:,3), ...
        'VariableNames',{'Scenario','Station','Status','MeanSeconds','MeanPercent','Lower95','Upper95'})]; %#ok<AGROW>
    fprintf(['%s | %.3f Gizmos/shift [%.3f, %.3f] (half-width %.3f) | WIP %.3f Gizmos ' ...
        '| versus %s: %+.3f [%.3f, %.3f] Gizmos/shift in %d pairs\n'], ...
        label,throughput,wip(1),reference,gain(1:3),numel(ids));
end
writetable(scenarios,fullfile(folder,group+"_summary.csv"),'Delimiter',',');
writetable(pairs,fullfile(folder,group+"_paired_gains.csv"),'Delimiter',',');
writetable(duration,fullfile(folder,group+"_station_durations.csv"),'Delimiter',',');
end

function interval = stats95(values)
% Two-sided Student t critical value without a Statistics Toolbox dependency.
df = numel(values)-1;
if df < 1
    interval = [mean(values) NaN NaN NaN];
    return
end
critical = sqrt(df*(1/betaincinv(0.05,df/2,0.5)-1));
center = mean(values);
halfWidth = critical*std(values)/sqrt(numel(values));
interval = [center,center-halfWidth,center+halfWidth,halfWidth];
end

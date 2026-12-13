function runs = runGizmoAuditCase(label, config, replicationIds, options)
%RUNGIZMOAUDITCASE Run serial replications and export evidence apart from the preset sweep.
arguments
    label (1,1) string
    config (1,1) struct
    replicationIds (1,:) double {mustBeInteger,mustBePositive,mustBeNonempty}
    options.RecordEvents (1,1) logical = true
    options.SaveFirstTrace (1,1) logical = false
    options.DataFolder (1,1) string = fullfile(assemblyProjectRoot(),'outputs','simevents_migration','audit_runs')
    options.RunModel (1,1) function_handle = @runAssemblyModel
end
assert(~isempty(regexp(label,'^[a-z][a-z0-9_]*$','once')), ...
    'Gizmo:InvalidAuditLabel','Use a lowercase scenario name with letters, digits, and underscores.');
assert(numel(unique(replicationIds)) == numel(replicationIds),'Duplicate replication ID.');
assert(~options.SaveFirstTrace || options.RecordEvents,'A saved event trace requires event logging.');
folder = options.DataFolder;
if ~isfolder(folder)
    mkdir(folder);
end

config.outputInterval = 0;
config = validateAssemblyConfig(config);
configs = repmat(config,numel(replicationIds),1);
statusNames = ["Busy","Blocked","Starved","Repair","WaitingForOperator","Break"];
statusColumns = reshape("S" + (1:6)' + "_" + statusNames,1,[]);
fillColumns = "S" + (1:6);
n = numel(replicationIds);
runs = table(repmat(label,n,1),repmat(config.policy,n,1),repmat(config.seed,n,1), ...
    replicationIds(:),repmat(config.warmup,n,1),repmat(config.measurement,n,1), ...
    repmat(config.stopTime,n,1),repmat(config.measurement/config.shiftTime,n,1), ...
    repmat(config.operatorCount,n,1), ...
    'VariableNames',{'Scenario','Preset','Seed','Replication','WarmupSeconds', ...
    'ObservationSeconds','StopSeconds','ShiftsObserved','AutoOperators'});
runs = [runs, array2table(repmat(config.capacity,n,1),'VariableNames',fillColumns+"_Capacity")];
measurements = NaN(n,7);
statusSeconds = zeros(n,36);
rackMin = NaN(n,6);
rackMax = NaN(n,6);
for k = 1:n
    cfg = config;
    cfg.replication = replicationIds(k);
    configs(k) = cfg;
    trace = options.RunModel(cfg,options.RecordEvents);
    [measurements(k,:),statusSeconds(k,:),rackMin(k,:),rackMax(k,:)] = ...
        measureTrace(trace,cfg,options.RecordEvents);
    if k == 1 && options.SaveFirstTrace
        save(fullfile(folder,label+"_first_trace.mat"),'trace','cfg','-v7');
    end
    fprintf(['%s | preset %d | seed %d rep %d | stop %.0f s | finished %d (%d measured), ' ...
        '%.3f Gizmos/shift | time-weighted WIP %.3f Gizmos | racks min %s max %s | ' ...
        'conservation %g | max duration error %.3g s\n'], ...
        label,cfg.policy,cfg.seed,cfg.replication,cfg.stopTime, ...
        measurements(k,1:4),mat2str(rackMin(k,:)),mat2str(rackMax(k,:)),measurements(k,6), ...
        max(abs(sum(reshape(statusSeconds(k,:),6,6),2)-cfg.measurement)));
end
runs = [runs, array2table(measurements,'VariableNames',{'Completed','MeasuredCompleted', ...
    'GizmosPerShift','MeanWip','FinalWip','ConservationError','Snapshots'}), ...
    array2table(rackMin,'VariableNames',fillColumns+"_Min"), ...
    array2table(rackMax,'VariableNames',fillColumns+"_Max"), ...
    array2table(100*statusSeconds/config.measurement,'VariableNames',statusColumns)];
save(fullfile(folder,label+"_configs.mat"),'configs','statusSeconds','statusColumns');
writetable(runs,fullfile(folder,label+".csv"),'Delimiter',',');
fprintf('%s | mean %.3f Gizmos/shift from %d replications\n',label,mean(runs.GizmosPerShift),n);
end

function [values,seconds,rackMin,rackMax] = measureTrace(trace,cfg,recordEvents)
time = trace.time(:);
snap = trace.signals.values;
slots = max([4 cfg.capacity]);
assert(time(end) == cfg.stopTime && all(diff(time) > 0) && ...
    size(snap,1) == numel(time) && size(snap,2) == 76+6*slots, ...
    'Gizmo:AuditTraceShape','Wrong trace width, end time, or event order.');
assert(all(snap(:,14:19) == cfg.capacity,'all') && all(snap(:,20) == cfg.operatorCount), ...
    'Gizmo:AuditConfiguration','Simulink did not use the requested rack and staffing resources.');
racks = snap(:,2:7);
status = snap(:,8:13);
assert(all(ismember(status,1:9),'all') && all(racks(:,1) == cfg.capacity(1)) && ...
    all(racks >= 0 & racks <= cfg.capacity & racks == fix(racks),'all'), ...
    'Gizmo:AuditStates','Illegal status or rack occupancy.');
assert(all(sum(ismember(status(:,4:5),[4 7 8]),2) <= cfg.operatorCount), ...
    'Gizmo:AuditOperators','Automatic-station work exceeds the configured staffing.');
wip = sum(racks(:,2:6),2) + sum(snap(:,22:27) > 0,2);
balance = max(abs(snap(:,28)-snap(:,1)-wip));
assert(balance == 0 && all(diff(snap(:,[1 21 28]),1,1) >= 0,'all'), ...
    'Gizmo:AuditConservation','Gizmo count did not balance or a cumulative counter decreased.');
ids = sort([snap(:,22:27) snap(:,77:end)],2);
assert(~any(diff(ids,1,2) == 0 & ids(:,2:end) > 0,'all') && ...
    all(ids >= 0 & ids == fix(ids),'all'), 'Gizmo:AuditIdentity','Invalid or duplicated Gizmo ID.');
for station = 1:6
    rackIDs = snap(:,76+(station-1)*slots+(1:slots));
    expected = racks(:,station) * (station ~= 1);
    assert(isequal(sum(rackIDs > 0,2),expected) && all(diff(rackIDs > 0,1,2) <= 0,'all'), ...
        'Gizmo:AuditRackIDs','Rack counts and FIFO slots disagree.');
end
seconds = snap(end,29:64);
byStation = reshape(seconds,6,6);
assert(all(seconds >= 0) && all(abs(sum(byStation,2)-cfg.measurement) < 1e-5), ...
    'Gizmo:AuditStatusDuration','Six status durations must cover the observation window.');
wipMean = NaN;
rackMin = NaN(1,6);
rackMax = NaN(1,6);
if recordEvents
    assert(time(1) == 0 && numel(time) > 1,'Expected a complete event trace from zero.');
    observed = max(0,time(2:end)-max(time(1:end-1),cfg.warmup));
    wipMean = dot(wip(1:end-1),observed)/cfg.measurement;
    rackMin = min(racks,[],1);
    rackMax = max(racks,[],1);
    assert(isequal(diff(snap(:,21)),diff(snap(:,1)).*(time(2:end) > cfg.warmup)), ...
        'Gizmo:AuditWarmupCompletions','Measured completions disagree with the warm-up cut.');
    status(status > 6) = 1;
    for station = 1:6
        counted = accumarray(status(1:end-1,station),observed,[6 1]);
        assert(all(abs(counted-byStation(station,:)') < 1e-5), ...
            'Gizmo:AuditStatusIntegral','Status accumulator differs from the event integral.');
    end
else
    assert(isscalar(time),'Expected one final snapshot for a summary run.');
end
values = [snap(end,1),snap(end,21),snap(end,21)/(cfg.measurement/cfg.shiftTime), ...
    wipMean,wip(end),balance,numel(time)];
end

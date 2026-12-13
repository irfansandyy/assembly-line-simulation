function [contests, diagnostics] = auditGizmoDispatch(trace, cfg, label, options)
%AUDITGIZMODISPATCH Read competition and overlapping delay from an event log.
arguments
    trace (1,1) struct
    cfg (1,1) struct
    label (1,1) string = "baseline"
    options.DataFolder (1,1) string = fullfile(assemblyProjectRoot(),'outputs','simevents_migration','audit_runs')
end
time = trace.time(:);
snap = trace.signals.values;
assert(time(1) == 0 && time(end) == cfg.stopTime && all(diff(time) > 0), ...
    'Gizmo:DispatchNeedsEvents','Use a full event trace for diagnostics.');
duration = [max(0,time(2:end)-max(time(1:end-1),cfg.warmup)); 0];
status = snap(:,8:13);
autoStatus = status(:,4:5);

% A failure that has yet to enter Repair accounts for part of the Wait state.
row = (1:numel(time))';
newFailure = diff([zeros(1,2); snap(:,68:69)],1,1) > 0;
repairPending = cummax(row.*newFailure,1) > cummax(row.*(autoStatus == 4),1);
deferred = zeros(size(autoStatus));
deferred(autoStatus == 5 & snap(:,25:26) == 0) = 3;
deferred(autoStatus == 5 & snap(:,25:26) > 0) = 2;
deferred(autoStatus == 5 & repairPending) = 1;

task = zeros(size(autoStatus));
task(autoStatus == 4) = 1;
task(autoStatus == 8) = 2;
task(autoStatus == 7) = 3;
previousStatus = [zeros(1,2); autoStatus(1:end-1,:)];
released = ismember(previousStatus,[1 2 3 5]) | (previousStatus == 8 & task == 3);
if cfg.breakLength > 0 && isfinite(cfg.breakOffset)
    % At break end, count grants to stations that did not hold the operator
    % immediately before the break. This excludes possible resumed work.
    for startTime = cfg.breakOffset:cfg.shiftTime:cfg.stopTime-cfg.breakLength
        endRow = find(time == startTime+cfg.breakLength,1);
        beforeBreak = find(time < startTime,1,'last');
        if ~isempty(endRow) && ~isempty(beforeBreak)
            released(endRow,:) = ~ismember(autoStatus(beforeBreak,:),[4 7 8]);
        end
    end
end
other = [2 1];
isContest = task > 0 & released & deferred(:,other) > 0 & time > cfg.warmup;
[event, auto] = find(isContest);
winner = sub2ind(size(task),event,auto);
loser = sub2ind(size(task),event,3-auto);
kinds = ["Repair";"Unload";"Load"];
contests = table(time(event),auto+3,kinds(task(winner)),6-auto,kinds(deferred(loser)), ...
    task(winner) > deferred(loser), ...
    'VariableNames',{'ModelSecond','GrantedStation','GrantedTask','WaitingStation', ...
    'WaitingTask','ClassPriorityWouldReverse'});
contests = sortrows(contests,'ModelSecond');

masks = [status(:,1) == 2, status(:,1) == 2 & status(:,2) == 4, ...
    status(:,2) == 3, status(:,2) == 3 & status(:,1) == 4, ...
    status(:,3) == 2, status(:,3) == 2 & status(:,4) == 5, ...
    status(:,3) == 3, status(:,3) == 3 & status(:,2) == 4, ...
    deferred(:,1) == (1:3), deferred(:,2) == (1:3), ...
    autoStatus == 4 | (autoStatus == 5 & repairPending)];
metric = ["S1Blocked","S1BlockedAndS2Repair","S2Starved","S2StarvedAndS1Repair", ...
    "S3Blocked","S3BlockedAndS4Wait","S3Starved","S3StarvedAndS2Repair", ...
    "S4WaitRepair","S4WaitUnload","S4WaitLoad","S5WaitRepair","S5WaitUnload","S5WaitLoad", ...
    "S4RepairOrWaitForRepair","S5RepairOrWaitForRepair"]';
seconds = (duration.'*double(masks)).';
diagnostics = table(metric,seconds,100*seconds/cfg.measurement, ...
    100*seconds/(cfg.measurement-sum(duration(status(:,1) == 6))), ...
    'VariableNames',{'Metric','Seconds','CalendarPercent','OutsideLunchPercent'});
folder = options.DataFolder;
if ~isfolder(folder), mkdir(folder); end
writetable(contests,fullfile(folder,label+"_contests.csv"),'Delimiter',',');
writetable(diagnostics,fullfile(folder,label+"_trace_diagnostics.csv"),'Delimiter',',');
fprintf('%s, rep %d: %d observed competing grants, %d class-order reversals.\n', ...
    label,cfg.replication,height(contests),nnz(contests.ClassPriorityWouldReverse));
disp(diagnostics);
end

% Compare the native model with the captured reference snapshots and times.
projectRoot = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(projectRoot,'src'),'-begin');
verifyControls(projectRoot);

function verifyControls(root)
evidence = fullfile(root,'outputs','simevents_migration');
destination = fullfile(evidence,'production_controls');
if ~isfolder(destination), mkdir(destination); end
paths = [string(fullfile(evidence,'legacy','baseline_900s.mat')); ...
    fullfile(root,'results','experiments','baseline_trace.mat'); ...
    fullfile(root,'results','gizmo_audit','confirm_audited_fifo_first_trace.mat'); ...
    fullfile(root,'results','gizmo_audit','confirm_improved_first_trace.mat')];
scenario = ["baseline_900s"; "historical_baseline"; "audit_baseline"; "audit_s2_six"];
for run = 1:numel(paths)
    archive = load(paths(run),'cfg','trace');
    cfg = archive.cfg;
    clock = tic;
    [trace,out] = runAssemblyModel(cfg);
    assert(isequal(out.assemblyLog.time,trace.time) && ...
        isequal(out.assemblyLog.signals.values,trace.signals.values));
    compareTrace(trace,archive.trace,scenario(run));
    fprintf('Exact %s event parity, including native population and delivered IDs at each event. Wall time %.3f s.\n', ...
        scenario(run),toc(clock));

    time = trace.time(:);
    v = trace.signals.values;
    racks = v(:,2:7);
    wip = sum(racks(:,2:6),2)+sum(v(:,22:27)>0,2);
    balance = max(abs(v(:,28)-v(:,1)-wip));
    durationError = max(abs(sum(reshape(v(end,29:64),6,6),2)-(cfg.stopTime-cfg.warmup)));
    observed = max(0,time(2:end)-max(time(1:end-1),cfg.warmup));
    meanWip = dot(wip(1:end-1),observed)/(cfg.stopTime-cfg.warmup);
    assert(balance == 0 && durationError < 1e-7 && all(isfinite(v),'all'));
    assert(time(1)==0 && time(end)==cfg.stopTime && all(diff(time)>0));
    assert(all(diff(v(:,[1 21 28]))>=0,'all'));
    ids = sort([v(:,22:27) v(:,77:end)],2);
    assert(all(diff(ids,1,2)>0 | ids(:,2:end)==0,'all') && ...
        all(sum(ids>0,2)==wip),'Repeated or missing product at a station or rack.');
    assert(isequal(diff(v(:,21)),diff(v(:,1)).*(time(2:end)>cfg.warmup)));
    assert(all(racks >= 0 & racks <= cfg.capacity,'all') && all(ismember(v(:,8:13),1:9),'all'));
    fprintf(['%s | preset %d seed %d substream %d horizon %.0f s | %d total, %d measured | ' ...
        '%d x %d | rack minima %s, peaks %s | WIP final %d, time-weighted %.8f Gizmo | ' ...
        'balance %g Gizmo, duration error %.3g s\n'],scenario(run),cfg.policy,cfg.seed, ...
        cfg.replication,cfg.stopTime,v(end,1),v(end,21),size(v,1),size(v,2), ...
        mat2str(min(racks)),mat2str(max(racks)),wip(end),meanWip,balance,durationError);
    summary = runAssemblyModel(cfg,false);
    assert(isscalar(summary.time) && summary.time == cfg.stopTime && ...
        isequal(summary.signals.values,v(end,:)), ...
        'Assembly:NativeFinalMismatch','Final-only snapshot differs in %s.',scenario(run));
    save(fullfile(destination,scenario(run)+".mat"),'trace','cfg','-v7');
end
end

function compareTrace(actual,reference,label)
time = actual.time(:);
expectedTime = reference.time(:);
values = actual.signals.values;
expectedValues = reference.signals.values;
rows = min(numel(time),numel(expectedTime));
assert(size(values,2) == size(expectedValues,2), ...
    'Assembly:NativeLogWidth','%s public trace width differs.',label);
row = find(time(1:rows) ~= expectedTime(1:rows) | ...
    any(values(1:rows,:) ~= expectedValues(1:rows,:),2),1);
if ~isempty(row)
    column = find(values(row,:) ~= expectedValues(row,:),1);
    error('Assembly:NativeTraceMismatch', ...
        ['%s first difference at event %d: native time %.17g s, reference %.17g s. ' ...
        'First difference in snapshot column %s: native %s, reference %s.'], ...
        label,row,time(row),expectedTime(row),mat2str(column), ...
        mat2str(values(row,column),17),mat2str(expectedValues(row,column),17));
end
assert(isempty(row) && numel(time) == numel(expectedTime), ...
    'Assembly:NativeLogLength','%s has %d event rows versus %d in the archive.', ...
    label,numel(time),numel(expectedTime));
end

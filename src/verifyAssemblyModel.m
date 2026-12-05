function verifyAssemblyModel()
%VERIFYASSEMBLYMODEL Check the line against deterministic event times.
load_system('assembly_line');
cfg = assemblyConfig(33);
cfg.processSpread(:) = 0;
cfg.meanFailure(:) = Inf;
cfg.breakOffset = Inf;
cfg.stopTime = 600;
cfg.warmup = 0;
log = runModel(cfg);
checkLog(log, cfg);
first = find(log.signals.values(:,1) > 0,1);
assert(log.time(first) == 316, 'The first Gizmo should complete at t=316 s.');
assert(all(log.signals.values(:,20) == 2), 'This fixture requires two automatic-station operators.');
fprintf('PASS six-station route and first completion at 316 s.\n');

cfg.breakOffset = 180;
cfg.stopTime = 2200;
log = runModel(cfg);
checkLog(log, cfg);
atBreak = log.signals.values(log.time == 180,8:13);
assert(isequal(atBreak([1 2 3 6]),[6 6 6 6]) && atBreak(4) == 1, ...
    'Manual work must pause while S4 keeps processing during the break.');
first = find(log.signals.values(:,1) > 0,1);
assert(log.time(first) == 2090, 'Unexpected first completion after the break.');
fprintf('PASS break handling and first completion at 2090 s.\n');

cfg = assemblyConfig();
cfg.meanFailure(:) = Inf;
cfg.breakOffset = Inf;
cfg.processSpread(:) = 0;
cfg.processMean(2) = 65;
cfg.warmup = 0;
cfg.stopTime = 3600;
log = runModel(cfg);
checkLog(log, cfg);
values = log.signals.values;
usesOperator = ismember(values(:,11:12),[4 7 8]);
assert(all(sum(usesOperator,2) <= 1) && any(values(:,11:12) == 5,'all'), ...
    'Shared-operator exclusivity or waiting failed.');
assert(any(values(:,8:13) == 2,'all') && any(values(:,8:13) == 3,'all'), ...
    'This fixture should exercise both blocking and starvation.');
assert(all(values(end,71:76) > 0), 'Every part must be resupplied in this fixture.');
fprintf('PASS shared operator, blocking, starvation and batch resupply A through F.\n');

cfg.outputInterval = cfg.stopTime;
summary = runModel(cfg);
assert(isequaln(summary.signals.values(end,:), values(end,:)), ...
    'The single final snapshot must match the full event trace.');
fprintf('PASS full trace and final-snapshot equivalence.\n');

cfg = assemblyConfig();
cfg.meanFailure(:) = Inf;
cfg.meanRepair(1) = 30;
cfg.repairSpread(1) = 0;
cfg.warmup = 0;
state = assemblyEngine('init', cfg);
state.failLeft(1) = 3;
state.pending = 3;
[state, v] = assemblyEngine('advance',state,3);
assert(v(8) == 4 && v(22) == 1 && v(65) == 1, 'S1 did not enter repair when expected.');
[state, v] = assemblyEngine('advance',state,33);
assert(v(8) == 7 && v(22) == 1 && state.workLeft(1) == 7, ...
    'Loading must resume with seven seconds remaining on the same Gizmo.');
[~, v] = assemblyEngine('advance',state,40);
assert(v(8) == 1 && v(22) == 1, 'Processing should start at t=40 s.');
fprintf('PASS repair resumes the active phase on the same Gizmo.\n');

cfg = assemblyConfig();
cfg.stopTime = 900;
recorded = runAssemblyModel(cfg);
live = AssemblyPlayback(cfg);
replay = AssemblyPlayback(recorded);
for time = [0 1 59 60 121.3 238.7 599.8 900]
    live.seek(time);
    replay.seek(time);
    assert(isequal(live.Snapshot,replay.Snapshot), ...
        'Live and recorded playback returned different event states.');
end
replay.seek(59);
live.reset();
live.seek(59);
assert(isequal(live.Snapshot,replay.Snapshot), ...
    'Restarting and seeking must reproduce the same simulated state.');
fprintf('PASS live and replay agree with Simulink, including restart and reverse seek.\n');
end

function log = runModel(cfg)
input = Simulink.SimulationInput('assembly_line');
input = input.setVariable('cfg',cfg,'Workspace','assembly_line');
out = sim(input);
log = out.assemblyLog;
end

function checkLog(log,cfg)
time = log.time;
v = log.signals.values;
assert(time(1) == 0 && abs(time(end)-cfg.stopTime) < 1e-7 && all(diff(time) > 0), ...
    'The trace must increase from zero to the requested stop time.');
assert(size(v,2) == 100 && all(v(:,8:13) >= 1 & v(:,8:13) <= 9,'all'), ...
    'Invalid snapshot width or station status.');
assert(all(v(:,2) == 4) && all(v(:,3:7) >= 0 & v(:,3:7) <= cfg.capacity(2:6),'all'), ...
    'Rack count exceeds capacity or the inbound source is depleted.');
assert(all(v(:,28) == v(:,1) + sum(v(:,3:7),2) + sum(v(:,22:27) ~= 0,2)), ...
    'A Gizmo was lost or duplicated.');
for station = 2:6
    slotColumns = 77 + (station-1)*4 + (0:3);
    ids = v(:,slotColumns);
    assert(isequal(sum(ids > 0,2),v(:,station+1)) && ...
        all(diff(ids > 0,1,2) <= 0,'all'), 'Rack occupancy and FIFO slots disagree.');
end
ids = sort([v(:,22:27), v(:,77:100)],2);
assert(~any(ids(:,2:end) > 0 & diff(ids,1,2) == 0,'all'), ...
    'An active Gizmo ID occupies more than one location.');
assert(all(diff(v(:,1)) >= 0) && all(v(:,65:70) == 0,'all'), ...
    'Completion must be monotone and this fixture must have no failures.');
seconds = reshape(v(end,29:64),6,6);
assert(all(abs(sum(seconds,2) - (cfg.stopTime-cfg.warmup)) < 1e-7), ...
    'The status times must sum to the observation horizon.');
end

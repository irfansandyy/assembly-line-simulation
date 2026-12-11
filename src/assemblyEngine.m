function [state, metrics, nextTime] = assemblyEngine(action, input, time)
%ASSEMBLY_ENGINE Event calendar and state for the six Gizmo stations.
% Initialize from a configuration, or advance an existing state to a clock time.
switch action
    case 'init'
        state = initialize(input);
    case 'advance'
        state = input;
        tolerance = 8 * eps(max(1,time));
        while state.pending <= time + tolerance && state.now < state.cfg.stopTime
            state = step(state);
        end
    otherwise
        error('Assembly:UnknownAction', 'Unknown event engine action.');
end
nextTime = state.pending;
if nargout > 1
    metrics = [state.finished, state.count, state.status, state.cfg.capacity, ...
        state.cfg.operatorCount, state.observedFinished, state.product, ...
        state.entered, reshape(state.observedTime,1,[]), ...
        state.failureCount, state.resupplyCount, reshape(state.racks.',1,[])];
end
end

function state = initialize(cfg)
state.cfg = cfg;
state.priorityDispatch = assemblyDispatchPolicy(cfg) == "repair-unload-load";
state.now = 0;
state.onBreak = cfg.breakOffset == 0 && cfg.breakLength > 0;
state.breakAt = cfg.breakOffset;
if cfg.breakLength == 0
    state.breakAt = Inf;
elseif state.onBreak
    state.breakAt = cfg.breakLength;
end
state.streams = RandStream.create('mrg32k3a', 'NumStreams',18, ...
    'Seed',cfg.seed, 'CellOutput',true);
for k = 1:18
    state.streams{k}.Substream = cfg.replication;
end

% Phase codes: idle, loading, processing, unloading, blocked, resupplying.
% The current phase is retained during repairs and scheduled breaks.
state.phase = zeros(1,6);
state.workLeft = inf(1,6);
state.repairLeft = inf(1,6);
state.failLeft = inf(1,6);
state.product = zeros(1,6);
state.stock = cfg.initialParts;
state.partInSupply = zeros(1,6);
state.partsAtStation = cell(1,6);
for station = [1 2 3 6]
    state.partsAtStation{station} = find(cfg.partStation == station);
end
state.failurePhase = false(6,6);
state.failurePhase([1 2 3 6],cfg.manualFailurePhases+1) = true;
state.failurePhase(4:5,cfg.autoFailurePhases+1) = true;
state.racks = zeros(6,max([4 cfg.capacity]));
state.count = [cfg.capacity(1), cfg.initialBuffer];
state.entered = sum(cfg.initialBuffer);
nextId = 1;
for station = 6:-1:2
    count = state.count(station);
    state.racks(station,1:count) = nextId:nextId+count-1;
    nextId = nextId + count;
end
state.requestAt = inf(1,6);
state.autoOwns = false(1,6);
state.finished = 0;
state.observedFinished = 0;
state.observedTime = zeros(6,6);
state.failureCount = zeros(1,6);
state.resupplyCount = zeros(1,6);
for station = 1:6
    state.failLeft(station) = timeToFailure(state,station);
end
state = settle(state);
state = schedule(state);
end

function state = step(state)
time = state.pending;
elapsed = time - state.now;
observed = time - max(state.now,state.cfg.warmup);
if observed > 0
    status = state.status;
    status(status >= 7) = 1;
    statusIndices = (1:6) + 6 * (status-1);
    state.observedTime(statusIndices) = state.observedTime(statusIndices) + observed;
end
state.workLeft(state.working) = state.workLeft(state.working) - elapsed;
state.failLeft(state.failureClock) = state.failLeft(state.failureClock) - elapsed;
state.repairLeft(state.repairing) = state.repairLeft(state.repairing) - elapsed;
state.now = time;
tolerance = 8 * eps(max(1,time));

for station = find(state.repairing & state.repairLeft <= tolerance)
    state.repairLeft(station) = Inf;
    state.failLeft(station) = timeToFailure(state,station);
    if state.phase(station) ~= 1 && state.phase(station) ~= 3
        state.autoOwns(station) = false;
    end
end

% Finish the task before applying a failure at the same instant.
complete = state.working & state.workLeft <= tolerance;
for station = 1:6
    if complete(station)
        state = finishWork(state,station);
    elseif state.failureClock(station) && state.failLeft(station) <= tolerance
        state.failureCount(station) = state.failureCount(station) + 1;
        state.repairLeft(station) = drawUniform(state,3,station,state.cfg.meanRepair(station),state.cfg.repairSpread(station));
    end
end

if abs(time - state.breakAt) <= tolerance
    state.onBreak = ~state.onBreak;
    if state.onBreak
        state.breakAt = state.breakAt + state.cfg.breakLength;
    else
        state.breakAt = state.breakAt + state.cfg.shiftTime - state.cfg.breakLength;
    end
end
state = settle(state);
state = schedule(state);
end

function state = finishWork(state,station)
state.workLeft(station) = Inf;
switch state.phase(station)
    case 1
        state.autoOwns(station) = false;
        state.phase(station) = 2;
        state.workLeft(station) = drawUniform(state,1,station,state.cfg.processMean(station),state.cfg.processSpread(station));
    case 2
        parts = state.partsAtStation{station};
        state.stock(parts) = state.stock(parts) - 1;
        state.phase(station) = 3;
        state.workLeft(station) = state.cfg.unloadTime;
    case 3
        state.autoOwns(station) = false;
        state.phase(station) = 4;
    case 5
        part = state.partInSupply(station);
        state.stock(part) = state.cfg.batchSize(part);
        state.resupplyCount(part) = state.resupplyCount(part) + 1;
        state.partInSupply(station) = 0;
        state.phase(station) = 0;
end
end

function state = settle(state)
% Repeat immediate transfers when loading frees a downstream rack slot.
changed = true;
while changed
    changed = false;
    for station = 6:-1:1
        if state.phase(station) ~= 4
            continue
        end
        if station == 6
            assert(state.product(station) == state.finished+1, 'Completed Gizmos must remain in FIFO order.');
            state.finished = state.finished + 1;
            state.observedFinished = state.observedFinished + (state.now > state.cfg.warmup);
        elseif state.count(station+1) < state.cfg.capacity(station+1)
            state.count(station+1) = state.count(station+1) + 1;
            state.racks(station+1,state.count(station+1)) = state.product(station);
        else
            continue
        end
        state.product(station) = 0;
        state.phase(station) = 0;
        changed = true;
    end

    if ~state.onBreak
        for station = [1 2 3 6]
            if state.phase(station) ~= 0
                continue
            end
            parts = state.partsAtStation{station};
            empty = find(state.stock(parts) == 0,1);
            if ~isempty(empty)
                part = parts(empty);
                state.phase(station) = 5;
                state.partInSupply(station) = part;
                state.workLeft(station) = state.cfg.resupplyTime(part);
            elseif state.count(station) > 0
                state = startLoading(state,station);
                changed = true;
            end
        end
    end

    for station = 4:5
        needsOperator = isfinite(state.repairLeft(station)) || state.phase(station) == 3 || ...
            (state.phase(station) == 0 && state.count(station) > 0);
        if state.autoOwns(station) || ~needsOperator
            state.requestAt(station) = Inf;
        else
            state.requestAt(station) = min(state.requestAt(station),state.now);
        end
    end

    free = state.cfg.operatorCount - nnz(state.autoOwns);
    while ~state.onBreak && free > 0
        requestTime = state.requestAt(4:5);
        if state.priorityDispatch && all(isfinite(requestTime))
            % A lower rank denotes a repair, an unload, then a load.
            rank = 3 - (state.phase(4:5) == 3);
            rank(isfinite(state.repairLeft(4:5))) = 1;
            requestTime(rank > min(rank)) = Inf;
        end
        % Within an eligible class, take the oldest request and break ties by station.
        [request,automaticIndex] = min(requestTime);
        if isinf(request)
            break
        end
        station = automaticIndex + 3;
        state.autoOwns(station) = true;
        state.requestAt(station) = Inf;
        if state.phase(station) == 0 && ~isfinite(state.repairLeft(station))
            state = startLoading(state,station);
            changed = true;
        end
        free = free - 1;
    end
end
end

function state = startLoading(state,station)
if station == 1
    state.entered = state.entered + 1;
    state.product(station) = state.entered;
else
    state.product(station) = state.racks(station,1);
    state.racks(station,:) = [state.racks(station,2:end), 0];
    state.count(station) = state.count(station) - 1;
end
state.phase(station) = 1;
state.workLeft(station) = state.cfg.loadTime;
end

function state = schedule(state)
automatic = [false false false true true false];
manual = ~automatic;
broken = isfinite(state.repairLeft);
processing = state.phase == 2;
canUseOperator = ~state.onBreak & (manual | state.autoOwns);
state.repairing = broken & canUseOperator;
state.working = ~broken & isfinite(state.workLeft) & ...
    (canUseOperator | (automatic & processing));
phases = state.phase;
state.failureClock = state.working & state.failurePhase((1:6) + 6*phases);

state.status = 3 * ones(1,6);
state.status(state.phase == 4) = 2;
state.status(isfinite(state.requestAt)) = 5;
state.status(state.repairing) = 4;
if state.onBreak
    state.status(~state.working) = 6;
end
workStatus = [7 1 8 2 9];
state.status(state.working) = workStatus(phases(state.working));

if state.now >= state.cfg.stopTime
    state.pending = state.cfg.stopTime + state.cfg.shiftTime;
    return
end
minRemaining = min([state.workLeft(state.working), state.failLeft(state.failureClock), ...
    state.repairLeft(state.repairing), Inf]);
interval = max(0,minRemaining);
state.pending = min([state.now + interval, state.breakAt, state.cfg.stopTime]);
end

function value = timeToFailure(state,station)
if isinf(state.cfg.meanFailure(station))
    value = Inf;
else
    value = -state.cfg.meanFailure(station) * log(max(realmin,rand(state.streams{6+station})));
end
end

function value = drawUniform(state,kind,station,center,spread)
value = center;
if spread ~= 0
    value = center + spread * (2 * rand(state.streams{(kind-1)*6+station}) - 1);
end
end

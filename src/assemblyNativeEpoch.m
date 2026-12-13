function [moves,loads,firstId,count,pending,values] = assemblyNativeEpoch(input,hit,reset,record)
%ASSEMBLYNATIVEEPOCH Compiled work-clock and decision actions of a Stateflow chart.
%#codegen
% Each invocation works at one SimEvents wake. Movement occurs when the
% enclosing chart sends the returned permits to the native plant.
persistent cfg state
if isempty(state) || reset
    cfg = unpack(input);
    state = initialize(cfg);
end
moves = zeros(1,6);
loads = zeros(1,6);
firstId = state.entered+1;
if reset
    [state,moves,loads] = settle(cfg,state,moves,loads);
    state = updateStatus(cfg,state);
end
while state.pending <= hit+8*eps(max(1,hit))
    state = applyElapsed(cfg,state);
    [state,moves,loads] = settle(cfg,state,moves,loads);
    state = updateStatus(cfg,state);
end
count = state.entered-firstId+1;
pending = state.pending;
values = zeros(196,1);
if record
    values = snapshot(cfg,state);
end
end

function cfg = unpack(input)
% The field order matches assemblySimEventsParameters.
cfg.seed = input(1);
cfg.replication = input(2);
cfg.capacity = reshape(input(3:8),1,6);
cfg.operators = input(9);
cfg.process = reshape(input(10:15),1,6);
cfg.processSpread = reshape(input(16:21),1,6);
cfg.load = input(22);
cfg.unload = input(23);
cfg.partStation = reshape(input(24:29),1,6);
cfg.batch = reshape(input(30:35),1,6);
cfg.supply = reshape(input(36:41),1,6);
cfg.failure = reshape(input(42:47),1,6);
cfg.repair = reshape(input(48:53),1,6);
cfg.repairSpread = reshape(input(54:59),1,6);
cfg.shift = input(60);
cfg.breakLength = input(61);
cfg.breakOffset = input(62);
cfg.initialRacks = reshape(input(63:67),1,5);
cfg.parts = reshape(input(68:73),1,6);
cfg.warmup = input(74);
cfg.stop = input(75);
cfg.failurePhases = false(6,6);
cfg.priority = input(89) ~= 0;
cfg.owner = input(90);
for phase = 1:6
    cfg.failurePhases([1 2 3 6],phase) = input(76+phase) ~= 0;
    cfg.failurePhases(4:5,phase) = input(82+phase) ~= 0;
end
end

function state = initialize(cfg)
coder.extrinsic('assemblySimEventsRandom');
state.token = 0;
state.now = 0;
state.pending = Inf;
state.onBreak = cfg.breakOffset == 0 && cfg.breakLength > 0;
state.breakAt = cfg.breakOffset;
state.phase = zeros(1,6);
state.work = inf(1,6);
state.repair = inf(1,6);
state.fail = inf(1,6);
state.refilling = zeros(1,6);
state.stock = cfg.parts;
state.racks = [cfg.capacity(1) cfg.initialRacks];
state.entered = sum(cfg.initialRacks);
state.done = 0;
state.measured = 0;
state.duration = zeros(6,6);
state.failures = zeros(1,6);
state.replenishments = zeros(1,6);
state.owners = false(1,6);
state.requests = inf(1,6);
state.working = false(1,6);
state.repairing = false(1,6);
state.failureClock = false(1,6);
state.releasePending = false(1,6);
state.status = 3*ones(1,6);
state.token = assemblySimEventsRandom('open',cfg.owner,[cfg.seed cfg.replication]);
if cfg.breakLength == 0
    state.breakAt = Inf;
elseif state.onBreak
    state.breakAt = cfg.breakLength;
end
for station = 1:6
    state.fail(station) = draw(state.token,2,station,cfg.failure(station),0);
end
end

function state = applyElapsed(cfg,state)
time = state.pending;
elapsed = time-state.now;
observed = time-max(state.now,cfg.warmup);
state.now = time;
tolerance = 8*eps(max(1,time));
complete = false(1,6);
for s = 1:6
    if observed > 0
        group = state.status(s);
        if group >= 7, group = 1; end
        state.duration(s,group) = state.duration(s,group)+observed;
    end
    if state.working(s)
        state.work(s) = state.work(s)-elapsed;
        complete(s) = state.work(s) <= tolerance;
    end
    if state.failureClock(s), state.fail(s) = state.fail(s)-elapsed; end
    if state.repairing(s)
        state.repair(s) = state.repair(s)-elapsed;
        if state.repair(s) <= tolerance
            state.repair(s) = Inf;
            state.fail(s) = draw(state.token,2,s,cfg.failure(s),0);
            if state.phase(s) ~= 1 && state.phase(s) ~= 3, state.owners(s) = false; end
        end
    end
end
for s = 1:6
    if complete(s)
        state = finishPhase(cfg,state,s);
    elseif state.failureClock(s) && state.fail(s) <= tolerance
        state.failures(s) = state.failures(s)+1;
        state.repair(s) = draw(state.token,3,s,cfg.repair(s),cfg.repairSpread(s));
    end
end
if abs(time-state.breakAt) <= tolerance
    state.onBreak = ~state.onBreak;
    if state.onBreak
        state.breakAt = state.breakAt+cfg.breakLength;
    else
        state.breakAt = state.breakAt+cfg.shift-cfg.breakLength;
    end
end
end

function state = finishPhase(cfg,state,station)
state.work(station) = Inf;
switch state.phase(station)
    case 1
        state.owners(station) = false;
        state.phase(station) = 2;
        state.work(station) = draw(state.token,1,station,cfg.process(station),cfg.processSpread(station));
    case 2
        for part = 1:6
            if cfg.partStation(part) == station, state.stock(part) = state.stock(part)-1; end
        end
        state.phase(station) = 3;
        state.work(station) = cfg.unload;
    case 3
        state.owners(station) = false;
        state.phase(station) = 4;
    case 5
        part = state.refilling(station);
        state.stock(part) = cfg.batch(part);
        state.replenishments(part) = state.replenishments(part)+1;
        state.refilling(station) = 0;
        state.phase(station) = 0;
end
end

function [state,moves,loads] = settle(cfg,state,moves,loads)
changed = true;
while changed
    changed = false;
    for s = 6:-1:1
        if state.phase(s) ~= 4, continue; end
        if ~state.releasePending(s)
            moves(s) = moves(s)+1;
            state.releasePending(s) = true;
        end
        if s == 6
            state.done = state.done+1;
            state.measured = state.measured+(state.now > cfg.warmup);
        elseif state.racks(s+1) < cfg.capacity(s+1)
            state.racks(s+1) = state.racks(s+1)+1;
        else
            continue
        end
        state.phase(s) = 0;
        state.releasePending(s) = false;
        changed = true;
    end
    if ~state.onBreak
        for s = [1 2 3 6]
            if state.phase(s) ~= 0, continue; end
            part = 0;
            for p = 1:6
                if cfg.partStation(p) == s && state.stock(p) == 0
                    part = p;
                    break
                end
            end
            if part > 0
                state.phase(s) = 5;
                state.refilling(s) = part;
                state.work(s) = cfg.supply(part);
            elseif state.racks(s) > 0
                state = startLoad(cfg,state,s);
                loads(s) = loads(s)+1;
                changed = true;
            end
        end
    end
    for s = 4:5
        need = isfinite(state.repair(s)) || state.phase(s) == 3 || ...
            (state.phase(s) == 0 && state.racks(s) > 0);
        if state.owners(s) || ~need
            state.requests(s) = Inf;
        else
            state.requests(s) = min(state.requests(s),state.now);
        end
    end
    free = cfg.operators-nnz(state.owners);
    while ~state.onBreak && free > 0
        station = chooseOperatorRequest(cfg,state);
        if station == 0, break; end
        state.owners(station) = true;
        state.requests(station) = Inf;
        if state.phase(station) == 0 && ~isfinite(state.repair(station))
            state = startLoad(cfg,state,station);
            loads(station) = loads(station)+1;
            changed = true;
        end
        free = free-1;
    end
end
end

function station = chooseOperatorRequest(cfg,state)
times = state.requests(4:5);
if cfg.priority && all(isfinite(times))
    rank = 3-double(state.phase(4:5) == 3);
    for i = 1:2
        if isfinite(state.repair(i+3)), rank(i) = 1; end
    end
    if rank(1) < rank(2), times(2) = Inf; end
    if rank(2) < rank(1), times(1) = Inf; end
end
[oldest,i] = min(times);
station = 0;
if isfinite(oldest), station = i+3; end
end

function state = startLoad(cfg,state,station)
if station == 1
    state.entered = state.entered+1;
else
    state.racks(station) = state.racks(station)-1;
end
state.phase(station) = 1;
state.work(station) = cfg.load;
end

function state = updateStatus(cfg,state)
workStatus = [7 1 8 2 9];
next = Inf;
for s = 1:6
    automatic = s == 4 || s == 5;
    available = ~state.onBreak && (~automatic || state.owners(s));
    broken = isfinite(state.repair(s));
    state.repairing(s) = broken && available;
    state.working(s) = ~broken && isfinite(state.work(s)) && ...
        (available || (automatic && state.phase(s) == 2));
    state.failureClock(s) = state.working(s) && cfg.failurePhases(s,state.phase(s)+1);
    status = 3;
    if state.phase(s) == 4, status = 2; end
    if isfinite(state.requests(s)), status = 5; end
    if state.repairing(s)
        status = 4;
        next = min(next,state.repair(s));
    end
    if state.onBreak, status = 6; end
    if state.working(s)
        status = workStatus(state.phase(s));
        next = min(next,state.work(s));
    end
    if state.failureClock(s), next = min(next,state.fail(s)); end
    state.status(s) = status;
end
state.pending = min([state.now+max(0,next),state.breakAt,cfg.stop]);
if state.now >= cfg.stop, state.pending = Inf; end
end

function v = snapshot(cfg,state)
v = zeros(196,1);
v(1:21) = [state.done,state.racks,state.status,cfg.capacity,cfg.operators,state.measured]';
v(28:76) = [state.entered,reshape(state.duration,1,36),state.failures,state.replenishments]';
last = state.done;
slots = max([4 cfg.capacity]);
for s = 6:-1:1
    if state.phase(s) >= 1 && state.phase(s) <= 4
        last = last+1;
        v(21+s) = last;
    end
    if s > 1
        for i = 1:state.racks(s)
            last = last+1;
            v(76+(s-1)*slots+i) = last;
        end
    end
end
assert(last == state.entered);
end

function value = draw(token,kind,station,center,spread)
coder.extrinsic('assemblySimEventsRandom');
value = center;
if (kind == 2 && isfinite(center)) || spread ~= 0
    value = assemblySimEventsRandom('draw',token,[kind,station,center,spread]);
end
end

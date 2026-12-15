function [priorityTrace, priorityConfig] = verifyAssemblyDispatch(runModel)
%VERIFYASSEMBLYDISPATCH Check contention and breaks through a model runner.
arguments
    runModel (1,1) function_handle = @runAssemblyModel
end
cfg = assemblyConfig(1,13519,1);
cfg.warmup = 0;
cfg.measurement = 180;
cfg.processSpread(:) = 0;
cfg.processMean([1 2 3 6]) = 200;
cfg.meanFailure(:) = Inf;
cfg.initialBuffer = [0 0 2 1 0];
cfg.breakOffset = 50;
cfg.breakLength = 40;
cfg = validateAssemblyConfig(cfg);

legacy = runModel(rmfield(cfg,'dispatchPolicy'));
fifo = runModel(cfg);
assert(isequal(legacy.time,fifo.time) && isequal(legacy.signals.values,fifo.signals.values), ...
    'A legacy configuration must use FIFO.');
assert(isequal(autoStatus(fifo,0),[7 5]),'Equal request times should favor S4.');
assert(isequal(autoStatus(fifo,90),[7 5]),'FIFO should accept the older S4 load at break end.');

priorityConfig = cfg;
priorityConfig.dispatchPolicy = "repair-unload-load";
priorityConfig = validateAssemblyConfig(priorityConfig);
priorityTrace = runModel(priorityConfig);
assert(isequal(autoStatus(priorityTrace,0),[7 5]), ...
    'Equal request times within a class should favor S4.');
assert(isequal(autoStatus(priorityTrace,90),[5 8]), ...
    'The S5 unload must precede the older S4 load.');
checkBreakAndOperator(fifo,cfg);
checkBreakAndOperator(priorityTrace,priorityConfig);
fprintf('PASS at 90 s: FIFO loads S4, class priority unloads S5, exclusivity holds.\n');

% At t=53 the S4 load has 7 s left. S5 requests an unload during lunch.
resume = priorityConfig;
resume.breakOffset = 53;
resume = validateAssemblyConfig(resume);
pausedLoad = runModel(resume);
assert(isequal(autoStatus(pausedLoad,93),[7 5]) && ...
    isequal(autoStatus(pausedLoad,100),[1 8]), ...
    'The held load must finish its remaining 7 s before the waiting unload.');
checkBreakAndOperator(pausedLoad,resume);
fprintf('PASS interrupted S4 load resumes at 93 s and releases the operator at 100 s.\n');

% Force the first S5 failure after loading and 30 s of processing (near t=50, during lunch).
repair = cfg;
repair.initialBuffer(3) = 1;
repair.breakOffset = 35;
repair.breakLength = 50;
streams = RandStream.create('mrg32k3a','NumStreams',18,'Seed',repair.seed,'CellOutput',true);
streams{11}.Substream = repair.replication;
repair.meanFailure(5) = -40/log(rand(streams{11}));
repair.meanRepair(5) = 20;
repair.repairSpread(5) = 0;
repairFifo = runModel(repair);
repair.dispatchPolicy = "repair-unload-load";
repair = validateAssemblyConfig(repair);
repairPriority = runModel(repair);
assert(isequal(autoStatus(repairFifo,85),[8 5]) && ...
    isequal(autoStatus(repairPriority,85),[5 4]), ...
    'Repair priority must precede the older unload at break end.');
atRepair = repairPriority.signals.values(repairPriority.time == 85,:);
afterRepair = repairPriority.signals.values(repairPriority.time == 105,:);
assert(atRepair(69) == 1 && atRepair(26) > 0 && isequal(autoStatus(repairPriority,105),[8 1]) ...
    && atRepair(26) == afterRepair(26),'S5 must resume the same Gizmo after its repair.');
checkBreakAndOperator(repairFifo,repair);
checkBreakAndOperator(repairPriority,repair);
fprintf('PASS at 85 s: S5 repair precedes S4 unload; S5 resumes the same Gizmo at 105 s.\n');

invalid = cfg;
invalid.dispatchPolicy = "shortest-job";
try
    validateAssemblyConfig(invalid);
catch issue
    assert(strcmp(issue.identifier,'Assembly:InvalidDispatchPolicy'), ...
        'Invalid dispatch must receive a configuration error.');
    fprintf('PASS invalid dispatch configuration rejected.\n');
    return
end
error('Gizmo:InvalidPolicyAccepted','Dispatch validation accepted an unsupported policy.');
end

function status = autoStatus(trace,time)
row = find(trace.time <= time,1,'last');
status = trace.signals.values(row,11:12);
end

function checkBreakAndOperator(trace,cfg)
usingOperator = ismember(trace.signals.values(:,11:12),[4 7 8]);
isBreak = trace.time >= cfg.breakOffset & trace.time < cfg.breakOffset+cfg.breakLength;
assert(all(sum(usingOperator,2) <= cfg.operatorCount) && ~any(usingOperator(isBreak,:),'all'), ...
    'Automatic-station operator exclusive ownership and break rules must hold.');
end

function config = validateAssemblyConfig(config)
%VALIDATEASSEMBLYCONFIG Check editable parameters and compute the run horizon.
arguments
    config (1,1) struct
end

scalarRules = {
    'policy', 'book preset', {'integer','>=',1,'<=',64}
    'seed', 'random seed', {'integer','>=',0,'<=',4294967295}
    'replication', 'replication index', {'integer','positive','<=',flintmax}
    'operatorCount', 'automatic station operators', {'integer','>=',1,'<=',2}
    'loadTime', 'loading time', {'finite','nonnegative'}
    'unloadTime', 'unloading time', {'finite','nonnegative'}
    'shiftTime', 'shift duration', {'finite','positive'}
    'breakLength', 'break duration', {'finite','nonnegative'}
    'breakOffset', 'break start', {'nonnan','nonnegative'}
    'warmup', 'warm-up duration', {'finite','nonnegative'}
    'measurement', 'observation duration', {'finite','positive'}
    'outputInterval', 'output interval', {'finite','nonnegative'}
    };
for k = 1:size(scalarRules,1)
    field = scalarRules{k,1};
    value = requiredValue(config,field);
    validateattributes(value,{'numeric'},[{'real','scalar'},scalarRules{k,3}], ...
        mfilename,scalarRules{k,2});
    config.(field) = double(value);
end

vectorRules = {
    'capacity', 'input rack capacities', 6, {'integer','>=',1,'<=',20}
    'initialBuffer', 'initial rack contents', 5, {'integer','nonnegative'}
    'processMean', 'mean processing times', 6, {'finite','positive'}
    'processSpread', 'processing half-ranges', 6, {'finite','nonnegative'}
    'meanFailure', 'mean times to failure', 6, {'nonnan','positive'}
    'meanRepair', 'mean repair times', 6, {'finite','nonnegative'}
    'repairSpread', 'repair half-ranges', 6, {'finite','nonnegative'}
    'partStation', 'component station assignments', 6, {'integer'}
    'batchSize', 'replenishment batch sizes', 6, {'integer','positive','<=',flintmax}
    'initialParts', 'initial component stock', 6, {'integer','nonnegative'}
    'resupplyTime', 'component replenishment times', 6, {'finite','nonnegative'}
    };
for k = 1:size(vectorRules,1)
    field = vectorRules{k,1};
    value = requiredValue(config,field);
    validateattributes(value,{'numeric'},[{'real','vector','numel',vectorRules{k,3}},vectorRules{k,4}], ...
        mfilename,vectorRules{k,2});
    config.(field) = double(reshape(value,1,[]));
end

station = find(config.initialBuffer > config.capacity(2:6),1) + 1;
if ~isempty(station)
    error('Assembly:InitialBufferExceedsCapacity', ...
        'Initial gizmos in rack S%d must fit its capacity of %d.',station,config.capacity(station));
end
station = find(config.processSpread >= config.processMean,1);
if ~isempty(station)
    error('Assembly:InvalidProcessingRange', ...
        'Station S%d must have a processing half-range below its mean.',station);
end
station = find(config.repairSpread > config.meanRepair,1);
if ~isempty(station)
    error('Assembly:InvalidRepairRange', ...
        'Station S%d must have a repair half-range at or below its mean.',station);
end
part = find(~ismember(config.partStation,[1 2 3 6]),1);
if ~isempty(part)
    error('Assembly:InvalidPartStation', ...
        'Component %s must be assigned to a manual station (1, 2, 3, or 6).',char('A'+part-1));
end
part = find(config.initialParts > config.batchSize,1);
if ~isempty(part)
    error('Assembly:InitialStockExceedsBatch', ...
        'Initial stock for component %s must fit its batch of %d.',char('A'+part-1),config.batchSize(part));
end

config.manualFailurePhases = checkedPhases(config,'manualFailurePhases',[1 2 3 5],'manual');
config.autoFailurePhases = checkedPhases(config,'autoFailurePhases',[1 2 3],'automatic');
config.dispatchPolicy = assemblyDispatchPolicy(config);

if config.breakLength == 0 || isinf(config.breakOffset)
    config.breakLength = 0;
    config.breakOffset = Inf;
elseif config.breakLength >= config.shiftTime || config.breakOffset > config.shiftTime-config.breakLength
    error('Assembly:BreakOutsideShift','The break must fit inside the shift and leave working time.');
end

config.stopTime = config.warmup + config.measurement;
if ~isfinite(config.stopTime) || config.stopTime <= config.warmup
    error('Assembly:InvalidRunHorizon','The observation must add a positive duration to the warm-up.');
end
end

function value = requiredValue(config,field)
if ~isfield(config,field)
    error('Assembly:MissingConfigField','The configuration is missing %s.',field);
end
value = config.(field);
end

function phases = checkedPhases(config,field,allowed,group)
phases = requiredValue(config,field);
if ~isnumeric(phases) || ~isreal(phases) || (~isempty(phases) && ~isvector(phases)) || ...
        any(~ismember(phases,allowed))
    error('Assembly:InvalidFailurePhase','Select valid working phases for %s stations.',group);
end
phases = unique(double(reshape(phases,1,[])),'stable');
end

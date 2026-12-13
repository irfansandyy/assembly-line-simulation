function result = assemblySimEventsParameters(input)
%ASSEMBLYSIMEVENTSPARAMETERS Transport configuration through a numeric port.
% Racks and solver settings also reference the original Model Workspace cfg.
arguments
    input (1,1) struct
end
fields = {
    'seed', 1
    'replication', 1
    'capacity', 6
    'operatorCount', 1
    'processMean', 6
    'processSpread', 6
    'loadTime', 1
    'unloadTime', 1
    'partStation', 6
    'batchSize', 6
    'resupplyTime', 6
    'meanFailure', 6
    'meanRepair', 6
    'repairSpread', 6
    'shiftTime', 1
    'breakLength', 1
    'breakOffset', 1
    'initialBuffer', 5
    'initialParts', 6
    'warmup', 1
    'stopTime', 1
    'outputInterval', 1
    'manualFailureMask', 6
    'autoFailureMask', 6
    'priorityDispatch', 1
    };
input.manualFailureMask = double(ismember(0:5,input.manualFailurePhases));
input.autoFailureMask = double(ismember(0:5,input.autoFailurePhases));
input.priorityDispatch = double(assemblyDispatchPolicy(input) == "repair-unload-load");
result = zeros(1,sum(cell2mat(fields(:,2))));
start = 1;
for row = 1:size(fields,1)
    name = fields{row,1};
    index = start:start+fields{row,2}-1;
    result(index) = input.(name);
    start = index(end)+1;
end
end

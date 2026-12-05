function data = runWarmupDiagnostics(replicationCount)
%RUNWARMUPDIAGNOSTICS Save independent equal-width observations for Welch plots.
arguments
    replicationCount (1,1) double {mustBeInteger,mustBePositive} = 20
end
config = assemblyConfig(1,470019);
config.warmup = 0;
config.stopTime = config.shiftTime;
intervalSeconds = 60;
timeSeconds = (intervalSeconds:intervalSeconds:config.stopTime).';
completedCounts = zeros(numel(timeSeconds), replicationCount);
meanWip = zeros(size(completedCounts));
for replication = 1:replicationCount
    config.replication = replication;
    trace = runAssemblyModel(config);
    [completedCounts(:,replication), meanWip(:,replication)] = ...
        binAssemblyTrace(trace,timeSeconds,intervalSeconds);
end
breakStartSeconds = config.breakOffset;
breakEndSeconds = breakStartSeconds + config.breakLength;
referenceWarmupSeconds = assemblyConfig().warmup;
data = struct('timeSeconds',timeSeconds,'completedCounts',completedCounts, ...
    'meanWip',meanWip,'intervalSeconds',intervalSeconds, ...
    'breakStartSeconds',breakStartSeconds,'breakEndSeconds',breakEndSeconds, ...
    'referenceWarmupSeconds',referenceWarmupSeconds,'seed',config.seed);
folder = fullfile(assemblyProjectRoot(),'results','diagnostics');
if ~isfolder(folder)
    mkdir(folder);
end
save(fullfile(folder,'warmup_diagnostics.mat'),'-struct','data');
fprintf('Saved %d one-shift Simulink replications for warmup diagnostics.\n',replicationCount);
end

function [counts,meanWip] = binAssemblyTrace(trace,ends,intervalSeconds)
% Integrate the previous event's WIP over [t_i,t_(i+1)) and split at bin edges.
time = trace.time(:);
values = trace.signals.values;
completion = values(:,1);
wip = sum(values(:,3:7),2) + sum(values(:,22:27) > 0,2);
area = [0; cumsum(wip(1:end-1).*diff(time))];
allEdges = [0;ends];
areaAtEdges = interp1(time,area,allEdges,'linear');
completedAtEdges = interp1(time,completion,allEdges,'previous');
counts = diff(completedAtEdges);
meanWip = diff(areaAtEdges)./intervalSeconds;
assert(sum(counts) == completion(end)-completion(1) && all(meanWip >= 0), ...
    'Assembly:InvalidDiagnosticBuckets','The diagnostic buckets must preserve output and WIP.');
end

function cfg = assemblyConfig(policy, seed, replication)
%ASSEMBLY_CONFIG Define a configuration from the 64 cases in Banks section 13.5.
% Bits 1 through 5 add one slot to each of the inbound racks S2 through S6.
% Bit 6 assigns a separate operator to each automatic station.
arguments
    policy (1,1) double {mustBeInteger,mustBeInRange(policy,1,64)} = 1
    seed (1,1) double {mustBeInteger,mustBeInRange(seed,0,4294967295)} = 13519
    replication (1,1) double {mustBeInteger,mustBePositive} = 1
end

cfg.policy = policy;
cfg.seed = seed;
cfg.replication = replication;
cfg.capacity = [4 2 2 2 1 2];
cfg.capacity(2:6) = cfg.capacity(2:6) + double(bitget(uint8(policy-1), 1:5));
cfg.operatorCount = 1 + double(bitget(uint8(policy-1), 6));
cfg.dispatchPolicy = "fifo";
cfg.processMean = [40 38 38 35 35 40];
cfg.processSpread = [2 2 2 0 0 2];
cfg.loadTime = 10;
cfg.unloadTime = 5;
cfg.partStation = [1 1 2 2 3 6];
cfg.batchSize = [15 10 8 14 25 32];
cfg.resupplyTime = [10 15 20 15 30 30];
cfg.meanFailure = 60 .* [36 4.5 27 9 18 Inf];
cfg.meanRepair = 60 .* [4 .5 3 1 2 0];
cfg.repairSpread = 60 .* [1 .1 1 .5 1 0];
cfg.shiftTime = 8 * 3600;
cfg.breakLength = 30 * 60;
cfg.breakOffset = 4 * 3600;
cfg.initialBuffer = zeros(1,5);
cfg.initialParts = cfg.batchSize;
cfg.manualFailurePhases = [1 2 3 5];
cfg.autoFailurePhases = [1 2 3];
cfg.warmup = 2 * 3600;
cfg.measurement = 5 * 24 * 3600;
cfg.stopTime = cfg.warmup + cfg.measurement;
cfg.outputInterval = 0;
end

function [cfg,label] = assemblyScenario(slot,session)
%ASSEMBLYSCENARIO Presentation order is independent of book policy bits.
arguments
    slot (1,1) double {mustBeInteger,mustBeBetween(slot,1,64)}
    session = []
end
order = [1 8 2:7 9:64];
policy = order(slot);
cfg = assemblyConfig(policy,13519,1);
if ~isempty(session)
    for field = ["seed","replication","warmup","measurement"]
        cfg.(field)=session.(field);
    end
end
cfg=validateAssemblyConfig(cfg);
switch policy
    case 1
        name="Baseline SimEvents";
    case 8
        name="Improvement S2, S3, S4";
    case 44
        name="Banks Table 7 (row 5)";
    otherwise
        name="Banks "+policy;
end
label=string(sprintf('%02d   %s   |   %s   ·   %d op',slot,name,mat2str(cfg.capacity),cfg.operatorCount));
end

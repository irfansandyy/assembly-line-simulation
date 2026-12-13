function [cfg,label] = assemblyScenario(slot,session)
%ASSEMBLYSCENARIO Presentation order is independent of book policy bits.
arguments
    slot (1,1) double {mustBeInteger,mustBeBetween(slot,1,66)}
    session = []
end
policy = slot-1;
if ismember(slot,[1 2 66]), policy=1; end
cfg = assemblyConfig(policy,13519,1);
if slot==2 || slot==66, cfg.autoFailurePhases=[1 2 3]; end
if slot==2, cfg.capacity(2)=6; end
if ~isempty(session)
    for field = ["seed","replication","warmup","measurement"]
        cfg.(field)=session.(field);
    end
end
cfg=validateAssemblyConfig(cfg);
switch slot
    case 1
        name="Jerry Banks Baseline";
    case 2
        name="Improved Rak S2 Enam Slot";
    case 66
        name="Baseline audit FIFO";
    case 45
        name="Banks Table 7";
    otherwise
        name="Book";
end
label=string(sprintf('%02d   %s   |   P%d   ·   %s   ·   %d op',slot,name,policy,mat2str(cfg.capacity),cfg.operatorCount));
end

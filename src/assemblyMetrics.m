function stats = assemblyMetrics(t,x,cfg,clock)
%ASSEMBLYMETRICS Integrate the left state through the visible playback clock.
assert(~isempty(t) && t(1)==0 && all(diff(t)>0) && t(end)<=clock);
racks=x(:,2:7);
queued=sum(racks(:,2:6),2);
active=sum(x(:,22:27)>0,2);
wip=queued+active;
assert(all(x(:,28)-x(:,1)==wip) && all(racks>=0 & racks<=cfg.capacity,'all') ...
    && all(x(:,14:19)==cfg.capacity,'all') && all(x(:,20)==cfg.operatorCount) ...
    && all(ismember(x(:,8:13),1:9),'all'),'Assembly:Balance','Invalid event state or Gizmo balance.');
observed=max(0,clock-cfg.warmup);
dt=diff(max([t;clock],cfg.warmup));
seconds=reshape(x(end,29:64),6,6);
status=x(end,8:13);
status(status>=7)=1;
idx=sub2ind([6 6],1:6,status);
% Solver wake-ups may repeat a settled snapshot without advancing the
% Stateflow accumulators. The current status spans the entire unposted tail.
covered=sum(seconds,2);
assert(all(covered>=0 & covered<=max(0,t(end)-cfg.warmup)+1e-5) && ...
    max(covered)-min(covered)<1e-5,'Assembly:Duration','Inconsistent duration coverage.');
if clock==cfg.stopTime
    assert(all(abs(covered-observed)<1e-5),'Assembly:Duration','Incomplete final durations.');
else
    seconds(idx)=seconds(idx)+max(0,observed-covered)';
end
stats.Seconds=seconds;
stats.Wip=wip;
stats.Queued=queued;
stats.Active=active;
stats.Peaks=max(racks,[],1);
stats.Rate=NaN;
stats.MeanWip=NaN;
stats.Shares=nan(6);
if observed>0
    stats.Rate=x(end,21)*cfg.shiftTime/observed;
    stats.MeanWip=dot(wip,dt)/observed;
    stats.Shares=100*seconds/observed;
end
end

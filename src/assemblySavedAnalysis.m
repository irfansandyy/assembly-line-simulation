function data=assemblySavedAnalysis(root)
%ASSEMBLYSAVEDANALYSIS Read the independent confirmation only.
if nargin<1, root=assemblyProjectRoot(); end
audit=fullfile(root,'results','audited','confirmation');
read=@(p)readtable(p,'TextType','string','Delimiter',',');
a=read(fullfile(audit,'baseline.csv'));
b=read(fullfile(audit,'improvement.csv'));
keys=["Seed","Replication","WarmupSeconds","ObservationSeconds","ShiftsObserved"];
a=sortrows(a,keys);
b=sortrows(b,keys);
assert(isequal(a(:,keys),b(:,keys)) && numel(unique(a.Replication))==height(a));
for k=1:2
    names=["baseline","improvement"];
    rows={a,b}; run=rows{k};
    saved=load(fullfile(audit,names(k)+"_configs.mat"));
    assert(isequal(run.Replication,(101:110)') && all(run.Seed==13519 & ...
        run.WarmupSeconds==7200 & run.ObservationSeconds==432000 & run.ShiftsObserved==15 & ...
        run.ConservationError==0 & run.AutoOperators==1 & abs(run.GizmosPerShift-run.MeasuredCompleted/15)<1e-9));
    for r=1:10
        cfg=assemblyScenario(k);
        cfg.replication=r+100;
        assert(isequaln(saved.configs(r),cfg) && run.Preset(r)==cfg.policy && ...
            isequal(run{r,"S"+(1:6)+"_Capacity"},cfg.capacity));
    end
    assert(max(abs(run{:,saved.statusColumns}-saved.statusSeconds/4320),[],'all')<1e-8);
end
data.Runs={a,b};
data.ID=a.Replication;
data.Values=[a.GizmosPerShift b.GizmosPerShift];
data.Gain=diff(data.Values,1,2);
data.Wip=[a.MeanWip b.MeanWip];
data.CI=[assemblyInterval(data.Values(:,1));assemblyInterval(data.Values(:,2));assemblyInterval(data.Gain)];
data.WipCI=[assemblyInterval(data.Wip(:,1));assemblyInterval(data.Wip(:,2))];
fields="S"+(1:6)'+"_"+["Busy","Blocked","Starved","Repair","WaitingForOperator","Break"];
data.Status=cat(3,reshape(mean(a{:,fields(:)}),6,6),reshape(mean(b{:,fields(:)}),6,6));
end

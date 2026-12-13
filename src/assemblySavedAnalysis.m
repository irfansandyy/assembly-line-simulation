function data=assemblySavedAnalysis()
%ASSEMBLYSAVEDANALYSIS Read historical data, verify the pairing, recompute intervals.
root=assemblyProjectRoot();
migration=fullfile(root,'outputs','simevents_migration');
audit=fullfile(migration,'audit');
if ~isfile(fullfile(audit,'confirm_improved.csv')), audit=fullfile(root,'results','gizmo_audit'); end
read=@(p)readtable(p,'TextType','string','Delimiter',',');
a=read(fullfile(audit,'confirm_audited_fifo.csv'));
b=read(fullfile(audit,'confirm_improved.csv'));
keys=["Seed","Replication","WarmupSeconds","ObservationSeconds","ShiftsObserved"];
a=sortrows(a,keys);
b=sortrows(b,keys);
assert(isequal(a(:,keys),b(:,keys)) && numel(unique(a.Replication))==height(a));
data.ID=a.Replication;
data.Values=[a.GizmosPerShift b.GizmosPerShift];
data.Gain=diff(data.Values,1,2);
data.Wip=[a.MeanWip b.MeanWip];
data.CI=[assemblyInterval(data.Values(:,1));assemblyInterval(data.Values(:,2));assemblyInterval(data.Gain)];
data.WipCI=[assemblyInterval(data.Wip(:,1));assemblyInterval(data.Wip(:,2))];
fields="S"+(1:6)'+"_"+["Busy","Blocked","Starved","Repair","WaitingForOperator","Break"];
data.Status=cat(3,reshape(mean(a{:,fields(:)}),6,6),reshape(mean(b{:,fields(:)}),6,6));
end

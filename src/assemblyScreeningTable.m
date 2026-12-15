function t=assemblyScreeningTable(run)
% Keep the same replication schema for native and verified screening runs.
t=removevars(run,intersect(["Scenario","Snapshots"],string(run.Properties.VariableNames)));
t=renamevars(t,["Preset","S"+(2:6)+"_Capacity"],["Configuration","Buffer"+(2:6)]);
end

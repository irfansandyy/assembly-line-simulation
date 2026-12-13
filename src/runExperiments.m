function runExperiments(configurations,options)
%RUNEXPERIMENTS Run Banks's ten paired replications per configuration.
arguments
    configurations (1,:) double {mustBeInteger,mustBeInRange(configurations,1,64)} = 1:64
    options.DataFolder (1,1) string = fullfile(assemblyProjectRoot(),'outputs','simevents_migration','experiments')
    options.RunModel (1,1) function_handle = @runAssemblyModel
end
folder = options.DataFolder;
replicationFolder = fullfile(folder,'replications');
if ~isfolder(replicationFolder)
    mkdir(replicationFolder);
end
categories = ["Busy","Blocked","Starved","Repair","WaitingForOperator","Break"];
for configuration = unique(configurations,'stable')
    percent = zeros(10,6,6);
    throughput = zeros(10,1);
    for replication = 1:10
        cfg = assemblyConfig(configuration,13519,replication);
        keepTrace = configuration == 1 && replication == 1;
        trace = options.RunModel(cfg,keepTrace);
        final = trace.signals.values(end,:);
        assert(final(20) == cfg.operatorCount && isequal(final(14:19),cfg.capacity), ...
            'Simulink did not use the requested configuration.');
        assert(final(28) == final(1)+sum(final(3:7))+nnz(final(22:27)), ...
            'The Gizmo population did not balance.');
        seconds = reshape(final(29:64),6,6);
        assert(all(abs(sum(seconds,2)-cfg.measurement) < 1e-4), ...
            'Station state durations must cover the observation horizon.');
        percent(replication,:,:) = 100 .* seconds ./ cfg.measurement;
        throughput(replication) = final(21) / (cfg.measurement/cfg.shiftTime);
        if keepTrace
            save(fullfile(folder,'baseline_trace.mat'),'trace','cfg','-v7');
        end
    end
    result = table(repmat(configuration,10,1),(1:10)',throughput, ...
        'VariableNames',{'Configuration','Replication','GizmosPerShift'});
    for category = 1:numel(categories)
        for station = 1:6
            field = sprintf('S%d_%s',station,categories(category));
            result.(field) = percent(:,station,category);
        end
    end
    destination = fullfile(replicationFolder,sprintf('replication_%02d.csv',configuration));
    temporary = [tempname(replicationFolder) '.csv'];
    writetable(result,temporary,'Delimiter',',');
    movefile(temporary,destination,'f');
    fprintf('Configuration %02d, ten replications, mean %.2f Gizmos per shift.\n', ...
        configuration,mean(throughput));
end
end

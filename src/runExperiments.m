function runExperiments(configurations,options)
%RUNEXPERIMENTS Run Banks's ten paired replications per configuration.
arguments
    configurations (1,:) double {mustBeInteger,mustBeInRange(configurations,1,64)} = 1:64
    options.DataFolder (1,1) string = fullfile(assemblyProjectRoot(),'results','audited','screening')
    options.RunModel (1,1) function_handle = @runAssemblyModel
end
folder = options.DataFolder;
replicationFolder = fullfile(folder,'replications');
if ~isfolder(replicationFolder)
    mkdir(replicationFolder);
end
for configuration = unique(configurations,'stable')
    label=compose("policy%02d",configuration);
    run=runGizmoAuditCase(label,assemblyConfig(configuration),1:10, ...
        DataFolder=folder,SaveFirstTrace=ismember(configuration,[1 8]),RunModel=options.RunModel);
    if configuration==8
        copyfile(fullfile(folder,label+"_first_trace.mat"),fullfile(folder,'improvement_trace.mat'));
    end
    if configuration==1
        copyfile(fullfile(folder,label+"_first_trace.mat"),fullfile(folder,'baseline_trace.mat'));
    end
    result=assemblyScreeningTable(run);
    destination = fullfile(replicationFolder,sprintf('replication_%02d.csv',configuration));
    temporary = [tempname(replicationFolder) '.csv'];
    writetable(result,temporary,'Delimiter',',');
    movefile(temporary,destination,'f');
    fprintf('Configuration %02d, ten replications, mean %.2f Gizmos per shift.\n', ...
        configuration,mean(result.GizmosPerShift));
end
end

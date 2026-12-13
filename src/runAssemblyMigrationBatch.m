function runAssemblyMigrationBatch(job,firstPreset,lastPreset)
%RUNASSEMBLYMIGRATIONBATCH Run an isolated native experiment checkpoint job.
arguments
    job (1,1) string {mustBeMember(job,["historical","screening","dispatch","welch"])}
    firstPreset (1,1) double {mustBeInteger,mustBeInRange(firstPreset,1,64)} = 1
    lastPreset (1,1) double {mustBeInteger,mustBeInRange(lastPreset,1,64)} = 64
end
assert(lastPreset >= firstPreset);
root = assemblyProjectRoot();
evidence = fullfile(root,'outputs','simevents_migration');
jobName = job;
if ismember(job,["historical","screening"]), jobName = job+"_"+firstPreset+"_"+lastPreset; end
folder = fullfile(evidence,'batches',jobName);
if ~isfolder(folder), mkdir(folder); end
fileGen = Simulink.fileGenControl('getConfig');
cleanup = onCleanup(@() Simulink.fileGenControl('setConfig','config',fileGen));
Simulink.fileGenControl('set','CacheFolder',folder,'CodeGenFolder',folder,'createDir',true);
assert(all(cellfun(@(feature) license('test',feature)==1,{'SIMULINK','SimEvents','Stateflow'})), ...
    'Assembly:NativeBatchLicense','The batch process requires Simulink, SimEvents and Stateflow.');
runModel = @(cfg,varargin) runAssemblySimEvents(cfg,varargin{:},Model="assembly_line_simevents_fast");
fprintf('START %s using %s.\n',jobName,version);
switch job
    case "historical"
        verifyAssemblySimEventsExperiments(job,firstPreset:lastPreset,RunModel=runModel);
    case "screening"
        verifyAssemblySimEventsExperiments(job,RunModel=runModel,ScreeningCases=firstPreset:lastPreset);
    otherwise
        verifyAssemblySimEventsExperiments(job,RunModel=runModel);
end
writelines("PASS "+jobName,fullfile(folder,'passed.txt'));
fprintf('PASS %s.\n',jobName);
end

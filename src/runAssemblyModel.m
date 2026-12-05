function [trace, output] = runAssemblyModel(config, recordEvents)
%RUNASSEMBLYMODEL Run Simulink with a per-run configuration override.
arguments
    config (1,1) struct = assemblyConfig()
    recordEvents (1,1) logical = true
end
model = 'assembly_line';
load_system(fullfile(assemblyProjectRoot(),[model '.slx']));
input = Simulink.SimulationInput(model);
if ~recordEvents
    config.outputInterval = config.stopTime;
    input = input.setBlockParameter([model '/Event Log'],'MaxDataPoints','1');
end
input = input.setVariable('cfg',config,'Workspace',model);
output = sim(input);
trace = output.assemblyLog;
assert(abs(trace.time(end)-config.stopTime) < 1e-7, ...
    'Assembly:IncompleteSimulation','Simulink stopped before the requested horizon.');
end

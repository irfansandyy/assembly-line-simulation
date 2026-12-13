function [trace, output] = runAssemblyModel(config, recordEvents)
%RUNASSEMBLYMODEL Run the production SimEvents line with an optional full log.
arguments
    config (1,1) struct = assemblyConfig()
    recordEvents (1,1) logical = true
end
[trace,output] = runAssemblySimEvents(config,recordEvents,Model="assembly_line");
end

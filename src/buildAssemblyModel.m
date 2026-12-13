function modelFile = buildAssemblyModel(config)
%BUILDASSEMBLYMODEL Rebuild the production SimEvents and Stateflow model.
arguments
    config (1,1) struct = assemblyConfig()
end
modelFile = buildAssemblySimEvents(config,Model="assembly_line");
end

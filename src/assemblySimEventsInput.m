function [input,model] = assemblySimEventsInput(config,model)
%ASSEMBLYSIMEVENTSINPUT Resolve the selected native model and scope its cfg.
arguments
    config (1,1) struct
    model (1,1) string = "assembly_line"
end
root = assemblyProjectRoot();
path = fullfile(root,model+".slx");
if model == "assembly_line_simevents_fast"
    path = fullfile(root,'outputs','simevents_migration',model+".slx");
    if ~isfile(path), buildAssemblySimEvents(Model=model); end
end
load_system(char(path));
assert(strcmpi(get_param(model,'FileName'),path),'Assembly:NativeModelPath', ...
    'The selected SimEvents model resolves to a different file.');
input = Simulink.SimulationInput(char(model));
input = input.setVariable('cfg',config,'Workspace',char(model));
end

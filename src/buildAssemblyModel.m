function modelFile = buildAssemblyModel(config)
% Build the Simulink model with the baseline configuration in its workspace.

arguments
    config (1, 1) struct = assemblyConfig()
end

folder = fileparts(fileparts(mfilename('fullpath')));
model = 'assembly_line';
modelFile = fullfile(folder, [model '.slx']);
if bdIsLoaded(model)
    error('Assembly:ModelOpen', ...
        'Save and close assembly_line before rebuilding it.');
end

load_system('simulink');
new_system(model, 'Model');
closeModel = onCleanup(@() close_system(model, 0));

workspace = get_param(model, 'ModelWorkspace');
assignin(workspace, 'cfg', config);
set_param(model, 'SolverType', 'Variable-step', 'Solver', 'VariableStepDiscrete', ...
    'StartTime', '0', 'StopTime', 'cfg.stopTime', 'SaveTime', 'off', ...
    'SaveOutput', 'off', 'ReturnWorkspaceOutputs', 'on', 'SaveState', 'off', ...
    'SignalLogging', 'off', 'ScreenColor', 'white');
set_param(model, 'PostLoadFcn', ...
    'addpath(fullfile(fileparts(get_param(''assembly_line'',''FileName'')),''src''));');

title = Simulink.Annotation(model, 'Gizmo Assembly Line');
title.Position = [30 24];
title.FontName = 'Arial';
title.FontSize = 22;
title.FontWeight = 'bold';
subtitle = Simulink.Annotation(model, ...
    'Six serial stations with finite WIP racks. Model time is in seconds.');
subtitle.Position = [31 69];
subtitle.FontName = 'Arial';
subtitle.FontSize = 11;

add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function', ...
    [model '/Discrete Event Calendar'], 'FunctionName', 'assemblySFunction', ...
    'Parameters', 'cfg', 'Position', [45 211 241 279], ...
    'BackgroundColor', '[0.85, 0.93, 1.0]', 'AttributesFormatString', 'Stations 1 through 6');
add_block('simulink/Sinks/To Workspace', [model '/Event Log'], ...
    'VariableName', 'assemblyLog', 'SaveFormat', 'Structure With Time', ...
    'MaxDataPoints', 'inf', 'Decimation', '1', 'SampleTime', '-1', ...
    'Position', [373 152 531 182], 'BackgroundColor', '[0.90, 0.96, 0.90]');
add_block('simulink/Sinks/Display', [model '/Completed Gizmos'], ...
    'Position', [558 307 653 345], 'BackgroundColor', '[0.90, 0.96, 0.90]');
add_block('simulink/Sinks/Display', [model '/Completed After Warmup'], ...
    'Position', [558 383 653 421], 'BackgroundColor', '[0.90, 0.96, 0.90]');
add_block('simulink/Sinks/Display', [model '/Rack Occupancy'], ...
    'Position', [558 461 653 584]);
add_block('simulink/Sinks/Display', [model '/Station Status'], ...
    'Position', [558 622 653 745]);

addIndicator(model, 'Total Count', '1', 326, 'Completed Gizmos');
addIndicator(model, 'Measured Count', '21', 402, 'Completed After Warmup');
addIndicator(model, 'Rack Counts', '2:7', 523, 'Rack Occupancy');
addIndicator(model, 'Status Codes', '8:13', 684, 'Station Status');

stateKey = Simulink.Annotation(model, sprintf([ ...
    'Station status codes\n' ...
    '1 Processing\n2 Blocked\n3 Starved\n' ...
    '4 Repairing\n5 Waiting for operator\n6 On break\n' ...
    '7 Loading\n8 Unloading\n9 Resupplying']));
stateKey.Position = [732 591];
stateKey.FontName = 'Arial';
stateKey.FontSize = 10;

line = add_line(model, 'Discrete Event Calendar/1', ...
    'Event Log/1', 'autorouting', 'on');
set_param(line, 'Name', 'Assembly Snapshot');
save_system(model, modelFile);
end

function addIndicator(model, name, index, y, sink)
add_block('simulink/Signal Routing/Selector', [model '/' name], ...
    'NumberOfDimensions', '1', 'IndexMode', 'One-based', ...
    'IndexOptionArray', {'Index vector (dialog)'}, 'IndexParamArray', {index}, ...
    'InputPortWidth', '76 + 6*max([4 cfg.capacity])', 'Position', [365 y - 14 421 y + 14]);
add_line(model, 'Discrete Event Calendar/1', [name '/1'], 'autorouting', 'on');
add_line(model, [name '/1'], [sink '/1'], 'autorouting', 'on');
end

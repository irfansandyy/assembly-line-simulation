function startAssemblyProject()
%STARTASSEMBLYPROJECT Open the simulation and analysis launcher.
folder = fileparts(mfilename('fullpath'));
addpath(fullfile(folder,'src'));
existing = findall(groot,'Type','figure','Tag','AssemblyProjectLauncher');
if ~isempty(existing)
    figure(existing(1));
    return
end

config = assemblyConfig();
config.warmup = 0;
config.measurement = 900;
config.stopTime = config.measurement;

window = uifigure('Name','Gizmo Assembly Project','Position',[120 180 500 480], ...
    'Tag','AssemblyProjectLauncher');
theme(window,'light');
layout = uigridlayout(window,[9 1]);
layout.Padding = [22 22 22 22];
layout.RowHeight = {34,24,40,40,40,40,40,40,40};
title = uilabel(layout,'Text','Gizmo Assembly Project','FontSize',23,'FontWeight','bold');
title.Layout.Row = 1;
configSummary = uilabel(layout,'FontColor',[.30 .36 .44]);
updateConfig(config);
uibutton(layout,'Text','Edit simulation parameters','ButtonPushedFcn',@editParameters);
uibutton(layout,'Text','Run live in 3D','ButtonPushedFcn',@(~,~) launch('live'));
uibutton(layout,'Text','Replay the saved baseline in 3D','ButtonPushedFcn',@(~,~) launch('replay'));
uibutton(layout,'Text','Open the Simulink model','ButtonPushedFcn', ...
    @openModel);
uibutton(layout,'Text','View input analysis plots','ButtonPushedFcn', ...
    @(~,~) showAnalysisPlots('input'));
uibutton(layout,'Text','View output analysis plots','ButtonPushedFcn', ...
    @(~,~) showAnalysisPlots('output'));
uibutton(layout,'Text','Open project documentation','ButtonPushedFcn', ...
    @(~,~) winopen(fullfile(folder,'docs')));

    function launch(mode)
        try
            if strcmp(mode,'live')
                showAssembly3D(config);
            else
                showAssembly3D(fullfile(folder,'results','experiments','baseline_trace.mat'));
            end
        catch failure
            uialert(window,failure.message,'3D Viewer');
        end
    end

    function editParameters(~,~)
        editAssemblyParameters(config,@updateConfig);
    end

    function updateConfig(updatedConfig)
        config = updatedConfig;
        configSummary.Text = sprintf('%.4g min run  |  %d automatic operator(s)  |  seed %d', ...
            config.stopTime/60,config.operatorCount,config.seed);
    end

    function openModel(~,~)
        model = 'assembly_line';
        try
            load_system(fullfile(folder,[model '.slx']));
            if ~strcmp(get_param(model,'SimulationStatus'),'stopped')
                uialert(window,'Stop the Simulink run before applying new parameters.','Simulink');
                return
            end
            workspace = get_param(model,'ModelWorkspace');
            if ~isequal(getVariable(workspace,'cfg'),config)
                assignin(workspace,'cfg',config);
            end
            open_system(model);
        catch failure
            uialert(window,failure.message,'Simulink');
        end
    end
end

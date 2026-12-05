function startAssemblyProject()
%STARTASSEMBLYPROJECT Open the simulation and analysis launcher.
folder = fileparts(mfilename('fullpath'));
addpath(fullfile(folder,'src'));
existing = findall(groot,'Type','figure','Tag','AssemblyProjectLauncher');
if ~isempty(existing)
    figure(existing(1));
    return
end

window = uifigure('Name','Gizmo Assembly Project','Position',[120 180 475 430], ...
    'Tag','AssemblyProjectLauncher');
theme(window,'light');
layout = uigridlayout(window,[8 1]);
layout.Padding = [22 22 22 22];
layout.RowHeight = {34,24,40,40,40,40,40,40};
title = uilabel(layout,'Text','Gizmo Assembly Project','FontSize',23,'FontWeight','bold');
title.Layout.Row = 1;
uilabel(layout,'Text','Six-station discrete-event simulation','FontColor',[.30 .36 .44]);
uibutton(layout,'Text','Run live in 3D','ButtonPushedFcn',@(~,~) launch('live'));
uibutton(layout,'Text','Replay the saved baseline in 3D','ButtonPushedFcn',@(~,~) launch('replay'));
uibutton(layout,'Text','Open the Simulink model','ButtonPushedFcn', ...
    @(~,~) open_system(fullfile(folder,'assembly_line.slx')));
uibutton(layout,'Text','View input analysis plots','ButtonPushedFcn', ...
    @(~,~) showAnalysisPlots('input'));
uibutton(layout,'Text','View output analysis plots','ButtonPushedFcn', ...
    @(~,~) showAnalysisPlots('output'));
uibutton(layout,'Text','Open project documentation','ButtonPushedFcn', ...
    @(~,~) winopen(fullfile(folder,'docs')));

    function launch(mode)
        try
            if strcmp(mode,'live')
                showAssembly3D();
            else
                showAssembly3D(fullfile(folder,'results','experiments','baseline_trace.mat'));
            end
        catch failure
            uialert(window,failure.message,'3D Viewer');
        end
    end
end

function [world, panel, playback] = showAssembly3D(source, options)
%SHOWASSEMBLY3D Start a procedural sim3d.World with live or recorded events.
% source is "live", a configuration, a Simulink output, a trace, or a MAT path.
arguments
    source = "live"
    options.Configuration (1,1) double {mustBeInteger,mustBeInRange(options.Configuration,1,64)} = 1
    options.Duration (1,1) double {mustBePositive,mustBeFinite} = 900
    options.Speed (1,1) double {mustBeNonnegative,mustBeFinite} = 0
    options.LivePlots (1,1) logical = true
end

if isempty(which('sim3d.World'))
    error('Assembly:Missing3DAnimation','Install and license Simulink 3D Animation to open this viewer.');
end
if (isstring(source) || ischar(source)) && strcmpi(source,'live')
    config = assemblyConfig(options.Configuration);
    config.stopTime = options.Duration;
    playback = AssemblyPlayback(config);
elseif isstruct(source) && isfield(source,'stopTime')
    playback = AssemblyPlayback(source);
else
    playback = AssemblyPlayback(readTrace(source));
end

% Use wall-clock deltas so a missed render frame does not change the model clock.
speed = options.Speed;
if speed == 0
    speed = max(1,round((playback.EndTime-playback.StartTime)/60));
end
playing = true;
clock = [];
panel = [];
progressText = [];
stationText = [];
playButton = [];
seekControl = [];
plotWindow = [];
scrubbing = false;
world = sim3d.World(Name='Gizmo Assembly Line',Output=@drawFrame,Release=@releaseViewer);
scene = createAssemblyScene(world,playback.Snapshot(14:19),playback.Snapshot(20));
world.EnablePacing = true;
world.PacingRate = 1;
panel = makeControls();
updatePanel();
try
    plotWindow = AssemblyLivePlots(options.LivePlots);
    plotWindow.update(playback.Time,playback.Snapshot);
    run(world,0.05,Inf);
catch failure
    delete(panel);
    if ~isempty(plotWindow)
        delete(plotWindow);
    end
    delete(world);
    rethrow(failure)
end

    function drawFrame(~)
        if ~isgraphics(panel)
            return
        end
        elapsed = 0;
        if ~isempty(clock)
            elapsed = toc(clock);
        end
        clock = tic;
        if playing
            playback.seek(playback.Time + elapsed*speed);
        end
        if playback.Time >= playback.EndTime
            playing = false;
            playButton.Text = 'Play';
        end
        updateAssemblyScene(scene,playback.Snapshot,playback.Time, ...
            playback.NextSnapshot,playback.NextTime,playback.EventTime);
        if ~scrubbing && ~isempty(plotWindow)
            plotWindow.update(playback.Time,playback.Snapshot);
        end
        updatePanel();
    end

    function fig = makeControls()
        fig = uifigure('Name','Assembly playback controls','Color',[.95 .97 .99], ...
            'Position',[60 110 515 365],'Resize','off','CloseRequestFcn',@closeViewer);
        theme(fig,'light');
        uilabel(fig,'Position',[22 314 470 29],'Text','Gizmo Assembly Line', ...
            'FontSize',21,'FontWeight','bold');
        progressText = uilabel(fig,'Position',[24 281 465 23],'FontSize',13);
        stationText = uilistbox(fig,'Position',[24 141 464 128], ...
            'FontName','Consolas','FontSize',12,'Items',{},'Value',{});
        playButton = uibutton(fig,'Position',[24 96 82 30],'Text','Pause', ...
            'Tag','AssemblyPlay','ButtonPushedFcn',@togglePlay);
        uibutton(fig,'Position',[112 96 80 30],'Text','Restart', ...
            'ButtonPushedFcn',@restart);
        uieditfield(fig,'numeric','Position',[204 96 70 30],'Value',speed, ...
            'Tag','AssemblySpeed','Limits',[0 Inf],'LowerLimitInclusive','off', ...
            'Tooltip','Simulated seconds per wall-clock second','ValueChangedFcn',@changeSpeed);
        uilabel(fig,'Position',[286 99 202 23],'Text','x speed (1 = real time)');
        uibutton(fig,'Position',[24 54 134 28],'Text','Line overview', ...
            'ButtonPushedFcn',@(~,~) setView(world,scene.overview));
        uibutton(fig,'Position',[165 54 134 28],'Text','S4 and S5 detail', ...
            'Tag','AssemblyDetail','ButtonPushedFcn',@(~,~) setView(world,scene.closeView));
        uibutton(fig,'Position',[306 54 182 28],'Text','Show live plots', ...
            'Tag','AssemblyShowPlots','ButtonPushedFcn',@openPlots);
        if playback.Mode == "replay" && playback.EndTime > playback.StartTime
            seekControl = uislider(fig,'Position',[28 30 455 3], ...
                'Limits',[playback.StartTime playback.EndTime],'Value',playback.StartTime, ...
                'MajorTicks',[],'MinorTicks',[],'Tag','AssemblyReplaySeek', ...
                'Tooltip','Drag to seek and pause replay', ...
                'ValueChangingFcn',@scrubReplay,'ValueChangedFcn',@commitReplay);
        end
    end

    function updatePanel()
        progressText.Text = sprintf('%s   |   %s / %s   |   %d completed', ...
            upper(playback.Mode), formatTime(playback.Time), ...
            formatTime(playback.EndTime),playback.Snapshot(1));
        statusNames = {'Processing','Blocked','Starved','Repairing','Waiting for operator', ...
            'On break','Loading','Unloading','Resupplying'};
        rows = cell(6,1);
        for station = 1:6
            rows{station} = sprintf('S%d   %-22s   Rack %d/%d',station, ...
                statusNames{playback.Snapshot(7+station)}, ...
                playback.Snapshot(1+station),playback.Snapshot(13+station));
        end
        if ~isequal(stationText.Items,rows.')
            stationText.Items = rows.';
        end
        if ~scrubbing && ~isempty(seekControl)
            seekControl.Value = playback.Time;
        end
    end

    function togglePlay(~,~)
        if playing
            playing = false;
            playButton.Text = 'Play';
        else
            if playback.Time >= playback.EndTime
                playback.reset();
                resetPlots();
            end
            playing = true;
            playButton.Text = 'Pause';
        end
        clock = tic;
    end

    function restart(~,~)
        playback.reset();
        resetPlots();
        clock = tic;
        updatePanel();
    end

    function changeSpeed(control,~)
        speed = control.Value;
        clock = tic;
    end

    function scrubReplay(~,event)
        scrubbing = true;
        holdReplay(event.Value);
    end

    function commitReplay(~,event)
        holdReplay(event.Value);
        scrubbing = false;
        resetPlots();
        updatePanel();
    end

    function holdReplay(time)
        playing = false;
        playButton.Text = 'Play';
        playback.seek(time);
        clock = tic;
        updatePanel();
    end

    function openPlots(~,~)
        plotWindow.show();
    end

    function resetPlots()
        if ~isempty(plotWindow)
            plotWindow.reset();
            plotWindow.update(playback.Time,playback.Snapshot);
        end
    end

    function closeViewer(~,~)
        close(world);
        releaseViewer(world);
        delete(world);
    end

    function releaseViewer(~)
        if isgraphics(panel)
            delete(panel);
        end
    end
end

function trace = readTrace(source)
if isa(source,'Simulink.SimulationOutput')
    trace = source.get('assemblyLog');
elseif isstruct(source)
    trace = source;
else
    saved = load(source,'trace');
    trace = saved.trace;
end
end

function text = formatTime(seconds)
seconds = floor(seconds);
text = sprintf('%02d:%02d:%02d',floor(seconds/3600), ...
    mod(floor(seconds/60),60),mod(seconds,60));
end

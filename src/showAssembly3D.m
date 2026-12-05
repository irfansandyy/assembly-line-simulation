function [world, panel, playback] = showAssembly3D(source, options)
%SHOWASSEMBLY3D Start a procedural sim3d.World with live or recorded events.
% source is "live", a Simulink output, an event trace, or a MAT trace path.
arguments
    source = "live"
    options.Configuration (1,1) double {mustBeInteger,mustBeInRange(options.Configuration,1,64)} = 1
    options.Duration (1,1) double {mustBePositive,mustBeFinite} = 900
    options.Speed (1,1) double {mustBeNonnegative,mustBeFinite} = 0
end

if isempty(which('sim3d.World'))
    error('Assembly:Missing3DAnimation','Install and license Simulink 3D Animation to open this viewer.');
end
if (isstring(source) || ischar(source)) && strcmpi(source,'live')
    config = assemblyConfig(options.Configuration);
    config.stopTime = options.Duration;
    playback = AssemblyPlayback(config);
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
world = sim3d.World(Name='Gizmo Assembly Line',Output=@drawFrame,Release=@releaseViewer);
scene = createAssemblyScene(world,playback.Snapshot(14:19),playback.Snapshot(20));
world.EnablePacing = true;
world.PacingRate = 1;
panel = makeControls();
updatePanel();
try
    run(world,0.05,Inf);
catch failure
    delete(panel);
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
            playButton.String = 'Play';
        end
        updateAssemblyScene(scene,playback.Snapshot,playback.Time, ...
            playback.NextSnapshot,playback.NextTime,playback.EventTime);
        updatePanel();
    end

    function fig = makeControls()
        fig = figure('Name','Assembly playback controls','NumberTitle','off', ...
            'MenuBar','none','ToolBar','none','Color',[.95 .97 .99], ...
            'Position',[100 100 492 350],'Resize','off','CloseRequestFcn',@closeViewer);
        theme(fig,'light');
        uicontrol(fig,'Style','text','Position',[22 307 448 28], ...
            'String','Gizmo Assembly Line','FontSize',17,'FontWeight','bold', ...
            'HorizontalAlignment','left','BackgroundColor',fig.Color);
        progressText = uicontrol(fig,'Style','text','Position',[24 270 446 22], ...
            'FontSize',11,'HorizontalAlignment','left','BackgroundColor',fig.Color);
        stationText = uicontrol(fig,'Style','listbox','Position',[24 136 444 125], ...
            'FontName','Consolas','FontSize',10,'Max',1,'Min',0,'Value',1);
        playButton = uicontrol(fig,'Style','pushbutton','Position',[24 86 82 30], ...
            'String','Pause','Callback',@togglePlay);
        uicontrol(fig,'Style','pushbutton','Position',[111 86 73 30], ...
            'String','Restart','Callback',@restart);
        uicontrol(fig,'Style','edit','Position',[194 86 63 30], ...
            'String',num2str(speed),'TooltipString','Simulated seconds per wall-clock second', ...
            'Callback',@changeSpeed);
        uicontrol(fig,'Style','text','Position',[263 88 205 23], ...
            'String','x speed   (1 = real time)','HorizontalAlignment','left', ...
            'BackgroundColor',fig.Color);
        uicontrol(fig,'Style','pushbutton','Position',[24 48 134 28], ...
            'String','Line overview','Callback',@(~,~) setView(world,scene.overview));
        uicontrol(fig,'Style','pushbutton','Position',[163 48 134 28], ...
            'String','S4 and S5 detail','Callback',@(~,~) setView(world,scene.closeView));
        if playback.Mode == "replay" && playback.EndTime > playback.StartTime
            seekControl = uicontrol(fig,'Style','slider','Position',[24 18 444 16], ...
                'Min',playback.StartTime,'Max',playback.EndTime,'Value',playback.StartTime, ...
                'SliderStep',[0.005 0.05],'Callback',@seekReplay);
        else
            seekControl = [];
        end
    end

    function updatePanel()
        progressText.String = sprintf('%s   |   %s / %s   |   %d completed', ...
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
        if ~isequal(stationText.String,rows)
            stationText.String = rows;
        end
        if ~isempty(seekControl)
            seekControl.Value = playback.Time;
        end
    end

    function togglePlay(~,~)
        if playing
            playing = false;
            playButton.String = 'Play';
        else
            if playback.Time >= playback.EndTime
                playback.reset();
            end
            playing = true;
            playButton.String = 'Pause';
        end
        clock = tic;
    end

    function restart(~,~)
        playback.reset();
        clock = tic;
        updatePanel();
    end

    function changeSpeed(control,~)
        candidate = str2double(control.String);
        if isfinite(candidate) && candidate > 0
            speed = candidate;
        end
        control.String = num2str(speed);
        clock = tic;
    end

    function seekReplay(control,~)
        playback.seek(control.Value);
        clock = tic;
        updatePanel();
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

function [world, panel, playback] = showAssembly3D(source, options)
%SHOWASSEMBLY3D Start a procedural sim3d.World with live or recorded events.
% source is "live", a configuration, a Simulink output, a trace, or a MAT path.
arguments
    source = "live"
    options.Configuration (1,1) double {mustBeInteger,mustBeBetween(options.Configuration,1,64)} = 1
    options.Duration (1,1) double {mustBePositive,mustBeFinite} = 900
    options.Speed (1,1) double {mustBeNonnegative,mustBeFinite} = 0
    options.LivePlots (1,1) logical = true
    options.Count (1,1) double = 1
    options.Slot (1,1) double = 0
    options.ApplyNext = []
    options.Fixture (1,1) logical = false
    options.NativeModel (1,1) string = "assembly_line"
end

if isempty(which('sim3d.World'))
    error('Assembly:Missing3DAnimation','Install and license Simulink 3D Animation to open this viewer.');
end
trace=[];
known=true;
if (isstring(source) || ischar(source)) && strcmpi(source,'live')
    cfg=assemblyConfig(options.Configuration);
    cfg.warmup=0;
    cfg.measurement=options.Duration;
elseif isstruct(source) && isfield(source,'stopTime')
    cfg=source;
else
    saved=struct();
    if isa(source,'Simulink.SimulationOutput')
        trace=source.get('assemblyLog');
    elseif isstruct(source)
        trace=source;
    else
        saved=load(source);
        trace=saved.trace;
    end
    known=isfield(saved,'cfg');
    if known
        cfg=saved.cfg;
    else
        cfg=assemblyConfig();
        frame=trace.signals.values(end,:);
        cfg.capacity=frame(14:19);
        cfg.operatorCount=frame(20);
        cfg.warmup=0;
        cfg.measurement=max(1,trace.time(end));
    end
end
cfg=validateAssemblyConfig(cfg);
speed=options.Speed;
if speed==0, speed=max(1,round(cfg.stopTime/60)); end
experiment=AssemblyExperiment(cfg,options.Count,options.Slot,speed,options.NativeModel,trace);
playback=experiment.Playback;
playing=~options.Fixture;
clock=[];
panel=[];
progressText=[]; timeText=[]; totals=[]; playButton=[]; stationText=[]; problem=[];
seekControl=[];
plotWindow=[];
world=[];
busy=false;
scrubbing=false;
try
    if options.Fixture
        idx=find(all(trace.signals.values(:,3:5)==cfg.capacity(2:4),2),1);
        if isempty(idx), idx=1; end
        playback.seek(trace.time(idx));
    end
    world=sim3d.World(Name='Gizmo Assembly Line',Output=@drawFrame,Release=@releaseViewer);
    scene=createAssemblyScene(world,playback.Snapshot(14:19),playback.Snapshot(20));
    world.EnablePacing=true;
    world.PacingRate=1;
    plotWindow=AssemblyLivePlots(experiment,cfg,options.Slot,known);
    panel=makeControls();
    panel.UserData=struct('Experiment',experiment,'Dashboard',plotWindow,'World',world);
    if options.LivePlots, plotWindow.show(1); end
    updatePanel();
    run(world,0.05,Inf);
catch failure
    releaseViewer([]);
    if ~isempty(world) && isvalid(world), delete(world); end
    rethrow(failure)
end

    function drawFrame(~)
        if ~isgraphics(panel) || busy, return; end
        busy=true;
        try
            elapsed=0;
            if ~isempty(clock), elapsed=toc(clock); end
            clock=tic;
            if playing
                % Limit the amount of work per UI tick at high playback speeds.
                experiment.advance(min(1200,elapsed*speed));
                if experiment.State=="Complete" || (playback.Mode=="replay" && playback.Time>=playback.EndTime)
                    playing=false;
                end
            end
            updateAssemblyScene(scene,playback.Snapshot,playback.Time, ...
                playback.NextSnapshot,playback.NextTime,playback.EventTime);
            updatePanel();
            if ~scrubbing, plotWindow.update(); end
        catch err
            playing=false;
            experiment.stop();
            disp(getReport(err,'extended'));
            if isgraphics(problem), problem.Text=err.message; end
        end
        busy=false;
    end

    function fig=makeControls()
        fig=uifigure('Name','Assembly playback controls','Tag','AssemblyControls', ...
            'Position',[40 145 642 547],'CloseRequestFcn',@closeViewer);
        theme(fig,'light');
        grid=uigridlayout(fig,[11 1],'RowHeight',{30,22,22,22,'1x',33,33,33,33,34,24}, ...
            'RowSpacing',6,'Padding',[16 10 16 10],'Scrollable','on');
        heading=upper(playback.Mode)+"   /   "+experiment.Name;
        if ~known, heading="REPLAY   /   Trace only · no run metadata"; end
        uilabel(grid,'Text',heading,'FontWeight','bold','FontSize',17);
        progressText=uilabel(grid,'Tag','AssemblyProgress','FontWeight','bold');
        timeText=uilabel(grid,'Tag','AssemblyClock');
        totals=uilabel(grid,'Tag','AssemblyTotals');
        stationText=uilistbox(grid,'FontName','Consolas','FontSize',13,'Items',{},'Value',{});
        r=uigridlayout(grid,[1 4],'Padding',[0 0 0 0]);
        playButton=button(r,'Pause','Play',@togglePlay);
        button(r,'Restart run','Restart',@(~,~)restart(false));
        button(r,'Restart all','RestartAll',@(~,~)restart(true));
        button(r,'Stop','Stop',@stopExperiment);
        r=uigridlayout(grid,[1 4],'Padding',[0 0 0 0]);
        uilabel(r,'Text','Speed (× real time)');
        uieditfield(r,'numeric','Value',speed,'Tag','AssemblySpeed','Limits',[0 Inf], ...
            'LowerLimitInclusive','off','ValueChangedFcn',@changeSpeed);
        button(r,'Line overview','Overview',@(~,~)setView(world,scene.overview));
        button(r,'S4 and S5 detail','Detail',@(~,~)setView(world,scene.closeView));
        r=uigridlayout(grid,[1 3],'Padding',[0 0 0 0]);
        button(r,'Live dashboard','ShowPlots',@(~,~)plotWindow.show(1));
        input=button(r,'Input analysis','Input',@(~,~)plotWindow.show(5));
        button(r,'Output analysis','Output',@(~,~)plotWindow.show(11));
        r=uigridlayout(grid,[1 3],'Padding',[0 0 0 0]);
        param=button(r,'Parameters · next run','EditNext',@parameters);
        resultsButton=button(r,'Replications','Results',@(~,~)plotWindow.show(3));
        resultsButton.Enable=playback.Mode=="live";
        saveButton=button(r,'Export results','Export',@saveResults);
        input.Enable=known;
        param.Enable=known;
        saveButton.Enable=playback.Mode=="live";
        if playback.Mode=="replay" && playback.EndTime>playback.StartTime
            seekControl=uislider(grid,'Limits',[playback.StartTime playback.EndTime], ...
                'Value',playback.Time,'MajorTicks',[],'MinorTicks',[],'Tag','AssemblyReplaySeek', ...
                'ValueChangingFcn',@scrubReplay,'ValueChangedFcn',@commitReplay);
        else
            uilabel(grid,'Text','Restart run resets this ID. Restart all starts a new series. Stop discards the unfinished run.');
        end
        problem=uilabel(grid,'Tag','AssemblyNotice','Text','');
    end

    function b=button(parent,label,tag,fn)
        b=uibutton(parent,'Text',label,'Tag',['Assembly' tag],'ButtonPushedFcn',fn);
    end
    function updatePanel()
        x=playback.Snapshot;
        t=playback.Time;
        n=height(experiment.Runs);
        k=experiment.ID-cfg.replication+1;
        phase="Warm-up";
        rate="—";
        if t==cfg.warmup, phase="Observation"; end
        if t>cfg.warmup
            phase="Observation";
            rate=compose("%.1f",x(21)*cfg.shiftTime/(t-cfg.warmup));
        end
        state=experiment.State;
        if ~playing && ismember(state,["Running","Replay"]), state="Paused"; end
        if playback.Mode=="live"
            progressText.Text=sprintf('%s   ·   Run %d of %d   ·   ID %d   ·   %d finished   ·   %.1f%% overall   ·   Seed %d', ...
                state,k,experiment.Count,experiment.ID,n,100*(k-1+t/cfg.stopTime)/experiment.Count,cfg.seed);
        else
            progressText.Text=state+"   ·   Replay   ·   Drag the slider to seek";
            if ~known, phase="Trace"; rate="—"; end
        end
        timeText.Text=sprintf('%s   |   %.2f / %g s   |   %.2f s remaining   |   %g×',phase,t,playback.EndTime,playback.EndTime-t,speed);
        totals.Text=sprintf('Completed %d   ·   Measured %d   ·   WIP %d   ·   %s Gizmos/shift (to date)', ...
            x(1),x(21),sum(x(3:7))+nnz(x(22:27)),rate);
        if playing, playButton.Text='Pause'; else, playButton.Text='Play'; end
        playButton.Enable=~ismember(experiment.State,["Stopped","Complete"]);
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
        if busy || ismember(experiment.State,["Stopped","Complete"]), return; end
        if playback.Mode=="replay" && playback.Time>=playback.EndTime, playback.reset(); end
        playing=~playing;
        clock=tic;
        updatePanel();
    end
    function restart(allRuns)
        if busy, return; end
        busy=true;
        try
            experiment.restart(allRuns);
            problem.Text='';
            plotWindow.reset();
            updatePanel();
            clock=tic;
        catch err
            playing=false;
            problem.Text=err.message;
            disp(getReport(err,'extended'));
        end
        busy=false;
    end
    function stopExperiment(~,~)
        if busy, return; end
        playing=false;
        experiment.stop();
        updatePanel();
    end
    function changeSpeed(control,~)
        speed=control.Value;
        experiment.setSpeed(speed);
        clock=tic;
    end
    function parameters(~,~)
        if isempty(options.ApplyNext)
            editAssemblyParameters(cfg,@storeNext,options.Slot);
        else
            editAssemblyParameters(cfg,options.ApplyNext,options.Slot);
        end
    end
    function storeNext(value)
        assignin('base','nextAssemblyConfig',value);
        if isgraphics(panel), problem.Text='Saved nextAssemblyConfig in MATLAB workspace.'; end
    end
    function saveResults(~,~)
        experiment.export();
        problem.Text="Saved in outputs/live_demo/"+extractAfter(experiment.Folder,"live_demo"+filesep);
    end
    function scrubReplay(~,event)
        scrubbing=true;
        playing=false;
        playback.seek(event.Value);
    end
    function commitReplay(~,event)
        playing=false;
        playback.seek(event.Value);
        scrubbing=false;
        plotWindow.reset();
        updatePanel();
    end
    function closeViewer(~,~)
        playing=false;
        close(world);
        releaseViewer([]);
        if isvalid(world), delete(world); end
    end
    function releaseViewer(~)
        playback.closeLiveRun();
        if ~isempty(plotWindow) && isvalid(plotWindow), delete(plotWindow); end
        if isgraphics(panel), delete(panel); end
    end
end

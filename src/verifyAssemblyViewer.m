function verifyAssemblyViewer(options)
%VERIFYASSEMBLYVIEWER Exercise the real sim3d.World, actors and UI callbacks.
arguments
    options.NativeModel (1,1) string = "assembly_line"
    options.BaselineTrace (1,1) string = fullfile(assemblyProjectRoot(),'results','audited','screening','baseline_trace.mat')
    options.ImprovedTrace (1,1) string = fullfile(assemblyProjectRoot(),'results','audited','confirmation','improvement_first_trace.mat')
    options.EvidenceFolder (1,1) string = ""
end
cfg = assemblyConfig(1,13519,1);
cfg.warmup = 0;
cfg.measurement = 900;
cfg = validateAssemblyConfig(cfg);
reference = runAssemblySimEvents(cfg,Model=options.NativeModel);
[world,panel,playback] = showAssembly3D(cfg,Speed=15,LivePlots=false,NativeModel=options.NativeModel);
closeLive = onCleanup(@() closePanel(panel,world));
waitUntil(@() playback.Time >= 10,'Live playback did not advance.');
push(panel,'AssemblyPlay');
heldTime = playback.Time;
pause(0.35);
assert(playback.Time == heldTime,'Pause did not hold the model clock.');
assertFrame(reference,playback);

speed = findobj(panel,'Tag','AssemblySpeed');
speed.Value = 1;
feval(speed.ValueChangedFcn,speed,[]);
push(panel,'AssemblyPlay');
pause(0.75);
elapsed = playback.Time-heldTime;
assert(elapsed > 0.1 && elapsed < 2,'The speed control did not switch to the real-time clock.');
push(panel,'AssemblyPlay');
assertFrame(reference,playback);
push(panel,'AssemblyDetail');
nextFrame(world);
push(panel,'AssemblyOverview');
nextFrame(world);
assert(isfield(world.Actors,'Station1') && isfield(world.Actors,'Gizmo1'), ...
    'Expected Simulink 3D Animation actors are missing.');
fprintf('Live at %.8f s, 1x advanced %.4f model seconds, Tool1 [%s] m.\n', ...
    playback.Time,elapsed,num2str(world.Actors.Tool1.Translation,9));
push(panel,'AssemblyRestart');
nextFrame(world);
assert(playback.Time == 0,'Restart did not reset the native model clock.');
assertFrame(reference,playback);
clear closeLive
fprintf('PASS live viewer, pause, 1× speed, both viewpoints, restart and agreement with the model trace.\n');

[world,panel,playback] = showAssembly3D(options.BaselineTrace,Speed=20,LivePlots=false);
closeReplay = onCleanup(@() closePanel(panel,world));
waitUntil(@() playback.Time > 0,'Replay did not advance.');
push(panel,'AssemblyPlay');
slider = findobj(panel,'Tag','AssemblyReplaySeek');
seekTo(slider,16,world);
position = world.Actors.Tool1.Translation;
seekTo(slider,18,world);
position18 = world.Actors.Tool1.Translation;
assert(norm(position18-position) > 1e-3, ...
    'Changing event time should move the native S1 tool actor.');
seekTo(slider,16,world);
assert(isequal(world.Actors.Tool1.Translation,position),'Backward seeking changed the same frame.');
seekTo(slider,900,world);
assert(playback.Time == 900 && playback.Snapshot(1) == 7, ...
    'Replay seek must show the baseline state at 900 seconds.');
fprintf('PASS replay | Tool1 16 s [%s] m, 18 s [%s] m, 900 s %d completions.\n', ...
    num2str(position,9),num2str(position18,9),playback.Snapshot(1));
clear closeReplay

if options.ImprovedTrace ~= ""
    improved = load(options.ImprovedTrace,'trace');
    event=find(all(improved.trace.signals.values(:,3:5)==3,2),1);
    assert(~isempty(event) && abs(improved.trace.time(event)-24933.054914462849)<1e-7);
    [world,panel,playback] = showAssembly3D(improved.trace,Speed=20,LivePlots=false);
    closeImproved = onCleanup(@() closePanel(panel,world));
    push(panel,'AssemblyPlay');
    % Use the stored double so rounding the printed locator cannot select the
    % snapshot immediately before the three racks fill.
    seekTo(findobj(panel,'Tag','AssemblyReplaySeek'),improved.trace.time(event),world);
    % Actors follow occupied stations, the four source units, then FIFO slots.
    actor=nnz(playback.Snapshot(22:27))+playback.Snapshot(2)+3;
    assert(actor==11);
    position = world.Actors.("Gizmo"+actor).Translation;
    occupancy = playback.Snapshot(3);
    capacity = playback.Snapshot(15);
    slotsPerRack = (numel(playback.Snapshot)-76)/6;
    slotId = playback.Snapshot(76+slotsPerRack+3);
    fprintf('Improvement replay at %.17g s | S2 %d/%d | slot 3 ID %d | Gizmo11 [%s] m.\n', ...
        playback.Time,occupancy,capacity,slotId,num2str(position,12));
    assert(occupancy==3 && capacity==3 && slotId==325 && all(playback.Snapshot(3:5)==3) && ...
        isequal(round(double(position),3),[-8.69 -0.22 0.837]),'The improvement replay differs.');
    if options.EvidenceFolder ~= ""
        if ~isfolder(options.EvidenceFolder), mkdir(options.EvidenceFolder); end
        writetable(table(playback.Time,occupancy,capacity,slotId,position(1),position(2),position(3), ...
            'VariableNames',{'TimeSeconds','S2Occupancy','S2Capacity','S2Slot3Id','Xmetres','Ymetres','Zmetres'}), ...
            fullfile(options.EvidenceFolder,'viewer_s2_translation.csv'),'Delimiter',',');
        exportapp(panel,fullfile(options.EvidenceFolder,'viewer_s2_controls.png'));
    end
end
end

function seekTo(slider,time,world)
slider.Value = time;
feval(slider.ValueChangedFcn,slider,struct('Value',time));
nextFrame(world);
end

function nextFrame(world)
currentFrame = world.SimulationTime;
waitUntil(@() world.SimulationTime > currentFrame,'The renderer did not draw a replay frame.');
end

function push(panel,tag)
button = findobj(panel,'Tag',tag);
assert(isscalar(button),'Missing control %s.',tag);
feval(button.ButtonPushedFcn,button,[]);
end

function assertFrame(trace,playback)
row = find(trace.time <= playback.Time,1,'last');
assert(isequal(playback.Snapshot,trace.signals.values(row,:)), ...
    'Live playback differs from the settled model snapshot at the same time.');
end

function waitUntil(condition,message)
start = tic;
while ~condition() && toc(start) < 15
    pause(0.1);
end
assert(condition(),message);
end

function closePanel(panel,world)
if isgraphics(panel)
    close(panel);
elseif isvalid(world)
    delete(world);
end
end

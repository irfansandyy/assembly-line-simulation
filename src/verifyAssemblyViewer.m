function verifyAssemblyViewer()
%VERIFYASSEMBLYVIEWER Exercise the real sim3d.World, actors and UI callbacks.
[world,panel,playback] = showAssembly3D("live",Duration=900,Speed=15);
closeLive = onCleanup(@() closePanel(panel,world));
waitUntil(@() playback.Time >= 10,'Live playback did not advance.');
pauseButton = findobj(panel,'Style','pushbutton','String','Pause');
feval(pauseButton.Callback,pauseButton,[]);
heldTime = playback.Time;
pause(0.35);
assert(playback.Time == heldTime,'Pause did not hold the model clock.');

speed = findobj(panel,'Style','edit');
speed.String = '1';
feval(speed.Callback,speed,[]);
feval(pauseButton.Callback,pauseButton,[]);
pause(0.75);
elapsed = playback.Time-heldTime;
assert(elapsed > 0.1 && elapsed < 2,'The speed control did not switch to the real-time clock.');
detailButton = findobj(panel,'Style','pushbutton','String','S4 and S5 detail');
feval(detailButton.Callback,detailButton,[]);
assert(isfield(world.Actors,'Station1') && isfield(world.Actors,'Gizmo1'), ...
    'Expected Simulink 3D Animation actors are missing.');
clear closeLive
fprintf('PASS live sim3d.World, procedural station and Gizmo assets, pause, 1x speed and view control.\n');

path = fullfile(assemblyProjectRoot(),'results','experiments','baseline_trace.mat');
[world,panel,playback] = showAssembly3D(path,Speed=20);
closeReplay = onCleanup(@() closePanel(panel,world));
waitUntil(@() playback.Time > 0,'Replay did not advance.');
pauseButton = findobj(panel,'Style','pushbutton','String','Pause');
feval(pauseButton.Callback,pauseButton,[]);
slider = findobj(panel,'Style','slider');
seekTo(slider,16,world);
position = world.Actors.Tool1.Translation;
seekTo(slider,18,world);
assert(norm(world.Actors.Tool1.Translation-position) > 1e-3, ...
    'Changing event time should move the native S1 tool actor.');
slider.Value = 900;
feval(slider.Callback,slider,[]);
assert(playback.Time == 900 && playback.Snapshot(1) == 7, ...
    'Replay seek must show the baseline state at 900 seconds.');
fprintf('PASS sim3d.World replay, actor movement, and seek to a verified Simulink state.\n');
end

function seekTo(slider,time,world)
slider.Value = time;
feval(slider.Callback,slider,[]);
currentFrame = world.SimulationTime;
waitUntil(@() world.SimulationTime > currentFrame,'The renderer did not draw a replay frame.');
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

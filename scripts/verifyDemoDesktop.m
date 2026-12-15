% Verify programmatic desktop controls on the production model.
verifyDesktopControls(fileparts(fileparts(mfilename('fullpath'))));

function verifyDesktopControls(root)
previous=pwd;
returnFolder=onCleanup(@()cd(previous));
cd(root);
addpath(fullfile(root,'src'));
dest=fullfile(root,'outputs','live_demo','verification');
if ~isfolder(dest), mkdir(dest); end
startAssemblyProject
w=findall(groot,'Tag','AssemblyProjectLauncher');
assert(isscalar(w));
setValue(w,'AssemblyMode','Full Experiment');
assert(w.UserData.stopTime==439200 && widget(w,'DemoCount').Value==10);
setValue(w,'AssemblyMode','Quick Demo');
setValue(w,'DemoFirstID',101);
setValue(w,'DemoCount',0);
assert(widget(w,'DemoStart').Enable=="off");
setValue(w,'DemoCount',3);
setValue(w,'AssemblyScenario',2);
assert(isequal(w.UserData.capacity,[4 3 3 3 1 2]) && w.UserData.replication==101 && w.UserData.stopTime==900);
push(w,'DemoParameters');
editor=findall(groot,'Tag','AssemblyParameters');
setValue(editor,'BookPreset',44);
push(editor,'LoadBookDefaults');
push(editor,'CancelParameters');
assert(w.UserData.policy==8 && isequal(w.UserData.capacity,[4 3 3 3 1 2]));
push(w,'DemoParameters');
editor=findall(groot,'Tag','AssemblyParameters');
setValue(editor,'BookPreset',44);
push(editor,'LoadBookDefaults');
setValue(editor,'LoadTime',11);
push(editor,'ApplyParameters');
assert(w.UserData.policy==44 && w.UserData.loadTime==11 && widget(w,'AssemblyScenario').Value==44);
push(w,'LoadPreset');
assert(w.UserData.loadTime==10);
push(w,'RestoreDefaults');
assert(w.UserData.replication==1 && w.UserData.stopTime==900);
setValue(w,'DemoFirstID',101);
setValue(w,'DemoCount',3);
setValue(w,'AssemblyScenario',2);
setValue(w,'DemoSpeed',30);
drawnow;
exportapp(w,fullfile(dest,'launcher.png'));
push(w,'DemoStart');
panel=findall(groot,'Tag','AssemblyControls');
assert(isscalar(panel),widget(w,'DemoMessage').Text);
cleanup=onCleanup(@()closePanel(panel));
e=panel.UserData.Experiment;
waitFor(@()e.Playback.Time>1);
push(panel,'AssemblyPlay');
t=e.Playback.Time;
pause(.5); assert(e.Playback.Time==t);
setValue(panel,'AssemblySpeed',1);
push(panel,'AssemblyPlay');
pause(.8);
push(panel,'AssemblyPlay');
assert(e.Playback.Time>t && e.Playback.Time<t+2);
push(panel,'AssemblyEditNext');
editor=findall(groot,'Tag','AssemblyParameters');
setValue(editor,'LoadTime',12);
exportapp(editor,fullfile(dest,'parameters.png'));
push(editor,'ApplyParameters');
assert(e.Config.loadTime==10 && w.UserData.loadTime==12);
push(panel,'AssemblyRestart');
assert(e.Playback.Time==0 && isempty(e.Runs));
push(panel,'AssemblyShowPlots');
dash=panel.UserData.Dashboard;
setValue(dash.Figure,'AssemblyChart',2);
assert(~isempty(dash.Layout) && e.State=="Running");
close(dash.Figure);
push(panel,'AssemblyInput');
assert(dash.Index==5);
push(panel,'AssemblyOutput');
assert(dash.Index==11 && ~isempty(dash.Layout));
push(panel,'AssemblyStop');
assert(e.State=="Stopped" && isempty(e.Runs));
push(panel,'AssemblyRestartAll');
setValue(panel,'AssemblySpeed',500);
push(panel,'AssemblyPlay');
waitFor(@()height(e.Runs)>=1);
push(panel,'AssemblyPlay');
push(panel,'AssemblyRestartAll');
assert(e.ID==101 && isempty(e.Runs));
push(panel,'AssemblyPlay');
waitFor(@()e.State=="Complete");
assert(isequal(e.Runs.Replication,(101:103)') && height(e.Runs)==3);
disp(e.Runs); disp(e.Folder);
ref=dir(fullfile(root,'outputs','live_demo','*slot1_racks*_r101-103','configuration','*.mat'));
assert(~isempty(ref),'Run testAssemblyDemo first for a reference.');
e.selectReference(fullfile(ref(end).folder,ref(end).name));
push(panel,'AssemblyExport');
push(panel,'AssemblyResults');
exportapp(panel,fullfile(dest,'controls.png'));
exportapp(dash.Figure,fullfile(dest,'dashboard.png'));
push(dash.Figure,'AssemblyExportChart');
push(dash.Figure,'AssemblyExportAll');
images=dir(fullfile(e.Folder,'**','*.png'));
assert(numel(images)==16,'Expected 16 charts, got %d.',numel(images));
clear cleanup
assert(strcmp(get_param('assembly_line','SimulationStatus'),'stopped'));
close(w);
startAssemblyProject
w=findall(groot,'Tag','AssemblyProjectLauncher');
assert(isscalar(w));
close(w);
fprintf('PASS controls, editor, three runs, exports, cleanup and relaunch.\n');
end

function h=widget(parent,tag)
h=findall(parent,'Tag',tag);
assert(isscalar(h),'Missing or duplicate %s.',tag);
end

function push(parent,tag)
h=widget(parent,tag);
feval(h.ButtonPushedFcn,h,[]);
drawnow;
end

function setValue(parent,tag,value)
h=widget(parent,tag);
h.Value=value;
if ~isempty(h.ValueChangedFcn), feval(h.ValueChangedFcn,h,[]); end
end

function waitFor(condition)
clock=tic;
while ~condition() && toc(clock)<55, pause(.1); end
assert(condition(),'Playback timeout.');
end

function closePanel(panel)
if isgraphics(panel), close(panel); end
end

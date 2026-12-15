function startAssemblyProject()
%STARTASSEMBLYPROJECT Configure the next experiment without mutating a live run.
folder=fileparts(mfilename('fullpath'));
addpath(fullfile(folder,'src'),'-begin');
existing=findall(groot,'Tag','AssemblyProjectLauncher');
if ~isempty(existing), figure(existing(1)); return; end
labels=strings(1,64);
for i=1:64, [~,labels(i)]=assemblyScenario(i); end
cfg=assemblyScenario(1);
win=uifigure('Name','Gizmo | FP-PEMSIM','Position',[80 200 705 568], ...
    'Tag','AssemblyProjectLauncher','Visible','off');
theme(win,'light');
g=uigridlayout(win,[11 1],'Padding',[20 14 20 14], ...
    'RowHeight',{36,34,32,23,32,72,39,36,36,36,'1x'},'RowSpacing',8,'Scrollable','on');
uilabel(g,'Text','Gizmo    /    Assembly line','FontSize',23,'FontWeight','bold');
scenario=uidropdown(g,'Items',labels,'ItemsData',1:64,'Tag','AssemblyScenario', ...
    'ValueChangedFcn',@loadScenario,'FontSize',14);
r=row(3);
mode=uidropdown(r,'Items',{'Quick Demo','Full Experiment','Custom'}, ...
    'Tag','AssemblyMode','ValueChangedFcn',@duration);
button(r,'Load preset','LoadPreset',@loadScenario);
button(r,'Restore all defaults','RestoreDefaults',@defaults);
r=row(4);
for name=["Seed","Starting ID","Replications","Speed (×)"], uilabel(r,'Text',name); end
r=row(4);
seed=field('DemoSeed',13519);
first=field('DemoFirstID',1);
count=field('DemoCount',1);
speed=field('DemoSpeed',15);
summary=uilabel(g,'FontSize',13,'Tag','DemoSummary','WordWrap','on');
r=row(2);
button(r,'Parameters','DemoParameters',@editParams);
start=button(r,'Start live 3D','DemoStart',@(~,~)launch(0));
start.FontWeight='bold';
r=row(2);
button(r,'Replay baseline','ReplayBaseline',@(~,~)launch(1));
button(r,'Replay improvement','ReplayImproved',@(~,~)launch(2));
r=row(3);
button(r,'Input analysis','DemoInput',@(~,~)preview(5));
button(r,'Output analysis','DemoOutput',@(~,~)preview(11));
button(r,'Open Simulink','DemoModel',@openModel);
r=row(3);
button(r,'Save preset','DemoSave',@savePreset);
button(r,'Open preset','DemoLoad',@loadSaved);
button(r,'Demo guide','DemoGuide',@(~,~)winopen(fullfile(folder,'docs','live_demo_guide.md')));
note=uilabel(g,'Tag','DemoMessage','WordWrap','on');
duration();
win.Visible='on';

    function grid=row(n)
        grid=uigridlayout(g,[1 n],'Padding',[0 0 0 0]);
    end
    function h=button(grid,name,tag,fn)
        h=uibutton(grid,'Text',name,'Tag',tag,'ButtonPushedFcn',fn);
    end
    function h=field(tag,value)
        h=uieditfield(r,'numeric','Tag',tag,'Value',value,'ValueDisplayFormat','%.12g','ValueChangedFcn',@refresh);
    end
    function defaults(varargin)
        scenario.Value=1;
        cfg=assemblyScenario(1);
        first.Value=1;
        seed.Value=13519;
        mode.Value='Quick Demo';
        duration();
    end
    function duration(varargin)
        switch mode.Value
            case 'Quick Demo'
                cfg.warmup=0; cfg.measurement=900; count.Value=1; speed.Value=15;
            case 'Full Experiment'
                cfg.warmup=7200; cfg.measurement=432000; count.Value=10; speed.Value=5000;
        end
        refresh();
        if strcmp(mode.Value,'Custom'), editParams(); end
    end
    function loadScenario(varargin)
        cfg=assemblyScenario(scenario.Value,cfg);
        refresh();
    end
    function ok=refresh(varargin)
        ok=false;
        try
            candidate=cfg;
            candidate.seed=seed.Value;
            candidate.replication=first.Value;
            AssemblyExperiment.validateCount(count.Value,first.Value);
            validateattributes(speed.Value,{'double'},{'positive','finite'});
            cfg=validateAssemblyConfig(candidate);
            base=assemblyScenario(scenario.Value,cfg);
            kind="Preset";
            if ~isequaln(base,cfg), kind="Customized"; end
            summary.Text=sprintf(['%s   |   S1–S6 %s   |   %d op   |   %s   |   Auto phases %s\n' ...
                'Seed %d   ·   ID %d–%d   ·   %g×   ·   Shift %g h\nWarm-up %g s   +   Observation %g s   =   %g s'], ...
                kind,mat2str(cfg.capacity),cfg.operatorCount,cfg.dispatchPolicy,mat2str(cfg.autoFailurePhases), ...
                cfg.seed,cfg.replication,cfg.replication+count.Value-1,speed.Value,cfg.shiftTime/3600,cfg.warmup,cfg.measurement,cfg.stopTime);
            note.Text='Settings apply to the next launch. Live metrics use every settled event.';
            win.UserData=cfg;
            ok=true;
        catch err
            note.Text=err.message;
        end
        start.Enable=ok;
    end
    function editParams(varargin)
        if ~refresh(), return; end
        editAssemblyParameters(cfg,@apply,scenario.Value);
    end
    function apply(value,slot)
        if ~isvalid(win), return; end
        cfg=value;
        scenario.Value=slot;
        first.Value=cfg.replication;
        seed.Value=cfg.seed;
        mode.Value='Custom';
        refresh();
    end
    function savePreset(varargin)
        if ~refresh(), return; end
        dest=fullfile(folder,'outputs','live_demo','presets');
        if ~isfolder(dest), mkdir(dest); end
        file=fullfile(dest,"preset_"+string(datetime('now','Format','yyyyMMdd_HHmmss_SSS'))+".mat");
        data=struct('version',2,'cfg',cfg,'slot',scenario.Value,'speed',speed.Value,'count',count.Value);
        save(file,'data','cfg');
        note.Text=file;
    end
    function loadSaved(varargin)
        [f,path]=uigetfile('*.mat','Open preset',fullfile(folder,'outputs','live_demo',filesep));
        if isequal(f,0), return; end
        try
            s=load(fullfile(path,f),'data');
            c=validateAssemblyConfig(s.data.cfg);
            AssemblyExperiment.validateCount(s.data.count,c.replication);
            if ~isfield(s.data,'version')
                % Legacy menu positions differ. Preserve custom parameters.
                if s.data.slot==2 && isequal(c.capacity,[4 6 2 2 1 2])
                    c.capacity=[4 3 3 3 1 2]; c.policy=8;
                end
                if isequal(c.autoFailurePhases,2), c.autoFailurePhases=[1 2 3]; end
                c=validateAssemblyConfig(c);
                s.data.slot=assemblyScenarioSlot(c.policy);
            end
            assemblyScenario(s.data.slot);
            validateattributes(s.data.speed,{'double'},{'scalar','positive','finite'});
            speed.Value=s.data.speed;
            count.Value=s.data.count;
            apply(c,s.data.slot);
        catch err
            note.Text=err.message;
        end
    end
    function launch(whichRun)
        if ~refresh(), return; end
        if ~isempty(findall(groot,'Tag','AssemblyControls'))
            note.Text='Close the current playback controls before starting another world.';
            return
        end
        start.Enable='off';
        note.Text='Opening Simulation 3D Viewer…';
        drawnow limitrate nocallbacks
        try
            if whichRun==0
                showAssembly3D(cfg,Count=count.Value,Slot=scenario.Value,Speed=speed.Value, ...
                    ApplyNext=@apply,LivePlots=false);
            else
                archive=fullfile(folder,'results','audited');
                if whichRun==1
                    file=fullfile(archive,'screening','baseline_trace.mat');
                else
                    file=fullfile(archive,'confirmation','improvement_first_trace.mat');
                end
                assert(isfile(file),'Replay MAT unavailable.');
                showAssembly3D(file,Slot=whichRun,Speed=15, ...
                    LivePlots=false,Fixture=whichRun==2,ApplyNext=@apply);
            end
            note.Text='Use Parameters in the viewer to prepare your next experiment.';
        catch err
            note.Text=err.message;
            disp(getReport(err,'extended'));
        end
        start.Enable='on';
    end
    function preview(index)
        if ~refresh(), return; end
        prev=findall(groot,'Tag','AssemblyPreview');
        delete(prev);
        plots=AssemblyLivePlots([],cfg,scenario.Value);
        plots.show(index);
    end
    function openModel(~,~)
        if ~refresh(), return; end
        try
            [~,model]=assemblySimEventsInput(cfg);
            assert(strcmp(get_param(model,'SimulationStatus'),'stopped'),'Stop live simulation first.');
            workspace=get_param(model,'ModelWorkspace');
            assignin(workspace,'cfg',cfg);
            open_system(model);
        catch err
            note.Text=err.message;
        end
    end
end

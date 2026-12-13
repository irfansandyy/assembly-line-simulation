function modelFile = buildAssemblySimEvents(config,options)
%BUILDASSEMBLYSIMEVENTS Build the native Gizmo model from its block and chart definitions.
arguments
    config (1,1) struct = assemblyConfig()
    options.Model (1,1) string {mustBeMember(options.Model, ...
        ["assembly_line","assembly_line_simevents_fast"])} = "assembly_line_simevents_fast"
end
settings = library.settingsLookup();
assert(settings.gatePass,'Assembly:NativeLibraryIndex','Resolve the SATK library settings before building.');
model = options.Model;
folder = assemblyProjectRoot();
loadedFolder = "fileparts(get_param('"+model+"','FileName'))";
if model ~= "assembly_line"
    folder = fullfile(folder,'outputs','simevents_migration');
    loadedFolder = "fileparts(fileparts("+loadedFolder+"))";
end
if ~isfolder(folder), mkdir(folder); end
modelFile = fullfile(folder,model+".slx");
assert(~bdIsLoaded(model),'Assembly:ModelOpen','Save and close %s before rebuilding it.',model);
load_system('sldelib');
new_system(char(model),'Model');
closeModel = onCleanup(@() close_system(model,0));
open_system(model);
workspace = get_param(model,'ModelWorkspace');
assignin(workspace,'cfg',config);
set_param(model,'SolverType','Variable-step','Solver','VariableStepDiscrete', ...
    'StopTime','cfg.stopTime','SaveTime','off','SaveOutput','off','SaveState','off', ...
    'SignalLogging','off','ReturnWorkspaceOutputs','on','ScreenColor','white');
set_param(model,'PostLoadFcn',"addpath(fullfile("+loadedFolder+",'src'),'-begin');", ...
    'StopFcn',sprintf(['assemblyNativeRuntime(''stopOwner'',get_param(''%s'',''Handle''),0); ' ...
        'assemblySimEventsRandom(''stop'',get_param(''%s'',''Handle''),0);'],model,model));

disp(model_read(model,"root","0"));
edit(model,"root",plantBlocks(model),"full");
plant = rootBlocks(model);
readChart = @(name) "blk_"+extractAfter(string(Simulink.ID.getSID(plant.(name))),":");
controlId = readChart("Line_Control");
sinkId = readChart("Completed");
logId = readChart("Event_Logger");
disp(model_read(model,controlId,"0"));
settingsWidth = numel(assemblySimEventsParameters(config))+1;
controlOps = controlChart(settingsWidth);
edit(model,controlId,controlOps,"full");
disp(model_read(model,sinkId,"0"));
sinkOps = completionChart();
edit(model,sinkId,sinkOps,"full");
disp(model_read(model,logId,"0"));
edit(model,logId,loggerBlocks(),"full");
logger = model+"/Event_Logger";
edit(model,logId,loggerLayout(rootBlocks(logger)),"incremental");
Simulink.BlockDiagram.routeLine(find_system(logger,'FindAll','on','SearchDepth',1,'Type','line'));

machine = find(sfroot,'-isa','Stateflow.Machine','Name',char(model));
charts = machine.find('-isa','Stateflow.Chart');
control = charts(strcmp({charts.Name},'Line_Control'));
sink = charts(strcmp({charts.Name},'Completed'));
assert(isscalar(control) && isscalar(sink));
sizeChartSignals(control,controlOps);
sizeChartSignals(sink,sinkOps);
edit(model,"root",plantWires(plant,control,sink),"full");
edit(model,"root",plantLayout(plant),"incremental");
lines = find_system(model,'FindAll','on','SearchDepth',1,'Type','line');
Simulink.BlockDiagram.routeLine(lines);
diagramLabel(model,"Gizmo assembly line",[25 28],24,true);
diagramLabel(model,"Stateflow · shared S4/S5 operator and station permits",[820 113],18,false);
diagramLabel(model,"Gizmo route and finite FIFO racks",[38 397],16,false);

viewer = string(Simulink.ID.getSID(control));
applySFAutolayout(char(model),layout.LayoutStateManager.instance(),dictionary,viewer, ...
    struct('type','hierarchical','orientation','top_to_bottom'));
set_param(model,'SimulationCommand','update');
check = model_check(model,"root",'["unconnected_ports","unconnected_lines"]');
assert(contains(string(check),"status: healthy"),'Assembly:NativeConnectivity','%s',check);
disp(check);
for scope = [controlId sinkId]
    report = model_check(model,scope,'["stateflow_lint"]');
    disp(report);
    assert(contains(string(report),"status: healthy"),'Assembly:ChartLint','%s',report);
end
% End layout editing before saving. A visible chart animates every event.
open_system(model);
set_param(model,'ZoomFactor','FitSystem');
drawnow;
save_system(model,char(modelFile));
end

function ops = plantLayout(blocks)
% Leave a direct entity route below the control ports and occupancy observations.
blue = '[0.88,0.93,0.99]';
rack = '[0.91,0.97,1.00]';
station = '[0.87,0.96,0.91]';
ops = {
    place(blocks.Line_Control,[25 150 1985 262],struct( ...
        'Orientation','down','BackgroundColor',blue,'ShowPortLabels','none','FontSize','17'))
    place(blocks.Initialize,[470 33 560 78],struct('Orientation','down'))
    place(blocks.Configuration,[1418 33 1563 78],struct('Orientation','down'))
    place(blocks.Event_Logger,[158 322 281 371],struct('BackgroundColor','[0.95,0.96,0.93]','FontSize','16'))
    place(blocks.Source_Handoff,[45 545 112 602],struct('BackgroundColor',rack,'FontSize','18'))
    place(blocks.S1,[165 545 225 602],struct('BackgroundColor',station,'FontSize','24'))
    place(blocks.Transfer_S1,[265 545 315 602],struct('ShowName','off'))
    place(blocks.Resident_S1,[90 470 191 497],struct('ShowName','off'))
    place(blocks.Completed,[2014 533 2134 618],struct( ...
        'BackgroundColor',blue,'ShowPortLabels','none','FontSize','18'))
    place(blocks.Native_Delivery_Log,[2170 556 2320 593],struct('ShowName','off'))
    };
hidden = struct('ShowName','off');
for index = 2:6
    s = string(index);
    x = 337+335*(index-2);
    ops{end+1} = place(blocks.("Seed_Buffer_S"+s),[x-8 345 x+45 382],hidden);
    ops{end+1} = place(blocks.("Initial_Stock_S"+s),[x 543 x+45 604],hidden);
    ops{end+1} = place(blocks.("Rack_S"+s),[x+59 545 x+133 602], ...
        struct('BackgroundColor',rack,'FontSize','23'));
    ops{end+1} = place(blocks.("Admit_S"+s),[x+153 545 x+197 602],hidden);
    ops{end+1} = place(blocks.("S"+s),[x+224 545 x+284 602], ...
        struct('BackgroundColor',station,'FontSize','24'));
    ops{end+1} = place(blocks.("Transfer_S"+s),[x+293 545 x+325 602],hidden);
    ops{end+1} = place(blocks.("Occupancy_S"+s),[x+5 468 x+102 495],hidden);
    ops{end+1} = place(blocks.("Resident_S"+s),[x+159 468 x+259 495],hidden);
end
end

function op = place(handle,rectangle,params)
params.Position = mat2str(rectangle);
op = struct('op','configure','target',blockId(handle),'params',params);
end

function diagramLabel(model,label,position,pointSize,isTitle)
note = Simulink.Annotation(model,label);
note.Position = position;
note.FontName = 'Times New Roman';
note.FontSize = pointSize;
if isTitle, note.FontWeight = 'bold'; end
end

function ops = plantBlocks(model)
ops = {
    native('Line_Control','Discrete-Event Chart',struct())
    native('Completed','Discrete-Event Chart',struct())
    native('Initialize','Entity Generator',struct('EntityType','Anonymous', ...
        'GenerateEntityAtSimulationStart','on','Period','cfg.stopTime+1'))
    block('Configuration','Constant',struct( ...
        'Value',"[assemblySimEventsParameters(cfg) get_param('"+model+"','Handle')]", ...
        'VectorParams1D','off'))
    native('Source_Handoff','Entity Queue',struct('Capacity','1'))
    block('Event_Logger','SubSystem',struct())
    logBlock('Native_Delivery_Log','nativeDelivered')
    };
for station = 1:6
    suffix = string(station);
    ops{end+1} = native("S"+suffix,'Entity Server',struct( ...
        'ServiceTimeValue','0','NumberEntitiesInBlock','on'));
    ops{end+1} = native("Transfer_S"+suffix,'Entity Gate',struct('OperatingMode','Release gate'));
    ops{end+1} = logBlock("Resident_S"+suffix,"nativeStation"+suffix);
    if station == 1, continue; end
    ops{end+1} = native("Initial_Stock_S"+suffix,'Entity Input Switch',struct());
    ops{end+1} = native("Seed_Buffer_S"+suffix,'Entity Queue',struct( ...
        'Capacity',"max(1,cfg.initialBuffer("+string(station-1)+"))"));
    ops{end+1} = native("Rack_S"+suffix,'Entity Queue',struct( ...
        'Capacity',"cfg.capacity("+suffix+")",'NumberEntitiesInBlock','on'));
    ops{end+1} = native("Admit_S"+suffix,'Entity Gate',struct('OperatingMode','Release gate'));
    ops{end+1} = logBlock("Occupancy_S"+suffix,"nativeRack"+suffix);
end
end

function ops = loggerBlocks()
ops = {
    element('TriggerPort','Settled_Snapshot',struct('TriggerType','message', ...
        'TriggerTime','on message available','ScheduleAsAperiodic','off'))
    element('Selector','Public_Columns',struct('InputPortWidth','196', ...
        'IndexOptionArray',{{'Index vector (dialog)'}}, ...
        'IndexParamArray',{{'1:(76+6*max([4 cfg.capacity]))'}}))
    element('ToWorkspace','Event_Log',struct('VariableName','assemblyLog','SaveFormat','Structure With Time'))
    line('#Settled_Snapshot.y1','#Public_Columns.u1')
    line('#Public_Columns.y1','#Event_Log.u1')
    };
indicators = ["Completed_Gizmos","Completed_After_Warmup","Rack_Occupancy","Station_Status"];
columns = ["1","21","2:7","8:13"];
for index = 1:numel(indicators)
    name = indicators(index);
    selector = name+"_Fields";
    ops{end+1} = element('Selector',selector,struct('InputPortWidth','76+6*max([4 cfg.capacity])', ...
        'IndexOptionArray',{{'Index vector (dialog)'}},'IndexParamArray',{{char(columns(index))}}));
    ops{end+1} = element('Display',name,struct());
    ops{end+1} = line('#Public_Columns.y1',"#"+selector+".u1");
    ops{end+1} = line("#"+selector+".y1","#"+name+".u1");
end
end

function ops = loggerLayout(b)
hideLabel = struct('ShowName','off');
ops = {
    place(b.Settled_Snapshot,[35 245 61 273],struct())
    place(b.Public_Columns,[137 233 197 283],struct())
    place(b.Event_Log,[360 30 540 66],struct())
    place(b.Completed_Gizmos_Fields,[269 105 319 149],hideLabel)
    place(b.Completed_Gizmos,[387 106 525 147],struct())
    place(b.Completed_After_Warmup_Fields,[269 189 319 233],hideLabel)
    place(b.Completed_After_Warmup,[387 191 525 232],struct())
    place(b.Rack_Occupancy_Fields,[269 310 319 354],hideLabel)
    place(b.Rack_Occupancy,[387 271 525 393],struct())
    place(b.Station_Status_Fields,[269 479 319 523],hideLabel)
    place(b.Station_Status,[387 440 525 562],struct())
    };
end

function ops = plantWires(b,controller,receiver)
c = blockId(b.Line_Control);
r = blockId(b.Completed);
ops = {
    line(blockId(b.Initialize)+".y1",c+port(controller,"Start","Input"))
    line(blockId(b.Configuration)+".y1",c+port(controller,"Settings","Input"))
    line(c+port(controller,"Snapshot","Output"),blockId(b.Event_Logger)+".trigger")
    line(r+port(receiver,"DeliveredId","Output"),blockId(b.Native_Delivery_Log)+".u1")
    };
for station = 1:6
    suffix = string(station);
    machine = blockId(b.("S"+suffix));
    transfer = blockId(b.("Transfer_S"+suffix));
    ops{end+1} = line(c+port(controller,"ReleaseS"+suffix,"Output"),transfer+".u1");
    ops{end+1} = line(machine+".y2",transfer+".u2");
    ops{end+1} = line(machine+".y1",blockId(b.("Resident_S"+suffix))+".u1");
    if station == 1
        handoff = blockId(b.Source_Handoff);
        ops{end+1} = line(c+port(controller,"NewGizmo","Output"),handoff+".u1");
        ops{end+1} = line(handoff+".y1",machine+".u1");
    else
        merge = blockId(b.("Initial_Stock_S"+suffix));
        rack = blockId(b.("Rack_S"+suffix));
        admit = blockId(b.("Admit_S"+suffix));
        ops{end+1} = line(blockId(b.("Transfer_S"+string(station-1)))+".y1",merge+".u1");
        seeding = blockId(b.("Seed_Buffer_S"+suffix));
        ops{end+1} = line(c+port(controller,"StockS"+suffix,"Output"),seeding+".u1");
        ops{end+1} = line(seeding+".y1",merge+".u2");
        ops{end+1} = line(merge+".y1",rack+".u1");
        ops{end+1} = line(c+port(controller,"LoadS"+suffix,"Output"),admit+".u1");
        ops{end+1} = line(rack+".y2",admit+".u2");
        ops{end+1} = line(rack+".y1",blockId(b.("Occupancy_S"+suffix))+".u1");
        ops{end+1} = line(admit+".y1",machine+".u1");
    end
    if station == 6
        ops{end+1} = line(transfer+".y1",r+port(receiver,"Gizmo","Input"));
    end
end
end

function ops = completionChart()
ops = {
    message('Gizmo','Input',0)
    data('DeliveredId','Output','1')
    state('Receive_Gizmos')
    arrow('?','Receive_Gizmos','{DeliveredId = 0;}',1)
    arrow('Receive_Gizmos','Receive_Gizmos', ...
        'Gizmo{assert(Gizmo.data == DeliveredId+1); DeliveredId = Gizmo.data;}',1)
    };
end

function ops = controlChart(settingsWidth)
snapshot = message('Snapshot','Output',280);
snapshot.arraySize = '196';
ops = {
    message('Start','Input',50)
    message('Continue','Local',240)
    data('Settings','Input',"[1 "+settingsWidth+"]")
    message('NewGizmo','Output',140)
    snapshot
    data('Moves','Local','[1 6]')
    data('Loads','Local','[1 6]')
    data('Stock','Local','[1 5]')
    data('Resolved','Local','[1 211]')
    data('Frame','Local','196')
    state('Ready_To_Initialize')
    state('Seeding_Downstream_Racks')
    state('Awaiting_Next_Deadline')
    state('Finishing_Same_Time_Transfers')
    state('Horizon_Complete')
    element('EMFunction','resolve',struct('Name','resolve','Script',strjoin({ ...
        'function packet = resolve(cfg,hit,reset,record)', ...
        'coder.extrinsic(''assemblyNativeRuntime'');', ...
        'persistent capture;', ...
        'if isempty(capture), capture = false; end', ...
        'if reset', ...
        '    reply = zeros(1,196);', ...
        '    reply = assemblyNativeRuntime(''isViewing'',cfg(90),0);', ...
        '    capture = reply(1) ~= 0;', ...
        'end', ...
        '[moves,loads,firstId,count,pending,frame] = assemblyNativeEpoch(cfg,hit,reset,record);', ...
        'packet = [moves,loads,firstId,count,pending,frame.''];', ...
        'if capture && record', ...
        '    width = 76+6*max([4; reshape(cfg(3:8),6,1)]);', ...
        '    assemblyNativeRuntime(''publish'',cfg(90),[hit;frame(1:width)]);', ...
        'end', ...
        'end'},newline)))
    };
for n = ["Horizon","SampleInterval","ClockHit","NextWake","Delay","Pending", ...
        "NextSample","ReportGap","SeedId","SourceId","Sources","Report"]
    ops{end+1} = data(n,'Local','1');
end
for station = 1:6
    s = string(station);
    ops{end+1} = message("ReleaseS"+s,'Output',100+6-station);
    if station > 1
        ops{end+1} = message("LoadS"+s,'Output',120+station);
        ops{end+1} = message("StockS"+s,'Output',20+6-station);
        ops{end+1} = junction("SeedS"+s);
    end
end
for n = ["Release6","Release5","Release4","Release3","Release2","Release1", ...
        "Admit2","Admit3","Admit4","Admit5","Admit6","Admit1","Check_Other_Permits", ...
        "Unpack_Decisions","Publish","Schedule","Schedule_Wake"]
    ops{end+1} = junction(n);
end
ops = [ops; {
    arrow('?','Ready_To_Initialize','',1)
    arrow('Ready_To_Initialize','Seeding_Downstream_Racks',action('Start', ...
        "Stock = Settings(63:67); SeedId=1; ClockHit=0; NextSample=0; " + ...
        "Horizon=Settings(75); SampleInterval=Settings(76); ReportGap=Horizon/50; send(Continue);"),1)
    arrow('Seeding_Downstream_Racks','SeedS6','Continue',1)
    arrow('Awaiting_Next_Deadline','Unpack_Decisions',action('after(Delay,sec)', ...
        "ClockHit=NextWake; Report=double(SampleInterval==0 || ClockHit==NextSample || ClockHit>=Horizon); " + ...
        "Resolved=resolve(Settings,ClockHit,false,Report~=0);"),1)
    arrow('Unpack_Decisions','Release6',action('', ...
        "Moves=Resolved(1:6); Loads=Resolved(7:12); SourceId=Resolved(13); " + ...
        "Sources=Resolved(14); Pending=Resolved(15); Frame=Resolved(16:end).';"),1)
    arrow('Finishing_Same_Time_Transfers','Release6','Continue',1)
    }];
for station = 6:-1:2
    suffix = string(station);
    index = string(station-1);
    name = "SeedS"+suffix;
    ops{end+1} = arrow(name,'Seeding_Downstream_Racks',action("[Stock("+index+")>0]", ...
        send("StockS"+suffix,'SeedId')+" SeedId=SeedId+1; Stock("+index+")=Stock("+index+")-1; send(Continue);"),1);
    if station > 2
        ops{end+1} = arrow(name,"SeedS"+index,'',2);
    else
        ops{end+1} = arrow(name,'Unpack_Decisions',action('', ...
            "Report=1; Resolved=resolve(Settings,ClockHit,true,true);"),2);
    end
end
for station = 6:-1:1
    this = string(station);
    following = "Release"+string(station-1);
    if station == 1, following = "Admit2"; end
    ops = [ops; pulse("Release"+this,following,"ReleaseS"+this,"Moves("+this+")")]; %#ok<AGROW>
end
for station = 2:6
    this = string(station);
    following = "Admit"+string(station+1);
    if station == 6, following = "Admit1"; end
    ops = [ops; pulse("Admit"+this,following,"LoadS"+this,"Loads("+this+")")]; %#ok<AGROW>
end
ops = [ops; {
    arrow('Admit1','Check_Other_Permits',action('[Sources>0]', ...
        send('NewGizmo','SourceId')+" SourceId=SourceId+1; Sources=Sources-1;"),1)
    arrow('Admit1','Check_Other_Permits','',2)
    arrow('Check_Other_Permits','Finishing_Same_Time_Transfers',action( ...
        '[any(Moves>0) || any(Loads(2:6)>0) || Sources>0]','send(Continue);'),1)
    arrow('Check_Other_Permits','Publish','',2)
    arrow('Publish','Schedule',action('[Report~=0]','Snapshot.data=Frame; send(Snapshot);'),1)
    arrow('Publish','Schedule','',2)
    arrow('Schedule','Horizon_Complete','[ClockHit>=Horizon]',1)
    arrow('Schedule','Schedule_Wake',action('[SampleInterval==0]','NextSample=ClockHit+ReportGap;'),2)
    arrow('Schedule','Schedule_Wake',action('[ClockHit==NextSample]', ...
        'NextSample=ClockHit+min(SampleInterval,ReportGap);'),3)
    arrow('Schedule','Schedule_Wake','',4)
    arrow('Schedule_Wake','Awaiting_Next_Deadline',action('', ...
        'NextWake=min([Pending,NextSample,Horizon]); Delay=NextWake-ClockHit;'),1)
    }];
end

function ops = pulse(from,to,messageName,counter)
ops = {arrow(from,to,action("["+counter+">0]",send(messageName,'1')+" "+counter+"="+counter+"-1;"),1); ...
    arrow(from,to,'',2)};
end

function label = send(messageName,value)
label = messageName+".data = "+value+"; send("+messageName+");";
end

function label = action(event,code)
code = replace(string(code),"send(Continue);",send('Continue','1'));
label = string(event)+"{"+newline+replace(code,"; ",";"+newline)+newline+"}";
end

function op = state(name)
op = element('State',name,struct('LabelString',name));
end

function op = junction(name)
op = element('Junction',name,struct());
end

function op = data(name,scope,size)
op = element('Data',name,struct('Name',name,'Scope',scope,'DataType','double'));
op.arraySize = size;
end

function op = message(name,scope,priority)
parameters = struct('Name',name,'Scope',scope,'DataType','double');
if scope ~= "Input", parameters.Priority = string(priority); end
op = element('Message',name,parameters);
end

function op = element(type,name,params)
op = struct('op','add_block','type',type,'name',name,'ref',name,'params',params);
end

function op = arrow(source,target,label,order)
if source ~= "?", source = "#"+source; end
op = struct('op','connect','target',source+" -> #"+target,'params',struct( ...
    'LabelString',label,'ExecutionOrder',order));
end

function op = native(name,type,params)
op = block(name,type,params);
path = find_system('sldelib','SearchDepth',1,'Name',type);
assert(isscalar(path),'Assembly:NativeLibraryBlock','Cannot resolve %s in the SimEvents library.',type);
op.ReferenceBlock = path{1};
end

function op = logBlock(name,variable)
op = block(name,'ToWorkspace',struct('VariableName',variable,'SaveFormat','Structure With Time'));
end

function op = block(name,type,params)
op = struct('op','add_block','name',name,'type',type,'params',params);
end

function op = line(source,target)
op = struct('op','connect','target',source+" -> "+target);
end

function identifier = port(chart,name,scope)
member = chart.find('-isa','Stateflow.Data','Name',char(name),'Scope',char(scope));
if isempty(member)
    member = chart.find('-isa','Stateflow.Message','Name',char(name),'Scope',char(scope));
end
assert(isscalar(member),'Assembly:NativeChartPort','Could not find the chart port %s.',name);
prefix = ".y";
if scope == "Input", prefix = ".u"; end
identifier = prefix+string(member.Port);
end

function sizeChartSignals(chart,ops)
% SATK sanitizes dotted properties in raw JSON. Apply the array contract
% through the Stateflow data API after authoring the chart with SATK.
for op = reshape(ops,1,[])
    if isfield(op{1},'arraySize')
        spec = op{1};
        type = 'Stateflow.Data';
        if strcmp(spec.type,'Message'), type = 'Stateflow.Message'; end
        datum = chart.find('-isa',type,'Name',char(spec.name));
        assert(isscalar(datum));
        datum.Props.Array.Size = char(spec.arraySize);
    end
end
end

function blocks = rootBlocks(model)
blocks = struct();
handles = find_system(char(model),'FindAll','on','SearchDepth',1,'Type','Block');
for h = reshape(handles,1,[])
    blocks.(get_param(h,'Name')) = h;
end
end

function id = blockId(handle)
id = "blk_"+extractAfter(string(Simulink.ID.getSID(handle)),":");
end

function edit(model,scope,ops,layout)
for k = 1:numel(ops)
    if isfield(ops{k},'arraySize'), ops{k} = rmfield(ops{k},'arraySize'); end
end
report = model_edit(model,scope,jsonencode(ops),layout);
if ~contains(string(report),"status: ok")
    disp(model_read(model,scope,"0"));
    disp(model_check(model,scope,'["unconnected_ports","unconnected_lines"]'));
    error('Assembly:NativeBuild','%s',report);
end
end

function window = editAssemblyParameters(config,onApply,slot)
%EDITASSEMBLYPARAMETERS Edit a run configuration and apply it through a callback.
arguments
    config (1,1) struct
    onApply (1,1) function_handle
    slot (1,1) double = 0
end

previous=findall(groot,'Type','figure','Tag','AssemblyParameters');
if ~isempty(previous), window=previous(1); figure(window); return; end
draft = validateAssemblyConfig(config);
window = uifigure('Name','Assembly Parameters','Position',[110 110 1050 665], ...
    'Tag','AssemblyParameters','Visible','off');
theme(window,'light');
layout = uigridlayout(window,[4 1],'Padding',[24 18 24 18], ...
    'RowHeight',{33,23,'1x',38},'RowSpacing',9);
uilabel(layout,'Text','Assembly parameters','FontSize',24,'FontWeight','bold');
context=uilabel(layout,'Text','Adjust the next run.', ...
    'FontColor',[.27 .34 .40]);

tabs = uitabgroup(layout);
runTab = uitab(tabs,'Title','Run settings');
stationTab = uitab(tabs,'Title','Stations');
partTab = uitab(tabs,'Title','Components');

settings = uigridlayout(runTab,[10 4],'Padding',[18 14 18 14], ...
    'ColumnWidth',{185,'1x',191,'1x'},'RowHeight',{32,28,28,28,28,28,28,28,31,'1x'}, ...
    'ColumnSpacing',13,'RowSpacing',8);
addLabel(settings,1,1,'Book preset');
presetItems = ["1  Baseline",compose("%d",2:64)];
presetItems(8)="8  Improvement S2, S3, S4";
preset = uidropdown(settings,'Items',presetItems,'ItemsData',1:64,'Tag','BookPreset');
place(preset,1,2);
reset = uibutton(settings,'Text','Load book defaults','ButtonPushedFcn',@loadPreset, ...
    'Tag','LoadBookDefaults');
place(reset,1,3);
addLabel(settings,1,4,'Keeps seed, ID and duration.');

fields.seed = numericField(settings,2,1,'Random seed','Seed');
fields.replication = numericField(settings,2,3,'Replication index','Replication');
fields.warmup = numericField(settings,3,1,'Warm-up (hours)','Warmup');
fields.measurement = numericField(settings,3,3,'Observation (hours)','Measurement');
fields.warmup.ValueChangedFcn = @refreshDuration;
fields.measurement.ValueChangedFcn = @refreshDuration;
fields.loadTime = numericField(settings,4,1,'Loading at every station (s)','LoadTime');
fields.unloadTime = numericField(settings,4,3,'Unloading at every station (s)','UnloadTime');
fields.shiftTime = numericField(settings,5,1,'Shift duration (hours)','ShiftTime');
addLabel(settings,5,3,'Operators for S4 and S5');
operators = uidropdown(settings,'Items',{'1 shared operator','2 dedicated operators'}, ...
    'ItemsData',[1 2],'Tag','AutomaticOperators');
place(operators,5,4);
fields.breakOffset = numericField(settings,6,1,'Break start from shift (hours)','BreakOffset');
fields.breakLength = numericField(settings,6,3,'Break duration (minutes)','BreakLength');
breakEnabled = uicheckbox(settings,'Text','Schedule a simultaneous break', ...
    'ValueChangedFcn',@refreshBreak,'Tag','BreakEnabled');
place(breakEnabled,7,[1 2]);
fields.outputInterval = numericField(settings,7,3,'Output interval (s)','OutputInterval');
addLabel(settings,8,1,'S4/S5 dispatch');
dispatch = uidropdown(settings,'Items',{'FIFO','Repair, unload, then load'}, ...
    'ItemsData',{'fifo','repair-unload-load'},'Tag','DispatchPolicy');
place(dispatch,8,2);
addLabel(settings,9,[3 4],'An interval of 0 records each event.');
duration = addLabel(settings,9,[1 2],'');
duration.FontWeight = 'bold';
duration.Tag = 'TotalDuration';

stationLayout = uigridlayout(stationTab,[5 1],'Padding',[18 14 18 14], ...
    'RowHeight',{22,'1x',23,61,24},'RowSpacing',9);
addLabel(stationLayout,1,1,'Rack S1 stays full. Put Inf in MTTF to disable random failures for a station.');
stations = uitable(stationLayout,'Tag','StationParameters', ...
    'ColumnName',{'Station','Rack capacity','Initial gizmos','Process mean (s)', ...
    'Process spread (s)','MTTF (min)','Repair mean (min)','Repair spread (min)'}, ...
    'ColumnWidth',{59,98,100,126,130,104,136,136}, ...
    'ColumnEditable',[false true true true true true true true], ...
    'RowName',{},'CellEditCallback',@syncSupplyRack);
place(stations,2,1);
phaseHeader = addLabel(stationLayout,3,1,'Work phases that count toward failure');
phaseHeader.FontWeight = 'bold';
phaseGrid = uigridlayout(stationLayout,[2 5],'Padding',[0 0 0 0], ...
    'ColumnWidth',{150,125,125,125,'1x'},'RowHeight',{24,24});
place(phaseGrid,4,1);
addLabel(phaseGrid,1,1,'Manual stations');
addLabel(phaseGrid,2,1,'Automatic stations');
phaseNames = ["Loading","Processing","Unloading","Replenishment"];
manualCodes = [1 2 3 5];
autoCodes = [1 2 3];
manualPhase = gobjects(1,numel(manualCodes));
autoPhase = gobjects(1,numel(autoCodes));
for k = 1:numel(manualCodes)
    manualPhase(k) = uicheckbox(phaseGrid,'Text',phaseNames(k), ...
        'Tag',"ManualPhase"+string(manualCodes(k)));
    place(manualPhase(k),1,k+1);
end
for k = 1:numel(autoCodes)
    autoPhase(k) = uicheckbox(phaseGrid,'Text',phaseNames(k), ...
        'Tag',"AutoPhase"+string(autoCodes(k)));
    place(autoPhase(k),2,k+1);
end
addLabel(stationLayout,5,1,'Spread is the half-range of the uniform distribution.');

partLayout = uigridlayout(partTab,[2 1],'Padding',[18 14 18 14], ...
    'RowHeight',{26,'1x'},'RowSpacing',9);
addLabel(partLayout,1,1, ...
    'Assign components to manual stations 1, 2, 3, and 6. Initial stock may be zero through one full batch.');
parts = uitable(partLayout,'Tag','ComponentParameters','RowName',{}, ...
    'ColumnName',{'Component','Station','Units per batch','Initial units','Replenishment time (s)'}, ...
    'ColumnWidth',{110,95,130,115,190},'ColumnEditable',[false true true true true]);
place(parts,2,1);

footer = uigridlayout(layout,[1 3],'Padding',[0 0 0 0],'ColumnWidth',{'1x',98,146});
status = uilabel(footer,'Tag','ParameterStatus','FontColor',[.27 .34 .40]);
uibutton(footer,'Text','Cancel','ButtonPushedFcn',@(~,~) delete(window),'Tag','CancelParameters');
uibutton(footer,'Text','Apply parameters','FontWeight','bold','BackgroundColor',[.10 .38 .51], ...
    'FontColor',[1 1 1],'ButtonPushedFcn',@apply,'Tag','ApplyParameters');

populate(draft);
window.Visible = 'on';

    function populate(value)
        draft = value;
        context.Text="Next experiment  ·  Slot "+slot+"  ·  Apply leaves any running experiment unchanged.";
        preset.Value = value.policy;
        operators.Value = value.operatorCount;
        dispatch.Value = char(value.dispatchPolicy);
        fields.seed.Value = value.seed;
        fields.replication.Value = value.replication;
        fields.warmup.Value = value.warmup/3600;
        fields.measurement.Value = value.measurement/3600;
        fields.loadTime.Value = value.loadTime;
        fields.unloadTime.Value = value.unloadTime;
        fields.shiftTime.Value = value.shiftTime/3600;
        fields.outputInterval.Value = value.outputInterval;
        breakEnabled.Value = isfinite(value.breakOffset) && value.breakLength > 0;
        fields.breakOffset.Value = min(value.breakOffset,value.shiftTime/2)/3600;
        if breakEnabled.Value
            fields.breakOffset.Value = value.breakOffset/3600;
        end
        fields.breakLength.Value = value.breakLength/60;
        if ~breakEnabled.Value
            fields.breakLength.Value = min(30,value.shiftTime/120);
        end
        refreshBreak();
        refreshDuration();

        stations.Data = table("S"+string((1:6)'),value.capacity(:), ...
            [value.capacity(1) value.initialBuffer]',value.processMean(:),value.processSpread(:), ...
            value.meanFailure(:)/60,value.meanRepair(:)/60,value.repairSpread(:)/60, ...
            'VariableNames',{'Station','Capacity','InitialGizmos','ProcessMean', ...
            'ProcessSpread','MeanFailure','MeanRepair','RepairSpread'});
        parts.Data = table(string(('A':'F')'),value.partStation(:),value.batchSize(:), ...
            value.initialParts(:),value.resupplyTime(:), ...
            'VariableNames',{'Component','Station','BatchSize','InitialUnits','ResupplyTime'});
        set(manualPhase,{'Value'},num2cell(ismember(manualCodes,value.manualFailurePhases)'));
        set(autoPhase,{'Value'},num2cell(ismember(autoCodes,value.autoFailurePhases)'));
        status.Text = '';
    end

    function loadPreset(~,~)
        slot=assemblyScenarioSlot(preset.Value);
        value=assemblyScenario(slot);
        value.seed=fields.seed.Value;
        value.replication=fields.replication.Value;
        value.warmup=fields.warmup.Value*3600;
        value.measurement=fields.measurement.Value*3600;
        populate(value);
        status.Text = sprintf('Loaded book preset %d.',draft.policy);
    end

    function syncSupplyRack(~,event)
        if event.Indices(1) == 1 && ismember(event.Indices(2),[2 3])
            edited = stations.Data;
            edited.InitialGizmos(1) = edited.Capacity(1);
            stations.Data = edited;
            if event.Indices(2) == 3
                status.Text = 'Rack S1 stays full at its configured capacity.';
            end
        end
    end

    function refreshBreak(varargin)
        fields.breakOffset.Enable = breakEnabled.Value;
        fields.breakLength.Enable = breakEnabled.Value;
    end

    function refreshDuration(varargin)
        hours = fields.warmup.Value + fields.measurement.Value;
        duration.Text = sprintf('Total horizon  %.6g hours',hours);
    end

    function apply(~,~)
        try
            value = draft;
            value.seed = fields.seed.Value;
            value.replication = fields.replication.Value;
            value.operatorCount = operators.Value;
            value.dispatchPolicy = dispatch.Value;
            value.loadTime = fields.loadTime.Value;
            value.unloadTime = fields.unloadTime.Value;
            value.shiftTime = fields.shiftTime.Value*3600;
            value.warmup = fields.warmup.Value*3600;
            value.measurement = fields.measurement.Value*3600;
            value.outputInterval = fields.outputInterval.Value;
            if breakEnabled.Value
                value.breakOffset = fields.breakOffset.Value*3600;
                value.breakLength = fields.breakLength.Value*60;
                if value.breakLength == 0
                    error('Assembly:EmptyScheduledBreak','Enter a positive break duration or clear the break option.');
                end
            else
                value.breakLength = 0;
                value.breakOffset = Inf;
            end

            data = stations.Data;
            value.capacity = data.Capacity;
            value.initialBuffer = data.InitialGizmos(2:6);
            value.processMean = data.ProcessMean;
            value.processSpread = data.ProcessSpread;
            value.meanFailure = data.MeanFailure*60;
            value.meanRepair = data.MeanRepair*60;
            value.repairSpread = data.RepairSpread*60;
            value.manualFailurePhases = manualCodes([manualPhase.Value]);
            value.autoFailurePhases = autoCodes([autoPhase.Value]);

            data = parts.Data;
            value.partStation = data.Station;
            value.batchSize = data.BatchSize;
            value.initialParts = data.InitialUnits;
            value.resupplyTime = data.ResupplyTime;

            value=validateAssemblyConfig(value);
            if nargin(onApply)==2, onApply(value,slot); else, onApply(value); end
            if isvalid(window)
                delete(window);
            end
        catch failure
            if isvalid(window)
                uialert(window,failure.message,'Check parameters');
            else
                rethrow(failure);
            end
        end
    end
end

function field = numericField(grid,row,column,label,tag)
addLabel(grid,row,column,label);
field = uieditfield(grid,'numeric','Limits',[0 Inf],'Tag',tag,'ValueDisplayFormat','%.9g');
place(field,row,column+1);
end

function label = addLabel(grid,row,column,text)
label = uilabel(grid,'Text',text);
place(label,row,column);
end

function place(component,row,column)
component.Layout.Row = row;
component.Layout.Column = column;
end

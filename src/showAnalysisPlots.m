function fig = showAnalysisPlots(group,parent,index)
%SHOWANALYSISPLOTS Inspect saved analysis data using interactive MATLAB axes.
arguments
    group (1,1) string {mustBeMember(group,["input","output"])} = "output"
    parent = []
    index = 1
end

root = assemblyProjectRoot();
analysisFolder = fullfile(root,'results','analysis');
migration = fullfile(root,'outputs','simevents_migration');
imageFolder = fullfile(migration,'interactive',group);
inputFolder = fullfile(migration,'input');
if ~all(isfile(fullfile(inputFolder,["distributionParameters.csv","syntheticInputSamples.csv","systemParameters.csv"])))
    inputFolder = fullfile(analysisFolder,'input');
end
if group == "input"
    dashboardTitle = "Input analysis";
    labels = ["Processing times","Times to failure","Repair times"];
    fileNames = ["processingTimes","failureTimes","repairTimes"];
    sources = [ ...
        "Synthetic draws for manual stations. Banks Table 3, printed page 521.", ...
        "Synthetic draws for stations with random failures. Banks Table 4, printed page 521.", ...
        "Synthetic draws for stations with repairs. Banks Table 4, printed page 521."];
    data.parameters = readSource(fullfile(inputFolder,'distributionParameters.csv'));
    data.samples = readSource(fullfile(inputFolder,'syntheticInputSamples.csv'));
else
    dashboardTitle = "Output analysis";
    labels = ["Welch warmup","Baseline throughput","Baseline station status", ...
        "Paired configurations"];
    fileNames = ["welch_warmup","baseline_throughput","baseline_station_status", ...
        "paired_configurations"];
    sources = [ ...
        "Independent Simulink diagnostics at one-minute intervals. Banks Figures 5 and 6, printed pages 435 and 436.", ...
        "Independent baseline replications and 95% t intervals. Banks, printed page 523.", ...
        "Station shares use elapsed time. Active repair and the book's down category have different definitions.", ...
        "Output is paired by replication ID using common random numbers. Banks, printed pages 524 and 525."];
    outputFolder = fullfile(migration,'analysis_output');
    baselineRuns = fullfile(migration,'experiments','replications','replication_01.csv');
    if ~isfile(baselineRuns)
        baselineRuns = fullfile(migration,'historical','replications','replication_01.csv');
    end
    required = ["welch_curves.csv","welch_sensitivity.csv","baseline_throughput.csv", ...
        "baseline_station_status.csv","paired_configurations.csv"];
    if ~all(isfile(fullfile(outputFolder,required))) || ~isfile(baselineRuns)
        dashboardTitle = "Output analysis (archive)";
        outputFolder = fullfile(analysisFolder,'output');
        baselineRuns = fullfile(root,'results','experiments','replications','replication_01.csv');
    end
    data.welch = readSource(fullfile(outputFolder,'welch_curves.csv'));
    data.sensitivity = readSource(fullfile(outputFolder,'welch_sensitivity.csv'));
    data.schedule = readSource(fullfile(inputFolder,'systemParameters.csv'));
    data.baseline = readSource(fullfile(outputFolder,'baseline_throughput.csv'));
    data.baselineRuns = readSource(baselineRuns);
    data.stations = readSource(fullfile(outputFolder,'baseline_station_status.csv'));
    data.paired = readSource(fullfile(outputFolder,'paired_configurations.csv'));
end

activeLayout=[];
if ~isempty(parent)
    plotPanel=parent;
    selectPlot(struct('Value',index),[]);
    fig=activeLayout;
    return
end
fig = uifigure('Name',dashboardTitle + " | Gizmo assembly line", ...
    'Position',[110 70 1180 775],'Color',[.96 .97 .98], ...
    'Visible','off','Tag','AssemblyAnalysisFigure');
theme(fig,'light');
layout = uigridlayout(fig,[4 3],'Padding',[18 14 18 14], ...
    'ColumnWidth',{'1x',235,105},'RowHeight',{37,'1x',24,21}, ...
    'RowSpacing',7,'ColumnSpacing',12,'BackgroundColor',[.96 .97 .98]);
heading = uilabel(layout,'Text',dashboardTitle,'FontWeight','bold', ...
    'FontSize',24,'FontColor',[.11 .20 .25]);
heading.Layout.Row = 1;
heading.Layout.Column = 1;

menu = uidropdown(layout,'Items',labels,'ItemsData',1:numel(labels), ...
    'Value',1,'ValueChangedFcn',@selectPlot,'Tag','AnalysisPlotMenu', ...
    'Tooltip','Choose an analysis chart');
menu.Layout.Row = 1;
menu.Layout.Column = 2;
saveButton = uibutton(layout,'Text','Save PNG...','ButtonPushedFcn',@savePlot, ...
    'Tooltip','Choose a path for the current chart view','Tag','AnalysisSavePng');
saveButton.Layout.Row = 1;
saveButton.Layout.Column = 3;

plotPanel = uipanel(layout,'BorderType','none','BackgroundColor','white', ...
    'Tag','AnalysisPlotPanel');
plotPanel.Layout.Row = 2;
plotPanel.Layout.Column = [1 3];
sourceLabel = uilabel(layout,'FontSize',12,'FontColor',[.24 .32 .39], ...
    'Tag','AnalysisSource');
sourceLabel.Layout.Row = 3;
sourceLabel.Layout.Column = [1 3];
controlLabel = uilabel(layout,'Text', ...
    'Hover over a chart for zoom, pan, data tips, and reset.', ...
    'FontSize',11,'FontColor',[.32 .40 .48]);
controlLabel.Layout.Row = 4;
controlLabel.Layout.Column = [1 3];

activeLayout = [];
try
    selectPlot(menu,[]);
catch cause
    delete(fig);
    rethrow(cause);
end
fig.Visible = 'on';

    function selectPlot(control,~)
        if ~isempty(activeLayout) && isgraphics(activeLayout)
            delete(activeLayout);
        end
        if group == "input"
            activeLayout = plotInputDistribution(plotPanel,data,control.Value);
        else
            switch control.Value
                case 1
                    activeLayout = plotWarmup(plotPanel,data.welch,data.sensitivity,data.schedule);
                case 2
                    activeLayout = plotBaseline(plotPanel,data.baseline,data.baselineRuns);
                case 3
                    activeLayout = plotStationStatus(plotPanel,data.stations);
                case 4
                    activeLayout = plotPairedComparisons(plotPanel,data.paired);
            end
        end
        if isempty(parent), sourceLabel.Text = sources(control.Value); end
    end

    function savePlot(~,~)
        try
            if ~isfolder(imageFolder)
                mkdir(imageFolder);
            end
            stem = fileNames(menu.Value) + "_interactive";
            suggestedPath = fullfile(imageFolder,stem + ".png");
            serial = 2;
            while isfile(suggestedPath)
                suggestedPath = fullfile(imageFolder,stem + "_" + serial + ".png");
                serial = serial + 1;
            end
            [file,folder] = uiputfile({'*.png','PNG image (*.png)'}, ...
                'Save analysis plot',char(suggestedPath));
            if isequal(file,0)
                return
            end
            path = fullfile(folder,file);
            [~,~,extension] = fileparts(path);
            if isempty(extension)
                path = [path '.png'];
                if isfile(path) && ~strcmp(uiconfirm(fig, ...
                        'A PNG with this name already exists. Replace it?', ...
                        'Confirm replacement','Options',{'Replace','Cancel'}, ...
                        'DefaultOption',2,'CancelOption',2),'Replace')
                    return
                end
            elseif ~strcmpi(extension,'.png')
                uialert(fig,'Use the .png filename extension.','Save as PNG');
                return
            end
            exportgraphics(activeLayout,path,'Resolution',150,'BackgroundColor','white', ...
                'Padding',14);
        catch cause
            uialert(fig,cause.message,'Could not save plot');
        end
    end
end

function data = readSource(path)
assert(isfile(path),'Assembly:MissingAnalysisData','Analysis data file is missing. %s',path);
data = readtable(path,'TextType','string','Delimiter',',','VariableNamingRule','preserve');
end

function layout = plotInputDistribution(parent,data,family)
inputNames = ["Processing time","Time to failure","Repair time"];
chartTitles = ["Manual processing times","Times to failure","Repair times"];
axisTitles = ["Processing duration (seconds)","Active working time (minutes)", ...
    "Repair duration (minutes)"];
input = inputNames(family);
rows = data.parameters(data.parameters.Input == input & ...
    data.parameters.Distribution ~= "Constant",:);
layout = makeLayout(parent,2,ceil(height(rows)/2),chartTitles(family));
xlabel(layout,axisTitles(family));
ylabel(layout,'Density');
for index = 1:height(rows)
    row = rows(index,:);
    mask = data.samples.Input == input & data.samples.Station == row.Station;
    values = data.samples.Value(mask);
    ax = makeAxes(layout);
    lower = row.LowerBound;
    upper = row.UpperBound;
    if row.Distribution == "Uniform"
        pad = 0.10 * (upper-lower);
        edges = linspace(lower,upper,19);
        x = [lower-pad lower lower upper upper upper+pad];
        y = [0 0 1/(upper-lower) 1/(upper-lower) 0 0];
        stationNote = sprintf('Uniform %.2f to %.2f',lower,upper);
    else
        upper = max(max(values),-row.Mean*log(.01));
        edges = linspace(0,upper,24);
        x = linspace(0,upper,200);
        y = exp(-x/row.Mean)/row.Mean;
        stationNote = sprintf('Exponential mean %.2f',row.Mean);
    end
    bars = histogram(ax,values,edges,'Normalization','pdf','FaceColor','#176C77', ...
        'FaceAlpha',.58,'EdgeColor','white');
    density = plot(ax,x,y,'Color','#A65D18','LineWidth',2);
    xlim(ax,[x(1) x(end)]);
    title(ax,"Station " + row.Station);
    subtitle(ax,stationNote);
end
key = styleLegend(ax,[bars density],["Synthetic samples","Theoretical density"]);
key.Layout.Tile = 'south';
end

function layout = plotWarmup(parent,curves,sensitivity,schedule)
runs = sensitivity.Replications(1);
layout = makeLayout(parent,2,1,sprintf('Welch warmup across %d independent baseline runs',runs));
mins = curves.BucketEndMinute;
booksWarmup = sensitivity.BookWarmupMinute(1);
windowSizes = sensitivity.WindowBins';
breakStart = 60 * schedule.Value(schedule.Parameter == "Break start");
breakEnd = breakStart + schedule.Value(schedule.Parameter == "Break length");
raw = [curves.EnsembleGizmosPerHour curves.EnsembleTimeWeightedWip];
reference = [sensitivity.ReferenceGizmosPerHour(1) sensitivity.ReferenceTimeWeightedWip(1)];
chartColumns = ["GizmosPerHour_Window","Wip_Window"];
metricTitles = ["Completed output","Work in process"];
units = ["Gizmos per hour","Gizmos in the line"];
colors = ["#446995","#176C77","#9F5127"];
for index = 1:2
    ax = makeAxes(layout);
    upper = ceil(max(raw(:,index))*1.07);
    scheduledBreak = patch(ax,[breakStart breakEnd breakEnd breakStart],[0 0 upper upper], ...
        [.95 .87 .70],'FaceAlpha',.48,'EdgeColor','none','PickableParts','none');
    observed = plot(ax,mins,raw(:,index),'Color','#A5AFBB','LineWidth',.8);
    windows = gobjects(1,numel(windowSizes));
    for i = 1:numel(windowSizes)
        column = chartColumns(index) + windowSizes(i);
        windows(i) = plot(ax,mins,curves.(column),'Color',colors(i),'LineWidth',1.7);
    end
    warmup = xline(ax,booksWarmup,'--','Color','#653776','LineWidth',1.2);
    referenceLine = yline(ax,reference(index),':','Color','#455160','LineWidth',1.15);
    xlim(ax,[0 mins(end)]);
    ylim(ax,[0 upper]);
    title(ax,metricTitles(index));
    ylabel(ax,units(index));
    xticks(ax,0:60:mins(end));
end
xlabel(layout,'Time since initialization (minutes)');
key = styleLegend(ax,[observed windows warmup scheduledBreak referenceLine], ...
    ["Ensemble mean","MA " + windowSizes + " min", ...
    "Book warmup (" + booksWarmup + " min)","Scheduled break","Pre-break reference"]);
key.NumColumns = 4;
key.Layout.Tile = 'south';
end

function layout = plotBaseline(parent,summary,replications)
layout = makeLayout(parent,1,2,'Baseline throughput');
left = makeAxes(layout);
histogram(left,replications.GizmosPerShift,'NumBins',5,'FaceColor','#176C77', ...
    'FaceAlpha',.60,'EdgeColor','white');
xline(left,summary.Mean,'--','Mean','Color','#176C77');
xline(left,summary.Target,':','Target','Color','#A65D18','LabelHorizontalAlignment','left');
title(left,sprintf('Distribution across %d replications',summary.Replications));
xlabel(left,'Gizmos per shift');
ylabel(left,'Replication count');
yticks(left,0:ceil(left.YLim(2)));

right = makeAxes(layout);
drawIntervals(right,2,summary.Mean,summary.Lower95,summary.Upper95,'#176C77',true);
drawIntervals(right,1,summary.BookMean,summary.BookLower95,summary.BookUpper95,'#A65D18',true);
xline(right,summary.Target,':',sprintf('Target %g',summary.Target),'Color','#A65D18', ...
    'LabelHorizontalAlignment','left');
yticks(right,[1 2]);
yticklabels(right,{'Banks, p. 523','Simulink'});
ylim(right,[0.5 2.5]);
xlim(right,[min([summary.BookLower95; summary.Lower95])-4, ...
    max([summary.BookUpper95; summary.Upper95; summary.Target])+4]);
title(right,'Mean and 95% confidence interval');
xlabel(right,'Gizmos per shift');
end

function layout = plotStationStatus(parent,summary)
layout = makeLayout(parent,1,2,'Baseline station status');
left = makeAxes(layout);
categories = ["Busy","Blocked","Starved","Repair","WaitingForOperator","Break"];
chartLabels = ["Busy","Blocked","Starved","Active repair","Waiting for operator","Break"];
stations = unique(summary.Station);
share = zeros(numel(stations),numel(categories));
for index = 1:numel(categories)
    state = sortrows(summary(summary.Status == categories(index),:),'Station');
    share(:,index) = state.MeanPercent;
end
bars = barh(left,stations,share,.62,'stacked','EdgeColor','none');
colors = ["#146F79","#C97728","#7A8DAA","#BA5350","#755994","#D4DEDF"];
for index = 1:numel(bars)
    bars(index).FaceColor = colors(index);
end
yticks(left,stations);
yticklabels(left,"S"+stations);
left.YDir = 'reverse';
xlim(left,[0 100]);
title(left,'Time-weighted station status');
xlabel(left,'Share of observed time (%)');
key = styleLegend(left,bars,chartLabels);
key.Location = 'southoutside';
key.NumColumns = 2;

right = makeAxes(layout);
selectedStations = [3 4 5 4 5];
selectedStates = ["Blocked","WaitingForOperator","WaitingForOperator","Repair","Repair"];
selectedLabels = ["S3 blocked","S4 waiting for operator","S5 waiting for operator", ...
    "S4 repair / down","S5 repair / down"];
rows = zeros(size(selectedStations));
for index = 1:numel(rows)
    rows(index) = find(summary.Station == selectedStations(index) & ...
        summary.Status == selectedStates(index),1);
end
data = summary(rows,:);
y = (1:height(data))';
model = drawIntervals(right,y-.12,data.MeanPercent,data.Lower95,data.Upper95,'#176C77',true);
book = drawIntervals(right,y+.12,NaN(size(y)),data.BookLower95,data.BookUpper95,'#A65D18',false);
yticks(right,y);
yticklabels(right,selectedLabels);
right.YDir = 'reverse';
ylim(right,[.5 height(data)+.5]);
xlim(right,[0 ceil(max([data.Upper95;data.BookUpper95])/2)*2]);
title(right,'Selected metrics from Table 6');
xlabel(right,'Share of observed time (%)');
key = styleLegend(right,[model book],["Simulink","Banks"]);
key.Location = 'southoutside';
end

function layout = plotPairedComparisons(parent,summary)
layout = makeLayout(parent,1,2,'Paired differences from baseline');
left = makeAxes(layout);
colors = ["#176C77","#A65D18"];
operators = gobjects(1,2);
for count = 1:2
    data = summary(summary.AutoOperators == count,:);
    center = data.MeanPairedDifference;
    operators(count) = errorbar(left,data.Configuration,center,center-data.PairedLower95, ...
        data.PairedUpper95-center,'o','Color',colors(count),'MarkerFaceColor',colors(count), ...
        'LineStyle','none','MarkerSize',4,'CapSize',3);
    operators(count).DataTipTemplate.DataTipRows = [ ...
        dataTipTextRow('Configuration',data.Configuration); ...
        dataTipTextRow('Gizmos per shift',center,'%.2f'); ...
        dataTipTextRow('Lower 95%',data.PairedLower95,'%.2f'); ...
        dataTipTextRow('Upper 95%',data.PairedUpper95,'%.2f')];
end
yline(left,0,':','Color',[.35 .4 .44]);
xlim(left,[0 max(summary.Configuration)+1]);
xticks(left,[1 16 32 48 64]);
title(left,'All 64 configurations');
xlabel(left,'Configuration ID');
ylabel(left,'Difference (Gizmos per shift)');
key = styleLegend(left,operators,["One operator","Two operators"]);
key.Location = 'southeast';

right = makeAxes(layout);
data = sortrows(summary(isfinite(summary.BookTable7Row),:),'BookTable7Row');
y = data.BookTable7Row;
model = drawIntervals(right,y-.12,data.MeanPairedDifference, ...
    data.PairedLower95,data.PairedUpper95,'#176C77',true);
book = drawIntervals(right,y+.12,data.BookMeanPairedDifference, ...
    data.BookPairedLower95,data.BookPairedUpper95,'#A65D18',true);
for curve = [model book]
    curve.DataTipTemplate.DataTipRows = [dataTipTextRow('Table 7 row',y); ...
        dataTipTextRow('Configuration',data.Configuration); ...
        dataTipTextRow('Gizmos per shift',curve.XData,'%.2f')];
end
yticks(right,y);
right.YDir = 'reverse';
ylim(right,[.5 max(y)+.5]);
xlim(right,[0 ceil(max([data.PairedUpper95;data.BookPairedUpper95])/5)*5]);
title(right,'Configurations reported in Table 7');
xlabel(right,'Difference (Gizmos per shift)');
ylabel(right,'Table 7 row');
key = styleLegend(right,[model book],["Simulink","Banks"]);
key.Location = 'southoutside';
end

function layout = makeLayout(parent,rows,columns,chartTitle)
layout = tiledlayout(parent,rows,columns,'Padding','compact','TileSpacing','compact');
title(layout,chartTitle,'FontName','Arial','FontSize',19,'FontWeight','bold');
end

function ax = makeAxes(layout)
ax = nexttile(layout);
hold(ax,'on');
grid(ax,'on');
ax.Box = 'off';
ax.GridAlpha = .19;
ax.FontName = 'Arial';
ax.FontSize = 11;
ax.Layer = 'top';
axtoolbar(ax,{'zoomin','zoomout','pan','datacursor','restoreview'});
end

function key = styleLegend(ax,objects,labels)
key = legend(ax,objects,labels,'Box','off','Orientation','horizontal', ...
    'AutoUpdate','off','FontSize',10);
end

function handle = drawIntervals(ax,y,c,low,high,color,showCenter)
for index = 1:numel(y)
    interval = plot(ax,[low(index) high(index)],[y(index) y(index)],'-', ...
        'Color',color,'LineWidth',1.7);
end
handle = interval;
if showCenter
    handle = plot(ax,c,y,'o','Color',color,'MarkerFaceColor',color,'MarkerSize',4.5);
    handle.DataTipTemplate.DataTipRows = [dataTipTextRow('Mean',c,'%.2f'); ...
        dataTipTextRow('Lower 95%',low,'%.2f');dataTipTextRow('Upper 95%',high,'%.2f')];
end
end

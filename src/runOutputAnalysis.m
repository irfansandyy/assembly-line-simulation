function results = runOutputAnalysis(projectRoot,options)
% Summarize the 640 recorded experiment runs and check initialization bias.
arguments
    projectRoot (1,1) string = string(assemblyProjectRoot())
    options.ReplicationFolder (1,1) string = fullfile(projectRoot,'outputs','simevents_migration','experiments','replications')
    options.DiagnosticFile (1,1) string = fullfile(projectRoot,'outputs','simevents_migration','diagnostics','warmup_diagnostics.mat')
    options.ResultsFolder (1,1) string = fullfile(projectRoot,'outputs','simevents_migration','analysis_output')
    options.ImageFolder (1,1) string = fullfile(projectRoot,'outputs','simevents_migration','analysis_output','figures')
    options.Resolution (1,1) double {mustBeInteger,mustBePositive} = 150
end

resultsFolder = options.ResultsFolder;
imageFolder = options.ImageFolder;
if ~isfolder(resultsFolder)
    mkdir(resultsFolder);
end
if ~isfolder(imageFolder)
    mkdir(imageFolder);
end

statusNames = ["Busy","Blocked","Starved","Repair","WaitingForOperator","Break"];
[throughput, stationPercent] = readRuns(options.ReplicationFolder,statusNames);
baseline = throughput(:,1);
sampleCount = numel(baseline);
degreesOfFreedom = sampleCount - 1;
critical = sqrt(degreesOfFreedom * (1 / betaincinv(0.05,degreesOfFreedom/2,0.5) - 1));
baselineCI = confidenceInterval(baseline,critical);
bookBaseline = [365.7 364.5 366.8];
target = 390;

results.baseline = array2table([sampleCount,baselineCI,std(baseline), ...
    bookBaseline,target,baselineCI(1)-bookBaseline(1),baselineCI(1)-target], ...
    'VariableNames',{'Replications','Mean','Lower95','Upper95', ...
    'StandardDeviation','BookMean','BookLower95','BookUpper95', ...
    'Target','DifferenceFromBookMean','DifferenceFromTarget'});
results.baselineStation = summarizeBaselineStation(stationPercent,statusNames,critical);
[results.paired,results.pairedStation] = summarizePairs( ...
    throughput,stationPercent,statusNames,critical);
[results.welchCurves,results.welchSensitivity] = analyzeWelchWarmup( ...
    options.DiagnosticFile,fullfile(imageFolder,'welch_warmup.png'),options.Resolution);

writeTable(results.baseline,resultsFolder,'baseline_throughput.csv');
writeTable(results.baselineStation,resultsFolder,'baseline_station_status.csv');
writeTable(results.paired,resultsFolder,'paired_configurations.csv');
writeTable(results.pairedStation,resultsFolder,'paired_station_status.csv');
writeTable(results.welchCurves,resultsFolder,'welch_curves.csv');
writeTable(results.welchSensitivity,resultsFolder,'welch_sensitivity.csv');

plotBaseline(baseline,baselineCI,bookBaseline,target, ...
    fullfile(imageFolder,'baseline_throughput.png'),options.Resolution);
plotStationStatus(results.baselineStation,fullfile(imageFolder,'baseline_station_status.png'),options.Resolution);
plotPairedResults(results.paired,fullfile(imageFolder,'paired_configurations.png'),options.Resolution);
end

function [throughput, stationPercent] = readRuns(folder,statusNames)
replicationIds = (1:10)';
throughput = zeros(10,64);
stationPercent = zeros(10,6,6,64);
for configuration = 1:64
    file = fullfile(folder,sprintf('replication_%02d.csv',configuration));
    assert(isfile(file),'Gizmo:MissingReplications','Replication file is missing. %s',file);
    run = sortrows(readtable(file,'Delimiter',',','VariableNamingRule','preserve'),'Replication');
    assert(isequal(run.Replication,replicationIds) && all(run.Configuration == configuration), ...
        'Gizmo:InvalidReplications','Replication or configuration IDs do not match. %s',file);
    throughput(:,configuration) = run.GizmosPerShift;
    for station = 1:6
        columns = "S" + station + "_" + statusNames;
        stationPercent(:,station,:,configuration) = reshape(run{:,columns},10,1,6);
    end
end
assert(all(isfinite(throughput) & throughput >= 0,'all'), ...
    'Gizmo:InvalidThroughput','Output per shift must be finite and nonnegative.');
assert(all(isfinite(stationPercent) & stationPercent >= 0 & stationPercent <= 100,'all') ...
    && all(abs(sum(stationPercent,3)-100) < 1e-7,'all'), ...
    'Gizmo:InvalidStationTime','The six statuses must cover 100 percent of each station time.');
end

function summary = summarizeBaselineStation(stationPercent,statusNames,critical)
% Bounds in Table 6, printed page 524. Columns are lower/upper bounds for
% down, blocked, starved, and waiting for operator. Station 6 is absent.
book = [8.8 9.6 11.4 12.5 0 0 0 0
        8.2 8.4 8.0 8.8 4.9 5.6 0 0
        7.9 8.6 9.9 10.4 6.1 6.9 0 0
        8.9 9.6 2.0 2.8 7.5 8.2 13.1 14.4
        8.3 9.0 0.0 0.2 19.4 20.4 3.9 4.7];
bookColumn = [0 3 5 1 7 0];
station = repelem((1:6)',6);
status = repmat(statusNames(:),6,1);
statistics = NaN(36,5);
for row = 1:36
    index = mod(row-1,6) + 1;
    statistics(row,1:3) = confidenceInterval(stationPercent(:,station(row),index,1),critical);
    if station(row) <= size(book,1) && bookColumn(index) > 0
        statistics(row,4:5) = book(station(row),bookColumn(index)+(0:1));
    end
end
summary = [table(station,status,'VariableNames',{'Station','Status'}), ...
    array2table(statistics,'VariableNames',{'MeanPercent','Lower95','Upper95', ...
    'BookLower95','BookUpper95'})];
end

function [summary,stationSummary] = summarizePairs(throughput,stationPercent,statusNames,critical)
% Capacities and paired improvements from Table 7, printed pages 525–526.
book = [3 3 3 2 2 31.7 30.3 33.1
        3 3 3 2 3 31.7 30.4 33.0
        3 3 2 2 3 30.0 28.6 31.3
        3 3 3 1 3 29.8 28.6 31.0
        3 3 2 2 2 29.7 28.1 31.3
        3 3 3 1 2 29.5 28.1 31.0
        3 3 2 1 3 26.6 25.4 27.9
        2 3 3 2 2 26.6 25.1 28.1
        2 3 3 2 3 26.6 25.0 28.1
        3 2 3 2 3 26.5 25.0 28.0
        3 2 3 2 2 26.4 25.3 27.5
        3 3 2 1 2 26.3 25.1 27.5];
sampleCount = size(throughput,1);
baseline = throughput(:,1);
values = NaN(64,22);
stationPairs = zeros(64*36,3);
for configuration = 1:64
    factors = double(bitget(uint8(configuration-1),1:6));
    capacities = [2 2 2 1 2] + factors(1:5);
    operatorCount = 1 + factors(6);
    run = throughput(:,configuration);
    difference = run - baseline;
    marginalCI = confidenceInterval(run,critical);
    pairedCI = confidenceInterval(difference,critical);
    correlations = corrcoef(run,baseline);
    pairedSE = std(difference) / sqrt(sampleCount);
    independentSE = hypot(std(run),std(baseline)) / sqrt(sampleCount);
    values(configuration,1:18) = [configuration,operatorCount,capacities,sum(capacities), ...
        sampleCount,marginalCI,pairedCI,correlations(1,2),pairedSE,independentSE];
    match = find(all(book(:,1:5) == capacities,2),1);
    if operatorCount == 2 && ~isempty(match)
        values(configuration,19:22) = [match,book(match,6:8)];
    end
    for station = 1:6
        for category = 1:6
            row = (configuration-1)*36 + (station-1)*6 + category;
            delta = stationPercent(:,station,category,configuration) - ...
                stationPercent(:,station,category,1);
            stationPairs(row,:) = confidenceInterval(delta,critical);
        end
    end
end
summary = array2table(values,'VariableNames',{'Configuration','AutoOperators', ...
    'Buffer2','Buffer3','Buffer4','Buffer5','Buffer6','TotalBuffer2To6', ...
    'Replications','MeanThroughput','ThroughputLower95','ThroughputUpper95', ...
    'MeanPairedDifference','PairedLower95','PairedUpper95','PairedCorrelation', ...
    'PairedStandardError','IndependentStandardErrorBenchmark','BookTable7Row', ...
    'BookMeanPairedDifference','BookPairedLower95','BookPairedUpper95'});
matched = sort(summary.BookTable7Row(isfinite(summary.BookTable7Row)));
assert(isequal(matched,(1:size(book,1))'), ...
    'Gizmo:InvalidBookComparison','The configuration mapping to Table 7 is incomplete.');
configuration = repelem((1:64)',36);
station = repmat(repelem((1:6)',6),64,1);
status = repmat(statusNames(:),64*6,1);
stationSummary = [table(configuration,station,status, ...
    'VariableNames',{'Configuration','Station','Status'}), ...
    array2table(stationPairs,'VariableNames',{'MeanDifferencePercentagePoints', ...
    'Lower95','Upper95'})];
end

function interval = confidenceInterval(values,critical)
center = mean(values);
margin = critical * std(values) / sqrt(numel(values));
interval = [center,center-margin,center+margin];
end

function writeTable(data,folder,name)
temporary = string(tempname(folder)) + ".csv";
writetable(data,temporary);
movefile(temporary,fullfile(folder,name),'f');
end

function plotBaseline(baseline,modelCI,bookCI,target,path,resolution)
fig = newFigure(1100,430);
cleanup = onCleanup(@() delete(fig));
layout = tiledlayout(fig,1,2,'Padding','compact','TileSpacing','compact');
left = nexttile(layout);
histogram(left,baseline,'NumBins',5,'FaceColor','#176C77','EdgeColor','white');
hold(left,'on');
xline(left,modelCI(1),'--','Mean','Color','#0E4E5D','LineWidth',1.4);
xline(left,target,':','Target','Color','#A65D18','LineWidth',1.4, ...
    'LabelHorizontalAlignment','left');
title(layout,sprintf('Baseline production and 95%% confidence intervals across %d replications',numel(baseline)), ...
    'FontName','Times New Roman','FontWeight','bold');
xlabel(left,'Gizmos per shift');
ylabel(left,'Replication count');
yticks(left,0:ceil(left.YLim(2)));
styleAxes(left);

right = nexttile(layout);
hold(right,'on');
drawIntervals(right,2,modelCI(1),modelCI(2),modelCI(3),'#176C77');
drawIntervals(right,1,bookCI(1),bookCI(2),bookCI(3),'#A65D18');
xline(right,target,':','Target 390','Color','#A65D18','LineWidth',1.4, ...
    'LabelHorizontalAlignment','left');
yticks(right,[1 2]);
yticklabels(right,{'Banks, p. 523','SimEvents'});
ylim(right,[0.5 2.5]);
xlim(right,[360 394]);
xlabel(right,'Gizmos per shift');
styleAxes(right);
exportgraphics(fig,path,'Resolution',resolution,'Padding',12);
end

function plotStationStatus(summary,path,resolution)
fig = newFigure(1150,475);
cleanup = onCleanup(@() delete(fig));
layout = tiledlayout(fig,1,2,'Padding','compact','TileSpacing','compact');
left = nexttile(layout);
bars = barh(left,reshape(summary.MeanPercent,6,6)',0.63,'stacked','EdgeColor','none');
palette = ["#146F79","#C97728","#7A8DAA","#BA5350","#755994","#D4DEDF"];
for index = 1:numel(bars)
    bars(index).FaceColor = palette(index);
end
yticks(left,1:6);
yticklabels(left,"S" + (1:6));
left.YDir = 'reverse';
xlim(left,[0 100]);
xlabel(left,'Share of observed time (%)');
title(layout,'Time-weighted station status and selected measurements from Banks Table 6', ...
    'FontName','Times New Roman','FontWeight','bold');
legend(left,bars,{'Busy','Blocked','Starved','Active repair', ...
    'Waiting for operator','Break'},'Location','southoutside','NumColumns',2);
styleAxes(left);

right = nexttile(layout);
labels = ["S3 blocked";"S4 waiting for operator";"S5 waiting for operator"; ...
    "S4 repair / down";"S5 repair / down"];
selected = [14 23 29 22 28];
data = summary(selected,:);
y = (1:height(data))';
hold(right,'on');
modelLine = drawIntervals(right,y-0.12,data.MeanPercent,data.Lower95,data.Upper95,'#176C77');
bookLine = drawIntervals(right,y+0.12,mean([data.BookLower95 data.BookUpper95],2), ...
    data.BookLower95,data.BookUpper95,'#A65D18',false);
yticks(right,y);
yticklabels(right,labels);
right.YDir = 'reverse';
ylim(right,[0.5 height(data)+0.5]);
xlim(right,[0 16]);
xlabel(right,'Share of observed time (%)');
legend(right,[modelLine bookLine],{'SimEvents','Banks'},'Location','southoutside', ...
    'Orientation','horizontal');
styleAxes(right);
exportgraphics(fig,path,'Resolution',resolution,'Padding',12);
end

function plotPairedResults(summary,path,resolution)
fig = newFigure(1200,480);
cleanup = onCleanup(@() delete(fig));
layout = tiledlayout(fig,1,2,'Padding','compact','TileSpacing','compact');
left = nexttile(layout);
hold(left,'on');
colors = ["#176C77","#A65D18"];
byOperators = gobjects(1,2);
for operatorCount = 1:2
    subset = summary(summary.AutoOperators == operatorCount,:);
    y = subset.MeanPairedDifference;
    byOperators(operatorCount) = errorbar(left,subset.Configuration,y, ...
        y-subset.PairedLower95,subset.PairedUpper95-y,'o','Color',colors(operatorCount), ...
        'MarkerFaceColor',colors(operatorCount),'MarkerSize',3,'CapSize',2, ...
        'LineStyle','none');
end
yline(left,0,':','Color',[0.35 0.4 0.44]);
xlim(left,[0 65]);
xticks(left,[1 16 32 48 64]);
xlabel(left,'Configuration ID');
ylabel(left,'Difference from baseline (Gizmos per shift)');
title(layout,'Paired production gains for 64 configurations and the twelve cases in Banks Table 7', ...
    'FontName','Times New Roman','FontWeight','bold');
legend(left,byOperators,{'One operator','Two operators'},'Location','southeast');
styleAxes(left);

right = nexttile(layout);
hold(right,'on');
bookRows = sortrows(summary(~isnan(summary.BookTable7Row),:),'BookTable7Row');
y = bookRows.BookTable7Row;
modelLine = drawIntervals(right,y-0.13,bookRows.MeanPairedDifference, ...
    bookRows.PairedLower95,bookRows.PairedUpper95,'#176C77');
bookLine = drawIntervals(right,y+0.13,bookRows.BookMeanPairedDifference, ...
    bookRows.BookPairedLower95,bookRows.BookPairedUpper95,'#A65D18');
yticks(right,y);
right.YDir = 'reverse';
ylim(right,[0.5 max(y)+0.5]);
xlim(right,[0 35]);
xlabel(right,'Difference from baseline (Gizmos per shift)');
ylabel(right,'Table 7 row');
legend(right,[modelLine bookLine],{'SimEvents','Banks'},'Location','southoutside', ...
    'Orientation','horizontal');
styleAxes(right);
exportgraphics(fig,path,'Resolution',resolution,'Padding',12);
end

function marker = drawIntervals(ax,y,center,low,high,color,showCenter)
arguments
    ax
    y
    center
    low
    high
    color
    showCenter = true
end
for row = 1:numel(y)
    horizontal = plot(ax,[low(row) high(row)],[y(row) y(row)],'-', ...
        'Color',color,'LineWidth',2);
end
marker = horizontal;
if showCenter
    marker = plot(ax,center,y,'o','Color',color,'MarkerFaceColor',color,'MarkerSize',4);
end
end

function fig = newFigure(width,height)
fig = figure('Visible','off','Color','white','Position',[100 100 width height]);
theme(fig,'light');
end

function styleAxes(ax)
grid(ax,'on');
ax.GridAlpha = 0.15;
ax.FontName = 'Times New Roman';
ax.FontSize = 11;
ax.Box = 'off';
ax.Layer = 'top';
end

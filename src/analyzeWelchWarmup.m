function [curves,sensitivity] = analyzeWelchWarmup(dataFile,imageFile,resolution,scenarioLabel)
% Compare smoothed ensemble means across independent diagnostic runs.
arguments
    dataFile (1,1) string
    imageFile (1,1) string
    resolution (1,1) double {mustBeInteger,mustBePositive} = 170
    scenarioLabel (1,1) string = "baseline"
end
data = load(dataFile,'timeSeconds','completedCounts','meanWip','intervalSeconds', ...
    'referenceWarmupSeconds','breakStartSeconds','breakEndSeconds');
timeMinutes = data.timeSeconds(:) / 60;
intervalMinutes = data.intervalSeconds / 60;
warmupMinutes = data.referenceWarmupSeconds / 60;
breakStart = data.breakStartSeconds / 60;
breakEnd = data.breakEndSeconds / 60;
sampleCount = numel(timeMinutes);
replicationCount = size(data.completedCounts,2);
assert(sampleCount > 2 && replicationCount > 1 ...
    && abs(timeMinutes(1)-intervalMinutes) < 1e-9 ...
    && all(abs(diff(timeMinutes)-intervalMinutes) < 1e-9), ...
    'Gizmo:InvalidWarmupGrid','Warmup diagnostics require uniformly spaced bucket-end times.');
assert(isequal(size(data.completedCounts),[sampleCount replicationCount]) ...
    && isequal(size(data.meanWip),[sampleCount replicationCount]) ...
    && all(isfinite(data.completedCounts) & data.completedCounts >= 0,'all') ...
    && all(data.completedCounts == fix(data.completedCounts),'all') ...
    && all(isfinite(data.meanWip) & data.meanWip >= 0,'all'), ...
    'Gizmo:InvalidWarmupMetrics','Invalid throughput counts or time-weighted WIP values.');

throughput = mean(data.completedCounts,2) * (60 / intervalMinutes);
wip = mean(data.meanWip,2);
halfWindowBins = [5;15;30];
smoothedThroughput = centeredMeans(throughput,halfWindowBins);
smoothedWip = centeredMeans(wip,halfWindowBins);

% Practical sensitivity check supplementary to the visual Welch reading.
% The late pre-break reference covers minutes (180, 210] in the case.
referenceStart = breakStart - 60;
referenceEnd = breakStart - 30;
referenceMask = timeMinutes > referenceStart & timeMinutes <= referenceEnd;
reference = [mean(throughput(referenceMask)),mean(wip(referenceMask))];
assert(all(isfinite(reference) & reference > 0), ...
    'Gizmo:InvalidWarmupReference','The late pre-break reference window is empty or zero.');
tolerancePercent = 5;
requiredMinutes = 15;
requiredBins = ceil(requiredMinutes / intervalMinutes);
[distance,warmupIndex] = min(abs(timeMinutes-warmupMinutes));
assert(distance < 1e-9,'Gizmo:MissingWarmupTime','The book warmup time is missing from the grid.');

statistics = NaN(numel(halfWindowBins),7);
for index = 1:numel(halfWindowBins)
    tolerance = tolerancePercent / 100;
    rateDeviation = 100 * (smoothedThroughput(:,index) ./ reference(1) - 1);
    wipDeviation = 100 * (smoothedWip(:,index) ./ reference(2) - 1);
    isInside = abs(rateDeviation) <= 100*tolerance & abs(wipDeviation) <= 100*tolerance;
    isInside = isInside & timeMinutes + halfWindowBins(index)*intervalMinutes <= breakStart;
    % Use full-width windows for this check even though the chart shows
    % shortened symmetric windows during the first few minutes.
    isInside(1:halfWindowBins(index)) = false;
    firstStart = find(conv(double(isInside),ones(requiredBins,1),'valid') == requiredBins,1);
    if ~isempty(firstStart)
        statistics(index,1:2) = [timeMinutes(firstStart), ...
            timeMinutes(firstStart+requiredBins-1)];
    end
    statistics(index,3:7) = [rateDeviation(warmupIndex),wipDeviation(warmupIndex), ...
        smoothedThroughput(warmupIndex,index),smoothedWip(warmupIndex,index), ...
        all(abs([rateDeviation(warmupIndex),wipDeviation(warmupIndex)]) <= 100*tolerance)];
end

windowBins = 2*halfWindowBins + 1;
curves = table(timeMinutes,throughput,wip,'VariableNames', ...
    {'BucketEndMinute','EnsembleGizmosPerHour','EnsembleTimeWeightedWip'});
for index = 1:numel(windowBins)
    curves.(sprintf('GizmosPerHour_Window%d',windowBins(index))) = smoothedThroughput(:,index);
    curves.(sprintf('Wip_Window%d',windowBins(index))) = smoothedWip(:,index);
end

windowCount = numel(halfWindowBins);
repeat = @(value) repmat(value,windowCount,1);
sensitivity = table(windowBins,windowBins*intervalMinutes, ...
    repeat(replicationCount),repeat(intervalMinutes),repeat(warmupMinutes), ...
    repeat(referenceStart),repeat(referenceEnd),repeat(reference(1)),repeat(reference(2)), ...
    repeat(tolerancePercent),repeat(requiredMinutes), ...
    'VariableNames',{'WindowBins','FullWindowMinutes','Replications','BinMinutes', ...
    'BookWarmupMinute','ReferenceStartMinute','ReferenceEndMinute','ReferenceGizmosPerHour', ...
    'ReferenceTimeWeightedWip','TolerancePercent','MinimumDurationMinutes'});
sensitivity = [sensitivity,array2table(statistics,'VariableNames', ...
    {'FirstQualifyingStartMinute','FirstQualifyingEndMinute', ...
    'ThroughputDeviationAtWarmupPercent','WipDeviationAtWarmupPercent', ...
    'GizmosPerHourAtWarmup','WipAtWarmup','BothWithinToleranceAtBookWarmup'})];

if strlength(imageFile) > 0
    plotWelch(timeMinutes,[throughput wip],{smoothedThroughput,smoothedWip}, ...
        windowBins,reference,warmupMinutes,[breakStart breakEnd],replicationCount,imageFile,resolution,scenarioLabel);
end
end

function smoothed = centeredMeans(values,halfWindowBins)
count = numel(values);
smoothed = NaN(count,numel(halfWindowBins));
prefix = [0;cumsum(values)];
for windowIndex = 1:numel(halfWindowBins)
    width = halfWindowBins(windowIndex);
    centers = (1:count-width)';
    radius = min(width,centers-1);
    first = centers - radius;
    last = centers + radius;
    smoothed(centers,windowIndex) = (prefix(last+1)-prefix(first)) ./ (2*radius+1);
end
end

function plotWelch(minutes,raw,smoothed,windowBins,reference,warmup,breakTimes,runs,path,resolution,scenarioLabel)
fig = figure('Visible','off','Position',[100 100 1180 660],'Color','white');
cleanup = onCleanup(@() delete(fig));
theme(fig,'light');
layout = tiledlayout(fig,2,1,'TileSpacing','compact','Padding','compact');
title(layout,sprintf('Welch warmup diagnostic across %d independent %s runs',runs,scenarioLabel), ...
    'FontName','Times New Roman','FontWeight','bold');
colors = ["#446995","#176C77","#9F5127"];
units = ["Throughput (Gizmos per hour)","Work in process (Gizmos)"];
for index = 1:2
    ax = nexttile(layout);
    hold(ax,'on');
    limit = ceil(max(raw(:,index))*1.07);
    scheduledBreak = patch(ax,breakTimes([1 2 2 1]),[0 0 limit limit], ...
        [0.95 0.87 0.70],'FaceAlpha',0.54,'EdgeColor','none');
    ensemble = plot(ax,minutes,raw(:,index),'Color','#A4ACB5','LineWidth',0.7);
    windowLines = gobjects(1,numel(windowBins));
    for width = 1:numel(windowBins)
        windowLines(width) = plot(ax,minutes,smoothed{index}(:,width), ...
            'Color',colors(width),'LineWidth',1.7);
    end
    warmupLine = xline(ax,warmup,'--','Color','#653776','LineWidth',1.25);
    referenceLine = yline(ax,reference(index),':','Color','#455160','LineWidth',1.15);
    xlim(ax,[0 minutes(end)]);
    ylim(ax,[0 limit]);
    xticks(ax,0:60:minutes(end));
    grid(ax,'on');
    ax.GridAlpha = 0.15;
    ax.FontName = 'Times New Roman';
    ax.FontSize = 11;
    ax.Box = 'off';
    ax.Layer = 'top';
    ylabel(ax,units(index));
    if index == 2
        xlabel(ax,'Time since initialization (minutes)');
        labels = ["Ensemble mean","MA " + string(windowBins') + " min", ...
            sprintf('Book warmup (%g min)',warmup),"Scheduled break","Pre-break reference"];
        legend(ax,[ensemble windowLines warmupLine scheduledBreak referenceLine],labels, ...
            'Location','southoutside','NumColumns',4);
    end
end
exportgraphics(fig,path,'Resolution',resolution,'Padding',12);
end

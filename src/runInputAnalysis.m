function analysis = runInputAnalysis(sampleCount, sampleSeed, options)
%RUNINPUTANALYSIS Export source parameters and illustrative input samples.
arguments
    sampleCount (1,1) double {mustBeInteger,mustBeGreaterThan(sampleCount,1)} = 1000
    sampleSeed (1,1) double {mustBeInteger,mustBeInRange(sampleSeed,0,4294967295)} = 13520
    options.DataFolder (1,1) string = fullfile(assemblyProjectRoot(),'results','analysis','input')
    options.ImageFolder (1,1) string = fullfile(assemblyProjectRoot(),'img','input')
    options.Resolution (1,1) double {mustBeInteger,mustBePositive} = 240
end

dataDir = options.DataFolder;
imageDir = options.ImageFolder;
if ~isfolder(dataDir)
    mkdir(dataDir);
end
if ~isfolder(imageDir)
    mkdir(imageDir);
end

cfg = assemblyConfig(1);
specification = distributionParameters(cfg);
system = systemParameters(cfg);
parts = table(string(('A':'F').'),cfg.partStation(:),cfg.batchSize(:),cfg.resupplyTime(:), ...
    repmat("Banks, Table 3, printed page 521",6,1), ...
    'VariableNames',{'Part','Station','UnitsPerBatch','ResupplySeconds','Reference'});

[samples,diagnostics] = sampleDistributions(specification,sampleCount,sampleSeed);
writetable(specification,fullfile(dataDir,'distributionParameters.csv'));
writetable(system,fullfile(dataDir,'systemParameters.csv'));
writetable(parts,fullfile(dataDir,'partResupply.csv'));
writetable(samples,fullfile(dataDir,'syntheticInputSamples.csv'));
writetable(diagnostics,fullfile(dataDir,'inputDiagnostics.csv'));

inputNames = ["Processing time","Time to failure","Repair time"];
chartTitles = ["Manual processing times","Times to failure","Repair times"];
axisTitles = ["Processing duration (seconds)","Active working time (minutes)","Repair duration (minutes)"];
imageNames = ["processingTimes.png","failureTimes.png","repairTimes.png"];
for family = 1:numel(chartTitles)
    take = diagnostics.Input == inputNames(family);
    plotDistributions(diagnostics(take,:),samples,chartTitles(family),axisTitles(family), ...
        sampleCount,fullfile(imageDir,imageNames(family)),options.Resolution);
end

notes = [
    "# Gizmo assembly line input analysis"
    ""
    "## Sources and scope"
    ""
    "Jerry Banks, John S. Carson II, Barry L. Nelson, and David M. Nicol present the case in *Discrete-Event System Simulation*, fifth edition, on printed pages 519 through 526, corresponding to PDF pages 524 through 531. Table 2 and printed page 520 give buffer capacities and flow rules. Tables 3 and 4 on page 521 give processing, replenishment, failure, and repair inputs. Table 5 on page 523 gives nominal cycle times, Table 6 on page 524 gives baseline utilization, and Table 7 on page 525 gives comparison results."
    ""
    "The *FP PEMSIM_KELOMPOK 3* presentation uses histograms on slides 10 and 11 for Case A, a single-machine queue. Slides 3, 6, and 8 give exponential interarrivals with a mean of 10 minutes, exponential processing with a mean of 7.5 minutes, and five 100,000-minute replications. Slide 12 covers warm-up for that queue. Those histograms serve as a presentation reference. The Gizmo parameters come from the book pages cited in the CSV files."
    ""
    "The book specifies assumed distributions and parameters. Neither PDF provides raw observations of the Gizmo line. The buffer before Station 1 stays full, so the assembly model has no random interarrival times. Loading and unloading take 10 and 5 seconds, respectively. Automated processing at Stations 4 and 5 takes 35 seconds. Station 6 has no random failures."
    ""
    "Printed pages 523 and 524 specify two hours of warm-up, five 24-hour observation days, and ten replications per configuration. The experiment totals 640 runs. The 64 configurations combine baseline or baseline plus one slot at each buffer before Stations 2 through 6, and one shared operator or two dedicated operators at Stations 4 and 5. Expected isolated availability for Stations 1 through 5 is 90 percent, calculated as mean time to failure divided by the sum of mean time to failure and mean time to repair."
    ""
    "The agreed implementation starts the simultaneous 30-minute break four hours after each shift begins and initializes empty buffers before Stations 2 through 6 and one full batch of each part. The shared operator handles requests in arrival order, with Station 4 winning simultaneous ties, and finishes each request before taking the next one. The failure clock runs during loading, processing, unloading, and replenishment at Stations 1 through 3. At Stations 4 and 5 it runs during automatic processing."
    ""
    "## Samples and charts"
    ""
    "The synthetic samples illustrate the specified inputs. `syntheticInputSamples.csv` contains " + string(sampleCount) + " draws per stochastic station and input combination, for a total of " + string(height(samples)) + " draws. A local MATLAB random stream uses seed " + string(sampleSeed) + ". The Simulink experiment uses its own streams."
    ""
    "The bars show empirical density and the lines show theoretical density in the same units. `inputDiagnostics.csv` gives sample means, standard deviations, and ranges alongside theoretical means and standard deviations. EmpiricalCdfDistance is the maximum absolute difference between the empirical and theoretical cumulative distribution functions. It describes the draws from the implemented sampler. Validation against the production system requires field observations."
    ""
    "Uniform inputs have bounded ranges. Exponential times to failure have a right tail and are expressed in minutes as in the book. The model converts failure and repair times to seconds. An upper bound of `Inf` denotes an unbounded range."
    ];
writelines(notes,fullfile(dataDir,'sourceNotes.md'),'Encoding','UTF-8');

analysis = struct('specification',specification,'system',system,'parts',parts, ...
    'samples',samples,'diagnostics',diagnostics);
end

function specification = distributionParameters(cfg)
station = [(1:6)'; (1:5)'; (1:5)'];
input = [repmat("Processing time",6,1); repmat("Time to failure",5,1); repmat("Repair time",5,1)];
processingFamily = repmat("Uniform",6,1);
processingFamily(cfg.processSpread == 0) = "Constant";
family = [processingFamily; repmat("Exponential",5,1); repmat("Uniform",5,1)];
units = [repmat("seconds",6,1); repmat("minutes",10,1)];
meanValue = [cfg.processMean(:); cfg.meanFailure(1:5)'/60; cfg.meanRepair(1:5)'/60];
lower = [(cfg.processMean-cfg.processSpread)'; zeros(5,1); (cfg.meanRepair(1:5)-cfg.repairSpread(1:5))'/60];
upper = [(cfg.processMean+cfg.processSpread)'; Inf(5,1); (cfg.meanRepair(1:5)+cfg.repairSpread(1:5))'/60];
reference = [repmat("Banks, Table 3, printed page 521",6,1); repmat("Banks, Table 4, printed page 521",10,1)];
specification = table(station,input,family,units,meanValue,lower,upper,reference, ...
    'VariableNames',{'Station','Input','Distribution','Unit','Mean','LowerBound','UpperBound','Reference'});
end

function system = systemParameters(cfg)
parameter = [repmat("Baseline buffer capacity",6,1); ...
    "Loading"; "Unloading"; "Shift length"; "Break length"; "Break start"; ...
    "Warm-up"; "Observation period"; "Production target"; "Replications per configuration"; ...
    "Configurations in the book"; "Experiment random number streams"; "Experiment seed"; ...
    "Initial stock per part type"; "Initial gizmos per buffer"; "Baseline automated station operators"];
station = ["S"+string((1:6)'); "All stations"; "All stations"; "Line"; "All operators"; "All operators"; ...
    "Line"; "Line"; "Line"; "Line"; "Line"; "Line"; "Line"; "S1 to S3 and S6"; "S2 to S6"; "S4 and S5"];
value = [cfg.capacity(:); cfg.loadTime; cfg.unloadTime; cfg.shiftTime/3600; ...
    cfg.breakLength/60; cfg.breakOffset/3600; cfg.warmup/3600; cfg.measurement/86400; ...
    390; 10; 64; 18; cfg.seed; 1; cfg.initialBuffer(1); cfg.operatorCount];
unit = [repmat("gizmos",6,1); "seconds"; "seconds"; "hours"; "minutes"; "hours from shift start"; ...
    "hours"; "days"; "gizmos per shift"; "replications"; "configurations"; "streams"; "integer"; "batches"; "gizmos"; "operators"];
reference = [repmat("Banks, Table 2, printed page 520",6,1); repmat("Banks, printed page 520",2,1); ...
    "Banks, printed page 522"; "Banks, printed page 520"; "Agreed implementation setting"; ...
    repmat("Banks, printed page 523",2,1); "Banks, printed page 522"; ...
    repmat("Banks, printed page 524",3,1); repmat("Agreed implementation setting",3,1); "Banks, printed page 520"];
system = table(parameter,station,value,unit,reference, ...
    'VariableNames',{'Parameter','StationOrScope','Value','Unit','Reference'});
end

function [samples,diagnostics] = sampleDistributions(specification,sampleCount,sampleSeed)
diagnostics = specification(specification.Distribution ~= "Constant",:);
stream = RandStream('mt19937ar','Seed',sampleSeed);
count = height(diagnostics);
values = zeros(sampleCount,count);
theoreticalStd = zeros(count,1);
cdfDistance = zeros(count,1);
rank = (1:sampleCount)'/sampleCount;

for k = 1:count
    q = rand(stream,sampleCount,1);
    lo = diagnostics.LowerBound(k);
    hi = diagnostics.UpperBound(k);
    mu = diagnostics.Mean(k);
    if diagnostics.Distribution(k) == "Uniform"
        values(:,k) = lo+(hi-lo)*q;
        theoreticalStd(k) = (hi-lo)/sqrt(12);
        theoreticalCdf = (sort(values(:,k))-lo)/(hi-lo);
    else
        values(:,k) = -mu*log1p(-q);
        theoreticalStd(k) = mu;
        theoreticalCdf = -expm1(-sort(values(:,k))/mu);
    end
    cdfDistance(k) = max([rank-theoreticalCdf; theoreticalCdf-rank+1/sampleCount]);
end

assert(all(isfinite(values),'all') && all(values >= diagnostics.LowerBound.','all') && ...
    all(values <= diagnostics.UpperBound.','all'),'Input samples exceed their source support.');
diagnostics.SampleCount = repmat(sampleCount,count,1);
diagnostics.SampleMean = mean(values,1).';
diagnostics.TheoreticalStd = theoreticalStd;
diagnostics.SampleStd = std(values,0,1).';
diagnostics.SampleMin = min(values,[],1).';
diagnostics.SampleMax = max(values,[],1).';
diagnostics.EmpiricalCdfDistance = cdfDistance;

samples = table(repelem(diagnostics.Station,sampleCount),repelem(diagnostics.Input,sampleCount), ...
    repelem(diagnostics.Distribution,sampleCount),repelem(diagnostics.Unit,sampleCount), ...
    repmat((1:sampleCount)',count,1),values(:), ...
    'VariableNames',{'Station','Input','Distribution','Unit','SampleIndex','Value'});
end

function plotDistributions(rows,samples,chartTitle,axisTitle,sampleCount,outputPath,resolution)
figureHandle = figure('Visible','off','Color','w','Position',[80 80 1180 700]);
figureCleanup = onCleanup(@() close(figureHandle));
theme(figureHandle,'light');
layout = tiledlayout(figureHandle,2,ceil(height(rows)/2),'TileSpacing','compact','Padding','compact');
ink = [.12 .19 .24];
muted = [.31 .39 .44];
title(layout,chartTitle,'FontSize',23,'FontName','Arial','FontWeight','bold','Color',ink);
subtitle(layout,sprintf('%d synthetic draws per station, Banks inputs on printed page 521',sampleCount), ...
    'FontSize',13,'FontName','Arial','Color',muted);
xlabel(layout,axisTitle,'FontName','Arial','FontSize',14,'Color',ink);
ylabel(layout,'Density','FontName','Arial','FontSize',14,'Color',ink);

teal = [.18 .56 .59];
orange = [.76 .30 .15];
for k = 1:height(rows)
    ax = nexttile(layout);
    keep = samples.Input == rows.Input(k) & samples.Station == rows.Station(k);
    values = samples.Value(keep);
    lo = rows.LowerBound(k);
    hi = rows.UpperBound(k);
    mu = rows.Mean(k);
    if rows.Distribution(k) == "Uniform"
        b = linspace(lo,hi,19);
        padding = (hi-lo)*.10;
        x = [lo-padding lo lo hi hi hi+padding];
        y = [0 0 1/(hi-lo) 1/(hi-lo) 0 0];
        stationNote = sprintf('Uniform  %.2f to %.2f',lo,hi);
    else
        upperPlot = max(max(values),-mu*log(.01));
        b = linspace(0,upperPlot,24);
        x = linspace(0,upperPlot,200);
        y = exp(-x/mu)/mu;
        stationNote = sprintf('Exponential  mean %.2f',mu);
    end

    h = histogram(ax,values,b,'Normalization','pdf','FaceColor',teal,'FaceAlpha',.70,'EdgeColor','none');
    hold(ax,'on');
    f = plot(ax,x,y,'Color',orange,'LineWidth',2.1);
    xlim(ax,[x(1),x(end)]);
    grid(ax,'on');
    ax.FontName = 'Arial';
    ax.FontSize = 11;
    ax.Box = 'off';
    ax.Color = [.98 .989 .991];
    ax.XColor = muted;
    ax.YColor = muted;
    ax.GridColor = [.82 .86 .89];
    ax.GridAlpha = .7;
    ax.XGrid = 'off';
    ax.Layer = 'top';
    title(ax,"Station "+string(rows.Station(k)),'FontWeight','bold','FontSize',13,'Color',ink);
    subtitle(ax,stationNote,'FontWeight','normal','FontSize',11,'Color',muted);
end
key = legend(ax,[h,f],{'Synthetic samples','Theoretical density'}, ...
    'Orientation','horizontal','FontSize',12,'Box','off','TextColor',ink);
key.Layout.Tile = 'south';
exportgraphics(figureHandle,outputPath,'Resolution',resolution,'BackgroundColor','white','Padding',60);
end

function exportAssemblyMigrationCharts(scope)
%EXPORTASSEMBLYMIGRATIONCHARTS Render report figures from verified tables.
arguments
    scope (1,1) string {mustBeMember(scope,["input","results","all"])} = "all"
end
root = assemblyProjectRoot();
migration = fullfile(root,'results','audited');
imageFolder = fullfile(root,'outputs','audited','report');
if ~isfolder(imageFolder), mkdir(imageFolder); end
if scope ~= "results"
    data = runInputAnalysis(1000,13520,DataFolder=fullfile(migration,'input'),DrawFigures=false);
    exportInputs(data.samples,data.specification,imageFolder);
end
if scope ~= "input"
    exportResults(migration,imageFolder);
end
end

function exportInputs(sample,parameters,imageFolder)
assert(height(sample) == 14000 && all(isfinite(sample.Value)));
histogramReport(sample,parameters,"Processing time","Waktu proses manual", ...
    "Durasi (s)","Kerapatan (s^{-1})",[1 2 3 6],imageFolder,"Gambar_3_01_Histogram_Proses");
histogramReport(sample,parameters,"Time to failure","Waktu aktif hingga gagal (TTF)", ...
    "Waktu aktif (menit)","Kerapatan (menit^{-1})",1:5,imageFolder,"Gambar_3_02_Histogram_TTF");
histogramReport(sample,parameters,"Repair time","Waktu perbaikan (TTR)", ...
    "Durasi (menit)","Kerapatan (menit^{-1})",1:5,imageFolder,"Gambar_3_03_Histogram_TTR");
end

function exportResults(migration,imageFolder)
readMigration = @(name) readtable(fullfile(migration,name+".csv"), ...
    TextType="string",Delimiter=",",VariableNamingRule="preserve");
readAudit = @(name) readMigration("confirmation/"+name);
base = readMigration("welch/baseline_curves");
improved = readMigration("welch/improvement_curves");
assert(isequal(base.BucketEndMinute,(1:480)') && isequal(base.BucketEndMinute,improved.BucketEndMinute));
welchReport(base,improved,"GizmosPerHour","Throughput menurut metode Welch", ...
    "Gizmo/jam",[0 125],imageFolder,"Gambar_4_03_Welch_Throughput");
welchReport(base,improved,"Wip","WIP menurut metode Welch", ...
    "Gizmo",[0 19],imageFolder,"Gambar_4_04_Welch_WIP");

comparison = throughputComparison(readAudit("confirmation_summary"));
assert(height(comparison) == 3 && comparison.Lower95(3) >= 390);
fig = reportFigure([900 400]);
ax = axes(fig);
hold(ax,'on');
order = [3 2 1];
m = comparison.MeanGizmosPerShift(order);
lo = comparison.Lower95(order);
hi = comparison.Upper95(order);
labels = ["Improvement","Baseline SimEvents","Baseline Banks"];
for k = 1:3
    color = [0.12 0.29 0.43];
    if k == 1, color = [0.03 0.39 0.30]; end
    errorbar(ax,m(k),k,m(k)-lo(k),hi(k)-m(k),'horizontal','o', ...
        LineWidth=2,CapSize=12,Color=color,MarkerFaceColor=color,MarkerSize=7);
end
targetLine = xline(ax,390,'--','Target 390',LineWidth=1.4, ...
    Color=[0.58 0.29 0.11],LabelVerticalAlignment='bottom');
targetLine.FontName = 'Times New Roman';
yticks(ax,1:3);
yticklabels(ax,labels);
ylim(ax,[0.5 3.5]);
xlim(ax,[360 400]);
xlabel(ax,'Gizmo per shift 8 jam');
title(ax,'Throughput dan interval kepercayaan 95%');
ax.YGrid = 'off';
writeFigure(fig,fig,imageFolder,"Gambar_6_01_Throughput_dan_Target_390");

statusReport(readAudit("confirmation_station_durations"),imageFolder);

base = sortrows(readAudit("baseline"),{'Seed','Replication'});
improved = sortrows(readAudit("improvement"),{'Seed','Replication'});
assert(isequal(base(:,{'Seed','Replication'}),improved(:,{'Seed','Replication'})));
gain = (improved.MeasuredCompleted - base.MeasuredCompleted) / 15;
pairSummary = readAudit("confirmation_paired_gains");
meanGain = pairSummary.GainGizmosPerShift(2);
assert(abs(mean(gain) - meanGain) < 1e-9);
fig = reportFigure([900 405]);
ax = axes(fig);
hold(ax,'on');
limits = [pairSummary.Lower95(2) pairSummary.Upper95(2)];
band = patch(ax,[100.5 110.5 110.5 100.5],limits([1 1 2 2]),[0.87 0.93 0.97],EdgeColor='none');
mid = yline(ax,meanGain,'-',LineWidth=1.8,Color=[0.11 0.36 0.47]);
points = scatter(ax,base.Replication,gain,60,[0.06 0.37 0.30],'filled',MarkerEdgeColor='w');
legend(ax,[points mid band],["Selisih per pasangan","Rerata","IK 95% rerata"], ...
    Location='northoutside',Orientation='horizontal',Box='off');
xticks(ax,base.Replication);
xlim(ax,[100.5 110.5]);
ylim(ax,[floor(min(gain))-1 ceil(max(gain))+1]);
xlabel(ax,'Substream replikasi');
ylabel(ax,'Tambahan Gizmo per shift');
title(ax,'Kenaikan throughput berpasangan');
writeFigure(fig,fig,imageFolder,"Gambar_6_03_Kenaikan_Berpasangan");
end

function comparison = throughputComparison(confirmation)
book = [365.7 364.5 366.8];
caseNames = ["baseline";"improvement"];
[found,rows] = ismember(caseNames,confirmation.Scenario);
assert(all(found));
comparison = array2table([book; ...
    confirmation{rows,["MeanGizmosPerShift","Lower95","Upper95"]}], ...
    'VariableNames',{'MeanGizmosPerShift','Lower95','Upper95'});
end

function histogramReport(sample,parameters,kind,mainTitle,xLabel,yLabel,stations,folder,name)
fig = reportFigure([990 560]);
columns = 2 + (numel(stations) > 4);
layout = tiledlayout(fig,2,columns,TileSpacing='compact',Padding='compact');
for k = 1:numel(stations)
    s = stations(k);
    ax = nexttile(layout);
    p = parameters(parameters.Input == kind & parameters.Station == s,:);
    values = sample.Value(sample.Input == kind & sample.Station == s);
    assert(height(p) == 1 && numel(values) == 1000);
    if p.Distribution == "Exponential"
        upper = max(ceil(max(values)),ceil(5*p.Mean));
        edges = linspace(0,upper,23);
        x = linspace(0,upper,400);
        y = exp(-x/p.Mean)/p.Mean;
    else
        spread = p.UpperBound - p.LowerBound;
        assert(all(values >= p.LowerBound & values <= p.UpperBound));
        edges = linspace(p.LowerBound,p.UpperBound,13);
        x = [p.LowerBound-0.055*spread p.LowerBound p.LowerBound p.UpperBound p.UpperBound p.UpperBound+0.055*spread];
        y = [0 0 1 1 0 0]/spread;
    end
    hold(ax,'on');
    h = histogram(ax,values,edges,Normalization='pdf',FaceColor=[0.39 0.62 0.73], ...
        EdgeColor=[1 1 1],FaceAlpha=0.92);
    ref = plot(ax,x,y,Color=[0.62 0.30 0.12],LineWidth=2);
    text(ax,0.95,0.96,"S"+s,Units='normalized',HorizontalAlignment='right', ...
        VerticalAlignment='top',FontName='Times New Roman',FontSize=17,FontWeight='bold');
    xlim(ax,[min(x) max(x)]);
    ax.XGrid = 'off';
    fprintf('%s S%d: %d sampel, rerata %.6g %s, rentang [%.6g %.6g].\n', ...
        kind,s,numel(values),mean(values),p.Unit,min(values),max(values));
end
lg = legend(ax,[h ref],["Sampel sintetis","Densitas teoretis"],Orientation='horizontal',Box='off');
lg.Layout.Tile = 'south';
title(layout,mainTitle,FontName='Times New Roman',FontSize=23,FontWeight='bold');
xlabel(layout,xLabel,FontName='Times New Roman',FontSize=18);
ylabel(layout,yLabel,FontName='Times New Roman',FontSize=18);
writeFigure(fig,layout,folder,name);
end

function welchReport(base,improved,metric,mainTitle,yLabel,yrange,folder,name)
fig = reportFigure([990 410]);
layout = tiledlayout(fig,1,2,TileSpacing='compact',Padding='compact');
tables = {base,improved};
colors = [0.42 0.52 0.62; 0.08 0.31 0.47; 0.61 0.31 0.13];
lineStyles = [":" "-" "--"];
scenarios = ["Baseline","Improvement"];
lineHandles = gobjects(1,3);
for k = 1:2
    ax = nexttile(layout);
    hold(ax,'on');
    T = tables{k};
    t = T.BucketEndMinute;
    patch(ax,[240 270 270 240],yrange([1 1 2 2]),[1 .88 .64],EdgeColor='none');
    cases=["baseline","improvement"];
    raw=load(fullfile(assemblyProjectRoot(),'results','audited','welch',cases(k)+".mat"));
    if metric=="Wip", samples=raw.meanWip; else, samples=raw.completedCounts*60; end
    lines=plot(ax,t,samples,'Color',[.83 .85 .87],'LineWidth',.35);
    ensemble=plot(ax,t,mean(samples,2),'Color',[.40 .46 .50],'LineWidth',.7);
    xline(ax,120,'-.',Color=[0.14 0.14 0.14],LineWidth=1.0);
    for w = 1:3
        window = [11 31 61];
        v = T.(metric + "_Window" + window(w));
        lineHandles(w) = plot(ax,t,v,lineStyles(w),LineWidth=1.6,Color=colors(w,:));
    end
    text(ax,0.5,1.03,scenarios(k),Units='normalized',HorizontalAlignment='center', ...
        VerticalAlignment='bottom',FontName='Times New Roman',FontSize=17);
    xlim(ax,[0 480]);
    ylim(ax,yrange);
    xticks(ax,0:120:480);
    ax.XGrid = 'off';
end
legendHandle = legend(ax,[lines(1) ensemble lineHandles],["Replikasi","Rerata","11 menit","31 menit","61 menit"],Orientation='horizontal',Box='off');
legendHandle.Layout.Tile = 'south';
title(layout,mainTitle,FontName='Times New Roman',FontSize=23,FontWeight='bold');
xlabel(layout,'Waktu (menit)     |     Warm-up 120     |     Istirahat 240–270     |     Akhir shift 480',FontName='Times New Roman',FontSize=18);
ylabel(layout,yLabel,FontName='Times New Roman',FontSize=18);
writeFigure(fig,layout,folder,name);
end

function statusReport(status,folder)
fig = reportFigure([990 420]);
layout = tiledlayout(fig,1,2,TileSpacing='compact',Padding='compact');
scenarios = ["baseline","improvement"];
classes = ["Busy","Blocked","Starved","Repair","WaitingForOperator","Break"];
labels = ["Sibuk","Terhalang","Menunggu Gizmo","Perbaikan","Menunggu operator","Istirahat"];
colors = [0.15 0.39 0.52; 0.71 0.31 0.14; 0.48 0.67 0.76; 0.50 0.37 0.55; 0.83 0.65 0.36; 0.75 0.77 0.79];
for i = 1:2
    ax = nexttile(layout);
    matrix = zeros(6,6);
    for j = 1:6
        rows = sortrows(status(status.Scenario == scenarios(i) & status.Status == classes(j),:),'Station');
        matrix(:,j) = rows.MeanPercent;
    end
    assert(max(abs(sum(matrix,2) - 100)) < 1e-8);
    bars = bar(ax,1:6,matrix,'stacked',BarWidth=0.68);
    for j = 1:6
        bars(j).FaceColor = colors(j,:);
        bars(j).EdgeColor = 'none';
    end
    xticks(ax,1:6);
    xticklabels(ax,"S"+(1:6));
    ylim(ax,[0 100]);
    yticks(ax,0:25:100);
    ax.XGrid = 'off';
    scenarioNames = ["Baseline","Improvement"];
    text(ax,0.5,1.03,scenarioNames(i),Units='normalized',HorizontalAlignment='center', ...
        VerticalAlignment='bottom',FontName='Times New Roman',FontSize=17);
end
l = legend(ax,bars,labels,Orientation='horizontal',NumColumns=3,Box='off');
l.Layout.Tile = 'south';
title(layout,'Proporsi waktu status stasiun',FontName='Times New Roman',FontSize=23,FontWeight='bold');
ylabel(layout,'Persentase waktu observasi (%)',FontName='Times New Roman',FontSize=18);
writeFigure(fig,layout,folder,"Gambar_6_02_Status_Stasiun");
end

function fig = reportFigure(dimensions)
fig = figure(Visible='off',Color='white',Units='pixels',Position=[100 100 dimensions], ...
    DefaultAxesFontName='Times New Roman',DefaultAxesFontSize=16, ...
    DefaultAxesFontWeight='normal',DefaultAxesBox='off',DefaultAxesYGrid='on', ...
    DefaultAxesGridAlpha=0.16,DefaultTextFontName='Times New Roman', ...
    DefaultLegendFontName='Times New Roman',DefaultLegendFontSize=15);
theme(fig,'light');
fig.Color = 'white';
end

function writeFigure(fig,target,folder,name)
path = fullfile(folder,name + ".png");
drawnow;
exportgraphics(target,path,Resolution=150,BackgroundColor='white',Padding=10);
info = imfinfo(path);
fprintf('PNG 150 dpi: %s | %d x %d px\n',name,info.Width,info.Height);
close(fig);
end

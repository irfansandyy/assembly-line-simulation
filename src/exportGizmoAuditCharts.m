function comparison = exportGizmoAuditCharts(baselineLabel, improvedLabel,options)
%EXPORTGIZMOAUDITCHARTS Export the audited comparison and 150 dpi figures.
arguments
    baselineLabel (1,1) string
    improvedLabel (1,1) string
    options.DataFolder (1,1) string = fullfile(assemblyProjectRoot(),'outputs','simevents_migration','audit')
    options.ImageFolder (1,1) string = fullfile(assemblyProjectRoot(),'outputs','simevents_migration','audit_figures')
end
root = assemblyProjectRoot();
dataFolder = options.DataFolder;
imageFolder = options.ImageFolder;
if ~isfolder(imageFolder), mkdir(imageFolder); end

summary = readtable(fullfile(dataFolder,'confirmation_summary.csv'),Delimiter=",",TextType="string");
gain = readtable(fullfile(dataFolder,'confirmation_paired_gains.csv'),Delimiter=",",TextType="string");
duration = readtable(fullfile(dataFolder,'confirmation_station_durations.csv'),Delimiter=",",TextType="string");
baseline = summary(summary.Scenario == baselineLabel,:);
improved = summary(summary.Scenario == improvedLabel,:);
assert(isscalar(baseline.Replications) && isscalar(improved.Replications) && baselineLabel ~= improvedLabel, ...
    'Two confirmation scenarios are required.');
summary = [baseline; improved];
finalGain = gain(gain.Scenario == improvedLabel & gain.ComparedWith == baselineLabel,:);
assert(height(finalGain) == 1,'The confirmed comparison requires paired gains.');

historical = readtable(fullfile(root,'results','gizmo_audit','pre_edit_summary.csv'),Delimiter=",",TextType="string");
historical = historical(historical.Scenario == "pre_edit_01",:);
resources = [historical; summary];
source = ["Banks, baseline"; "Simulink, arsip historis"; "SimEvents, baseline audit"; "SimEvents, perbaikan"];
book = [365.7 364.5 366.8 1.14];
throughput = [book; resources{:,["MeanGizmosPerShift","Lower95","Upper95","HalfWidth"]}];
paired = [NaN(3,4); finalGain{:,["GainGizmosPerShift","Lower95","Upper95","HalfWidth"]}];
slotColumns = "S"+(2:6)+"_Capacity";
comparison = [table(source,[10;resources.Replications],[1;resources.AutoOperators], ...
    [sum([2 2 2 1 2]); sum(resources{:,slotColumns},2)],[NaN;resources.MeanWipGizmos], ...
    throughput(:,2) >= 390,'VariableNames',{'Source','Replications','AutoOperators', ...
    'SlotsS2ToS6','MeanWipGizmos','LowerBoundMeets390'}), ...
    array2table([throughput paired], 'VariableNames',{'MeanGizmosPerShift','Lower95', ...
    'Upper95','HalfWidth','PairedGain','PairedLower95','PairedUpper95','PairedHalfWidth'})];
writetable(comparison,fullfile(dataFolder,'three_way_comparison.csv'));
disp(comparison);

colors = ["#595D68","#25638B","#097966"];
throughputChart(imageFolder,source,throughput,[colors(1) "#7A728C" colors(2:3)]);
bookStatus = readtable(fullfile(root,'results','analysis','output','baseline_station_status.csv'), ...
    Delimiter=",",TextType="string");
bookStatus = bookStatus(isfinite(bookStatus.BookLower95),["Station","Status","BookLower95","BookUpper95"]);
bookStatus.Status(bookStatus.Status == "Repair") = "Down";
writetable(bookStatus,fullfile(dataFolder,'banks_table6_intervals.csv'));
stationChart(imageFolder,duration,bookStatus,summary.Scenario,colors);
screeningGains = readtable(fullfile(dataFolder,'audited_screening_paired_gains.csv'),Delimiter=",",TextType="string");
gainChart(imageFolder,[screeningGains(screeningGains.Scenario ~= screeningGains.ComparedWith,:); finalGain]);
end

function throughputChart(folder,labels,values,colors)
fig = newFigure([1040 540]);
cleanup = onCleanup(@() close(fig));
ax = axes(fig);
hold(ax,'on');
h = yline(ax,390,'--','Target 390','Color','#9B5231','LineWidth',1.5);
h.LabelHorizontalAlignment = 'left';
for k = 1:size(values,1)
    meanValue = values(k,1);
    errorbar(ax,k,meanValue,meanValue-values(k,2),values(k,3)-meanValue, ...
        'o','Color',colors(k),'MarkerFaceColor',colors(k),'MarkerSize',8,'CapSize',13,'LineWidth',2);
    text(ax,k+0.08,meanValue,sprintf('%.2f\n[%.2f, %.2f]',values(k,1:3)), ...
        'Color',colors(k),'FontSize',12,'Interpreter','none');
end
xlim(ax,[.55 numel(labels)+.72]);
ylim(ax,[min(values(:,2))-4,max(390,max(values(:,3)))+4]);
xticks(ax,1:numel(labels));
xticklabels(ax,labels);
ylabel(ax,'Gizmo selesai per shift 8 jam');
title(ax,'Produksi rata-rata per shift dan interval kepercayaan 95%');
styleAxes(ax);
exportgraphics(fig,fullfile(folder,'throughput_tiga_arah.png'),'Resolution',150,'Padding',25);
end

function stationChart(folder,duration,book,labels,colors)
stations = [1 2 3 3 4 5];
categories = ["Blocked","Repair","Blocked","Starved","WaitingForOperator","WaitingForOperator"];
names = ["S1 terhalang","S2 perbaikan","S3 terhalang","S3 kekurangan","S4 tunggu op.","S5 tunggu op."];
fig = newFigure([1120 540]);
cleanup = onCleanup(@() close(fig));
ax = axes(fig);
hold(ax,'on');
keys = gobjects(1,3);
for k = 1:numel(stations)
    station = stations(k);
    category = categories(k);
    refCategory = category;
    if category == "Repair", refCategory = "Down"; end
    ref = book(book.Station == station & book.Status == refCategory,:);
    keys(1) = plot(ax,[k k]-.22,[ref.BookLower95 ref.BookUpper95], ...
        '_-','MarkerSize',9,'Color',colors(1),'LineWidth',2);
    for j = 1:2
        sample = duration(duration.Scenario == labels(j) & duration.Station == station & ...
            duration.Status == category,:);
        x = k + .22*(j-1);
        keys(j+1) = errorbar(ax,x,sample.MeanPercent,sample.MeanPercent-sample.Lower95, ...
            sample.Upper95-sample.MeanPercent,'o','MarkerSize',6,'Color',colors(j+1), ...
            'MarkerFaceColor',colors(j+1),'CapSize',9,'LineWidth',1.5);
    end
end
xlim(ax,[.5 numel(stations)+.5]);
xticks(ax,1:numel(stations));
xticklabels(ax,names);
ylim(ax,[0 max(15,ceil(max(ylim(ax))))]);
ylabel(ax,'Persen waktu observasi');
title(ax,'Waktu terhalang, kekurangan Gizmo, perbaikan, dan tunggu operator');
legend(ax,keys,["Banks, rentang Tabel 6","Baseline audit","Perbaikan"], ...
    'Location','southoutside','Orientation','horizontal');
styleAxes(ax);
exportgraphics(fig,fullfile(folder,'status_bottleneck.png'),'Resolution',150,'Padding',25);
end

function gainChart(folder,gains)
count = height(gains);
fig = newFigure([1100 max(450,92*count)]);
cleanup = onCleanup(@() close(fig));
ax = axes(fig);
hold(ax,'on');
xline(ax,0,':','Color','#6B747D','LineWidth',1.5);
scenarioLabels = ["audited_04","audited_44","audited_priority_01","audited_buffer_s2_4", ...
    "audited_buffer_s2_5","audited_buffer_s2_6","audited_buffer_s3_4"];
chartLabels = ["Preset 4 vs baseline audit","Preset 44 vs baseline audit", ...
    "Prioritas vs FIFO audit","Rak S2 2 ke 4 slot","Rak S2 2 ke 5 slot", ...
    "Rak S2 2 ke 6 slot","Rak S3 2 ke 4 slot"];
names = replace(gains.Scenario,scenarioLabels,chartLabels);
names(end) = "Konfirmasi perbaikan";
for k = 1:count
    ci = gains{k,["Lower95","Upper95"]};
    center = gains.GainGizmosPerShift(k);
    color = "#25638B";
    if k == count
        color = "#097966";
    end
    y = count+1-k;
    plot(ax,ci,[y y],'|-','Color',color,'LineWidth',2,'MarkerSize',9);
    plot(ax,center,y,'o','MarkerFaceColor',color,'MarkerEdgeColor',color,'MarkerSize',7);
    text(ax,ci(2)+0.18,y,sprintf('%+.2f [%.2f, %.2f]',center,ci), ...
        'FontSize',10,'Color',color,'Interpreter','none');
end
yticks(ax,1:count);
yticklabels(ax,flip(names));
ylim(ax,[.4 count+.6]);
xlim(ax,[min(0,min(gains.Lower95))-.6,max(0,max(gains.Upper95))+4.3]);
xlabel(ax,'Kenaikan Gizmo selesai per shift 8 jam');
title(ax,'Selisih produksi berpasangan dan interval kepercayaan 95%');
styleAxes(ax);
exportgraphics(fig,fullfile(folder,'kenaikan_berpasangan.png'),'Resolution',150,'Padding',25);
end

function fig = newFigure(dimensions)
fig = figure('Visible','off','Color','w','Position',[80 80 dimensions]);
theme(fig,'light');
end

function styleAxes(ax)
ax.FontName = 'Times New Roman';
set(findall(ax,'Type','text'),'FontName','Times New Roman');
ax.FontSize = 11;
ax.Box = 'off';
ax.GridAlpha = 0.15;
ax.TickLabelInterpreter = 'none';
grid(ax,'on');
end

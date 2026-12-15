function layout=assemblySavedChart(parent,index)
%ASSEMBLYSAVEDCHART Saved project evidence only. Never initiates a simulation.
if index<=13
    layout=showAnalysisPlots("output",parent,index-9);
    if index==13, return; end
    subtitle(layout,'SAVED ANALYSIS   /   SimEvents FIFO and Banks reference','FontSize',12);
    return
end
labels=["Baseline","Improvement"];
if index==16
    layout=tiledlayout(parent,2,2,'TileSpacing','compact','Padding','compact');
    title(layout,'SAVED ANALYSIS   /   Welch · 20 independent runs · one-minute buckets');
    names=["baseline","improvement"];
    for k=1:2
        file=names(k)+"_curves.csv";
        path=fullfile(assemblyProjectRoot(),'results','audited','welch',file);
        s=readtable(path);
        for j=1:2
            ax=nexttile(layout,k+2*(j-1));
            plot(ax,s.BucketEndMinute,s{:,j+1:2:9},'LineWidth',1.1);
            xline(ax,120,'--','120 min','HandleVisibility','off','LabelVerticalAlignment','bottom');
            xregion(ax,240,270,'FaceColor','#E7B95C','FaceAlpha',.25,'HandleVisibility','off');
            xlim(ax,[0 480]); xticks(ax,0:60:480);
            if j==1, ylim(ax,[0 90]); else, ylim(ax,[0 15]); end
            title(ax,labels(k));
            units=["Gizmos/hour","Mean WIP (Gizmos)"];
            ylabel(ax,units(j)); xlabel(ax,'Time (min)'); grid(ax,'on');
            if j==1 && k==1
                key=legend(ax,'Ensemble mean','11 min','31 min','61 min','Orientation','horizontal');
                key.Layout.Tile='south';
            end
        end
    end
    return
end
s=assemblySavedAnalysis();
if index==14
    layout=tiledlayout(parent,2,2,'Padding','compact','TileSpacing','compact');
    title(layout,'SAVED ANALYSIS   /   Baseline vs. improvement S2, S3, S4 · 95% t intervals');
    ax=nexttile(layout);
    plot(ax,s.ID,s.Values,'-o','LineWidth',1.5);
    yline(ax,390,'--','Target 390','HandleVisibility','off');
    xlabel(ax,'Replication ID'); ylabel(ax,'Gizmos / 8 h shift');
    xlim(ax,[min(s.ID)-.5 max(s.ID)+.5]);
    legend(ax,labels,'Location','southoutside','Orientation','horizontal'); grid(ax,'on');
    ax=nexttile(layout);
    intervals(ax,s.CI(1:2,:),labels,'Gizmos / 8 h shift');
    yline(ax,390,'--','Target');
    title(ax,sprintf('Means   %.2f  /  %.2f',s.CI(1:2,1)));
    ax=nexttile(layout);
    bar(ax,s.ID,s.Gain);
    yline(ax,s.CI(3,1),'--');
    xlabel(ax,'Matched replication ID'); ylabel(ax,'Gain (Gizmos / shift)');
    title(ax,sprintf('Gain %+.2f [%.2f, %.2f]   ·   %+.2f%%',s.CI(3,1:3),100*s.CI(3,1)/s.CI(1,1)));
    ax=nexttile(layout);
    intervals(ax,s.WipCI,labels,'Time-weighted WIP (Gizmos)');
    title(ax,sprintf('Means   %.2f  /  %.2f',s.WipCI(:,1)));
else
    layout=tiledlayout(parent,1,2,'Padding','compact','TileSpacing','compact');
    title(layout,'SAVED ANALYSIS   /   Time-weighted station status · matched IDs 101–110');
    for k=1:2
        ax=nexttile(layout);
        barh(ax,s.Status(:,:,k),'stacked');
        yticks(ax,1:6); yticklabels(ax,"S"+(1:6));
        xlim(ax,[0 100]); xlabel(ax,'Observation time (%)');
        [v,i]=max(s.Status(:,1,k));
        title(ax,sprintf('%s  ·  Highest busy share S%d (%.1f%%)',labels(k),i,v));
        if k==1
            key=legend(ax,'Busy','Blocked','Starved','Repair','Operator wait','Break','Orientation','horizontal');
            key.Layout.Tile='south';
        end
    end
end
end

function intervals(ax,ci,labels,unit)
errorbar(ax,1:2,ci(:,1),ci(:,4),'o','LineWidth',2,'MarkerSize',8,'CapSize',18);
xticks(ax,1:2); xticklabels(ax,labels); xlim(ax,[.5 2.5]);
ylabel(ax,unit); grid(ax,'on'); ylim(ax,'padded');
end

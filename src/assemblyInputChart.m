function [layout,markers]=assemblyInputChart(parent,cfg,index,source)
%ASSEMBLYINPUTCHART Configured densities and separate observed-draw markers.
layout=tiledlayout(parent,2,3,'Padding','compact','TileSpacing','compact');
markers=gobjects(1,6);
if index==8
    title(layout,"CONFIGURED INPUT   /   "+source+"   ·   Component supply");
    for i=1:6
        ax=nexttile(layout);
        bar(ax,[cfg.initialParts(i),cfg.batchSize(i)]);
        xticks(ax,1:2); xticklabels(ax,{'Initial','Batch'});
        ylim(ax,[0 1.16*cfg.batchSize(i)]);
        ylabel(ax,'Units');
        title(ax,sprintf('%c  ·  S%d  ·  %.3g s refill',64+i,cfg.partStation(i),cfg.resupplyTime(i)));
    end
    return
end
[spec,samples,diag]=assemblyInputData(cfg,1000,13520);
k=index-4;
names=["Processing time","Time to failure","Repair time"];
units=["s","min","min"];
title(layout,"SYNTHETIC INPUT   /   "+names(k)+"   ·   seed 13520   ·   1,000 per random input");
subtitle(layout,source+"   |   Bars = synthetic   ·   line = theory   ·   red ticks = observed live draws, if available");
for i=1:6
    ax=nexttile(layout);
    row=spec(spec.Input==names(k) & spec.Station==i,:);
    if isempty(row)
        title(ax,"S"+i+"   ·   Failures disabled"); axis(ax,'off'); continue
    end
    if row.Distribution=="Constant"
        title(ax,sprintf('S%d   ·   Constant %g %s',i,row.Mean,units(k)));
        xline(ax,row.Mean,'LineWidth',2);
        xlim(ax,row.Mean+[-1 1]*max(.1,row.Mean*.1)); yticks(ax,[]);
        xlabel(ax,units(k)); continue
    end
    d=diag(diag.Input==names(k) & diag.Station==i,:);
    values=samples.Value(samples.Input==names(k) & samples.Station==i);
    histogram(ax,values,22,'Normalization','pdf','EdgeColor','none');
    hold(ax,'on');
    if k==2
        z=linspace(0,max(values),250);
        plot(ax,z,exp(-z/row.Mean)/row.Mean,'LineWidth',2);
        title(ax,sprintf('S%d   ·   Exponential mean %g min',i,row.Mean));
    else
        lo=row.LowerBound; hi=row.UpperBound;
        plot(ax,[lo lo hi hi],[0 1 1 0]/(hi-lo),'LineWidth',2);
        title(ax,sprintf('S%d   ·   U(%g, %g) %s',i,lo,hi,units(k)));
    end
    subtitle(ax,sprintf('Sample mean %.3g   ·   SD %.3g',d.SampleMean,d.SampleStd));
    markers(i)=plot(ax,NaN,NaN,'|','Color',[.78 .15 .15],'MarkerSize',11,'LineWidth',1.3);
    xlabel(ax,"Duration ("+units(k)+")"); ylabel(ax,"Density (1/"+units(k)+")");
end
end

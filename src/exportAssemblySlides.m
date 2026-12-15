function exportAssemblySlides()
% Wide MATLAB panels for the original 16:9 slide placeholders.
s=assemblySavedAnalysis();
dest=fullfile(assemblyProjectRoot(),'outputs','audited','slides');
if ~isfolder(dest), mkdir(dest); end
labels=["Baseline" "Improvement"];
colors=[.19 .29 .40; .03 .45 .39];
fields=["Busy" "Blocked" "Starved" "WaitingForOperator" "Repair" "Break"];
units=["Utilization" "Blocking" "Starvation" "Waiting for operator" "Active repair" "Scheduled break"];
for i=18:28
    fig=figure('Visible','off','Color','w','Position',[40 60 1250 460], ...
        'DefaultAxesFontSize',17,'DefaultLegendFontSize',14);
    theme(fig,'light');
    closeFig=onCleanup(@()delete(fig));
    if i<=19
        fig.Position(4)=490;
        layout=tiledlayout(fig,1,2,'TileSpacing','compact','Padding','compact');
        for k=1:2
            ax=nexttile(layout);
            d=load(fullfile(assemblyProjectRoot(),'results','audited','welch',lower(labels(k))+".mat"));
            t=d.timeSeconds/60;
            if i==18
                v=d.completedCounts*60; y="Throughput (Gizmo/jam)"; lim=[0 125];
            else
                v=d.meanWip; y="WIP (Gizmo)"; lim=[0 19];
            end
            assert(isequal(size(v),[480 20]) && max(v,[],'all')<=lim(2));
            raw=plot(ax,t,v,'Color',[.86 .88 .90],'LineWidth',.35);
            hold(ax,'on');
            xregion(ax,240,270,'FaceColor','#FFBE49','FaceAlpha',.30);
            avg=mean(v,2);
            ensemble=plot(ax,t,avg,'Color',colors(1,:),'LineWidth',1.1);
            smooth=movmean(avg,31);
            for j=0:14
                smooth(1+j)=mean(avg(1:1+2*j));
                smooth(end-j)=mean(avg(end-2*j:end));
            end
            ma=plot(ax,t,smooth,'Color','#B74419','LineWidth',2.5);
            xline(ax,120,'--','120 min','LabelVerticalAlignment','top');
            title(ax,labels(k)); ylabel(ax,y);xlabel(ax,'Waktu (menit)');
            ylim(ax,lim); xlim(ax,[0 480]);xticks(ax,0:60:480);box(ax,'off');
        end
        lg=legend(ax,[raw(1) ensemble ma],["20 replikasi" "Ensemble mean" "Moving average 31 menit"],'Orientation','horizontal','Box','off');
        lg.Layout.Tile='south';
    else
        ax=axes(fig); hold(ax,'on'); grid(ax,'on'); ax.GridAlpha=.12;
        if ismember(i,[20 25 26])
            values=s.Values; unit="Throughput (Gizmo/shift)";
            if i==25, values=s.Wip;unit="WIP (Gizmo)";end
            if i==26, values=s.Gain;unit="Kenaikan (Gizmo/shift)";end
            for k=1:size(values,2)
                v=values(:,k); ci=assemblyInterval(v);
                label=labels(k);
                if i==26,label="Paired difference";end
                plot(ax,s.ID,v,'-o','Color',colors(k,:),'MarkerFaceColor',colors(k,:), ...
                    'LineWidth',2,'MarkerSize',7,'DisplayName',label);
                yline(ax,ci(1),'--','Color',colors(k,:),'LineWidth',1.7,'DisplayName',sprintf('Mean %.2f',ci(1)));
                if i==26
                    patch(ax,[100.5 110.5 110.5 100.5],ci([2 2 3 3]),colors(k,:), ...
                        'FaceAlpha',.12,'EdgeColor','none','DisplayName','IK 95% rerata');
                end
            end
            if i==20, yline(ax,390,':','Color','#B74419','LineWidth',2,'DisplayName','Target 390');end
            xticks(ax,s.ID);xlim(ax,[100.5 110.5]);xlabel(ax,'Replikasi');ylabel(ax,unit);ylim(ax,'padded');
        else
            index=find([21:24 27 28]==i);
            for k=1:2
                v=s.Runs{k}{:,"S"+(1:6)+"_"+fields(index)};
                x=(1:6)+(k-1.5)*.32;
                for j=1:6
                    dots=scatter(ax,x(j)+linspace(-.09,.09,10)',v(:,j),36,colors(k,:),'filled', ...
                        'MarkerFaceAlpha',.5,'DisplayName',labels(k)+" • replikasi");
                    line=plot(ax,x(j)+[-.12 .12],repmat(mean(v(:,j)),1,2), ...
                        'Color',colors(k,:),'LineWidth',3,'DisplayName',labels(k)+" • mean");
                    if j>1,dots.HandleVisibility='off';line.HandleVisibility='off';end
                end
            end
            xlim(ax,[.5 6.5]); xticks(ax,1:6);xticklabels(ax,"S"+(1:6));ylabel(ax,units(index)+" (%)");ylim(ax,'padded');
        end
        legend(ax,'Location','eastoutside','Box','off');
    end
    drawnow;
    exportgraphics(fig,fullfile(dest,"analysis"+i+".png"),'Resolution',150,'BackgroundColor','white','Padding',14);
    % Imported Canva frames use center crop. Provide a small safe margin.
    if i>=20 && i<=26
        file=fullfile(dest,"analysis"+i+".png");
        a=imread(file);
        ratios=[1620/596 1620/585 1620/585 1620/585 1620/592 1620/593 1620/595];
        ratio=ratios(i-19);
        h=ceil(max(size(a,1),size(a,2)/ratio)*1.045);
        w=round(h*ratio);
        canvas=repmat(uint8(255),h,w,3);
        canvas(floor((h-size(a,1))/2)+(1:size(a,1)),floor((w-size(a,2))/2)+(1:size(a,2)),:)=a;
        imwrite(canvas,file,'ResolutionUnit','meter','XResolution',5906,'YResolution',5906);
    end
    clear closeFig
end
end

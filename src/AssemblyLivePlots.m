classdef AssemblyLivePlots < handle
    %ASSEMBLYLIVEPLOTS One lazily drawn dashboard per playback or preview.
    properties (SetAccess=private)
        Figure = []
        Layout = []
        Index = 1
    end
    properties (Access=private)
        Experiment
        Config
        Known
        Name
        Menu
        Panel
        Note
        Table
        Grid
        Ax
        Lines
        LastPaint
        LastKey = []
        Exporting = false
        Switching = false
        CompareButton
    end
    properties (Constant,Access=private)
        Labels=["Live   /   Production & WIP","Live   /   Racks","Experiment   /   Replications", ...
            "Live   /   Stations","Input   /   Processing","Input   /   Failures","Input   /   Repairs", ...
            "Input   /   Components","Experiment   /   Compare","Saved   /   Welch warm-up", ...
            "Saved   /   Baseline & Banks","Saved   /   Status & Table 6","Saved   /   64 configurations", ...
            "Saved   /   Gain & WIP","Saved   /   Station status","Saved   /   Welch comparison"]
        Files=["production","racks","replications","status","processing","failure","repair","parts", ...
            "paired","welch","baseline","table6","throughput_64","audit","audit_status","audit_welch"]
    end
    methods
        function obj=AssemblyLivePlots(experiment,cfg,slot,known)
            if nargin<4, known=true; end
            obj.Known=known;
            obj.Config=cfg;
            obj.Experiment=experiment;
            if isempty(experiment)
                [~,label]=assemblyScenario(slot);
                obj.Name=extractBefore(label,"   |");
            else
                obj.Name=experiment.Name;
            end
            if ~known, obj.Name="Trace without metadata"; end
        end

        function show(obj,index)
            if nargin<2, index=obj.Index; end
            if isempty(obj.Figure) || ~isgraphics(obj.Figure)
                obj.build();
            end
            if obj.Exporting, return; end
            obj.select(index);
            obj.Figure.Visible='on';
            figure(obj.Figure);
        end

        function close(obj)
            if ~isempty(obj.Figure) && isgraphics(obj.Figure), delete(obj.Figure); end
            obj.Figure=[];
        end
        function delete(obj)
            obj.close();
        end
        function reset(obj)
            obj.LastKey=[];
            obj.LastPaint=[];
            obj.update();
        end
        function update(obj)
            if obj.Switching || obj.Exporting || isempty(obj.Experiment) || isempty(obj.Figure) || ~isgraphics(obj.Figure) ...
                    || obj.Figure.WindowState=="minimized" || obj.Figure.Visible=="off" || obj.Index>=10, return; end
            if ~isempty(obj.LastPaint) && toc(obj.LastPaint)<.4, return; end
            try
                obj.paint(false);
            catch err
                disp(getReport(err,'extended'));
                if ~isempty(obj.Figure) && isgraphics(obj.Figure), obj.Note.Text=err.message; end
            end
        end

        function files=exportCharts(obj,allCharts)
            if obj.Exporting, files=[]; return; end
            obj.Exporting=true;
            initial=obj.Index;
            guard=onCleanup(@()obj.finish(initial));
            if isempty(obj.Experiment)
                dest=fullfile(assemblyProjectRoot(),'outputs','live_demo',"preview_"+string(datetime('now','Format','yyyyMMdd_HHmmss_SSS')));
                stem="racks"+join(string(obj.Config.capacity),"-");
            else
                obj.Experiment.export();
                dest=obj.Experiment.Folder;
                stem=obj.Experiment.stem()+"_id"+obj.Experiment.ID;
            end
            files=strings(0,1);
            indices=initial;
            if allCharts, indices=obj.Menu.ItemsData; end
            for i=indices
                if isempty(obj.Figure) || ~isgraphics(obj.Figure), break; end
                obj.select(i);
                if isempty(obj.Layout) || ~isgraphics(obj.Layout), continue; end
                sub="live";
                if i>=10, sub="output_analysis";
                elseif i==9, sub="comparisons";
                elseif i>=5, sub="input_analysis";
                elseif i==3, sub="replications";
                end
                folder=fullfile(dest,sub);
                if ~isfolder(folder), mkdir(folder); end
                path=fullfile(folder,stem+"_"+obj.Files(i)+".png");
                drawnow limitrate nocallbacks
                exportgraphics(obj.Layout,path,'Resolution',150,'BackgroundColor','white','Padding',16);
                files(end+1)=path; %#ok<AGROW>
                drawnow
            end
            if obj.Known
                folder=fullfile(dest,'input_analysis');
                if ~isfolder(folder), mkdir(folder); end
                [spec,samples,diag]=assemblyInputData(obj.Config,1000,13520);
                writetable(spec,fullfile(folder,stem+"_parameters.csv"));
                writetable(samples,fullfile(folder,stem+"_synthetic.csv"));
                writetable(diag,fullfile(folder,stem+"_diagnostics.csv"));
                if ~isempty(obj.Experiment)
                    [~,~,d]=obj.Experiment.Playback.history();
                    writetable(array2table(d,'VariableNames',{'Time_s','Kind','Station','Draw_s'}),fullfile(folder,stem+"_observed.csv"));
                end
            end
            clear guard
            if ~isempty(obj.Figure) && isgraphics(obj.Figure)
                obj.Note.Text=sprintf('%d chart(s) saved · %s',numel(files),dest);
            end
        end
    end
    methods (Access=private)
        function build(obj)
            tag='AssemblyDashboard';
            ids=1:16;
            if isempty(obj.Experiment)
                tag='AssemblyPreview'; ids=[5:8 10:16];
            elseif obj.Experiment.Playback.Mode=="replay"
                ids=[1 2 4:8 10:16];
                if ~obj.Known, ids=[1 2 10:16]; end
            end
            obj.Figure=uifigure('Name','Gizmo | Analysis','Position',[245 125 1110 700], ...
                'Visible','off','Tag',tag,'CloseRequestFcn',@(~,~)obj.close());
            theme(obj.Figure,'light');
            obj.Grid=uigridlayout(obj.Figure,[4 1],'RowHeight',{40,'1x',0,31},'RowSpacing',5);
            header=uigridlayout(obj.Grid,[1 5],'ColumnWidth',{'1x',270,145,125,106},'Padding',[0 0 0 0]);
            uilabel(header,'Text',obj.Name,'FontWeight','bold','FontSize',15);
            obj.Menu=uidropdown(header,'Items',obj.Labels(ids),'ItemsData',ids,'Tag','AssemblyChart', ...
                'ValueChangedFcn',@(h,~)obj.select(h.Value));
            obj.CompareButton=uibutton(header,'Text','Choose reference','Tag','AssemblyReference', ...
                'ButtonPushedFcn',@(~,~)obj.reference());
            uibutton(header,'Text','Export current','Tag','AssemblyExportChart','ButtonPushedFcn',@(~,~)obj.exportCharts(false));
            uibutton(header,'Text','Export all','Tag','AssemblyExportAll','ButtonPushedFcn',@(~,~)obj.exportCharts(true));
            obj.Panel=uipanel(obj.Grid,'BorderType','none');
            obj.Table=uitable(obj.Grid,'Tag','AssemblyData','RowName',{},'Visible','off');
            obj.Note=uilabel(obj.Grid,'Tag','AssemblySource','WordWrap','on');
        end

        function reference(obj)
            [name,folder]=uigetfile('*.mat','Select completed configuration MAT', ...
                fullfile(assemblyProjectRoot(),'outputs','live_demo',filesep));
            if isequal(name,0), return; end
            try
                obj.Experiment.selectReference(fullfile(folder,name));
                obj.select(9);
            catch err
                obj.Note.Text=err.message;
            end
        end

        function finish(obj,i)
            obj.Exporting=false;
            if ~isempty(obj.Figure) && isgraphics(obj.Figure), obj.select(i); end
        end

        function endSwitch(obj)
            obj.Switching=false;
        end

        function select(obj,i)
            if obj.Switching, return; end
            obj.Switching=true;
            guard=onCleanup(@()obj.endSwitch());
            if ~ismember(i,obj.Menu.ItemsData), i=obj.Menu.ItemsData(1); end
            obj.Index=i;
            obj.Menu.Value=i;
            obj.LastKey=[];
            obj.Note.Text='';
            obj.CompareButton.Enable=ismember(9,obj.Menu.ItemsData);
            obj.Grid.RowHeight={40,'1x',0,31};
            obj.Table.Visible='off';
            delete(obj.Panel.Children);
            obj.Layout=[];
            obj.Ax=[];
            obj.Lines=[];
            try
                if i>=10
                    obj.Note.Text='SAVED ANALYSIS  ·  SimEvents FIFO and published Banks references. No simulations launched.';
                    if i==13
                        obj.Note.Text='SAVED ANALYSIS  ·  Audited FIFO model. Each point averages 10 replications of 15 shifts after a 2 h warm-up.';
                    end
                    obj.Layout=assemblySavedChart(obj.Panel,i);
                elseif i>=5 && i<=8
                    [obj.Layout,obj.Lines]=assemblyInputChart(obj.Panel,obj.Config,i,obj.Name);
                    obj.Note.Text='Configured values · Synthetic stream independent of SimEvents. Constant inputs require no random draw.';
                end
                obj.paint(true);
            catch err
                obj.Note.Text=err.message;
                disp(getReport(err,'extended'));
                obj.Layout=[];
            end
        end

        function paint(obj,force)
            e=obj.Experiment;
            i=obj.Index;
            if isempty(e) || i>=10 || i==8, return; end
            p=e.Playback;
            key=[e.ID height(e.Runs)];
            if ~ismember(i,[3 9]), key(end+1)=p.Time; end
            if ~force && isequal(obj.LastKey,key), return; end
            obj.LastKey=key;
            obj.LastPaint=tic;
            if i==3 || i==9
                obj.statistics();
                return
            end
            [t,x,d]=p.history();
            if i>=5
                if p.Mode=="replay", return; end
                divisor=1+59*(i>5);
                for s=1:6
                    if ~isgraphics(obj.Lines(s)), continue; end
                    draws=d(d(:,2)==i-4 & d(:,3)==s,4)/divisor;
                    set(obj.Lines(s),'XData',draws,'YData',zeros(size(draws)));
                end
                obj.Note.Text=sprintf('LIVE  ·  ID %d  ·  %d observed draws in this family through %.2f s. Red ticks mark actual random values.',e.ID,nnz(d(:,2)==i-4),p.Time);
                return
            end
            source=upper(p.Mode)+"   /   "+obj.Name;
            if obj.Known, source=source+"   ·   ID "+e.ID; end
            if isempty(obj.Layout)
                obj.makeLive(i);
            end
            if obj.Known && t(1)==0
                m=assemblyMetrics(t,x,obj.Config,p.Time);
            else
                m.Queued=sum(x(:,3:7),2);
                m.Active=sum(x(:,22:27)>0,2);
                m.Wip=m.Queued+m.Active;
                m.Peaks=max(x(:,2:7),[],1);
                m.Shares=nan(6);
                m.MeanWip=NaN;
            end
            title(obj.Layout,source);
            sample=unique([1:ceil(numel(t)/4000):numel(t),numel(t)]);
            minutes=[t(sample);p.Time]/60;
            if i==1
                values=[x(:,[1 21]) m.Wip m.Queued m.Active];
                for k=1:5
                    set(obj.Lines(k),'XData',minutes,'YData',values([sample end],k));
                end
                elapsed=[t(sample);p.Time]-obj.Config.warmup;
                rate=values([sample end],2)*obj.Config.shiftTime./max(elapsed,eps);
                rate(elapsed<=0 | ~obj.Known)=NaN;
                set(obj.Lines(6),'XData',minutes,'YData',rate);
                text="Warm-up";
                if ~obj.Known, text="Rate unavailable without cfg";
                elseif elapsed(end)>0, text=compose("Observation · %.1f Gizmos/shift · mean WIP %.2f",rate(end),m.MeanWip); end
                obj.Note.Text=text+compose("   |   %.1f s",p.Time);
                if p.Mode=="live"
                    obj.Note.Text=string(obj.Note.Text)+compose("   ·   %d/%d runs complete",height(e.Runs),e.Count);
                end
                if p.Time<p.EndTime, obj.Note.Text=string(obj.Note.Text)+"   ·   Provisional rate"; end
                subtitle(obj.Layout,obj.Note.Text);
            elseif i==2
                for k=1:6
                    set(obj.Lines(k),'XData',minutes,'YData',x([sample end],k+1));
                    cap=x(end,13+k); n=x(end,k+1);
                    flag="";
                    if n==cap, flag="  FULL"; end
                    title(obj.Ax(k),sprintf('S%d   %d/%d   (%.0f%%)   max %d%s',k,n,cap,100*n/cap,m.Peaks(k),flag));
                end
                obj.Note.Text='Dashed lines show capacity. S1 is permanent supply and excluded from WIP. Peaks use all visible events.';
            else
                for k=1:6, obj.Lines(k).YData=m.Shares(:,k); end
                states=["Processing","Blocked","Starved","Repair","Operator wait","Break","Loading","Unloading","Resupply"];
                obj.Table.Data=table(("S"+(1:6))',states(x(end,8:13))',x(end,65:70)', ...
                    'VariableNames',{'Station','Current','Failures'});
                obj.Table.Data=[obj.Table.Data array2table(round(m.Shares,2),'VariableNames', ...
                    {'Busy_pct','Blocked_pct','Starved_pct','Repair_pct','Wait_pct','Break_pct'})];
                info="Warm-up · duration shares pending";
                if isfinite(m.Shares(1))
                    [v,k]=max(m.Shares(:,1));
                    info=compose("Highest busy share S%d (%.1f%%) · bottleneck candidate",k,v);
                end
                obj.Note.Text=info+"   |   Replenishments A–F "+mat2str(x(end,71:76));
                subtitle(obj.Layout,obj.Note.Text);
            end
        end

        function makeLive(obj,i)
            if i==1
                obj.Layout=tiledlayout(obj.Panel,2,2,'Padding','compact','TileSpacing','compact');
                ax=nexttile(obj.Layout);
                obj.Lines=gobjects(1,6);
                hold(ax,'on');
                for j=1:2, obj.Lines(j)=stairs(ax,NaN,NaN,'LineWidth',1.8); end
                legend(ax,'Total','After warm-up','Location','northwest');
                title(ax,'Completed Gizmos'); ylabel(ax,'Count'); xlabel(ax,'Time (min)'); grid(ax,'on');
                ax=nexttile(obj.Layout);
                hold(ax,'on');
                for j=3:5, obj.Lines(j)=stairs(ax,NaN,NaN,'LineWidth',1.6); end
                legend(ax,'Total','Queued','Active','Location','southoutside','Orientation','horizontal');
                title(ax,'Work in process'); ylabel(ax,'Gizmos'); xlabel(ax,'Time (min)'); grid(ax,'on');
                ax=nexttile(obj.Layout,[1 2]);
                obj.Lines(6)=plot(ax,NaN,NaN,'LineWidth',1.8);
                if obj.Config.shiftTime==28800 && obj.Known, yline(ax,390,'--','Target 390','LabelVerticalAlignment','bottom'); end
                title(ax,'Running average throughput since warm-up'); ylabel(ax,'Gizmos / shift'); xlabel(ax,'Time (min)'); grid(ax,'on');
            elseif i==2
                obj.Layout=tiledlayout(obj.Panel,2,3,'Padding','compact','TileSpacing','compact');
                obj.Ax=gobjects(1,6); obj.Lines=gobjects(1,6);
                for j=1:6
                    ax=nexttile(obj.Layout);
                    obj.Ax(j)=ax;
                    cap=obj.Config.capacity(j);
                    obj.Lines(j)=stairs(ax,NaN,NaN,'LineWidth',1.7);
                    if j==2, obj.Lines(j).LineWidth=2.6; obj.Lines(j).Color=[.06 .48 .42]; end
                    yline(ax,cap,'--','Color',[.68 .29 .08]);
                    ylim(ax,[-.1 cap+.4]); yticks(ax,unique([0:ceil(cap/8):cap cap]));
                    ylabel(ax,'Gizmos'); xlabel(ax,'Time (min)'); grid(ax,'on');
                end
            else
                obj.Grid.RowHeight={40,'1x',183,31};
                obj.Table.Visible='on';
                obj.Layout=tiledlayout(obj.Panel,1,1,'Padding','compact');
                ax=nexttile(obj.Layout);
                obj.Lines=barh(ax,zeros(6),'stacked');
                yticks(ax,1:6); yticklabels(ax,"S"+(1:6)); xlim(ax,[0 100]); xlabel(ax,'Observation time (%)');
                legend(ax,'Busy','Blocked','Starved','Repair','Operator wait','Break', ...
                    'Orientation','horizontal','Location','southoutside');
            end
        end

        function statistics(obj)
            e=obj.Experiment;
            runs=e.Runs;
            if ~isempty(obj.Layout), delete(obj.Layout); obj.Layout=[]; end
            if isempty(runs)
                obj.Note.Text='CURRENT EXPERIMENT   /   Waiting for a completed replication.';
                return
            end
            if obj.Index==9 && (isempty(e.Reference) || ~any(ismember(runs.Replication,e.Reference.runs.Replication)))
                obj.Note.Text='Choose reference → configuration MAT from a finished experiment with matching IDs and assumptions.';
                return
            end
            obj.Grid.RowHeight={40,'1x',145,31};
            obj.Table.Visible='on';
            obj.Layout=tiledlayout(obj.Panel,1,2,'Padding','compact');
            title(obj.Layout,"CURRENT EXPERIMENT   /   "+obj.Name+"   ·   "+e.Config.measurement+" s observed");
            if obj.Index==3
                obj.Table.Data=runs;
                ax=nexttile(obj.Layout);
                bar(ax,runs.Replication,runs.GizmosPerShift);
                if e.Config.shiftTime==28800
                    yline(ax,390,'--','Target 390');
                    ylim(ax,[0 1.2*max([390;runs.GizmosPerShift])]);
                end
                xlabel(ax,'Replication ID'); ylabel(ax,'Gizmos / shift'); title(ax,'Finished runs');
                ax=nexttile(obj.Layout);
                plot(ax,runs.Replication,runs.RunningMean,'-o','LineWidth',1.5); hold(ax,'on');
                errorbar(ax,runs.Replication,runs.RunningMean,runs.HalfWidth,'LineStyle','none');
                title(ax,'Running mean and 95% CI'); grid(ax,'on');
                xlim(ax,[runs.Replication(1)-.5 runs.Replication(end)+.5]);
                if height(runs)<=15, xticks(ax,runs.Replication); end
                ylim(ax,'padded');
                xlabel(ax,'Replication ID'); ylabel(ax,'Gizmos / shift');
                ci=assemblyInterval(runs.GizmosPerShift);
                note=sprintf('n = %d   ·   Mean %.2f   ·   Range %.2f–%.2f',height(runs),ci(1),runs.Minimum(end),runs.Maximum(end));
            else
                c=e.compare();
                obj.Table.Data=c.Rows;
                ax=nexttile(obj.Layout);
                bar(ax,c.Rows.ID,c.Rows.Gain); title(ax,'Matched throughput gain');
                if all(c.Rows.Gain==0), text(ax,mean(c.Rows.ID),.35,'No change','HorizontalAlignment','center'); end
                xlabel(ax,'Replication ID'); ylabel(ax,'Gizmos / shift');
                ax=nexttile(obj.Layout);
                busy=round(c.Busy,10);
                bar(ax,busy); xticks(ax,1:6); xticklabels(ax,"S"+(1:6));
                if all(busy==0), text(ax,3.5,.35,'No change','HorizontalAlignment','center'); end
                title(ax,'Change in busy share'); ylabel(ax,'Percentage points');
                ci=c.Gain;
                note=sprintf('vs. %s   ·   Gain %+.2f (%+.2f%%)   ·   Δ WIP %+.2f',c.Reference,ci(1),c.Percent,c.Wip(1));
            end
            if isnan(ci(4))
                note=string(note)+"   ·   CI needs at least two runs";
            else
                note=string(note)+compose("   ·   95%% CI [%.2f, %.2f]",ci(2),ci(3));
            end
            obj.Note.Text=note;
            subtitle(obj.Layout,note);
        end
    end
end

classdef AssemblyLivePlots < handle
    %ASSEMBLYLIVEPLOTS Inspect actual snapshots observed during viewer playback.
    properties (SetAccess = private)
        Figure = []
    end

    properties (Access = private)
        Tabs = []
        Overview = []
        Racks = []
        OverviewLayout = []
        RackLayout = []
        ChartAxes = []
        Series = []
        History = zeros(2048,11)
        SampleCount = 0
        Dirty = true
        LastPaint = []
    end

    methods
        function obj = AssemblyLivePlots(openWindow)
            arguments
                openWindow (1,1) logical = true
            end
            if openWindow
                obj.show();
            end
        end

        function update(obj,time,snapshot)
            arguments
                obj (1,1) AssemblyLivePlots
                time (1,1) double {mustBeFinite,mustBeNonnegative}
                snapshot (1,:) double
            end
            if numel(snapshot) < 27
                error('Assembly:PlotSnapshot','The chart requires an assembly snapshot.');
            end
            rackCounts = snapshot(2:7);
            active = nnz(snapshot(22:27));
            queued = sum(rackCounts(2:6));
            sample = [time,snapshot(1),active+queued,queued,active,rackCounts];
            if obj.SampleCount > 0 && time < obj.History(obj.SampleCount,1)
                obj.reset();
            end
            isNewTime = obj.SampleCount == 0 || time > obj.History(obj.SampleCount,1);
            if isNewTime
                obj.SampleCount = obj.SampleCount + 1;
                if obj.SampleCount > size(obj.History,1)
                    obj.History(end+2048,11) = 0;
                end
            end
            if isNewTime || ~isequal(obj.History(obj.SampleCount,:),sample)
                obj.History(obj.SampleCount,:) = sample;
                obj.Dirty = true;
            end
            obj.paint(false);
        end

        function reset(obj)
            obj.SampleCount = 0;
            obj.Dirty = true;
            if obj.hasWindow()
                set(obj.ChartAxes,'XLimMode','auto');
                obj.paint(true);
            end
        end

        function show(obj)
            if ~obj.hasWindow()
                obj.buildWindow();
            end
            obj.Figure.Visible = 'on';
            obj.paint(true);
            figure(obj.Figure);
        end

        function close(obj)
            if obj.hasWindow()
                obj.Figure.Visible = 'off';
            end
        end

        function delete(obj)
            if obj.hasWindow()
                delete(obj.Figure);
            end
        end

        function target = exportPng(obj,target)
            %EXPORTPNG Save the currently selected tab and its displayed scale.
            arguments
                obj (1,1) AssemblyLivePlots
                target (1,1) string = ""
            end
            if ~obj.hasWindow()
                obj.buildWindow();
            end
            if strlength(target) == 0
                directory = fullfile(assemblyProjectRoot(),'img');
                stamp = string(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
                suggested = fullfile(directory,"assembly_live_"+stamp+".png");
                [filename,folder] = uiputfile({'*.png','PNG image'}, ...
                    'Save displayed chart',char(suggested));
                if isequal(filename,0)
                    target = "";
                    return
                end
                target = string(fullfile(folder,filename));
            end
            obj.paint(true);
            layout = obj.OverviewLayout;
            if obj.Tabs.SelectedTab == obj.Racks
                layout = obj.RackLayout;
            end
            exportgraphics(layout,target,'Resolution',180,'BackgroundColor','white','Padding',14);
        end
    end

    methods (Access = private)
        function value = hasWindow(obj)
            value = ~isempty(obj.Figure) && isgraphics(obj.Figure);
        end

        function buildWindow(obj)
            background = [0.95 0.97 0.98];
            ink = [0.11 0.20 0.26];
            teal = [0.04 0.45 0.43];
            blue = [0.20 0.40 0.68];
            amber = [0.69 0.37 0.12];
            obj.Figure = figure('Name','Assembly live charts','NumberTitle','off', ...
                'Color',background,'Position',[110 110 940 665],'Visible','off', ...
                'MenuBar','none','ToolBar','none','WindowStyle','normal', ...
                'CloseRequestFcn',@(~,~)obj.close());
            theme(obj.Figure,'light');
            uicontrol(obj.Figure,'Style','text','Units','normalized', ...
                'Position',[0.04 0.924 0.55 0.052],'String','Assembly live charts', ...
                'FontName','Segoe UI','FontSize',19,'FontWeight','bold', ...
                'HorizontalAlignment','left','BackgroundColor',background,'ForegroundColor',ink);
            uicontrol(obj.Figure,'Style','pushbutton','Units','normalized', ...
                'Position',[0.80 0.929 0.16 0.04],'String','Save chart as PNG', ...
                'FontName','Segoe UI','FontSize',10,'Callback',@(~,~)obj.exportPng());
            obj.Tabs = uitabgroup(obj.Figure,'Units','normalized','Position',[0.03 0.035 0.94 0.875]);
            obj.Overview = uitab(obj.Tabs,'Title','Output and WIP','BackgroundColor','white');
            obj.Racks = uitab(obj.Tabs,'Title','Rack occupancy','BackgroundColor','white');
            obj.OverviewLayout = tiledlayout(obj.Overview,2,1,'TileSpacing','compact','Padding','compact');
            title(obj.OverviewLayout,'Output and work in process','FontWeight','bold','Color',ink);
            subtitle(obj.OverviewLayout,'Playback frame samples. Lines connect observed samples as a visual guide.');
            xlabel(obj.OverviewLayout,'Simulated time (min)');
            obj.ChartAxes = gobjects(8,1);
            obj.Series = gobjects(10,1);

            output = nexttile(obj.OverviewLayout);
            obj.ChartAxes(1) = output;
            obj.styleAxis(output,ink);
            title(output,'Completed Gizmos');
            ylabel(output,'Cumulative count');
            ylim(output,[0 Inf]);
            obj.Series(1) = obj.makeSeries(output,teal,'Completed');

            wip = nexttile(obj.OverviewLayout);
            obj.ChartAxes(2) = wip;
            obj.styleAxis(wip,ink);
            title(wip,'Work in process');
            ylabel(wip,'Gizmos');
            ylim(wip,[0 Inf]);
            obj.Series(2) = obj.makeSeries(wip,teal,'Total WIP');
            obj.Series(3) = obj.makeSeries(wip,amber,'In racks R2 to R6');
            obj.Series(4) = obj.makeSeries(wip,blue,'At stations');
            set(obj.Series(3:4),'LineStyle','--');
            legend(wip,obj.Series(2:4),'Location','northwest','Orientation','horizontal','Box','off');

            obj.RackLayout = tiledlayout(obj.Racks,2,3,'TileSpacing','compact','Padding','compact');
            title(obj.RackLayout,'Input racks before each station','FontWeight','bold','Color',ink);
            subtitle(obj.RackLayout,'Playback frame samples. R1 is the feed supply and is excluded from WIP.');
            xlabel(obj.RackLayout,'Simulated time (min)');
            ylabel(obj.RackLayout,'Gizmos in rack');
            for s = 1:6
                axisHandle = nexttile(obj.RackLayout);
                obj.ChartAxes(s+2) = axisHandle;
                obj.styleAxis(axisHandle,ink);
                title(axisHandle,sprintf('R%d before S%d',s,s));
                axisHandle.YLim = [-0.14 4.3];
                axisHandle.YTick = 0:4;
                color = teal;
                if s == 1
                    color = blue;
                end
                obj.Series(s+4) = obj.makeSeries(axisHandle,color,sprintf('Rack R%d',s));
            end
            obj.Dirty = true;
        end

        function paint(obj,force)
            if ~obj.hasWindow() || (~force && (~obj.Dirty || obj.Figure.Visible == "off"))
                return
            end
            if ~force && ~isempty(obj.LastPaint) && toc(obj.LastPaint) < 0.16
                return
            end
            minutes = obj.History(1:obj.SampleCount,1)/60;
            for k = 1:numel(obj.Series)
                set(obj.Series(k),'XData',minutes,'YData',obj.History(1:obj.SampleCount,k+1));
            end
            obj.Dirty = false;
            obj.LastPaint = tic;
            drawnow limitrate nocallbacks
        end
    end

    methods (Static, Access = private)
        function styleAxis(ax,ink)
            ax.FontName = 'Segoe UI';
            ax.FontSize = 11;
            ax.XColor = ink;
            ax.YColor = ink;
            ax.GridAlpha = 0.16;
            ax.GridColor = [0.32 0.44 0.48];
            ax.TickDir = 'out';
            ax.Box = 'off';
            grid(ax,'on');
            hold(ax,'on');
            axtoolbar(ax,{'zoomin','zoomout','pan','datacursor','restoreview'});
        end

        function handle = makeSeries(ax,color,name)
            handle = plot(ax,NaN,NaN,'-','Color',color,'LineWidth',1.2, ...
                'Marker','.','MarkerSize',8,'DisplayName',name);
            handle.DataTipTemplate.DataTipRows(1).Label = 'Simulated time (min)';
            handle.DataTipTemplate.DataTipRows(2).Label = name;
        end
    end
end

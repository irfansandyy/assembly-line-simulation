classdef AssemblySimEventsLiveRun < handle
    %ASSEMBLYSIMEVENTSLIVERUN Step a real, paused SimEvents simulation for 3D.
    properties (Access = private)
        Simulation
        Owner
        Horizon
        Finished = false
        Times = zeros(2048,1)
        Frames
        Count = 0
        Draws = zeros(1024,4)
        DrawCount = 0
    end

    methods
        function obj = AssemblySimEventsLiveRun(config,model)
            config.outputInterval = 0;
            [input,model] = assemblySimEventsInput(config,model);
            assert(strcmp(get_param(model,'SimulationStatus'),'stopped'), ...
                'Assembly:NativeModelBusy','The selected SimEvents model is already running.');
            owner = get_param(model,'Handle');
            obj.Horizon = config.stopTime;
            obj.Frames = zeros(2048,76+6*max([4 config.capacity]));
            obj.Simulation = simulation(input);
            assemblyNativeRuntime('attachViewer',owner,obj);
            obj.Owner = owner;
        end

        function [event,snapshot,nextEvent,nextSnapshot] = frame(obj,time)
            if ~obj.Finished && obj.Simulation.Time < time
                obj.Finished = step(obj.Simulation,PauseTime=time);
            end
            while ~obj.Finished && (obj.Count == 0 || obj.Times(obj.Count) <= time)
                obj.Finished = step(obj.Simulation);
            end
            if obj.Finished && obj.Count && obj.Times(obj.Count) == obj.Horizon
                obj.stopRun();
            end
            assert(obj.Count>0,'Assembly:NativeLiveLog','No settled SimEvents snapshot was received.');
            index = obj.visibleCount(time);
            following = min(index+1,obj.Count);
            event = obj.Times(index);
            snapshot = obj.Frames(index,:);
            nextEvent = obj.Times(following);
            nextSnapshot = obj.Frames(following,:);
        end

        function append(obj,time,values)
            assert(obj.Count==0 || time > obj.Times(obj.Count), ...
                'Assembly:NativeLiveOrder','Live snapshots must increase in time.');
            if obj.Count == numel(obj.Times)
                obj.Times(2*obj.Count) = 0;
                obj.Frames(2*obj.Count,end) = 0;
            end
            obj.Count = obj.Count+1;
            obj.Times(obj.Count) = time;
            obj.Frames(obj.Count,:) = values(:)';
        end

        function recordDraw(obj,values)
            % RNG calls precede publication of the settled epoch.
            obj.DrawCount = obj.DrawCount+1;
            obj.Draws(obj.DrawCount,:) = [obj.Count+1 values];
        end

        function n = visibleCount(obj,t)
            n = obj.Count;
            while n>0 && obj.Times(n)>t, n=n-1; end
        end

        function [t,x,d] = history(obj,time)
            n = obj.visibleCount(time);
            t = obj.Times(1:n);
            x = obj.Frames(1:n,:);
            d = obj.Draws(1:obj.DrawCount,:);
            d = d(d(:,1)<=n,:);
            d(:,1) = t(d(:,1));
        end

        function delete(obj)
            obj.stopRun();
        end
    end

    methods (Access = private)
        function stopRun(obj)
            if isempty(obj.Owner), return; end
            owner = obj.Owner;
            obj.Owner = [];
            cleanup = onCleanup(@() assemblyNativeRuntime('detachViewer',owner,0));
            if ~isempty(obj.Simulation) && obj.Simulation.Status ~= "inactive"
                stop(obj.Simulation);
            end
        end
    end
end

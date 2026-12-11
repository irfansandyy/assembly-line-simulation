classdef AssemblyPlayback < handle
    %ASSEMBLYPLAYBACK Supply timestamped snapshots to a graphical viewer.
    % Live mode computes each event once. Replay reads the saved snapshots.
    properties (SetAccess = private)
        Mode
        Time
        StartTime
        EndTime
        Snapshot
        NextSnapshot
        EventTime
        NextTime
    end

    properties (Access = private)
        Config
        UpcomingState
        FutureTime
        Times
        Frames
    end

    methods
        function obj = AssemblyPlayback(configOrTrace)
            if isfield(configOrTrace,'signals')
                obj.Mode = "replay";
                times = configOrTrace.time(:);
                frames = configOrTrace.signals.values;
                assert(size(frames,1) == numel(times) && ~isempty(times) && ...
                    validSnapshotWidth(size(frames,2)) && all(isfinite(times)) && ...
                    all(diff(times) > 0) && all(frames(:,8:13) >= 1 & frames(:,8:13) <= 9,'all'), ...
                    'Assembly:InvalidReplay','An assembly event trace with ordered times is required.');
                obj.Times = times;
                obj.Frames = frames;
                obj.StartTime = times(1);
                obj.EndTime = times(end);
            else
                obj.Mode = "live";
                obj.Config = configOrTrace;
                obj.StartTime = 0;
                obj.EndTime = obj.Config.stopTime;
            end
            obj.reset();
        end

        function reset(obj)
            obj.Time = obj.StartTime;
            if obj.Mode == "replay"
                obj.seek(obj.StartTime);
                return
            end
            [state,obj.Snapshot,nextEvent] = assemblyEngine('init',obj.Config);
            obj.EventTime = obj.StartTime;
            obj.scheduleUpcoming(state,nextEvent);
        end

        function seek(obj,time)
            time = min(max(time,obj.StartTime),obj.EndTime);
            if obj.Mode == "replay"
                frame = find(obj.Times <= time,1,'last');
                nextFrame = min(frame+1,numel(obj.Times));
                obj.EventTime = obj.Times(frame);
                obj.Snapshot = obj.Frames(frame,:);
                obj.NextTime = obj.Times(nextFrame);
                obj.NextSnapshot = obj.Frames(nextFrame,:);
            else
                assert(time >= obj.Time,'Assembly:LiveSeekBack','Restart the live run to move backward.');
                while obj.NextTime <= time && obj.NextTime > obj.EventTime
                    obj.EventTime = obj.NextTime;
                    obj.Snapshot = obj.NextSnapshot;
                    obj.scheduleUpcoming(obj.UpcomingState,obj.FutureTime);
                end
            end
            obj.Time = time;
        end
    end

    methods (Access = private)
        function scheduleUpcoming(obj,state,nextEvent)
            if nextEvent > obj.EndTime
                obj.NextTime = obj.EventTime;
                obj.NextSnapshot = obj.Snapshot;
                return
            end
            % Keep the computed next event. Random streams are handle objects,
            % so this advance must never be repeated using the previous state.
            [obj.UpcomingState,obj.NextSnapshot,obj.FutureTime] = ...
                assemblyEngine('advance',state,nextEvent);
            obj.NextTime = nextEvent;
        end
    end
end

function valid = validSnapshotWidth(width)
valid = width == 76 || (width >= 100 && mod(width-76,6) == 0);
end

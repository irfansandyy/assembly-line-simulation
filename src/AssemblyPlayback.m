classdef AssemblyPlayback < handle
    %ASSEMBLYPLAYBACK Supply timestamped snapshots to a graphical viewer.
    % Live mode advances the SimEvents model. Replay reads recorded snapshots.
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
        Times
        Frames
        NativeModel
        NativeRun
        ClosedHistory
    end

    methods
        function obj = AssemblyPlayback(configOrTrace,options)
            arguments
                configOrTrace (1,1) struct
                options.NativeModel (1,1) string = "assembly_line"
            end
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
                obj.Config = validateAssemblyConfig(configOrTrace);
                obj.NativeModel = options.NativeModel;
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
            obj.closeLiveRun();
            obj.ClosedHistory = [];
            obj.NativeRun = AssemblySimEventsLiveRun(obj.Config,obj.NativeModel);
            try
                obj.seek(obj.StartTime);
            catch failure
                delete(obj.NativeRun);
                obj.NativeRun = [];
                rethrow(failure)
            end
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
                [obj.EventTime,obj.Snapshot,obj.NextTime,obj.NextSnapshot] = obj.NativeRun.frame(time);
            end
            obj.Time = time;
        end

        function restartAt(obj,id)
            obj.Config.replication = id;
            obj.Config = validateAssemblyConfig(obj.Config);
            obj.reset();
        end

        function [t,x,d] = history(obj)
            if obj.Mode == "replay"
                n = find(obj.Times<=obj.Time,1,'last');
                t = obj.Times(1:n);
                x = obj.Frames(1:n,:);
                d = zeros(0,4);
            elseif ~isempty(obj.NativeRun)
                [t,x,d] = obj.NativeRun.history(obj.Time);
            else
                [t,x,d] = obj.ClosedHistory{:};
            end
        end

        function closeLiveRun(obj,keep)
            if nargin>1 && keep && ~isempty(obj.NativeRun)
                [t,x,d] = obj.history();
                obj.ClosedHistory = {t,x,d};
            end
            if ~isempty(obj.NativeRun)
                delete(obj.NativeRun);
                obj.NativeRun = [];
            end
        end

        function delete(obj)
            obj.closeLiveRun();
        end
    end

end

function valid = validSnapshotWidth(width)
valid = width == 76 || (width >= 100 && mod(width-76,6) == 0);
end

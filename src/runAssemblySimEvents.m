function [trace,output] = runAssemblySimEvents(config,recordEvents,options)
%RUNASSEMBLYSIMEVENTS Run a Gizmo SimEvents model and check its native flow.
arguments
    config (1,1) struct = assemblyConfig()
    recordEvents (1,1) logical = true
    options.Model (1,1) string = "assembly_line"
end
if ~recordEvents
    config.outputInterval = config.stopTime;
end
[input,model] = assemblySimEventsInput(config,options.Model);
if ~recordEvents
    logNames = ["Event_Logger/Event_Log","Native_Delivery_Log","Resident_S"+(1:6),"Occupancy_S"+(2:6)];
    for name = logNames
        input = input.setBlockParameter(string(model)+"/"+name,'MaxDataPoints','1');
    end
end
output = sim(input);
trace = output.assemblyLog;
assert(~isempty(trace.time) && trace.time(end) == config.stopTime, ...
    'Assembly:NativeIncompleteSimulation','SimEvents did not record the requested horizon.');
width = 76 + 6*max([4 config.capacity]);
assert(iscolumn(trace.time) && all(diff(trace.time) > 0) && ...
    isequal(size(trace.signals.values),[numel(trace.time),width]), ...
    'Assembly:NativeLogOrder','The event logger must commit one correctly sized snapshot per time.');
assert(recordEvents || isscalar(trace.time),'Assembly:NativeSummaryShape', ...
    'A final-only run must return exactly one snapshot.');
checkNativePopulation(trace,output);
end

function checkNativePopulation(trace,output)
values = trace.signals.values;
for station = 1:6
    checkCount(output.get("nativeStation"+station),trace.time, ...
        double(values(:,21+station)>0),"S"+station);
    if station > 1
        checkCount(output.get("nativeRack"+station),trace.time, ...
            values(:,1+station),"rack S"+station);
    end
end
checkCount(output.nativeDelivered,trace.time,values(:,1),'delivery');
end

function checkCount(signal,queries,expected,location)
[time,last] = unique(signal.time(:),'last');
samples = [0; reshape(signal.signals.values(last),[],1)];
bins = discretize(queries,[-Inf;time;Inf]);
current = samples(bins);
different = find(expected ~= current,1);
if ~isempty(different)
    error('Assembly:NativeFlowMismatch', ...
        '%s at %.17g s: native occupancy or delivery %.0f, chart reservation %.0f.', ...
        location,queries(different),current(different),expected(different));
end
end

function assemblySFunction(block)
% Run the discrete-event calendar at Simulink variable sample hits.

state = [];
stopTime = 0;
outputInterval = 0;
lastTime = -inf;
nextHit = 0;
block.NumDialogPrms = 1;
block.DialogPrmsTunable = {'Nontunable'};
config = block.DialogPrm(1).Data;
metrics = zeros(76 + 6*max([4 config.capacity]),1);
block.NumInputPorts = 0;
block.NumOutputPorts = 1;
block.OutputPort(1).Dimensions = numel(metrics);
block.OutputPort(1).DatatypeID = 0;
block.OutputPort(1).Complexity = 'Real';
block.SampleTimes = [-2 0];
block.SimStateCompliance = 'DisallowSimState';
block.RegBlockMethod('InitializeConditions', @initialize);
block.RegBlockMethod('Outputs', @output);
block.RegBlockMethod('Terminate', @terminate);

    function initialize(runtime)
        config = runtime.DialogPrm(1).Data;
        stopTime = config.stopTime;
        outputInterval = config.outputInterval;
        state = assemblyEngine('init', config);
        lastTime = -inf;
        nextHit = 0;
    end

    function output(runtime)
        time = runtime.CurrentTime;
        if time > lastTime
            [state, snapshot, nextEvent] = assemblyEngine('advance', state, time);
            metrics = snapshot(:);
            lastTime = time;
            if time < stopTime
                if outputInterval > 0
                    nextEvent = time + outputInterval;
                end
                nextHit = min(nextEvent, stopTime);
                assert(nextHit > time, 'Assembly:InvalidEventTime', ...
                    'The next event must occur after the current time.');
            else
                nextHit = time + max(1, time);
            end
        end
        runtime.OutputPort(1).Data = metrics;
        runtime.NextTimeHit = nextHit;
    end

    function terminate(~)
        state = [];
    end
end

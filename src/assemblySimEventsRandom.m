function value = assemblySimEventsRandom(command,key,parameters)
%ASSEMBLYSIMEVENTSRANDOM Keep RandStream draws in MATLAB's native RNG.
persistent runs nextToken
if isempty(nextToken)
    runs = containers.Map('KeyType','double','ValueType','any');
    nextToken = 1;
end
value = 0;
switch command
    case 'open'
        streams = RandStream.create('mrg32k3a','NumStreams',18,'Seed',parameters(1),'CellOutput',true);
        for k = 1:18, streams{k}.Substream = parameters(2); end
        value = nextToken;
        viewing = assemblyNativeRuntime('isViewing',key,0);
        runs(value) = struct('owner',key,'streams',{streams},'capture',logical(viewing(1)));
        nextToken = nextToken+1;
    case 'draw'
        run = runs(key);
        kind = parameters(1);
        station = parameters(2);
        center = parameters(3);
        spread = parameters(4);
        u = rand(run.streams{(kind-1)*6+station});
        if kind == 2
            value = -center*log(max(realmin,u));
        else
            value = center+spread*(2*u-1);
        end
        if run.capture
            assemblyNativeRuntime('draw',run.owner,[kind station value]);
        end
    case 'stop'
        for token = cell2mat(keys(runs))
            if runs(token).owner == key, remove(runs,token); end
        end
    otherwise
        error('Assembly:NativeRngCommand','Unknown RNG operation %s.',command);
end
end

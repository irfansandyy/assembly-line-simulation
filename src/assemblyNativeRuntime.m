function packet = assemblyNativeRuntime(command,token,payload)
%ASSEMBLYNATIVERUNTIME Deliver settled chart snapshots to a live viewer.
persistent viewers
if isempty(viewers)
    viewers = containers.Map('KeyType','double','ValueType','any');
end
packet = zeros(1,196);
switch command
    case 'attachViewer'
        assert(~isKey(viewers,token),'Assembly:NativeLiveBusy','The model already has a live viewer.');
        viewers(token) = payload;
    case {'detachViewer','stopOwner'}
        if isKey(viewers,token), remove(viewers,token); end
    case 'isViewing'
        packet(1) = isKey(viewers,token);
    case 'draw'
        if isKey(viewers,token)
            viewer = viewers(token);
            viewer.recordDraw(payload);
        end
    case 'publish'
        if isKey(viewers,token)
            viewer = viewers(token);
            viewer.append(payload(1),payload(2:end));
        end
    otherwise
        error('Assembly:NativeRuntimeCommand','Unknown SimEvents chart operation %s.',command);
end
end

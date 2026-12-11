function policy = assemblyDispatchPolicy(config)
%ASSEMBLYDISPATCHPOLICY Resolve the optional S4/S5 dispatch rule.
% The checked-in model and older cfg structs predate this setting.
policy = "fifo";
if ~isfield(config,'dispatchPolicy')
    return
end
value = config.dispatchPolicy;
if (isstring(value) && isscalar(value)) || (ischar(value) && isrow(value))
    if ismember(string(value),["fifo","repair-unload-load"])
        policy = string(value);
        return
    end
end
error('Assembly:InvalidDispatchPolicy', ...
    'Dispatch policy must be "fifo" or "repair-unload-load".');
end

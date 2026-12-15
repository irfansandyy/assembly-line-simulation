function slot=assemblyScenarioSlot(policy)
% Invert the presentation order without assuming a slot equals a policy.
for slot=1:64
    cfg=assemblyScenario(slot);
    if cfg.policy==policy, return; end
end
error('Assembly:UnknownPolicy','Unknown configuration.');
end

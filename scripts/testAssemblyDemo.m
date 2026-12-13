function tests=testAssemblyDemo
tests=functiontests(localfunctions);
end

function setupOnce(~)
root=fileparts(fileparts(mfilename('fullpath')));
addpath(root,fullfile(root,'src'));
end

function testPresets(tc)
verifyEqual(tc,assemblyScenario(1),assemblyConfig(1));
a=assemblyConfig(1);
a.autoFailurePhases=[1 2 3];
verifyEqual(tc,assemblyScenario(66),a);
a.capacity(2)=6;
verifyEqual(tc,assemblyScenario(2),a);
for k=2:64
    cfg=assemblyScenario(k+1);
    verifyEqual(tc,cfg,assemblyConfig(k));
    bits=mod(floor((k-1)./2.^(0:5)),2);
    verifyEqual(tc,[cfg.capacity cfg.operatorCount],[4 2 2 2 1 2 1]+[0 bits]);
end
for n=[0 -1 1.1 Inf NaN]
    rejected=false;
    try
        AssemblyExperiment.validateCount(n,1);
    catch
        rejected=true;
    end
    verifyTrue(tc,rejected);
end
a.initialBuffer(1)=7;
verifyError(tc,@()validateAssemblyConfig(a),'Assembly:InitialBufferExceedsCapacity');
end

function testSeries(tc)
for slot=[1 66 2]
    cfg=assemblyScenario(slot);
    if slot~=1, cfg.replication=101; end
    cfg.warmup=0;
    cfg.measurement=900;
    cfg=validateAssemblyConfig(cfg);
    e=AssemblyExperiment(cfg,3,slot,15);
    cleanup=onCleanup(@()delete(e));
    e.advance(9);
    [t,~,d]=e.Playback.history();
    verifyTrue(tc,all(t<=9) && all(d(:,1)<=9));
    e.restart(false);
    rates=zeros(3,1);
    for k=1:3
        if k>1, e.advance(0); end
        verifyEqual(tc,e.Playback.Time,0);
        cfg.replication=e.Config.replication+k-1;
        verifyEqual(tc,e.ID,cfg.replication);
        e.advance(900);
        [t,x,d]=e.Playback.history();
        assert(~isempty(d));
        ref=runAssemblyModel(cfg);
        a=ref.signals.values;
        assert(isequal(t,ref.time) && isequal(a,x));
        if k==1
            % Test every visible prefix including repeated solver wake-ups.
            expected=zeros(6,6);
            for j=1:numel(t)-1
                code=a(j,8:13);
                code(code>=7)=1;
                idx=sub2ind([6 6],1:6,code);
                dt=t(j+1)-t(j);
                halfway=expected;
                halfway(idx)=halfway(idx)+dt/2;
                partial=assemblyMetrics(t(1:j),a(1:j,:),cfg,t(j)+dt/2);
                assert(max(abs(halfway-partial.Seconds),[],'all')<1e-7);
                expected(idx)=expected(idx)+dt;
            end
            assert(max(abs(expected(:)'-a(end,29:64)))<1e-7);
        end
        w=sum(a(:,3:7),2)+sum(a(:,22:27)>0,2);
        balance=max(abs(a(:,28)-a(:,1)-w));
        assert(balance==0 && all(a(:,2:7)>=0 & a(:,2:7)<=cfg.capacity,'all'));
        rates(k)=a(end,21)/(cfg.measurement/cfg.shiftTime);
        verifyEqual(tc,e.Runs{k,2:7},[cfg.replication a(end,[1 21]) rates(k) dot(w(1:end-1),diff(t))/900 w(end)],'AbsTol',1e-9);
        verifyEqual(tc,e.Seconds(k,:),a(end,29:64));
        fprintf('slot %d seed %d rep %d | 900 s | %d/%d done/measured | WIP %d mean %.8f | racks %s to %s balance %g\n', ...
            slot,cfg.seed,e.ID,a(end,[1 21]),w(end),e.Runs.MeanWip(k),mat2str(min(a(:,2:7))),mat2str(max(a(:,2:7))),balance);
    end
    e.advance(1);
    assert(e.State=="Complete" && height(e.Runs)==3 && isnan(e.Runs.HalfWidth(1)));
    verifyEqual(tc,e.Runs.RunningMean,cumsum(rates)./(1:3)','AbsTol',1e-9);
    verifyEqual(tc,e.Runs.HalfWidth(3),4.30265272975*std(rates)/sqrt(3),'AbsTol',1e-7);
    if slot==66
        file=fullfile(e.Folder,'configuration',e.stem()+".mat");
    elseif slot==2
        e.selectReference(file);
        c=e.compare();
        assert(height(c.Rows)==3);
        e.export();
    end
    disp(e.Folder); disp(e.Runs);
    clear cleanup
end
end

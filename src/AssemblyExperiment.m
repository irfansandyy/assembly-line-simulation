classdef AssemblyExperiment < handle
    %ASSEMBLYEXPERIMENT One model owner, immutable settings and committed rows.
    properties (SetAccess=private)
        Config
        Playback
        Count
        Slot
        Name
        Folder
        Runs = table()
        Seconds = zeros(0,36)
        State = "Running"
        Speed
        Reference = []
        ID
    end
    methods
        function obj=AssemblyExperiment(cfg,n,slot,speed,model,trace)
            if nargin<5, model="assembly_line"; end
            if nargin<6, trace=[]; end
            obj.Config=validateAssemblyConfig(cfg);
            AssemblyExperiment.validateCount(n,cfg.replication);
            obj.Count=n;
            obj.Slot=slot;
            obj.ID=cfg.replication;
            obj.Speed=speed;
            if slot>0
                [original,label]=assemblyScenario(slot,cfg);
                obj.Name=extractBefore(label,"   |");
                if ~isequaln(original,obj.Config), obj.Name=obj.Name+" (custom)"; end
            else
                obj.Name="S1–S6 "+mat2str(cfg.capacity)+" · "+cfg.operatorCount+" op";
            end
            obj.newFolder();
            if isempty(trace)
                obj.Playback=AssemblyPlayback(obj.Config,NativeModel=model);
            else
                obj.Playback=AssemblyPlayback(trace);
                obj.State="Replay";
            end
        end

        function newFolder(obj)
            stamp=string(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
            obj.Folder=fullfile(assemblyProjectRoot(),'outputs','live_demo',stamp+"_"+obj.stem());
        end

        function name=stem(obj)
            name="slot"+obj.Slot+"_racks"+join(string(obj.Config.capacity),"-")+"_op"+obj.Config.operatorCount+ ...
                "_r"+obj.Config.replication+"-"+(obj.Config.replication+obj.Count-1);
        end

        function setSpeed(obj,value)
            obj.Speed=value;
        end

        function advance(obj,dt)
            if obj.State=="Next"
                obj.ID=obj.Config.replication+height(obj.Runs);
                obj.Playback.restartAt(obj.ID);
                obj.State="Running";
                return
            end
            if ~ismember(obj.State,["Running","Replay"]), return; end
            p=obj.Playback;
            p.seek(p.Time+dt);
            if p.Time<p.EndTime || p.Mode=="replay", return; end
            p.closeLiveRun(true);
            [t,x,draws]=p.history();
            cfg=obj.Config;
            cfg.replication=obj.ID;
            assert(t(end)==cfg.stopTime && obj.ID==cfg.replication && ...
                obj.ID==obj.Config.replication+height(obj.Runs) && size(x,2)==76+6*max([4 cfg.capacity]));
            m=assemblyMetrics(t,x,cfg,p.Time);
            rates=m.Rate;
            if ~isempty(obj.Runs), rates=[obj.Runs.GizmosPerShift;rates]; end
            ci=assemblyInterval(rates);
            sd=std(rates);
            if numel(rates)<2, sd=NaN; end
            row=array2table([cfg.seed obj.ID x(end,[1 21]) m.Rate m.MeanWip m.Wip(end) sd ci ...
                min(rates) max(rates) double(m.Rate>=390 && cfg.shiftTime==28800)], ...
                'VariableNames',{'Seed','Replication','Completed','MeasuredCompleted','GizmosPerShift', ...
                'MeanWip','FinalWip','SD','RunningMean','Lower95','Upper95','HalfWidth','Minimum','Maximum','Meets390'});
            if cfg.shiftTime~=28800, row.Meets390=NaN; end
            % Save the complete settled trace even when the model editor requests sampling.
            trace.time=t;
            trace.signals.values=x;
            trace.signals.dimensions=size(x,2);
            dest=fullfile(obj.Folder,'replay');
            if ~isfolder(dest), mkdir(dest); end
            save(fullfile(dest,obj.stem()+"_id"+obj.ID+".mat"),'trace','cfg','draws','-v7');
            obj.Runs=[obj.Runs;row];
            obj.Seconds(end+1,:)=m.Seconds(:)';
            obj.State="Next";
            if height(obj.Runs)==obj.Count, obj.State="Complete"; end
            obj.export();
        end

        function restart(obj,allRuns)
            if obj.Playback.Mode=="replay", obj.Playback.reset(); return; end
            if allRuns
                obj.Runs=table();
                obj.Seconds=zeros(0,36);
                obj.ID=obj.Config.replication;
                obj.newFolder();
            elseif ~isempty(obj.Runs) && obj.Runs.Replication(end)==obj.ID
                % Reopen the last committed run in a new branch of the evidence.
                obj.Runs(end,:)=[];
                obj.Seconds(end,:)=[];
                obj.newFolder();
            end
            obj.Playback.restartAt(obj.ID);
            obj.State="Running";
        end

        function stop(obj)
            obj.Playback.closeLiveRun(true);
            if obj.State~="Complete" && obj.State~="Replay", obj.State="Stopped"; end
        end

        function data=export(obj)
            cfg=obj.Config;
            data=struct('cfg',cfg,'count',obj.Count,'slot',obj.Slot,'name',obj.Name, ...
                'speed',obj.Speed,'runs',obj.Runs,'seconds',obj.Seconds,'mode',obj.Playback.Mode);
            for part=["configuration","replications","comparisons","figures","live","input_analysis","output_analysis"]
                dirName=fullfile(obj.Folder,part);
                if ~isfolder(dirName), mkdir(dirName); end
            end
            name=obj.stem();
            save(fullfile(obj.Folder,'configuration',name+".mat"),'data','cfg');
            if ~isempty(obj.Runs)
                writetable(obj.Runs,fullfile(obj.Folder,'replications',name+".csv"));
                stations="S"+(1:6)'+"_"+["Busy","Blocked","Starved","Repair","Wait","Break"];
                durations=array2table(obj.Seconds,'VariableNames',stations(:)');
                writetable([obj.Runs(:,1:2) durations],fullfile(obj.Folder,'replications',name+"_seconds.csv"));
            end
            if ~isempty(obj.Reference) && ~isempty(obj.Runs)
                c=obj.compare();
                save(fullfile(obj.Folder,'comparisons',name+".mat"),'c');
                writetable(c.Rows,fullfile(obj.Folder,'comparisons',name+".csv"));
            end
        end

        function selectReference(obj,file)
            s=load(file,'data');
            a=s.data.cfg;
            b=obj.Config;
            ignore={'replication','capacity','operatorCount','policy','outputInterval'};
            assert(s.data.mode=="live" && height(s.data.runs)==s.data.count && ...
                isequaln(rmfield(a,ignore),rmfield(b,ignore)) && ...
                ~isempty(intersect(s.data.runs.Replication,b.replication+(0:obj.Count-1))), ...
                'Assembly:Unmatched','Require a finished reference with matching seed, IDs, times and operating rules.');
            obj.Reference=s.data;
        end

        function c=compare(obj)
            ref=obj.Reference;
            [ids,i,j]=intersect(obj.Runs.Replication,ref.runs.Replication);
            base=ref.runs.GizmosPerShift(j);
            candidate=obj.Runs.GizmosPerShift(i);
            gain=candidate-base;
            wip=obj.Runs.MeanWip(i)-ref.runs.MeanWip(j);
            c.Rows=table(repmat(obj.Config.seed,numel(i),1),ids,base,candidate,gain,wip, ...
                'VariableNames',{'Seed','ID','Reference','Candidate','Gain','DeltaWip'});
            c.Gain=assemblyInterval(gain);
            c.Wip=assemblyInterval(wip);
            c.Percent=NaN;
            if mean(base)>0, c.Percent=100*mean(gain)/mean(base); end
            c.Busy=100*mean(obj.Seconds(i,1:6)-ref.seconds(j,1:6),1)/obj.Config.measurement;
            c.Reference=ref.name;
        end

        function delete(obj)
            if ~isempty(obj.Playback), obj.Playback.closeLiveRun(); end
        end
    end
    methods (Static)
        function validateCount(n,id)
            validateattributes(n,{'double'},{'scalar','finite','positive','integer','<=',flintmax});
            assert(n-1<=flintmax-id,'Replication range exceeds exact integer precision.');
        end
    end
end

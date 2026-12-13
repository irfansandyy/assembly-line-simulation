function [specification,samples,diagnostics]=assemblyInputData(cfg,sampleCount,sampleSeed)
%ASSEMBLYINPUTDATA Sample configured inputs independently of the production streams.
specification=distributionParameters(cfg);
[samples,diagnostics]=sampleDistributions(specification,sampleCount,sampleSeed);
end

function specification = distributionParameters(cfg)
enabled=find(isfinite(cfg.meanFailure));
n=numel(enabled);
station=[(1:6)'; enabled(:); enabled(:)];
input = [repmat("Processing time",6,1); repmat("Time to failure",n,1); repmat("Repair time",n,1)];
processingFamily = repmat("Uniform",6,1);
processingFamily(cfg.processSpread == 0) = "Constant";
family = [processingFamily; repmat("Exponential",n,1); repmat("Uniform",n,1)];
family(6+n+find(cfg.repairSpread(enabled)==0))="Constant";
units = [repmat("seconds",6,1); repmat("minutes",2*n,1)];
meanValue = [cfg.processMean(:); cfg.meanFailure(enabled)'/60; cfg.meanRepair(enabled)'/60];
lower = [(cfg.processMean-cfg.processSpread)'; zeros(n,1); (cfg.meanRepair(enabled)-cfg.repairSpread(enabled))'/60];
upper = [(cfg.processMean+cfg.processSpread)'; Inf(n,1); (cfg.meanRepair(enabled)+cfg.repairSpread(enabled))'/60];
reference = [repmat("Banks, Table 3, printed page 521",6,1); repmat("Banks, Table 4, printed page 521",2*n,1)];
specification = table(station,input,family,units,meanValue,lower,upper,reference, ...
    'VariableNames',{'Station','Input','Distribution','Unit','Mean','LowerBound','UpperBound','Reference'});
end

function [samples,diagnostics] = sampleDistributions(specification,sampleCount,sampleSeed)
diagnostics = specification(specification.Distribution ~= "Constant",:);
stream = RandStream('mt19937ar','Seed',sampleSeed);
count = height(diagnostics);
values = zeros(sampleCount,count);
theoreticalStd = zeros(count,1);
cdfDistance = zeros(count,1);
rank = (1:sampleCount)'/sampleCount;

for k = 1:count
    q = rand(stream,sampleCount,1);
    lo = diagnostics.LowerBound(k);
    hi = diagnostics.UpperBound(k);
    mu = diagnostics.Mean(k);
    if diagnostics.Distribution(k) == "Uniform"
        values(:,k) = lo+(hi-lo)*q;
        theoreticalStd(k) = (hi-lo)/sqrt(12);
        theoreticalCdf = (sort(values(:,k))-lo)/(hi-lo);
    else
        values(:,k) = -mu*log1p(-q);
        theoreticalStd(k) = mu;
        theoreticalCdf = -expm1(-sort(values(:,k))/mu);
    end
    cdfDistance(k) = max([rank-theoreticalCdf; theoreticalCdf-rank+1/sampleCount]);
end

assert(all(isfinite(values),'all') && all(values >= diagnostics.LowerBound.','all') && ...
    all(values <= diagnostics.UpperBound.','all'),'Input samples exceed their source support.');
diagnostics.SampleCount = repmat(sampleCount,count,1);
diagnostics.SampleMean = mean(values,1).';
diagnostics.TheoreticalStd = theoreticalStd;
diagnostics.SampleStd = std(values,0,1).';
diagnostics.SampleMin = min(values,[],1).';
diagnostics.SampleMax = max(values,[],1).';
diagnostics.EmpiricalCdfDistance = cdfDistance;

samples = table(repelem(diagnostics.Station,sampleCount),repelem(diagnostics.Input,sampleCount), ...
    repelem(diagnostics.Distribution,sampleCount),repelem(diagnostics.Unit,sampleCount), ...
    repmat((1:sampleCount)',count,1),values(:), ...
    'VariableNames',{'Station','Input','Distribution','Unit','SampleIndex','Value'});
end

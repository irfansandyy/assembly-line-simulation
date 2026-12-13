function ci = assemblyInterval(x)
%ASSEMBLYINTERVAL Two-sided 95% Student t interval and half-width.
df=numel(x)-1;
ci=[mean(x) NaN NaN NaN];
if df<1, return; end
half=sqrt(df*(1/betaincinv(.05,df/2,.5)-1))*std(x)/sqrt(df+1);
ci(2:4)=[ci(1)-half ci(1)+half half];
end

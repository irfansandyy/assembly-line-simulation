function fig = showAnalysisPlots(group)
%SHOWANALYSISPLOTS Browse exported analysis plots without rerunning a model.
arguments
    group (1,1) string {mustBeMember(group,["input","output"])} = "output"
end
files = dir(fullfile(assemblyProjectRoot(),'img',group,'*.png'));
if isempty(files)
    error('Assembly:MissingPlots','Run the %s analysis to generate its plots.',group);
end
fig = uifigure('Name',sprintf('%s analysis plots',upper(group)), ...
    'Position',[100 80 1050 690]);
theme(fig,'light');
layout = uigridlayout(fig,[2 1]);
layout.RowHeight = {32,'1x'};
labels = regexprep(erase(string({files.name}),'.png'),'(?<=[a-z])(?=[A-Z])',' ');
menu = uidropdown(layout,'Items',replace(labels,'_',' '), ...
    'ItemsData',string({files.name}),'ValueChangedFcn',@select);
picture = uiimage(layout,'ScaleMethod','fit');
select(menu,[]);

    function select(control,~)
        picture.ImageSource = fullfile(files(1).folder,control.Value);
    end
end

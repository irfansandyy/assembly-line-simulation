function folder = assemblyProjectRoot()
%ASSEMBLYPROJECTROOT Locate project files independently of the current folder.
folder = fileparts(fileparts(mfilename('fullpath')));
end

function root = setup_paths()
% Adds the project folders to the MATLAB path. Run once per session.
% backup_original/ is left out on purpose: old copies must never be run by mistake.
root = fileparts(mfilename('fullpath'));
addpath(root, fullfile(root,'source'), fullfile(root,'solution'), ...
        fullfile(root,'dashboard'), fullfile(root,'hardware'), fullfile(root,'tests'));
end

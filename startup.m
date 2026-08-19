%STARTUP  Initialize EEG_analysis_v3 and launch the Project Manager GUI.
%
%   Run this script to start the application:
%       >> startup
%
%   What it does:
%     1. Adds every project sub-module to the MATLAB path.
%     2. Opens the Project Manager GUI automatically.
%
%   To suppress GUI launch (e.g. in headless/batch environments) set
%   the environment variable EEG_NO_GUI=1 before starting MATLAB, or
%   call the script with the variable already defined:
%       setenv('EEG_NO_GUI', '1'); startup;

root = fileparts(mfilename('fullpath'));
setenv('EEG_APP_ROOT', root);

% Core domain classes
addpath(fullfile(root, 'core'));

% File-format loaders
addpath(fullfile(root, 'loaders'));

% Signal processing utilities
addpath(fullfile(root, 'signal_processing'));

% Batch processing pipeline
addpath(fullfile(root, 'pipeline'));

% File-system / project utilities
addpath(fullfile(root, 'utils'));

% Plotting helpers
addpath(fullfile(root, 'plotting'));

% Statistical analysis helpers
addpath(fullfile(root, 'stats'));

% User-defined custom analysis protocols now live under signal_processing/
addpath(genpath(fullfile(root, 'signal_processing')));

% Third-party / vendor libraries
addpath(fullfile(root, 'third_party', 'abfload'));
addpath(fullfile(root, 'third_party', 'NeuralynxImport'));
addpath(fullfile(root, 'third_party', 'IntanRHD'));
addpath(fullfile(root, 'third_party', 'BlackrockNSx'));

% GUI App Designer files
addpath(fullfile(root, 'gui'));

fprintf('[EEG_analysis_v3] Paths initialized from: %s\n', root);

% --------------------------------------------------------------------------
% Application data directory  (masterfile.mat lives here, not in tests/)
% --------------------------------------------------------------------------
data_dir = fullfile(root, 'data');
if ~isfolder(data_dir)
    mkdir(data_dir);
end
setenv('EEG_DATA_DIR', data_dir);   % GUI reads this to locate masterfile.mat

% Create an empty masterfile on first run so the GUI always has a valid file.
mf_path = fullfile(data_dir, 'masterfile.mat');
if ~isfile(mf_path)
    masterfile.info_table      = {};
    masterfile.processing_objs = struct();
    save(mf_path, 'masterfile');
    fprintf('[EEG_analysis_v3] Created fresh data store: %s\n', mf_path);
end

% --------------------------------------------------------------------------
% Launch the Project Manager GUI
% --------------------------------------------------------------------------
% Skipped in headless environments (no Java desktop) or when EEG_NO_GUI=1.
no_gui = strcmp(getenv('EEG_NO_GUI'), '1');
if ~no_gui && usejava('desktop')
    fprintf('[EEG_analysis_v3] Opening Project Manager...\n');
    Project_manager;
end

function all_folder_with_protocol = find_folders_with_protocol(mother_folder, varargin)
%FIND_FOLDERS_WITH_PROTOCOL  Return paths of every sub-folder that contains
%   at least one .mat file with an 'all_operations' variable (i.e. a protocol).
%
%   Inputs:
%       mother_folder – root directory to search recursively
%       varargin      – (optional) custom pattern string passed to the inner
%                       filter (currently unused; reserved for future use)
%
%   Output:
%       all_folder_with_protocol – cell array of folder paths

    all_folder_with_protocol = {};
    row = 1;
    row = recurse_folders(mother_folder, all_folder_with_protocol, row);
    % trim unused pre-allocated rows
    all_folder_with_protocol = all_folder_with_protocol(1:row-1);
end

function row = recurse_folders(folder, all_folder_with_protocol, row) %#ok<INUSL>
    % Check whether this folder itself has a protocol .mat/.json
    entries = dir(folder);
    for k = 1:numel(entries)
        if entries(k).isdir || startsWith(entries(k).name, '.')
            continue
        end
        full_path = fullfile(entries(k).folder, entries(k).name);
        if ProtocolIO.is_protocol_file(full_path)
            all_folder_with_protocol{row} = folder; %#ok<AGROW>
            row = row + 1;
            break   % one protocol found – no need to check more files
        end
    end

    % Recurse into sub-folders
    sub = dir(folder);
    sub = sub([sub.isdir] & ~ismember({sub.name}, {'.','..'}));
    for k = 1:numel(sub)
        row = recurse_folders(fullfile(folder, sub(k).name), all_folder_with_protocol, row);
    end
end

function [path_sei,list_repeat]=search_every_folder_recur(folderpath,tail,pattern,path_sei,list_repeat)

files = dir(folderpath);
files = files(3:end,:);
[path_sei,list_repeat]=filter_foldercontent(files,tail,pattern,list_repeat,path_sei);

dirFlags = [files.isdir];
subFolders = files(dirFlags); 
subFolderNames = {subFolders.name};
if isempty(subFolderNames)
    return
    
else
    for folders=1:length(subFolderNames)
        this_name=subFolderNames{folders};
        if ispc
            fullpath=strcat(folderpath,'\',this_name);
        elseif ismac
            fullpath=strcat(folderpath,'/',this_name);
        end
        [path_sei,list_repeat]=search_every_folder_recur(fullpath,tail,pattern,path_sei,list_repeat);
    end
end
end

function check_if_folder(mother_folder)
filtered_info={};
folder_info=dir(folder_name);
info_count=1;
for names=1:size(folder_info,1)
    if folder_info(names).isdir
        
    end
end
end
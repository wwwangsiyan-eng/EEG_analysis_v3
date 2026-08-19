function final_struct = search_every_folder_recur(folderpath, final_struct)
%SEARCH_EVERY_FOLDER_RECUR  Wrapper – delegates to FileUtils.search_folder_recursive.
    if nargin < 2
        final_struct = struct();
    end
    final_struct = FileUtils.search_folder_recursive(folderpath, final_struct);
end
function filtered_info = filter_foldercontent_return_path(folder_name, file_type, varargin)
%FILTER_FOLDERCONTENT_RETURN_PATH  Wrapper – delegates to FileUtils.filter_folder.
%   Maintained for backward compatibility with existing call-sites.
%
%   filtered_info – Nx2 cell: {filename, fullpath}
    filtered_info = FileUtils.filter_folder(folder_name, file_type, varargin{:});
end
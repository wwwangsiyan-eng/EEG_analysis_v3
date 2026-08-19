classdef FileUtils
%FILEUTILS  Static methods for file-system traversal and project structure.
%
%   All methods are callable without instantiation:
%       info = FileUtils.filter_folder(folder, '.mat');

    methods (Static)

        function filtered_info = filter_folder(folder_name, file_type, varargin)
            %FILTER_FOLDER  List files matching extension, with optional MAT class check.
            %
            %   filtered_info = FileUtils.filter_folder(folder, ext)
            %   filtered_info = FileUtils.filter_folder(folder, ext, classtype, varname)
            %   filtered_info = FileUtils.filter_folder(folder, ext, classtype, varname, not_type)
            %
            %   Columns of filtered_info: {filename, fullpath}
            %
            %   not_type == 1  → return files that do NOT match the class.
            classtype = [];
            varname   = [];
            not_type  = 0;
            if numel(varargin) >= 2
                classtype = varargin{1};
                varname   = varargin{2};
            end
            if numel(varargin) >= 3
                not_type = varargin{3};
            end

            filtered_info = {};
            info_count    = 1;
            folder_info   = dir(folder_name);

            for k = 1:numel(folder_info)
                this_name = folder_info(k).name;
                if this_name(1) == '.'
                    continue
                end

                matched = isempty(file_type) || endsWith(this_name, file_type);
                if ~matched
                    continue
                end

                if ispc
                    this_path = [folder_info(k).folder, '\', this_name];
                else
                    this_path = [folder_info(k).folder, '/', this_name];
                end

                is_class = FileUtils.check_mat_class(this_path, classtype, varname);
                if not_type
                    is_class = ~is_class;
                end

                if is_class
                    filtered_info(info_count, 1) = {this_name};
                    filtered_info(info_count, 2) = {this_path};
                    info_count = info_count + 1;
                end
            end
        end

        function final_struct = search_folder_recursive(folderpath, final_struct)
            %SEARCH_FOLDER_RECURSIVE  Build a nested struct mirroring the folder tree.
            files = dir(folderpath);
            everything = files(~ismember({files.name}, {'.', '..', '.DS_Store'}));
            sub_dirs    = everything([everything.isdir]);
            sub_names   = {sub_dirs.name};
            final_struct.all_non_folders = everything(~[everything.isdir]);

            for k = 1:numel(sub_names)
                name = sub_names{k};
                if ispc
                    fullp = [folderpath, '\', name];
                else
                    fullp = [folderpath, '/', name];
                end
                final_struct.(name) = FileUtils.search_folder_recursive(fullp, struct());
            end
        end

        function generate_folder_structure(mother_path, folder_struct)
            %GENERATE_FOLDER_STRUCTURE  Create directory tree from a struct definition.
            folder_names = fieldnames(folder_struct);
            for k = 1:numel(folder_names)
                name = folder_names{k};
                mkdir(mother_path, name);
                if ~isempty(fieldnames(folder_struct.(name)))
                    FileUtils.generate_folder_structure(fullfile(mother_path, name), ...
                        folder_struct.(name));
                end
            end
        end

    end % methods (Static)

    methods (Static, Access = private)

        function is_class = check_mat_class(path_mat, classname, varname)
            if isempty(classname) || isempty(varname)
                is_class = true;
                return
            end
            try
                mf = matfile(path_mat);
                is_class = isa(mf.(varname), classname);
            catch
                is_class = false;
            end
        end

    end
end

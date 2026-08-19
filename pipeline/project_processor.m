classdef project_processor<handle
    properties
        folder_name
        project_name
        path_protocol
        path_group
        protocol
        dataset_type

        job_distributors
        files_processed
        files_not_processed
        files_fail_to_process
    end
    
    methods

        function obj=project_processor(folder_name,project_name)
            obj.folder_name=folder_name;
            obj.project_name=project_name;
            obj.path_group=obj.find_subfolders(obj.folder_name);
        end

        function generate_folder_structure(obj,folder_struct)
            mother_path=obj.folder_name;
            folder_names=fieldnames(folder_struct);
            for folder=1:length(folder_names)
                this_name=folder_names{folder};
                mkdir(mother_path,this_name)
                if size(folder_struct.(this_name),1)~=0
                    new_mother_path=fullfile(mother_path,this_name);
                    generate_folder_structure(new_mother_path,folder_struct.(this_name))
                end
            end
        end

        function dataset_type=check_format_of_dataset(obj)
            % dataset_type can be either 'indiv' or 'conti'
            dataset_type='indiv';
            subfolders_exist=0;
            for path=1:length(obj.path_group)
                this_path=obj.path_group{path};

                [subFolders,~]=obj.find_folder_info(this_path);
                if ~isempty(subFolders)
                    subfolders_exist=1;
                    dataset_type='conti';
                    return
                end
            end
        end
%% protocol
        function all_prot_loaded=load_all_protocols(obj)%test
            all_prot_loaded={};
            for paths_prot=1:length(obj.path_protocol)
                this_path=obj.path_protocol{paths_prot};
                this_prot=ProtocolIO.load_protocol_file(this_path);
                all_prot_loaded{paths_prot}=this_prot;
            end
        end
%% go through folders

        function list_folders=generate_list_folders(obj)
            %GENERATE_LIST_FOLDERS  Return the list of leaf folders to process.
            %   In 'indiv' mode, each group folder is one entry.
            %   In 'conti' mode, subfolders within each group are the entries.
            obj.dataset_type=obj.check_format_of_dataset();  % fixed: was check_format_of_dataset(obj)
            if strcmp(obj.dataset_type,'indiv')
                list_folders=obj.path_group;
            elseif strcmp(obj.dataset_type,'conti')
                list_folders=obj.find_all_subfolders_in_folders(obj.path_group);
            end
        end

        function output_group=find_all_subfolders_in_folders(obj,folder_paths)
            func_one_group=@(folderpath)obj.find_subfolders(folderpath);
            output_group=obj.go_through_folder_paths_apply_fuhnc(folder_paths,func_one_group);
        end

        function path_subfolder=find_subfolders(obj,folderpath)
            path_subfolder=[];
            [subFolders,~]=obj.find_folder_info(folderpath);
            for group_folder=1:size(subFolders,1)
                this_sub_folder=fullfile(subFolders(group_folder).folder,subFolders(group_folder).name);
                path_subfolder=[path_subfolder;{this_sub_folder}];
            end
        end

        function [subFolders,all_not_folder]=find_folder_info(obj,folderpath)
            files = dir(folderpath);
            everything_folder = files(~ismember({files(:).name},{'.','..','.DS_Store'}));
            subFolders = everything_folder([everything_folder(:).isdir]);
            all_not_folder=everything_folder(~[everything_folder(:).isdir]);
        end

        function output_group=go_through_folder_paths_apply_fuhnc(obj,folder_paths,func_one_group)
            output_group=[];
            for path=1:length(folder_paths)
                this_path=folder_paths{path};
                this_output=func_one_group(this_path);
                output_group=[output_group;this_output];
            end
        end


%% processing paradigm
        function set_up_processing_paradigm(obj)
            %SET_UP_PROCESSING_PARADIGM  Discover files/protocols and start batch processing.
            all_protocol_paths=ProtocolIO.find_protocol_files(obj.folder_name);
            obj.path_protocol=all_protocol_paths(:,2);
            obj.protocol=obj.load_all_protocols();
            list_folders=obj.generate_list_folders();
            obj.dataset_type=obj.check_format_of_dataset();

            obj.job_distributors = main_job_distributer(list_folders, obj.dataset_type, ...
                obj.protocol, Inf);
        end

        function continue_processing_paradigm(obj)
            %CONTINUE_PROCESSING_PARADIGM  Resume batch processing from saved state.
            list_folders=obj.generate_list_folders();
            obj.job_distributors = main_job_distributer(list_folders, obj.dataset_type, ...
                obj.protocol, obj.files_processed, obj.files_not_processed, ...
                obj.files_fail_to_process, Inf);
        end
        
        function terminate_all_jobs(obj)
            %TERMINATE_ALL_JOBS  Stop all batch jobs and timers; snapshot file state.
            if isempty(obj.job_distributors)
                return
            end
            obj.files_processed      = obj.job_distributors.files_processed;
            obj.files_not_processed  = obj.job_distributors.files_not_processed;
            obj.files_fail_to_process= obj.job_distributors.files_fail_to_process;
            obj.job_distributors.delete();  % stops timers + cancels batch job
            obj.job_distributors=[];        % release handle; do NOT call delete() again
        end
    end
end
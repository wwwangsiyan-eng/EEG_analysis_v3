classdef project_reader<handle
    % this class is in charge of gathering results and making averages
    properties
        project_processor
        dataset_type
        final_result_mode
        fs

        all_prot
        all_chn
        all_results
        dim_results
        avg_dim
        plot_type
        plot_color

        selected_option
        selected_option_ind

        selected_prot
        selected_field
        selected_fields
        selected_field_inds
        fields_to_collect
        plotting_func
        app_analysis_parameter
    end
    
    methods
        %% 
        function obj=project_reader(project_processor)
            obj.project_processor=project_processor;
            obj.dataset_type=obj.project_processor.check_format_of_dataset();
        end

        %% set parameters for result gathering
        function find_field_to_be_collected(obj, varargin)
            allow_multi = false;
            if nargin >= 2 && ~isempty(varargin{1})
                allow_multi = logical(varargin{1});
            end

            first_analysis=obj.find_the_first_analysis();
            obj.fs=first_analysis.recording.Recording_data.Sampling_frequeny;
            this_result_prot=first_analysis.results;
            obj.all_prot=fieldnames(this_result_prot);
            obj.selected_prot=obj.select_from_a_list(obj.all_prot');
            % chn_names=obj.recording.Recording_data.Chn_names;
            
            this_result=this_result_prot.(obj.selected_prot);
            % make a judgement of the type of analysis
            mode='';
            if ~isfield(this_result,'plotting_func')
                all_fields=fieldnames(this_result);
                
                mode='inter';
            else
                all_fields=fieldnames(this_result.results);
                obj.avg_dim=this_result.avg_dim;
                obj.plot_type=this_result.plot_type;
                this_result=this_result.results;
                mode='exter';
            end
            obj.all_chn=[];
            if length(obj.all_chn)==first_analysis.recording.Recording_data.n_chn
                all_vars=fieldnames(this_result.(obj.all_chn{1}));
            else
                all_vars=all_fields;
            end

            if allow_multi
                [selected_fields, selected_inds] = obj.select_multiple_from_a_list(all_vars');
                obj.selected_fields = selected_fields;
                obj.selected_field_inds = selected_inds;
                if isempty(obj.selected_fields)
                    obj.selected_field = '';
                    obj.fields_to_collect = {};
                else
                    obj.configure_selected_field(mode, obj.selected_fields{1}, obj.selected_field_inds(1));
                end
            else
                obj.selected_field=obj.select_from_a_list(all_vars');
                obj.selected_fields={obj.selected_field};
                obj.selected_field_inds=obj.selected_option_ind;
                obj.configure_selected_field(mode, obj.selected_field, obj.selected_option_ind);
            end
            obj.final_result_mode=mode;
        end

        function configure_selected_field(obj, mode, selected_field, selected_ind)
            obj.selected_field = selected_field;
            if isempty(selected_field) || strcmp(selected_field, 'please select')
                obj.fields_to_collect = {};
                return
            end

            if isempty(obj.plot_type) || isempty(obj.avg_dim)
                obj.avg_dim=[];
                obj.plot_type=[];
            else
                if isempty(selected_ind) || ~isscalar(selected_ind) || selected_ind < 1
                    selected_ind = 1;
                end
                selected_ind = min(selected_ind, numel(obj.avg_dim));
                obj.avg_dim=obj.avg_dim(selected_ind,:);
                obj.plot_type=obj.plot_type(selected_ind,:);
            end

            if strcmp(mode,'inter')
                obj.fields_to_collect=[{obj.selected_prot},{obj.selected_field}];
            elseif strcmp(mode,'exter')
                obj.fields_to_collect=[{obj.selected_prot},{'results'},{obj.selected_field}];
            end
        end

        function selected_option=select_from_a_list(obj,all_options)
            if length(all_options)==1 
                selected_option=all_options{1};
                return
            elseif ischar(all_options) || isstring(all_options)
                selected_option=char(all_options);
                return
            else

                all_options=[{'please select'},all_options];
                fig = uifigure;
                fig.Position(3:4) = [350 150];
                dd = uidropdown(fig,"Items",all_options,"ValueChangedFcn",@(src,event)obj.close_collect_field_dropdown(src,fig));
                waitfor(fig);
            end
            selected_option=obj.selected_option;
            obj.selected_option_ind = find(ismember(all_options, selected_option));
            obj.selected_option_ind =obj.selected_option_ind -1;
        end


        function close_collect_field_dropdown(obj,src,fig)
            obj.selected_option=src.Value;
            delete(fig)
        end

        function [selected_options, selected_inds] = select_multiple_from_a_list(obj, all_options)
            selected_options = {};
            selected_inds = [];
            if isempty(all_options)
                return
            end

            if ischar(all_options) || isstring(all_options)
                selected_options = {char(all_options)};
                selected_inds = 1;
                return
            end

            if numel(all_options) == 1
                selected_options = {all_options{1}};
                selected_inds = 1;
                return
            end

            fig = uifigure('Name', 'Select parameters to compare', 'Position', [100 100 450 500]);

            panel_height = max(350, 25 * numel(all_options) + 20);
            panel = uipanel(fig, 'Position', [20 90 410 380], 'Scrollable', 'on');
            checkboxes = gobjects(numel(all_options), 1);
            for i = 1:numel(all_options)
                y = panel_height - (i * 25);
                checkboxes(i) = uicheckbox(panel, 'Text', all_options{i}, 'Position', [10 y 380 22], 'Value', false);
            end

            uibutton(fig, 'Text', 'Select All', 'Position', [20 45 100 30], ...
                'ButtonPushedFcn', @(~,~) set(checkboxes, 'Value', true));
            uibutton(fig, 'Text', 'Clear', 'Position', [130 45 100 30], ...
                'ButtonPushedFcn', @(~,~) set(checkboxes, 'Value', false));
            uibutton(fig, 'Text', 'OK', 'Position', [240 45 90 30], ...
                'ButtonPushedFcn', @(~,~) on_ok());
            uibutton(fig, 'Text', 'Cancel', 'Position', [340 45 90 30], ...
                'ButtonPushedFcn', @(~,~) on_cancel());

            uiwait(fig);

            function on_ok()
                keep = arrayfun(@(cb) logical(cb.Value), checkboxes);
                selected_options = all_options(keep);
                uiresume(fig);
                delete(fig)
            end

            function on_cancel()
                selected_options = {};
                uiresume(fig);
                delete(fig)
            end

            if isempty(selected_options)
                selected_inds = [];
                return
            end
            selected_inds = find(ismember(all_options, selected_options));
        end


        function first_analysis=find_the_first_analysis(obj)
            group_list=obj.project_processor.path_group;
            for group=1:size(group_list,1)
                this_group_path=group_list{group};
                if strcmp(obj.dataset_type,'indiv')
                    list_analysis=filter_foldercontent_return_path(this_group_path,'.mat');
                    try
                        a=load(list_analysis{1,2});
                        first_analysis=a.this_analysis;
                        return
                    catch
                        continue
                    end
                elseif strcmp(obj.dataset_type,'conti')
                    list_subfolders=obj.project_processor.find_subfolders(this_group_path);
                    for list=1:size(list_subfolders,1)
                        this_folder=list_subfolders{list};
                        list_analysis=filter_foldercontent_return_path(this_folder,'.mat');
                        try
                            a=load(list_analysis{1,2});
                            first_analysis=a.this_analysis;
                            return
                        catch
                            continue
                        end
                    end
                end


            end
        end
        %% gather results
        function gather_all_results(obj)
            obj.find_field_to_be_collected();
            if isempty(obj.fields_to_collect)
                return
            end
            
            obj.all_results=[];
            group_list=obj.project_processor.path_group;
            obj.app_analysis_parameter=plotting_stats_selection(group_list);
            waitfor(obj.app_analysis_parameter,'done',1)
            
            wanted_ind=obj.app_analysis_parameter.selecte_group_ind;
            obj.plot_color=obj.app_analysis_parameter.color(wanted_ind);
            obj.app_analysis_parameter.delete;
            f = waitbar(0,'Please wait...');
            for group=1:length(wanted_ind)
                this_group=wanted_ind(group);
                this_group_path=group_list{this_group};
                [results_one_group,dim_reults,all_file_names]=obj.gather_one_group_results(this_group_path,obj.fields_to_collect);
                [~,this_group_name,~] = fileparts(this_group_path);
                obj.all_results.(this_group_name)=results_one_group;
                obj.all_results.(this_group_name).file_sequence=all_file_names;
                if dim_reults==0
                    continue
                else
                    obj.dim_results=dim_reults;
                end
                waitbar(group/length(wanted_ind),f,'Please be patient...');
            end
            close(f)
        end

        function [wanted_ind, group_list] = select_groups_for_compare(obj)
            group_list=obj.project_processor.path_group;
            obj.app_analysis_parameter=plotting_stats_selection(group_list);
            waitfor(obj.app_analysis_parameter,'done',1)

            wanted_ind=obj.app_analysis_parameter.selecte_group_ind;
            obj.plot_color=obj.app_analysis_parameter.color(wanted_ind);
            obj.app_analysis_parameter.delete;
        end

        function gather_all_results_for_current_field(obj, wanted_ind, group_list)
            obj.all_results=[];
            f = waitbar(0,'Please wait...');
            for group=1:length(wanted_ind)
                this_group=wanted_ind(group);
                this_group_path=group_list{this_group};
                [results_one_group,dim_reults,all_file_names]=obj.gather_one_group_results(this_group_path,obj.fields_to_collect);
                [~,this_group_name,~] = fileparts(this_group_path);
                obj.all_results.(this_group_name)=results_one_group;
                obj.all_results.(this_group_name).file_sequence=all_file_names;
                if dim_reults==0
                    continue
                else
                    obj.dim_results=dim_reults;
                end
                waitbar(group/length(wanted_ind),f,'Please be patient...');
            end
            close(f)
        end

        function [results_one_group,dim_reults,all_file_names]=gather_one_group_results(obj,group_folder,field_to_be_collected)
            % all_file_names output needs to be organized for in vivo
            % experiments
            all_file_names=[];
            if strcmp(obj.dataset_type,'indiv')
                list_analysis=filter_foldercontent_return_path(group_folder,'.mat');
                [results_one_group,dim_reults,all_file_names]=obj.gather_individual_files_one_folder(list_analysis,field_to_be_collected);
            elseif strcmp(obj.dataset_type,'conti')
                list_subfolders=obj.project_processor.find_subfolders(group_folder);
                [results_one_group,dim_reults]=obj.gather_continuous_files_one_group(list_subfolders,field_to_be_collected);
            end
        end

        function [result_one_group,dim_reults]=gather_continuous_files_one_group(obj,sub_folders,field_to_be_collected)
            result_one_group=[];
            for folder=1:size(sub_folders,1)
                this_subfolder=sub_folders{folder};
                [result_one_folder,~,dim_reults]=obj.gather_continuous_files_one_folder(this_subfolder,field_to_be_collected);
                result_one_group=obj.combine_results(result_one_group,result_one_folder,2);
            end
        end

        function [result_one_folder,all_paths_sorted,dim_reults]=gather_continuous_files_one_folder(obj,folder_path,field_to_be_collected)
            % for continuous files, the last 3 digits of the file name has
            % to be a number for the sequence.
            result_one_folder=[];
            %all_file_names=[];
            path_indi_files=filter_foldercontent_return_path(folder_path,'.mat');
            [all_paths_sorted,sorted_num_list]=obj.sort_paths_to_sequence(path_indi_files);
            missing_sets_before=0;
            for file=1:sorted_num_list(end)
                if sum(sorted_num_list==file)==1
                    this_path=all_paths_sorted{file,2};
                    %this_name=all_paths_sorted{file,1};
                    %all_file_names=[all_file_names,{this_name}];
                    [one_result,dim_reults,chn_names]=obj.load_one_result(this_path,field_to_be_collected);
                else
                    if exist('dim_reults','var')==1
                        one_result=obj.create_empty_result(dim_reults,chn_names);
                    else
                        missing_sets_before=missing_sets_before+1;
                        continue
                    end
                end
                result_one_folder=obj.combine_results(result_one_folder,one_result,1);
            end

            % fill up missing data at the beginning assuming the file size
            % is the same as the last one.
            for miss=1:missing_sets_before
                one_result=obj.create_empty_result(dim_reults,chn_names);
                result_one_folder=obj.combine_results(one_result,result_one_folder,1);
            end

        end

        function [result_one_folder,dim_result,all_file_names]=gather_individual_files_one_folder(obj,files_list,field_to_be_collected)
            result_one_folder=[];
            all_file_names=[];
            dim_result=0;
            for file=1:size(files_list,1)
                this_path=files_list{file,2};
                this_name=files_list{file,1};
                [one_result,dim_result,~]=obj.load_one_result(this_path,field_to_be_collected);
                result_one_folder=obj.combine_results(result_one_folder,one_result,2);
                all_file_names=[all_file_names;{this_name}];
            end
        end

        function name_list=generate_names_from_path_list(obj,path_list)
            name_list={};
            for a=1:size(path_list,1)
                this_path=path_list{a};
                [~,this_name,~] = fileparts(this_path);
                name_list=[name_list;this_name];
            end
        end

        function [one_result,dim_reults,chn_names]=load_one_result(obj,file_path,field_to_be_collected)
            a=load(file_path);
            % [~,this_name,~] = fileparts(file);
            if strcmp(obj.final_result_mode,'inter')
                all_one_result=a.this_analysis.results.(field_to_be_collected{1});
            elseif strcmp(obj.final_result_mode,'exter')
                all_one_result=a.this_analysis.results.(field_to_be_collected{1}).(field_to_be_collected{2});
            end
            if isempty(obj.all_chn)
                this_result=all_one_result.(field_to_be_collected{end});
                one_result.chn1=this_result;
                dim_reults=size(this_result);
                chn_names={'chn1'};
            else
                chn_names=fieldnames(all_one_result);
                dim_reults=0;
                for chn=1:length(chn_names)
                    this_name=chn_names{chn};
                    this_result=all_one_result.(this_name).(field_to_be_collected{end});
                    dim_reults=size(this_result);
                    one_result.(this_name)=this_result;
                end
            end
        end

        %% making average between groups
        function [averaged_results,std_all,dim_result]=making_average(obj)
            if ~isempty(obj.avg_dim)
                nonan_len = length(obj.avg_dim(~isnan(obj.avg_dim)));
            else
                obj.avg_dim=2;
                nonan_len=1;
            end
            averaged_results=obj.all_results;
            for dim=1:nonan_len
                dimension_average=obj.avg_dim(dim);
                [averaged_results,std_all,dim_result]=obj.average_each_group(averaged_results,dimension_average);
                if dim_result(1)==1 && dim_result(2)==1
                    break
                end
            end
        end

        function [averaged_results,std_all,dim_result]=average_each_group(obj,all_results,dimension_average)
            % std here means standard error of mean
            averaged_results=[];
            groups=fieldnames(all_results);
            for group=1:length(groups)
                this_group=groups{group};
                this_group_data=all_results.(this_group);
                if ~isempty(obj.all_chn)
                    for chn=1:length(obj.all_chn)
                        this_chn=obj.all_chn{chn};
                        if isempty(this_group_data)
                            this_chn_data=[];
                        else
                            this_chn_data=this_group_data.(this_chn);
                        end
                        this_mean=mean(this_chn_data,dimension_average,'omitnan');
                        dim_result=size(this_mean);
                        averaged_results.(this_group).(this_chn)=this_mean;
                        std_all.(this_group).(this_chn) = std(this_chn_data,0,dimension_average,'omitnan') / sqrt(size(this_chn_data,dimension_average));
                    end
                else
                    this_chn='chn1';
                    if isempty(this_group_data)
                        this_chn_data=[];
                    else
                        this_chn_data=this_group_data.(this_chn);
                    end
                    this_mean=mean(this_chn_data,dimension_average,'omitnan');
                    dim_result=size(this_mean);
                    averaged_results.(this_group).(this_chn)=this_mean;
                    std_all.(this_group).(this_chn) = std(this_chn_data,0,dimension_average,'omitnan') / sqrt(size(this_chn_data,dimension_average));
                end

            end
        end

        function [organized_data,organized_cat,data_for_points,file_seq]=organize_results_for_boxplot(obj,all_results,remove_outlier)
            % it takes results after averaging. one number for one sample
            organized_data=[];
            organized_cat=[];
            file_seq=[];
            groups=fieldnames(all_results);
            for group=1:length(groups)
                this_group=groups{group};
                this_group_data=all_results.(this_group);
                if isempty(this_group_data)
                    continue
                end
                
                for chn=1:length(obj.all_chn)
                    this_chn=obj.all_chn{chn};
                    this_chn_data=this_group_data.(this_chn);
                    this_file_seq=obj.all_results.(this_group).file_sequence;
                    if remove_outlier==1
                        [this_chn_data,rmind]=rmoutliers(this_chn_data);
                        ind_ramaining=find(rmind==0);
                        this_file_seq=this_file_seq(ind_ramaining);
                    end
                    organized_data=[organized_data;this_chn_data];
                    this_name=strcat(this_group,this_chn);
                    this_cat=cell(length(this_chn_data),1);
                    this_cat(:)={this_name};
                    organized_cat=[organized_cat;this_cat];
                    data_for_points.(this_name)=this_chn_data;
                    file_seq.(this_name)=this_file_seq;
                end
            end
        end
        
        function [data_for_points,std_plot]=organize_result_time_series(obj,averaged_results,std_all)
            groups=fieldnames(averaged_results);
            for group=1:length(groups)
                this_group=groups{group};
                this_group_data=averaged_results.(this_group);
                if isempty(this_group_data)
                    continue
                end
                if ~isempty(obj.all_chn)
                    for chn=1:length(obj.all_chn)
                        this_chn=obj.all_chn{chn};
                        this_chn_data=this_group_data.(this_chn);
                        this_chn_std=std_all.(this_group).(this_chn);
                        this_name=strcat(this_group,this_chn);
                        
                        data_for_points.(this_name)=this_chn_data;
                        std_plot.(this_name)=this_chn_std;
                    end
                else
                    this_chn='chn1';
                    this_chn_data=this_group_data.(this_chn);
                    this_chn_std=std_all.(this_group).(this_chn);
                    this_name=strcat(this_group,this_chn);
                    
                    data_for_points.(this_name)=this_chn_data;
                    std_plot.(this_name)=this_chn_std;
                end
            end
        end

        function data_for_bar=rearrange_data_for_every_point_bar_box(obj,all_results)
            data_for_bar=[];
            groups=fieldnames(all_results);
            for group=1:length(groups)
                this_group=groups{group};
                this_group_data=all_results.(this_group);
                if isempty(this_group_data)
                    continue
                end

                for chn=1:length(obj.all_chn)
                    this_chn=obj.all_chn{chn};
                    this_chn_data=this_group_data.(this_chn);
                    if size(this_chn_data,2) >1
                        this_chn_data=reshape(this_chn_data,[],1);
                    end
                    data_for_bar.(this_group).(this_chn)=this_chn_data;
                end
            end
        end

        
        %% plotting

        function plot_results(obj,remove_outlier)
            obj.find_field_to_be_collected(true);
            if isempty(obj.selected_fields)
                return
            end

            [wanted_ind, group_list] = obj.select_groups_for_compare();
            if isempty(wanted_ind)
                return
            end

            all_field_names = obj.selected_fields;
            all_field_inds = obj.selected_field_inds;
            if isempty(all_field_inds)
                all_field_inds = 1:numel(all_field_names);
            end

            for field_idx = 1:numel(all_field_names)
                this_field = all_field_names{field_idx};
                this_ind = all_field_inds(min(field_idx, numel(all_field_inds)));
                obj.configure_selected_field(obj.final_result_mode, this_field, this_ind);
                obj.gather_all_results_for_current_field(wanted_ind, group_list);

                if isempty(obj.avg_dim)
                    all_options={'specify average dimensions','plot all data points', 'try my luck'};
                    selected_option=obj.select_from_a_list(all_options);
                    switch selected_option
                        case 'specify average dimensions'
                            user_dim= inputdlg('Enter dimention of average (e.g. 1,2)','Average', [1 50]);
                            convert_to_var=strcat('obj.avg_dim=[',user_dim{1},']');
                            eval(convert_to_var);
                        case 'plot all data points'
                            obj.all_results=obj.rearrange_data_for_every_point_bar_box(obj.all_results);
                    end
                    answer = questdlg('Do you ean to specify the plot type?', ...
	                'Plot type', ...
	                'Yes','No','yes');
                    % Handle response
                    switch answer
                        case 'Yes'
                            all_options={'line','box', 'cum'};
                            obj.plot_type=obj.select_from_a_list(all_options);
                            if strcmp(obj.plot_type,'please select')
                                obj.plot_type=[];
                            end
                    end
                end

                [averaged_results,std_all,dim_result]=obj.making_average();
                [data_for_points,std_plot]=obj.organize_result_time_series(averaged_results,std_all);
                [organized_data,organized_cat,~,file_seq]=obj.organize_results_for_boxplot(averaged_results,remove_outlier);
                if isempty(obj.plot_color)
                    obj.plot_color = repmat({'k'}, 1, max(1, numel(fieldnames(data_for_points))));
                end

                PlottingUtils.dispatch_compare_plot(obj.plot_type, dim_result, ...
                    data_for_points, std_plot, organized_data, organized_cat, ...
                    obj.plot_color, obj.fs, file_seq, this_field);

                if strcmp(obj.final_result_mode,'inter')
                    obj.plot_type=[];
                    obj.avg_dim=[];
                end
            end
        end

%% helper functions

        function [all_paths_sorted,sorted_num_list]=sort_paths_to_sequence(obj,all_paths)
            all_names=all_paths(:,1);
            num_list=find_all_numbers_from_list(all_names);
            [sorted_num_list,ind_sort]=sort(num_list);
            all_paths_sorted=all_paths(ind_sort,:);
        
            function num_list=find_all_numbers_from_list(all_names)
                num_list=[];
                for a=1:length(all_names)
                    thisname=all_names{a};
                    this_num_str=thisname(end-15:end-13);
                    this_num=str2num(this_num_str);
                    num_list=[num_list;this_num];
                end
            end
        end


        function empty_result_one=create_empty_result(obj,size_create,field_names)
            for chn=1:length(chn_names)
                this_name=field_names{chn};
                empty_result_one.(this_name)=nan(size_create);
            end
        end

        function combined_result=combine_results(obj,result_1,result_2,type_combine)
            % results must have the same fields
            % type combine specifies the combination is either the same
            % group and continuous files (type_combine=1) or different group (type_combine=2)
            combined_result=[];
            all_fieldes=fieldnames(result_2);
            for field=1:length(all_fieldes)
                this_field=all_fieldes{field};
                try
                    dt_1=result_1.(this_field);
                catch
                    dt_1=[];
                end
                dt_2=result_2.(this_field);
                if type_combine==1
                    this_combined=obj.combine_data_row(dt_1,dt_2);
                elseif type_combine==2
                    this_combined=obj.combine_data_col(dt_1,dt_2);
                end
                combined_result.(this_field)=this_combined;
            end
        end
        
        function combined_data=combine_data_row(obj,dt_1,dt_2)
            % combine data  
            combined_data=[];
            row_d1=size(dt_1,1);
            col_d1=size(dt_1,2);
            row_d2=size(dt_2,1);
            col_d2=size(dt_2,2);
            if row_d1>row_d2
                diff_row=row_d1-row_d2;
                nan_fill=nan(diff_row,col_d2);
                dt_2=[dt_2;nan_fill];
            elseif row_d1<row_d2
                diff_row=row_d2-row_d1;
                nan_fill=nan(diff_row,col_d1);
                dt_1=[dt_1;nan_fill];
            end
            combined_data=[dt_1,dt_2];
        end
        
        function combined_data=combine_data_col(obj,dt_1,dt_2)
            combined_data=[];
            row_d1=size(dt_1,1);
            col_d1=size(dt_1,2);
            row_d2=size(dt_2,1);
            col_d2=size(dt_2,2);
            if col_d1>col_d2
                diff_col=col_d1-col_d2;
                nan_fill=nan(row_d2,diff_col);
                dt_2=[dt_2,nan_fill];
            elseif col_d1<col_d2
                diff_col=col_d2-col_d1;
                nan_fill=nan(row_d1,diff_col);
                dt_1=[dt_1,nan_fill];
            end
            combined_data=[dt_1;dt_2];
        end
    end
end
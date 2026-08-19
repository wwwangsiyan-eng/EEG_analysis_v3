classdef Pharmacology_description
    properties
        Main_class
        Pharmacology_table
    end
    
    methods
        function obj = Pharmacology_description(Main_class,Pharmacology_table)
            obj.Main_class=Main_class;
            obj.Pharmacology_table=Pharmacology_table;
        end

        function drug_time=find_time_multiple_drugs_cell_input(obj,cell_drugs)

            % real deal starts here
            fs=obj.Main_class.Recording_data.Sampling_frequeny;
            channels=obj.get_recording_channels();
            if isempty(cell_drugs) || strcmp(cell_drugs{1},'Everything')
                fields=fieldnames(channels);
                if isempty(fields)
                    drug_time=[];
                    return
                end
                max_time=length(channels.(fields{1}));
                drug_time=[fs,max_time];
                return
            end
            input_str='';
            for a=1:length(cell_drugs)
                this_drug_name=cell_drugs{a};
                input_str=strcat(input_str,'"',this_drug_name,'"',',');
            end
            input_str=input_str(1:end-1);
            str_exp=strcat('drug_time=obj.find_time_multiple_drugs(',input_str,');');
            eval(str_exp);
        end

        function drug_time=find_time_multiple_drugs(obj,varargin)
            %generate all start and end
            if length(varargin)==1
                drug_time=obj.generate_time_period_of_one_drug(varargin{1});
                return
            end
            pharm_des=obj.Pharmacology_table;
            current_time=[min(cell2mat(pharm_des(:,2))),max(cell2mat(pharm_des(:,3)))];
            for drug=1:length(varargin)
                this_drug=varargin{drug};
                if isempty(this_drug)
                    continue
                end

                drug_row=find(strcmp(pharm_des(:,1),this_drug));
                if isempty(drug_row)
                    drug_time=[];
                    return
                end
                this_start=pharm_des{drug_row,2};
                this_end=pharm_des{drug_row,3};

                if this_end<=current_time(1) || this_start>=current_time(2)
                    drug_time=[];
                    return
                elseif this_start<=current_time(1) && this_end<current_time(2) && this_end>current_time(1)
                    current_time(1,2)=this_end;
                elseif this_end>=current_time(2) && this_start<current_time(2) && this_start>current_time(1)
                    current_time(1,1)=this_start;
                elseif this_end<current_time(2) && this_end>current_time(1) && this_start<current_time(2) && this_start>current_time(1)
                    current_time=[this_start,this_end];
                end
            end
            fs=obj.Main_class.Recording_data.Sampling_frequeny;
            drug_time=current_time*fs;
        end

        function drug_time=generate_time_period_of_one_drug(obj,drug_name)
            % if base line is wanted, key in []. else, give a string as a
            % drug name
            pharm_des=obj.Pharmacology_table;
            if isempty(drug_name)
                drud_time_this=min([pharm_des{:,2}]);
                if drud_time_this==1
                    drug_time=[];
                    disp('period does not exist')
                else
                    drug_time=[1,drud_time_this];
                end
            elseif any(strcmp(pharm_des(:,1),drug_name))
                drug_row=find(strcmp(pharm_des(:,1),drug_name));
                drug_time_this=[pharm_des{drug_row,2:3}];
                drud_time_all=cell2mat(pharm_des(:,2:3));
                drud_time_all(drug_row,:)=[];
                if isempty(drud_time_all)
                    drug_time=drug_time_this;
                else
                    drug_time_one=obj.from_drug_times_find_single_drug(drug_time_this,drud_time_all,1);
                    drug_time=drug_time_one;
                end
            elseif ~any(strcmp(pharm_des(:,1),drug_name))
                drug_time=[];
                disp('drug not found')
            end
            fs=obj.Main_class.Recording_data.Sampling_frequeny;
            drug_time=drug_time*fs;
        end

        function drug_time_one=from_drug_times_find_single_drug(obj,drug_time_this,drug_time_all,row_num)
            %find start larger than drug wanted
            other_start=drug_time_all(row_num,1);
            other_end=drug_time_all(row_num,2);
            for pieces=1:size(drug_time_this,1)
                this_start=drug_time_this(pieces,1);
                this_end=drug_time_this(pieces,2);
                if other_start<=this_start && other_end>=this_end
                    drug_time_this(pieces,:)=[];
                elseif other_start<=this_start && other_end<this_end && other_end>this_start
                    drug_time_this(pieces,1)=other_end;
                elseif other_end>=this_end && other_start<this_end && other_start>this_start
                    drug_time_this(pieces,2)=other_start;
                elseif other_end<this_end && other_end>this_start && other_start<this_end && other_start>this_start
                    drug_time_this(pieces,:)=[];
                    new_rows=[this_start,other_start;other_end,this_end];
                    drug_time_this=[drug_time_this;new_rows];
                end
            end

            if row_num==size(drug_time_all,1) || isempty(drug_time_this)
                drug_time_one=drug_time_this;
                drug_time_one = sortrows(drug_time_one,1);
                return
            else
                row_num=row_num+1;
                drug_time_one=from_drug_times_find_single_drug(obj,drug_time_this,drug_time_all,row_num);
            end
        end


        function outputs=go_through_all_drugs(obj,function_for_one_chn,varargin)
            % function_for_one_chn the first argument has to be the data
            % for one channel

            % if data is specified, 1s input of varargin should be
            % 'spec_input', 2nd input of varargin should be specified data
            outputs=[];
            if any(strcmp(varargin,'TimeRange'))
                check_spec=strcmp(varargin,'TimeRange');
                ind_arg=find(check_spec==1);
                time_range=varargin{ind_arg+1};
                varargin(ind_arg)=[];
                varargin(ind_arg)=[];
                all_time=cell2mat(obj.Pharmacology_table(:,2:3));
                [if_overlap,~,overlapped_time]=obj.Main_class.check_if_time_range_during_another(time_range,all_time');
                this_drug_table=obj.Pharmacology_table(find(if_overlap==1),:);
                this_drug_table(:,2:3)=num2cell(overlapped_time');
            else
                this_drug_table=obj.Pharmacology_table;
            end

            if any(strcmp(varargin,'pass_drug_no'))
                check_spec=strcmp(varargin,'pass_drug_no');
                ind_arg=find(check_spec==1);
                loop_pass=varargin{ind_arg+1};
                varargin(ind_arg)=[];
                varargin(ind_arg)=[];
            else
                loop_pass=0;
            end


            for drug=1:size(this_drug_table,1)
                this_drug=this_drug_table(drug,:);
                if loop_pass==0
                    thisoutputs=function_for_one_chn(this_drug,varargin{:});
                else
                    thisoutputs=function_for_one_chn(this_drug,drug,varargin{:});
                end
                outputs=[outputs,thisoutputs];
            end
        end

        function subplt_hdls=plot_all_drugs(obj,subplt_hdls)

            % figure_hdl=figure;
            % hold on
            % subplt_handles=a.Recording_data.plot_all_chns([],figure_hdl);
            % subplt_handles=a.Opto_info.plot_all_opto(subplt_handles);
            applied_function=@(this_chn_data,chn_name,subplt_hdls)obj.plot_drug_one_chn(this_chn_data,chn_name,subplt_hdls);
            subplt_hdls=obj.Main_class.Recording_data.go_through_all_chns(applied_function,subplt_hdls,'pass_chn_name',1);
        end

        function thissubplt_hdls_with_opto=plot_drug_one_chn(obj,this_chn_data,chn_name,subplt_hdls)
            y_value=max(this_chn_data);
            thissubplt_hdls=subplt_hdls.(chn_name);
            applied_function=@(this_drug_info,drug_num,subplt_hdls_one_chn,y_value)obj.plot_one_drug(this_drug_info,drug_num,subplt_hdls_one_chn,y_value);
            drug_hdls=obj.go_through_all_drugs(applied_function,thissubplt_hdls,y_value,'pass_drug_no',1);
            thissubplt_hdls{4}={drug_hdls};
            thissubplt_hdls_with_opto=thissubplt_hdls;
        end

        function drug_hdls_one_chn_out=plot_one_drug(obj,this_drug_info,drug_num,subplt_hdls_one_chn,y_value)
            y_value=y_value+drug_num*4;
            hold(subplt_hdls_one_chn{1},'on')
            this_drug_timing=cell2mat(this_drug_info(2:3));
            this_drug_name=this_drug_info{1};
            this_drug=plot(subplt_hdls_one_chn{1},this_drug_timing,[y_value,y_value],'LineWidth',2);
            text(subplt_hdls_one_chn{1},(this_drug_timing(1)+this_drug_timing(2))/2,y_value,this_drug_name,'HorizontalAlignment','center','VerticalAlignment','bottom')
            if length(subplt_hdls_one_chn)>=4
                subplt_hdls_one_chn{3}=[subplt_hdls_one_chn{3},this_drug];
            elseif length(subplt_hdls_one_chn)<4
                subplt_hdls_one_chn{4}=[];
                subplt_hdls_one_chn{4}=[subplt_hdls_one_chn{4},this_drug];
            end
            drug_hdls_one_chn_out=subplt_hdls_one_chn{4};
        end

        function adjust_pharm_table_to_noise()

        end

        function channels=get_recording_channels(obj)
            channels = obj.Main_class.Recording_data.Data;
            if isempty(channels) || ~isstruct(channels)
                channels = struct();
            end
        end
    end
end
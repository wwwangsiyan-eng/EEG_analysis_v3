classdef Analysis<handle
    properties
        recording
        analysis_protocol
        results

        timer_job
        timer_file

        selected_chn
        selected_prot
        selected_option
    end
    
    methods

        function obj=Analysis(recording,analysis_protocol)
            obj.recording=recording;
            obj.analysis_protocol=analysis_protocol; 
            obj.results=[];
        end

        function do_the_analysis_one_protocol(obj,this_protocol)
            if isfield(this_protocol, 'steps')
                obj.do_the_analysis_one_protocol_graph(this_protocol);
                return
            end

            protocol_name=this_protocol.name_protocol;
            all_steps=this_protocol.all_operations;
            for step=1:size(all_steps,1)
                this_line=all_steps(step,:);
                if strcmp(this_line{3},'fs')
                    fs=obj.recording.Recording_data.Sampling_frequeny;
                end
                this_step_for_evaluation=strcat('obj.recording.',this_line{1},'.',this_line{2},'(',this_line{3},');');
                if step~=size(all_steps,1)
                    
                    eval(this_step_for_evaluation)
                else
                    this_step_for_evaluation=strcat('obj.results.',protocol_name,'=',this_step_for_evaluation);
                    eval(this_step_for_evaluation)
                end
            end
        end

        function do_the_analysis_one_protocol_graph(obj, this_protocol)
            protocol_name = this_protocol.name_protocol;
            all_steps = this_protocol.steps;
            protocol_output = [];

            for step_idx = 1:numel(all_steps)
                this_step = all_steps(step_idx);
                is_last = step_idx == numel(all_steps);

                if obj.is_branch_step(this_step)
                    if ~is_last
                        error('Analysis:branchNotTerminal', ...
                            'Branch step must be the final step in protocol %s.', protocol_name);
                    end
                    protocol_output = obj.execute_branch_step(this_step, protocol_name);
                else
                    if is_last
                        protocol_output = obj.execute_action_step(this_step, true);
                    else
                        obj.execute_action_step(this_step, false);
                    end
                end
            end

            obj.results.(protocol_name) = protocol_output;
        end

        function output = execute_action_step(obj, step, expect_output)
            target_obj = obj.resolve_target_object(step.target);
            args = obj.resolve_step_args(step.args);

            if expect_output
                try
                    output = target_obj.(step.method)(args{:});
                catch ME
                    if contains(ME.message, 'Too many output arguments')
                        target_obj.(step.method)(args{:});
                        output = [];
                    else
                        rethrow(ME)
                    end
                end
            else
                target_obj.(step.method)(args{:});
                output = [];
                if isa(target_obj, 'Recording_data')
                    target_obj.stash_output_temp(step.method);
                end
            end

            if isa(target_obj, 'Recording_data')
                target_obj.record_processing_step(step.method, step.target, args);
            end
        end

        function output = execute_branch_step(obj, step, protocol_name)
            output = struct();
            for b = 1:numel(step.branches)
                this_branch = step.branches(b);
                branch_recording = obj.clone_recording_context(obj.recording);
                branch_analysis = Analysis(branch_recording, {});
                branch_out = branch_analysis.execute_steps_on_context(this_branch.steps, ...
                    sprintf('%s__%s', protocol_name, this_branch.name));
                branch_name = matlab.lang.makeValidName(this_branch.name);
                output.(branch_name) = branch_out;
            end
        end

        function output = execute_steps_on_context(obj, steps, protocol_name) %#ok<INUSD>
            output = [];
            for step_idx = 1:numel(steps)
                this_step = steps(step_idx);
                is_last = step_idx == numel(steps);

                if obj.is_branch_step(this_step)
                    if ~is_last
                        error('Analysis:branchNotTerminal', ...
                            'Nested branch step must be terminal.');
                    end
                    output = obj.execute_branch_step(this_step, protocol_name);
                else
                    if is_last
                        output = obj.execute_action_step(this_step, true);
                    else
                        obj.execute_action_step(this_step, false);
                    end
                end
            end
        end

        function args = resolve_step_args(obj, raw_args)
            if nargin < 2 || isempty(raw_args)
                args = {};
                return
            end

            if ischar(raw_args) || isstring(raw_args)
                token = char(string(raw_args));
                if startsWith(token, '$legacyargs:')
                    expr = strtrim(token(numel('$legacyargs:') + 1:end));
                    if isempty(expr)
                        args = {};
                        return
                    end
                    args = eval(['{' expr '}']);
                    for j = 1:numel(args)
                        args{j} = obj.resolve_arg_token(args{j});
                    end
                    return
                end
            end

            if iscell(raw_args)
                args = cell(1, numel(raw_args));
                for i = 1:numel(raw_args)
                    args{i} = obj.resolve_arg_token(raw_args{i});
                end
            else
                args = {obj.resolve_arg_token(raw_args)};
            end
        end

        function val = resolve_arg_token(obj, token)
            if isstring(token) || ischar(token)
                token = char(string(token));
                if strcmp(token, 'fs') || strcmp(token, '$fs')
                    val = obj.recording.Recording_data.Sampling_frequeny;
                    return
                end
                if startsWith(token, '$cache:')
                    feature_name = strtrim(token(numel('$cache:') + 1:end));
                    val = obj.recording.Recording_data.get_intermediate_feature(feature_name);
                    return
                end
                if startsWith(token, '$eval:')
                    fs = obj.recording.Recording_data.Sampling_frequeny; %#ok<NASGU>
                    val = eval(token(7:end));
                    return
                end
            end
            val = token;
        end

        function target_obj = resolve_target_object(obj, target_path)
            if isstring(target_path) || ischar(target_path)
                target_path = char(string(target_path));
            else
                error('Analysis:invalidTargetPath', 'Step target must be a string.');
            end

            nodes = strsplit(target_path, '.');
            target_obj = obj.recording;
            for i = 1:numel(nodes)
                node = strtrim(nodes{i});
                if isempty(node)
                    continue
                end
                target_obj = target_obj.(node);
            end
        end

        function copied = clone_recording_context(~, recording_ctx)
            try
                copied = getArrayFromByteStream(getByteStreamFromArray(recording_ctx));
            catch ME
                error('Analysis:cloneFailed', ...
                    'Failed to clone recording context for branch execution: %s', ME.message);
            end
        end

        function tf = is_branch_step(~, step)
            tf = isstruct(step) && isfield(step, 'type') && strcmp(step.type, 'branch');
        end

        function do_the_analysis(obj)
            for prot=1:length(obj.analysis_protocol)
                this_protocol=obj.analysis_protocol{prot};
                obj.do_the_analysis_one_protocol(this_protocol)
                obj.recording.Recording_data.Keep_raw=0;
            end
        end
        
        function display_results(obj, varargin)
            interactive_mode = false;
            if nargin >= 2 && ~isempty(varargin{1})
                interactive_mode = logical(varargin{1});
            end

            all_prot_names={};
            for prot=1:length(obj.analysis_protocol)
                this_protocol=obj.analysis_protocol{prot};
                this_name=this_protocol.name_protocol;
                all_prot_names=[all_prot_names,{this_name}];
            end

            if isempty(all_prot_names)
                return
            end
            
            if interactive_mode
                obj.selected_prot=obj.select_from_a_list(all_prot_names);
                if isempty(obj.selected_prot) || strcmp(obj.selected_prot, 'please select')
                    return
                end
                this_result=obj.results.(obj.selected_prot);
                PlottingUtils.plot_single_result(this_result, obj.recording.Recording_data, obj.selected_prot, interactive_mode);
            else
                for prot_idx = 1:numel(all_prot_names)
                    obj.selected_prot = all_prot_names{prot_idx};
                    this_result=obj.results.(obj.selected_prot);
                    PlottingUtils.plot_single_result(this_result, obj.recording.Recording_data, obj.selected_prot, interactive_mode);
                end
            end
        end

        function close_dropdown_chn(obj,src,fig)
            obj.selected_option=src.Value;
            delete(fig)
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
                dd = uidropdown(fig,"Items",all_options,"ValueChangedFcn",@(src,event)obj.close_dropdown_chn(src,fig));
                waitfor(fig);
            end
            selected_option=obj.selected_option;
        end

        function plot_fft_one_chn(obj,chn_name)
            this_fft=obj.results.(obj.selected_prot).(chn_name);
            this_data=this_fft.trace;
            this_fs=this_fft.fs;
            this_xaxis=1/this_fs:1/this_fs:length(this_data)/this_fs;
            figure
            ax1=subplot(2,1,1);
            plot(this_xaxis,this_data)
            ylabel('LFP (\muV)')
            ax2=subplot(2,1,2);
            imagesc(this_fft.t,this_fft.f,this_fft.ps)
            axis xy
            colorbar('southoutside')
            ylim([0,50])
            xlabel('Time (s)')
            ylabel('Frequency (Hz)')
            linkaxes([ax1,ax2],'x')
        end

        function plot_power_over_time(obj,chn_name)
            this_power=obj.results.(obj.selected_prot).(chn_name).all_power;
            this_x_axis_power=obj.results.(obj.selected_prot).(chn_name).all_time;
            this_data=obj.recording.Recording_data.Data.(chn_name);
            this_fs=obj.recording.Recording_data.Sampling_frequeny;
            this_xaxis_data=1/this_fs:1/this_fs:length(this_data)/this_fs;
            figure
            ax1=subplot(2,1,1);
            plot(this_xaxis_data,this_data)
            ylabel('LFP (\muV)')
            ax2=subplot(2,1,2);
            plot(this_x_axis_power,this_power)
            xlabel('Time (s)')
            ylabel('Power Ratio')
            linkaxes([ax1,ax2],'x')
        end

        function plot_EPSC_IPSC(obj,chn_name)
            this_data=obj.recording.Recording_data.Data.(chn_name);
            this_data=obj.recording.Recording_data.make_sweep_continuous(this_data);
            fs=obj.recording.Recording_data.Sampling_frequeny;

            figure
            x_axis=1/fs:1/fs:length(this_data)/fs;
            ax1=subplot(2,1,1);
            plot(x_axis,this_data);
            ylabel('Current (pA)')
            ax2=subplot(2,1,2);
            hold on
            plot(x_axis,obj.results.(obj.selected_prot).(chn_name).filtered_trace);
            plot(obj.results.(obj.selected_prot).(chn_name).all_PSC_info(:,2),obj.results.(obj.selected_prot).(chn_name).all_PSC_info(:,1),'*g')
            xlabel('time (s)')
            ylabel('Current (pA)')
            title(strcat('Spike rate per Second=',num2str(obj.results.(obj.selected_prot).(chn_name).spike_rate)))
            linkaxes([ax1,ax2],'x')

            figure
            all_peaks=obj.results.(obj.selected_prot).(chn_name).all_PSC_trace;
            x_axis=1/fs:1/fs:size(all_peaks,2)/fs;
            ax3=subplot(2,1,1);
            hold on
            for peak=1:size(all_peaks,1)
                plot(x_axis,all_peaks(peak,:))
            end
            ylabel('Current (pA)')
            title(strcat('n=',num2str(size(all_peaks,1))))
            ax4=subplot(2,1,2);
            plot(x_axis,mean(all_peaks,1))
            xlabel('time (s)')
            ylabel('Current (pA)')
            linkaxes([ax3,ax4],'x')
        end
    end
end
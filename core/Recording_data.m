classdef Recording_data<handle
    properties
        Path

        Data
        Data_store
        DataPacket
        IntermediateCache
        SourceFiles
        ProcessingSteps
        ChannelNamesLatest
        IntermediateFeatures
        n_chn
        Sampling_frequeny%int
        Tags
        Keep_raw
        Chn_wanted
        Chn_names
        all_external_func_handles
        output_temp
    end
    
    methods
        function obj = Recording_data(Keep_raw,varargin)
            %RECORDING_DATA  Constructor.
            %   Recording_data()          – empty object for manual/test use.
            %   Recording_data(Keep_raw, chn_wanted, chn_names, paths)
            %     Keep_raw  – 1 keep data in memory, 0 load on demand.
            %     paths     – cell array of full file paths.
            if nargin == 0
                obj.Keep_raw  = 1;
                obj.Data      = struct();
                obj.DataPacket = obj.create_empty_packet();
                obj.IntermediateCache = struct();
                obj.SourceFiles = struct('path', {}, 'format', {}, 'chn_wanted', {}, 'chn_names', {});
                obj.ProcessingSteps = struct('timestamp', {}, 'target', {}, 'step', {}, 'args', {});
                obj.ChannelNamesLatest = {};
                obj.IntermediateFeatures = struct();
                obj.n_chn     = 0;
                obj.output_temp = [];
                obj.all_external_func_handles = {};
                return
            end
            obj.Keep_raw=Keep_raw;
            obj.load_file(obj.Keep_raw,varargin{:});
            obj.read_external_functions();
            obj.output_temp=[];
        end

        function load_file(obj,Keep_raw,varargin)
            %LOAD_FILE  Load one or more recording files.
            %   varargin: {chn_wanted, chn_names, paths_cell}
            %   paths_cell is a cell array of full file paths.
            if numel(varargin) < 3 || isempty(varargin{3})
                error('Recording_data:load_file:noPaths', ...
                    'A cell array of file paths must be supplied as the 3rd argument.');
            end
            packet_all = obj.create_empty_packet();
            chn_wanted=[];
            chn_names=[];

            all_paths=varargin{3};
            if ~iscell(all_paths)
                all_paths = {all_paths};
            end
            for path=1:length(all_paths)
                this_path=all_paths{path};
                Loading_function=obj.determine_loading_func_from_path(this_path);
                varargin{3}=this_path;
                [data_struct,fs,all_tags,~,chn_wanted_this,chn_names_this]=Loading_function(varargin);

                [~, ~, ext] = fileparts(this_path);
                this_packet = obj.packet_from_loader_output( ...
                    data_struct, fs, all_tags, this_path, chn_wanted_this, chn_names_this, lower(ext));
                packet_all = obj.merge_packets(packet_all, this_packet);

                chn_wanted=[chn_wanted;chn_wanted_this];
                chn_names=[chn_names;chn_names_this];
            end

            obj.Sampling_frequeny = packet_all.Metadata.sampling_frequency_hz;
            obj.Tags = packet_all.Metadata.tags_latest;
            obj.DataPacket = packet_all;
            obj.IntermediateCache = struct();
            obj.SourceFiles = packet_all.Metadata.source_files;
            obj.ProcessingSteps = packet_all.Metadata.processing_steps;
            obj.ChannelNamesLatest = packet_all.Metadata.channel_names_latest;
            obj.IntermediateFeatures = packet_all.Metadata.intermediate_features;

            if Keep_raw==1
                obj.Data = packet_all.Channels;
            else
                obj.Data=nan;
            end

            obj.Path=all_paths;
            obj.Chn_wanted=chn_wanted;
            obj.Chn_names=chn_names;
            obj.n_chn=length(fieldnames(packet_all.Channels));
        end

        function a=get.Data(obj)
            if obj.Keep_raw==1
                if ~isempty(obj.DataPacket) && isstruct(obj.DataPacket) && isfield(obj.DataPacket, 'Channels')
                    if isempty(fieldnames(obj.DataPacket.Channels))
                        a=obj.Data_store;
                    else
                        a=obj.DataPacket.Channels;
                    end
                else
                    a=obj.Data_store;
                end
                return
            else
                all_paths=obj.Path;
                packet_all = obj.create_empty_packet();
                for path=1:length(all_paths)
                    this_path=all_paths{path};
                    Loading_function=obj.determine_loading_func_from_path(this_path);
                    [data_struct,fs,all_tags,~,chn_wanted_this,chn_names_this]=Loading_function({[],[],this_path});
                    [~, ~, ext] = fileparts(this_path);
                    this_packet = obj.packet_from_loader_output( ...
                        data_struct, fs, all_tags, this_path, chn_wanted_this, chn_names_this, lower(ext));
                    packet_all = obj.merge_packets(packet_all, this_packet);
                end
                obj.DataPacket = packet_all;
                obj.SourceFiles = packet_all.Metadata.source_files;
                obj.ProcessingSteps = packet_all.Metadata.processing_steps;
                obj.ChannelNamesLatest = packet_all.Metadata.channel_names_latest;
                obj.IntermediateFeatures = packet_all.Metadata.intermediate_features;
                a=packet_all.Channels;
            end
        end

        function set.Data(obj, value)
            if isempty(value)
                value = struct();
            end
            obj.Data_store = value;
        end

        function loading_func=determine_loading_func_from_path(obj,one_path)
            [~, ~, file_type] = fileparts(one_path);
            loading_func = determine_loading_function(file_type);
        end

        function outputs=go_through_all_chns(obj,function_for_one_chn,varargin)
            %GO_THROUGH_ALL_CHNS  Apply a function to every channel in obj.Data.
            %
            %   Named keyword pairs in varargin (consumed before dispatch):
            %     'spec_input'   DATA  – use DATA instead of obj.Data
            %     'pass_chn_no'  1    – pass channel index as 2nd arg to func
            %     'pass_chn_name' 1   – pass channel field name as 2nd arg to func
            %
            %   All remaining varargin entries are forwarded to function_for_one_chn.

            [this_data,  varargin] = obj.pop_named_arg(varargin, 'spec_input',    obj.Data);
            if isstruct(this_data) && isfield(this_data, 'Channels')
                this_data = this_data.Channels;
            end
            [loop_pass,  varargin] = obj.pop_named_arg(varargin, 'pass_chn_no',   0);
            [loop_pass_name, varargin] = obj.pop_named_arg(varargin, 'pass_chn_name', 0);

            if isempty(this_data) || (~isstruct(this_data) && ~iscell(this_data))
                outputs = struct();
                return
            end

            fields = fieldnames(this_data);
            outputs = struct();
            for chn = 1:numel(fields)
                this_field_name = fields{chn};
                this_chn_data   = this_data.(this_field_name);
                if loop_pass == 0 && loop_pass_name == 0
                    outputs.(this_field_name) = function_for_one_chn(this_chn_data, varargin{:});
                elseif loop_pass == 1
                    outputs.(this_field_name) = function_for_one_chn(this_chn_data, chn, varargin{:});
                elseif loop_pass_name == 1
                    outputs.(this_field_name) = function_for_one_chn(this_chn_data, this_field_name, varargin{:});
                end
            end
        end

        function [value, remaining] = pop_named_arg(~, args, key, default)
            %POP_NAMED_ARG  Extract a keyword/value pair from a varargin cell.
            %   Returns the value (or default) and the cell with the pair removed.
            idx = find(strcmp(args, key), 1);
            if isempty(idx)
                value     = default;
                remaining = args;
            else
                value     = args{idx + 1};
                remaining = args;
                remaining([idx, idx+1]) = [];
            end
        end

        function varargout=downsample_all_chn(obj,varargin)
            if nargout == 0
                SignalProcessing.downsample_all_chn(obj, varargin{:});
            else
                [varargout{1:nargout}] = SignalProcessing.downsample_all_chn(obj, varargin{:});
            end
        end

        function downsamped=downsample_one_channel(obj,signal,SR_wanted,varargin)
            downsamped = SignalProcessing.downsample_one_channel(obj, signal, SR_wanted, varargin{:});
        end

        function varargout=slice_data_all_chn(obj,time_range,varargin)
            if nargout == 0
                SignalProcessing.slice_data_all_chn(obj, time_range, varargin{:});
            else
                [varargout{1:nargout}] = SignalProcessing.slice_data_all_chn(obj, time_range, varargin{:});
            end
        end

        function sliced_data=slice_data_one_chn(obj,data,time_range,varargin)
            sliced_data = SignalProcessing.slice_data_one_chn(obj, data, time_range, varargin{:});
        end

        function outputs=calculate_bandpower_ratio_all_chn(obj,power_range_wanted,varargin)
            outputs = SignalProcessing.calculate_bandpower_ratio_all_chn(obj, power_range_wanted, varargin{:});
        end

        function power_ratio=calculate_bandpower_ratio_one(obj,signal,power_range_wanted,varargin)
            power_ratio = SignalProcessing.calculate_bandpower_ratio_one(obj, signal, power_range_wanted, varargin{:});
        end

        function output_all=power_range_over_time_all_chn(obj,power_range_wanted,varargin)
            if nargout == 0
                SignalProcessing.power_range_over_time_all_chn(obj, power_range_wanted, varargin{:});
            else
                [output_all] = SignalProcessing.power_range_over_time_all_chn(obj, power_range_wanted, varargin{:});
            end
        end

        function output=power_range_over_time_one(obj,data,freq_range,time_step,varargin)
            output = SignalProcessing.power_range_over_time_one(obj, data, freq_range, time_step, varargin{:});
        end

        function all_outputs=loop_over_signal_by_section_one_chn(obj,function_for_one_sec,data_one_chn,window_sz,overlap_sz,varargin)
            all_outputs = SignalProcessing.loop_over_signal_by_section_one_chn(obj, function_for_one_sec, data_one_chn, window_sz, overlap_sz, varargin{:});
        end

        function outputs=find_the_best_baseline_all_chns(obj,varargin)
            outputs = SignalProcessing.find_the_best_baseline_all_chns(obj, varargin{:});
        end
        
        function best_baseline_range=find_the_best_baseline_one_chn(obj,data,percentage_original,percentage_overlap,varargin)
            best_baseline_range = SignalProcessing.find_the_best_baseline_one_chn(obj, data, percentage_original, percentage_overlap, varargin{:});
        end

        function output=analyze_one_piece_baseline(obj,data,fs,method,varargin)
            output = SignalProcessing.analyze_one_piece_baseline(obj, data, fs, method, varargin{:});
        end

        function outputs=fft_all_chns(obj,varargin)
            outputs = SignalProcessing.fft_all_chns(obj, varargin{:});
        end

        function this_fft=fft_one_chn(obj,data,window_size,overlap,nfft)
            this_fft = SignalProcessing.fft_one_chn(obj, data, window_size, overlap, nfft);
        end

        function varargout=bring_to_baseline_all_chn(obj,varargin)
            if nargout == 0
                SignalProcessing.bring_to_baseline_all_chn(obj, varargin{:});
            else
                [varargout{1:nargout}] = SignalProcessing.bring_to_baseline_all_chn(obj, varargin{:});
            end
        end
        % to be tested

        function output=make_sweep_continuous(obj,data)
            output = SignalProcessing.make_sweep_continuous(obj, data);
        end

        function make_sweep_continuous_all_chn(obj)
            SignalProcessing.make_sweep_continuous_all_chn(obj);
        end

        function overwrite_channel_data(obj, channels, step_name, step_args)
            if nargin < 4
                step_args = {};
            end

            previous_packet = obj.ensure_packet_struct(obj.DataPacket);
            obj.Keep_raw = 1;
            obj.Data = channels;
            obj.DataPacket = obj.create_empty_packet();
            obj.DataPacket.Channels = channels;
            obj.DataPacket.Metadata = previous_packet.Metadata;
            obj.DataPacket.Metadata.channel_names_latest = fieldnames(channels);
            obj.n_chn = numel(fieldnames(channels));
            if nargin >= 3 && ~isempty(step_name)
                obj.DataPacket = obj.append_step_to_packet(obj.DataPacket, step_name, 'Recording_data', step_args);
            end
            obj.sync_metadata_fields_from_packet();
        end

        function record_processing_step(obj, step_name, target_name, args)
            obj.DataPacket = obj.append_step_to_packet(obj.DataPacket, step_name, target_name, args);
            obj.sync_metadata_fields_from_packet();
        end

        function cache_intermediate_feature(obj, feature_name, value)
            key = matlab.lang.makeValidName(feature_name);
            obj.IntermediateCache.(key) = value;
            obj.DataPacket = obj.ensure_packet_struct(obj.DataPacket);
            obj.DataPacket.Metadata.intermediate_features.(key) = value;
            obj.sync_metadata_fields_from_packet();
        end

        function stash_output_temp(obj, step_name)
            if isempty(obj.output_temp)
                return
            end
            obj.cache_intermediate_feature(step_name, obj.output_temp);
        end

        function value = get_intermediate_feature(obj, feature_name)
            key = matlab.lang.makeValidName(feature_name);
            if isfield(obj.IntermediateCache, key)
                value = obj.IntermediateCache.(key);
                return
            end
            error('Recording_data:missingIntermediateFeature', ...
                'Intermediate feature not found: %s', feature_name);
        end

        function output_all=detect_EPSC_IPSC_all_chn(obj,varargin)
            if nargout == 0
                SignalProcessing.detect_EPSC_IPSC_all_chn(obj, varargin{:});
            else
                [output_all] = SignalProcessing.detect_EPSC_IPSC_all_chn(obj, varargin{:});
            end
        end

        function output=detect_EPSC_IPSC_one_trace(obj,trace,membrane_test_V,Ra_cutoff,mode,varargin)
            output = SignalProcessing.detect_EPSC_IPSC_one_trace(obj, trace, membrane_test_V, Ra_cutoff, mode, varargin{:});

        end

        function [pos_peak_matrix,neg_peak_matrix]=detect_spikes(obj,trace,varargin)
            [pos_peak_matrix,neg_peak_matrix] = SignalProcessing.detect_spikes(obj, trace, varargin{:});
        end
        
        %% Visualization

        function subplt_handles=plot_all_chns(obj,time_range,figure_hdl)
            % for handles, row one corresponds to each axis, row 2
            % corresponds to data plot handle, row 3 correponds to handle
            % for each round of opto, row 4 corresponds to handles of each
            % drug.
            if isempty(time_range)
                sliced_data=obj.Data;
            else
                sliced_data=obj.slice_data_all_chn(time_range,0);
            end


            tiledlayout(figure_hdl,obj.n_chn,1)
            applied_function=@(data)obj.plt_one_chn(data);
            subplt_handles=obj.go_through_all_chns(applied_function,'spec_input',sliced_data);
        end

        function this_hdl=plt_one_chn(obj,data)
            ax=nexttile;
            fs=obj.Sampling_frequeny;
            x_axis=1/fs:1/fs:(length(data)/fs);
            grf_hdl=plot(ax,x_axis,data);
            this_hdl={ax;grf_hdl};
        end
        %% Reading external functions

        function read_external_functions(obj)
            obj.all_external_func_handles={};
            app_root = getenv('EEG_APP_ROOT');
            if isempty(app_root)
                startup_file = which('startup');
                if isempty(startup_file)
                    error('Recording_data:read_external_functions:noAppRoot', ...
                        'EEG_APP_ROOT is not set and startup.m could not be located.');
                end
                app_root = fileparts(startup_file);
            end

            partial_path = fullfile(app_root, 'signal_processing', 'Custom_functions');
            addpath(partial_path)
            filtered_info=filter_foldercontent_return_path(partial_path,'.m');
            
            for funcs=1:size(filtered_info,1)
                this_name=filtered_info{funcs,1};
                this_name=this_name(1:end-2);
                this_handle=str2func(this_name);
                obj.all_external_func_handles(funcs).name=this_name;
                obj.all_external_func_handles(funcs).handle=this_handle;
            end
        end

        function packet = create_empty_packet(obj)
            packet = struct();
            packet.Channels = struct();
            packet.Metadata = obj.normalize_metadata(struct());
        end

        function metadata = normalize_metadata(~, metadata)
            if nargin < 2 || isempty(metadata)
                metadata = struct();
            end
            if ~isfield(metadata, 'sampling_frequency_hz'); metadata.sampling_frequency_hz = []; end
            if ~isfield(metadata, 'tags_latest'); metadata.tags_latest = []; end
            if ~isfield(metadata, 'source_files'); metadata.source_files = struct('path', {}, 'format', {}, 'chn_wanted', {}, 'chn_names', {}); end
            if ~isfield(metadata, 'processing_steps'); metadata.processing_steps = struct('timestamp', {}, 'target', {}, 'step', {}, 'args', {}); end
            if ~isfield(metadata, 'channel_names_latest'); metadata.channel_names_latest = {}; end
            if ~isfield(metadata, 'intermediate_features'); metadata.intermediate_features = struct(); end
        end

        function packet = packet_from_loader_output(obj, data_struct, fs, tags, path_in, chn_wanted, chn_names, source_format)
            if nargin < 8
                source_format = '';
            end
            if isempty(data_struct)
                data_struct = struct();
            end
            names = fieldnames(data_struct);
            for i = 1:numel(names)
                nm = names{i};
                data_struct.(nm) = double(data_struct.(nm));
            end

            packet = obj.create_empty_packet();
            packet.Channels = data_struct;
            packet.Metadata.sampling_frequency_hz = fs;
            packet.Metadata.tags_latest = tags;
            packet.Metadata.channel_names_latest = chn_names;
            source = struct();
            source.path = path_in;
            source.format = source_format;
            source.chn_wanted = chn_wanted;
            source.chn_names = chn_names;
            packet.Metadata.source_files = source;
        end

        function packet = merge_packets(obj, packet, other)
            packet = obj.ensure_packet_struct(packet);
            other = obj.ensure_packet_struct(other);

            other_names = fieldnames(other.Channels);
            for i = 1:numel(other_names)
                nm = other_names{i};
                packet.Channels.(nm) = other.Channels.(nm);
            end

            if ~isempty(other.Metadata.source_files)
                packet.Metadata.source_files = [packet.Metadata.source_files; other.Metadata.source_files];
            end
            if isfield(other.Metadata, 'channel_names_latest')
                packet.Metadata.channel_names_latest = other.Metadata.channel_names_latest;
            end
            if isfield(other.Metadata, 'sampling_frequency_hz') && ~isempty(other.Metadata.sampling_frequency_hz)
                packet = obj.ensure_sampling_frequency(packet, other.Metadata.sampling_frequency_hz);
            end
            if isfield(other.Metadata, 'tags_latest')
                packet.Metadata.tags_latest = other.Metadata.tags_latest;
            end
            if isfield(other.Metadata, 'processing_steps') && ~isempty(other.Metadata.processing_steps)
                packet.Metadata.processing_steps = [packet.Metadata.processing_steps; other.Metadata.processing_steps];
            end
            if isfield(other.Metadata, 'intermediate_features') && ~isempty(fieldnames(other.Metadata.intermediate_features))
                names = fieldnames(other.Metadata.intermediate_features);
                for i = 1:numel(names)
                    nm = names{i};
                    packet.Metadata.intermediate_features.(nm) = other.Metadata.intermediate_features.(nm);
                end
            end
        end

        function packet = ensure_sampling_frequency(obj, packet, fs)
            packet = obj.ensure_packet_struct(packet);
            if isempty(fs)
                return
            end
            if isempty(packet.Metadata.sampling_frequency_hz)
                packet.Metadata.sampling_frequency_hz = fs;
                return
            end
            if abs(packet.Metadata.sampling_frequency_hz - fs) > eps(max(1, fs))
                error('Recording_data:mixedSamplingRates', ...
                    'Mixed sampling frequencies are not supported in one packet (%g vs %g).', ...
                    packet.Metadata.sampling_frequency_hz, fs);
            end
        end

        function packet = append_step_to_packet(obj, packet, step_name, target, args)
            packet = obj.ensure_packet_struct(packet);
            if nargin < 5
                args = {};
            end
            rec = struct();
            rec.timestamp = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
            rec.target = target;
            rec.step = step_name;
            rec.args = args;
            packet.Metadata.processing_steps = [packet.Metadata.processing_steps; rec];
        end

        function packet = ensure_packet_struct(obj, packet)
            if nargin < 2 || isempty(packet) || ~isstruct(packet)
                packet = obj.create_empty_packet();
                return
            end
            if ~isfield(packet, 'Channels') || isempty(packet.Channels)
                packet.Channels = struct();
            end
            if ~isfield(packet, 'Metadata') || isempty(packet.Metadata)
                packet.Metadata = struct();
            end
            packet.Metadata = obj.normalize_metadata(packet.Metadata);
        end

        function sync_metadata_fields_from_packet(obj)
            obj.DataPacket = obj.ensure_packet_struct(obj.DataPacket);
            obj.SourceFiles = obj.DataPacket.Metadata.source_files;
            obj.ProcessingSteps = obj.DataPacket.Metadata.processing_steps;
            obj.ChannelNamesLatest = obj.DataPacket.Metadata.channel_names_latest;
            obj.IntermediateFeatures = obj.DataPacket.Metadata.intermediate_features;
            obj.Tags = obj.DataPacket.Metadata.tags_latest;
            obj.Sampling_frequeny = obj.DataPacket.Metadata.sampling_frequency_hz;
        end

        function varargout=execute_external_function(obj,function_name,varargin)
            %EXECUTE_EXTERNAL_FUNCTION  Run a signal_processing/Custom_functions protocol by name.
            %   Searches obj.all_external_func_handles for function_name, calls it
            %   and returns a bundle struct with fields: results, plotting_func,
            %   avg_dim, plot_type. With no output, updates obj in-place.
            ind_wanted = [];
            for func=1:size(obj.all_external_func_handles,2)
                this_func_name=obj.all_external_func_handles(func).name;
                if strcmp(this_func_name,function_name)
                    ind_wanted=func;
                    break
                end
            end
            if isempty(ind_wanted)
                error('Recording_data:execute_external_function:notFound', ...
                    'No external function named ''%s'' was found in signal_processing/Custom_functions/.', function_name);
            end
            this_func=obj.all_external_func_handles(ind_wanted).handle;
            [output_results,plotting_function,recording_data_obj,~,avg_dim,plot_type]=this_func(obj,0,varargin{:});
            output_bundle.results=output_results;
            output_bundle.plotting_func=plotting_function;
            output_bundle.avg_dim=avg_dim;
            output_bundle.plot_type=plot_type;
            if nargout==0
                obj=recording_data_obj;
            else
                varargout{1}=output_bundle;
            end
        end

        function varargout=execute_eternal_function(obj,function_name,varargin)
            %EXECUTE_ETERNAL_FUNCTION  Backward-compatible alias for execute_external_function.
            [varargout{1:nargout}]=obj.execute_external_function(function_name,varargin{:});
        end
    end
end
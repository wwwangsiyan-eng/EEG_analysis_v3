classdef PlottingUtils
%PLOTTINGUTILS  Static helpers for EEG data visualization and dispatch.
%
%   All methods are callable without instantiation:
%       PlottingUtils.style_box_plot(ax);

    methods (Static)

        % ------------------------------------------------------------------
        %  Axes styling
        % ------------------------------------------------------------------

        function style_box_plot(plot_handle)
            %STYLE_BOX_PLOT  Apply clean styling to a box-plot axes.
            if nargin == 0
                plot_handle = gca;
            end
            plot_handle.XAxis.TickLength = [0 0];
            plot_handle.YAxis.TickLength = [0 0];
            plot_handle.LineWidth = 1;
            set(plot_handle, 'XAxisLocation', 'bottom', 'box', 'off');

            box_handle = findobj(plot_handle, 'Tag', 'Box');
            if ~isempty(box_handle)
                box_handle.Color = 'k';
                box_handle.LineWidth = 1;
            end
            med_handle = findobj(plot_handle, 'type', 'line', 'Tag', 'Median');
            if ~isempty(med_handle)
                med_handle.Color = 'k';
                med_handle.LineWidth = 1;
            end
            out_handles = findobj(plot_handle, 'type', 'line', 'Tag', 'Outliers');
            for j = 1:numel(out_handles)
                out_handles(j).MarkerEdgeColor = 'k';
                out_handles(j).LineWidth = 1;
            end
            set(plot_handle, 'color', 'none');
        end

        function style_hist_bar(plot_handle)
            %STYLE_HIST_BAR  Apply clean styling to a histogram / bar axes.
            if nargin == 0
                plot_handle = gca;
            end
            style_hist_bar(plot_handle);
        end

        function style_line_plot(plot_handle)
            %STYLE_LINE_PLOT  Apply clean styling to a line-plot axes.
            if nargin == 0
                plot_handle = gca;
            end
            style_line_plot(plot_handle);
        end

        % ------------------------------------------------------------------
        %  Figure layout
        % ------------------------------------------------------------------

        function [all_ax, fig] = display_data_with_figure(num_plots, data_for_table)
            %DISPLAY_DATA_WITH_FIGURE  Create a uifigure with axes + data table.
            [all_ax, fig] = display_data_with_figure(num_plots, data_for_table);
        end

        % ------------------------------------------------------------------
        %  Plot type wrappers
        % ------------------------------------------------------------------

        function plot_time_series(data_struct, fs, y_label)
            %PLOT_TIME_SERIES  Overlay individual traces + mean +- SEM.
            plot_time_series(data_struct, fs, y_label);
        end

        function plot_box_with_stats(organized_data, organized_cat, data_for_points, ...
                colors, y_label, file_seq, stats_summary)
            %PLOT_BOX_WITH_STATS  Violin + box + bar with optional stats title.
            if nargin < 7
                stats_summary = [];
            end
            plot_box_with_stats_multiple_cat(organized_data, organized_cat, ...
                data_for_points, colors, y_label, file_seq, stats_summary);
        end

        function plot_cumulative_curve(data_struct, colors)
            %PLOT_CUMULATIVE_CURVE  Cumulative probability + histogram.
            plot_cumulative_probability_curve(data_struct, colors);
        end

        function plot_averaged_trace(varargin)
            %PLOT_AVERAGED_TRACE  Plot averaged line trace with optional error shading.
            plot_averaged_line_one_trace(varargin{:});
        end

        % ------------------------------------------------------------------
        %  Unified dispatchers
        % ------------------------------------------------------------------

        function stats_summary = dispatch_compare_plot(plot_type, dim_result, ...
                data_for_points, std_plot, organized_data, organized_cat, ...
                colors, fs, file_seq, y_label)
            %DISPATCH_COMPARE_PLOT  Route compare output to the correct plotting routine.

            if nargin < 11 || isempty(y_label)
                y_label = '';
            end

            stats_summary = struct('h', [], 'p', [], 'stats', [], 'c', [], 'test_used', '');

            if strcmp(plot_type, 'line')
                PlottingUtils.plot_averaged_trace(data_for_points, std_plot, fs, colors);
                return
            end

            if strcmp(plot_type, 'cum')
                PlottingUtils.plot_cumulative_curve(data_for_points, colors);
                return
            end

            should_use_box = strcmp(plot_type, 'box') || ...
                (~strcmp(plot_type, 'line') && ~strcmp(plot_type, 'cum') && dim_result(2) == 1);
            if should_use_box
                [h, p, stats, c, test_used] = StatsUtils.compare_groups_auto(data_for_points, 'auto');
                stats_summary = struct('h', h, 'p', p, 'stats', stats, 'c', c, 'test_used', test_used);
                PlottingUtils.plot_box_with_stats(organized_data, organized_cat, data_for_points, ...
                    colors, y_label, file_seq, stats_summary);
                return
            end

            PlottingUtils.plot_averaged_trace(data_for_points, std_plot, fs, colors);
        end

        function plot_single_result(result_for_protocol, recording_data, protocol_name, interactive_mode)
            %PLOT_SINGLE_RESULT  Route one file result to its plotting routine.

            if nargin < 3
                protocol_name = '';
            end
            if nargin < 4
                interactive_mode = false;
            end

            if isfield(result_for_protocol, 'plotting_func')
                result_for_protocol.plotting_func(result_for_protocol.results);
                return
            end

            if ~isstruct(result_for_protocol)
                PlottingUtils.plot_generic_fallback(result_for_protocol, recording_data, '', protocol_name);
                return
            end

            if PlottingUtils.looks_like_single_channel_result(result_for_protocol)
                PlottingUtils.plot_one_channel_result(result_for_protocol, recording_data, '', protocol_name);
                return
            end

            all_fields = fieldnames(result_for_protocol);
            if isempty(all_fields)
                return
            end

            if interactive_mode
                chn_name = all_fields{1};
                if numel(all_fields) > 1
                    chn_name = PlottingUtils.select_from_list(all_fields', 'Select channel');
                    if strcmp(chn_name, 'please select')
                        return
                    end
                end
                PlottingUtils.plot_one_channel_result(result_for_protocol, recording_data, chn_name, protocol_name);
                return
            end

            for i = 1:numel(all_fields)
                chn_name = all_fields{i};
                PlottingUtils.plot_one_channel_result(result_for_protocol, recording_data, chn_name, protocol_name);
            end
        end
    end

    methods (Static, Access = private)

        function selected_option = select_from_list(all_options, fig_title)
            if nargin < 2
                fig_title = 'Select';
            end

            if length(all_options) == 1
                selected_option = all_options{1};
                return
            elseif ischar(all_options) || isstring(all_options)
                selected_option = char(all_options);
                return
            end

            all_options = [{'please select'}, all_options];
            fig = uifigure('Name', fig_title);
            fig.Position(3:4) = [350 150];
            dd = uidropdown(fig, 'Items', all_options, 'Position', [20 70 310 30]); %#ok<NASGU>
            btn = uibutton(fig, 'Text', 'OK', 'Position', [125 25 100 30], ...
                'ButtonPushedFcn', @(~,~) delete(fig)); %#ok<NASGU>
            waitfor(fig);
            selected_option = dd.Value;
        end

        function plot_fft_channel(this_fft)
            this_data = this_fft.trace;
            this_fs = this_fft.fs;
            this_xaxis = 1/this_fs:1/this_fs:length(this_data)/this_fs;
            figure
            ax1 = subplot(2,1,1);
            plot(this_xaxis, this_data)
            ylabel('LFP (\muV)')
            ax2 = subplot(2,1,2);
            imagesc(this_fft.t, this_fft.f, this_fft.ps)
            axis xy
            colorbar('southoutside')
            ylim([0,50])
            xlabel('Time (s)')
            ylabel('Frequency (Hz)')
            linkaxes([ax1,ax2], 'x')
        end

        function plot_power_over_time_channel(this_result, recording_data, chn_name)
            this_power = this_result.all_power;
            this_x_axis_power = this_result.all_time;
            this_data = recording_data.Data.(chn_name);
            this_fs = recording_data.Sampling_frequeny;
            this_xaxis_data = 1/this_fs:1/this_fs:length(this_data)/this_fs;
            figure
            ax1 = subplot(2,1,1);
            plot(this_xaxis_data, this_data)
            ylabel('LFP (\muV)')
            ax2 = subplot(2,1,2);
            plot(this_x_axis_power, this_power)
            xlabel('Time (s)')
            ylabel('Power Ratio')
            linkaxes([ax1,ax2], 'x')
        end

        function plot_epsc_ipsc_channel(this_result, recording_data, chn_name, protocol_name)
            this_data = recording_data.Data.(chn_name);
            this_data = recording_data.make_sweep_continuous(this_data);
            fs = recording_data.Sampling_frequeny;

            figure
            x_axis = 1/fs:1/fs:length(this_data)/fs;
            ax1 = subplot(2,1,1);
            plot(x_axis, this_data);
            ylabel('Current (pA)')
            ax2 = subplot(2,1,2);
            hold on
            plot(x_axis, this_result.filtered_trace);
            plot(this_result.all_PSC_info(:,2), this_result.all_PSC_info(:,1), '*g')
            xlabel('time (s)')
            ylabel('Current (pA)')
            if isempty(protocol_name)
                title(strcat('Spike rate per Second=', num2str(this_result.spike_rate)))
            else
                title(strcat(protocol_name, ', Spike rate per Second=', num2str(this_result.spike_rate)))
            end
            linkaxes([ax1,ax2], 'x')

            figure
            all_peaks = this_result.all_PSC_trace;
            x_axis = 1/fs:1/fs:size(all_peaks,2)/fs;
            ax3 = subplot(2,1,1);
            hold on
            for peak = 1:size(all_peaks,1)
                plot(x_axis, all_peaks(peak,:))
            end
            ylabel('Current (pA)')
            title(strcat('n=', num2str(size(all_peaks,1))))
            ax4 = subplot(2,1,2);
            plot(x_axis, mean(all_peaks,1))
            xlabel('time (s)')
            ylabel('Current (pA)')
            linkaxes([ax3,ax4], 'x')
        end

        function plot_one_channel_result(result_for_protocol, recording_data, chn_name, protocol_name)
            if isempty(chn_name)
                this_result = result_for_protocol;
            else
                if ~isfield(result_for_protocol, chn_name)
                    return
                end
                this_result = result_for_protocol.(chn_name);
            end

            if ~isstruct(this_result)
                PlottingUtils.plot_generic_fallback(this_result, recording_data, chn_name, protocol_name);
                return
            end

            this_fields = fieldnames(this_result);
            if isempty(this_fields)
                PlottingUtils.plot_generic_fallback(this_result, recording_data, chn_name, protocol_name);
                return
            end

            if strcmp(this_fields{1}, 'f')
                PlottingUtils.plot_fft_channel(this_result);
            elseif strcmp(this_fields{1}, 'all_power')
                PlottingUtils.plot_power_over_time_channel(this_result, recording_data, PlottingUtils.resolve_channel_name(recording_data, chn_name));
            elseif strcmp(this_fields{1}, 'membrane_test_table')
                PlottingUtils.plot_epsc_ipsc_channel(this_result, recording_data, PlottingUtils.resolve_channel_name(recording_data, chn_name), protocol_name);
            else
                PlottingUtils.plot_generic_fallback(this_result, recording_data, chn_name, protocol_name);
            end
        end

        function tf = looks_like_single_channel_result(result_struct)
            tf = false;
            if ~isstruct(result_struct)
                return
            end
            fields = fieldnames(result_struct);
            if isempty(fields)
                return
            end
            known_single = {'all_power','all_time','f','t','ps','trace','membrane_test_table', ...
                'all_PSC_info','all_PSC_trace','filtered_trace','autocorr','lags'};
            tf = any(ismember(fields, known_single));
        end

        function plot_generic_fallback(payload, recording_data, chn_name, protocol_name)
            raw_trace = PlottingUtils.try_get_raw_trace(recording_data, chn_name);

            if isnumeric(payload) || islogical(payload)
                PlottingUtils.plot_numeric_payload(payload, raw_trace, protocol_name, chn_name);
                return
            end

            if isstruct(payload)
                if isfield(payload, 'all_time') && isfield(payload, 'all_power')
                    PlottingUtils.plot_timecourse_with_raw(payload.all_time, payload.all_power, raw_trace, protocol_name, chn_name, 'Outcome');
                    return
                end

                if isfield(payload, 't') && isfield(payload, 'f') && isfield(payload, 'ps')
                    PlottingUtils.plot_colormap_with_raw(payload.t, payload.f, payload.ps, raw_trace, protocol_name, chn_name);
                    return
                end

                [event_times, event_values, found_events] = PlottingUtils.extract_event_points(payload);
                if found_events
                    PlottingUtils.plot_events_with_raw(event_times, event_values, raw_trace, protocol_name, chn_name);
                    return
                end

                [x_data, y_data, series_label, found_series] = PlottingUtils.extract_series_pair(payload);
                if found_series
                    PlottingUtils.plot_timecourse_with_raw(x_data, y_data, raw_trace, protocol_name, chn_name, series_label);
                    return
                end

                PlottingUtils.show_struct_as_table(payload, protocol_name, chn_name);
                return
            end

            PlottingUtils.show_scalar_table(payload, protocol_name, chn_name, 'Value');
        end

        function plot_numeric_payload(payload, raw_trace, protocol_name, chn_name)
            if isempty(payload)
                return
            end

            if isscalar(payload)
                PlottingUtils.show_scalar_table(payload, protocol_name, chn_name, 'Value');
                return
            end

            if isvector(payload)
                x_data = 1:numel(payload);
                PlottingUtils.plot_timecourse_with_raw(x_data(:), payload(:), raw_trace, protocol_name, chn_name, 'Outcome');
                return
            end

            [event_times, event_values, found_events] = PlottingUtils.detect_events_from_matrix(payload, raw_trace);
            if found_events
                PlottingUtils.plot_events_with_raw(event_times, event_values, raw_trace, protocol_name, chn_name);
                return
            end

            if min(size(payload)) > 1
                PlottingUtils.plot_matrix_heatmap(payload, raw_trace, protocol_name, chn_name);
                return
            end

            PlottingUtils.show_scalar_table(payload, protocol_name, chn_name, 'Value');
        end

        function plot_timecourse_with_raw(x_data, y_data, raw_trace, protocol_name, chn_name, y_label)
            figure
            has_raw = ~isempty(raw_trace);
            if has_raw
                ax1 = subplot(2,1,1);
                plot(raw_trace(:,1), raw_trace(:,2));
                ylabel('Raw signal')
                title(PlottingUtils.compose_title(protocol_name, chn_name, 'Raw'))
                ax2 = subplot(2,1,2);
            else
                ax2 = subplot(1,1,1);
            end

            plot(ax2, x_data, y_data);
            xlabel('Index / Time')
            ylabel(y_label)
            title(PlottingUtils.compose_title(protocol_name, chn_name, y_label))

            if has_raw
                linkaxes([ax1, ax2], 'x')
            end
        end

        function plot_colormap_with_raw(t_data, f_data, ps_data, raw_trace, protocol_name, chn_name)
            figure
            has_raw = ~isempty(raw_trace);
            if has_raw
                ax1 = subplot(2,1,1);
                plot(raw_trace(:,1), raw_trace(:,2));
                ylabel('Raw signal')
                title(PlottingUtils.compose_title(protocol_name, chn_name, 'Raw'))
                ax2 = subplot(2,1,2);
            else
                ax2 = subplot(1,1,1);
            end
            imagesc(ax2, t_data, f_data, ps_data);
            axis(ax2, 'xy')
            colorbar(ax2, 'southoutside')
            xlabel(ax2, 'Time')
            ylabel(ax2, 'Frequency')
            title(ax2, PlottingUtils.compose_title(protocol_name, chn_name, 'Colormap'))
            if has_raw
                linkaxes([ax1, ax2], 'x')
            end
        end

        function plot_events_with_raw(event_times, event_values, raw_trace, protocol_name, chn_name)
            figure
            has_raw = ~isempty(raw_trace);
            if has_raw
                ax1 = subplot(2,1,1);
                plot(raw_trace(:,1), raw_trace(:,2));
                hold(ax1, 'on')
                plot(ax1, event_times, event_values, 'or', 'MarkerSize', 4)
                ylabel('Raw signal')
                title(PlottingUtils.compose_title(protocol_name, chn_name, 'Raw + events'))
                ax2 = subplot(2,1,2);
            else
                ax2 = subplot(1,1,1);
            end
            scatter(ax2, event_times, event_values, 20, 'filled')
            xlabel(ax2, 'Time / Index')
            ylabel(ax2, 'Event value')
            title(ax2, PlottingUtils.compose_title(protocol_name, chn_name, 'Detected events'))
            if has_raw
                linkaxes([ax1, ax2], 'x')
            end
        end

        function plot_matrix_heatmap(mat, raw_trace, protocol_name, chn_name)
            figure
            has_raw = ~isempty(raw_trace);
            if has_raw
                subplot(2,1,1)
                plot(raw_trace(:,1), raw_trace(:,2));
                ylabel('Raw signal')
                title(PlottingUtils.compose_title(protocol_name, chn_name, 'Raw'))
                subplot(2,1,2)
            end
            imagesc(mat)
            axis xy
            colorbar('southoutside')
            xlabel('Column')
            ylabel('Row')
            title(PlottingUtils.compose_title(protocol_name, chn_name, 'Matrix output'))
        end

        function show_struct_as_table(payload, protocol_name, chn_name)
            fields = fieldnames(payload);
            names = {};
            values = {};
            for i = 1:numel(fields)
                f = fields{i};
                v = payload.(f);
                if isnumeric(v) || islogical(v)
                    if isscalar(v)
                        names{end+1,1} = f; %#ok<AGROW>
                        values{end+1,1} = v; %#ok<AGROW>
                    else
                        names{end+1,1} = sprintf('%s_size', f); %#ok<AGROW>
                        values{end+1,1} = mat2str(size(v)); %#ok<AGROW>
                    end
                elseif ischar(v) || isstring(v)
                    names{end+1,1} = f; %#ok<AGROW>
                    values{end+1,1} = char(string(v)); %#ok<AGROW>
                end
            end

            if isempty(names)
                names = {'info'};
                values = {'No scalar summary fields available'};
            end
            PlottingUtils.show_table_figure(names, values, PlottingUtils.compose_title(protocol_name, chn_name, 'Quantification'));
        end

        function show_scalar_table(value, protocol_name, chn_name, key_name)
            if nargin < 4
                key_name = 'Value';
            end
            PlottingUtils.show_table_figure({key_name}, {value}, PlottingUtils.compose_title(protocol_name, chn_name, 'Quantification'));
        end

        function show_table_figure(names, values, fig_title)
            fig = figure('Name', fig_title);
            t = table(names(:), values(:), 'VariableNames', {'Metric','Value'});
            uitable(fig, 'Data', table2cell(t), 'ColumnName', t.Properties.VariableNames, ...
                'Units', 'normalized', 'Position', [0 0 1 1]);
        end

        function [event_times, event_values, found] = detect_events_from_matrix(mat, raw_trace)
            found = false;
            event_times = [];
            event_values = [];
            if ~isnumeric(mat) || size(mat,2) < 2 || size(mat,1) == 0
                return
            end
            time_candidate = mat(:,2);
            value_candidate = mat(:,1);
            if ~isvector(time_candidate) || ~isvector(value_candidate)
                return
            end

            if isempty(raw_trace)
                event_times = time_candidate(:);
                event_values = value_candidate(:);
                found = true;
                return
            end

            max_time = raw_trace(end,1);
            if all(isfinite(time_candidate)) && all(time_candidate >= 0) && max(time_candidate) <= max_time * 1.5
                event_times = time_candidate(:);
            else
                event_times = (time_candidate(:) - min(time_candidate(:))) + raw_trace(1,1);
            end
            event_values = value_candidate(:);
            found = true;
        end

        function [event_times, event_values, found] = extract_event_points(payload)
            found = false;
            event_times = [];
            event_values = [];
            if ~isstruct(payload)
                return
            end

            candidate_fields = {'all_PSC_info','all_spikes','spikes','events','peaks'};
            for i = 1:numel(candidate_fields)
                nm = candidate_fields{i};
                if isfield(payload, nm)
                    mat = payload.(nm);
                    if isnumeric(mat) && size(mat,2) >= 2 && size(mat,1) > 0
                        event_times = mat(:,2);
                        event_values = mat(:,1);
                        found = true;
                        return
                    end
                end
            end
        end

        function [x_data, y_data, label, found] = extract_series_pair(payload)
            found = false;
            x_data = [];
            y_data = [];
            label = 'Outcome';
            if ~isstruct(payload)
                return
            end

            pairs = {
                'all_time', 'all_power', 'Power'
                'lags', 'autocorr', 'Autocorrelation'
                't', 'trace', 'Trace'
            };
            for i = 1:size(pairs,1)
                x_name = pairs{i,1};
                y_name = pairs{i,2};
                if isfield(payload, x_name) && isfield(payload, y_name)
                    xv = payload.(x_name);
                    yv = payload.(y_name);
                    if isnumeric(xv) && isnumeric(yv) && isvector(xv) && isvector(yv)
                        n = min(numel(xv), numel(yv));
                        x_data = xv(1:n);
                        y_data = yv(1:n);
                        label = pairs{i,3};
                        found = true;
                        return
                    end
                end
            end
        end

        function raw_trace = try_get_raw_trace(recording_data, chn_name)
            raw_trace = [];
            if nargin < 2
                chn_name = '';
            end
            try
                data_struct = recording_data.Data;
            catch
                return
            end
            if ~isstruct(data_struct) || isempty(fieldnames(data_struct))
                return
            end

            if isempty(chn_name) || ~isfield(data_struct, chn_name)
                fields = fieldnames(data_struct);
                chn_name = fields{1};
            end

            trace = data_struct.(chn_name);
            if ~isnumeric(trace)
                return
            end
            if ismatrix(trace) && size(trace,2) > 1
                trace = mean(trace,2,'omitnan');
            end
            trace = trace(:);

            fs = recording_data.Sampling_frequeny;
            if isempty(fs) || ~isscalar(fs) || ~isfinite(fs) || fs <= 0
                x_axis = (1:numel(trace))';
            else
                x_axis = (1:numel(trace))' ./ fs;
            end
            raw_trace = [x_axis, trace];
        end

        function composed = compose_title(protocol_name, chn_name, suffix)
            if isempty(chn_name)
                chn_name = 'channel';
            end
            if isempty(protocol_name)
                composed = sprintf('%s (%s)', suffix, strrep(chn_name, '_', '\_'));
            else
                composed = sprintf('%s | %s (%s)', strrep(protocol_name, '_', '\_'), suffix, strrep(chn_name, '_', '\_'));
            end
        end

        function resolved = resolve_channel_name(recording_data, chn_name)
            resolved = chn_name;
            if ~isempty(resolved)
                return
            end
            data_struct = recording_data.Data;
            if isstruct(data_struct)
                fields = fieldnames(data_struct);
                if ~isempty(fields)
                    resolved = fields{1};
                end
            end
        end
    end
end

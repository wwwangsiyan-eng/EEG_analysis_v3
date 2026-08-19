classdef SignalProcessing
%SIGNALPROCESSING  Static methods for EEG/LFP signal processing.
%
%   All methods are callable without instantiation:
%       out = SignalProcessing.bring_to_baseline(signal, fs);
%
%   The individual standalone .m files in signal_processing/ delegate to
%   these methods so legacy call-sites continue to work.

    methods (Static)

        % ------------------------------------------------------------------
        %  Baseline removal
        % ------------------------------------------------------------------

        function out = bring_to_baseline(signal, fs)
            %BRING_TO_BASELINE  Remove slow drift using Savitzky-Golay filter.
            %   The window is 20 s wide (must be odd number of samples).
            win = fs * 20 + 1;
            % Ensure window is odd
            if mod(win, 2) == 0
                win = win + 1;
            end
            sgolay_filtered = sgolayfilt(signal, 1, win);
            out = signal - sgolay_filtered;
        end

        % ------------------------------------------------------------------
        %  Filtering
        % ------------------------------------------------------------------

        function filtered = lowpass_gauss(fs, fco, data)
            %LOWPASS_GAUSS  FIR Gaussian low-pass filter.
            %   fs  – sampling rate (Hz)
            %   fco – cut-off frequency (Hz)
            b = SignalProcessing.gauss_filter_coeffs(fs, fco);
            filtered = filter(b, 1, data);
        end

        % ------------------------------------------------------------------
        %  Spike / peak detection
        % ------------------------------------------------------------------

        function peaks_matrix = detect_peak_first_deflection(data, baseline_section, fs, ...
                threshold_times_std, min_peak_dist)
            %DETECT_PEAK_FIRST_DEFLECTION  Find onset/offset of each deflection.
            if nargin < 4 || isempty(threshold_times_std)
                threshold_times_std = 3;
            end

            spike_freq = 10;
            adjusted_data = [];
            while spike_freq > 1
                [peaks_matrix, adjusted_data] = SignalProcessing.detect_all_peaks_abs( ...
                    data, baseline_section, fs, threshold_times_std, min_peak_dist, 3);
                time = numel(data) / fs;
                spike_freq = size(peaks_matrix, 1) / time;
                threshold_times_std = threshold_times_std + 0.2;
                if threshold_times_std > 20
                    break  % Safety guard
                end
            end

            all_peaks_loc = [];
            for peak = 1:size(peaks_matrix, 1)
                this_peak_ind = peaks_matrix(peak, 1);
                if this_peak_ind <= 2 * fs || numel(data) - this_peak_ind <= 4 * fs
                    continue
                end
                period_before = 2 * fs;
                period_after  = 5 * fs;
                try
                    this_snippet = adjusted_data(this_peak_ind - period_before : ...
                        this_peak_ind + period_after - 1);
                catch
                    continue
                end

                abs_snippet = abs(this_snippet);
                differentiated = gradient(abs_snippet);
                interval = round(0.15 * fs);
                peak_ind_local = period_before;
                threshold_slope = 3;
                grace_period_len = 100;
                [onset_loc, end_loc] = SignalProcessing.deal_with_one_spike( ...
                    this_snippet, fs, interval, peak_ind_local, ...
                    threshold_slope, grace_period_len);

                area_threshold = 20;
                done = false;
                while ~done && area_threshold > 1
                    [peak_start, peak_end] = SignalProcessing.search_from_both_side( ...
                        differentiated, abs_snippet, fs, area_threshold);
                    if peak_start == -1 || peak_start > 2 * fs || peak_end < 2 * fs
                        area_threshold = area_threshold - 2;
                    else
                        done = true;
                    end
                end

                % Resolve peak_start
                if peak_start == -1 && isempty(onset_loc)
                    continue
                elseif peak_start ~= -1 && ~isempty(onset_loc) && ...
                        peak_start - onset_loc > 0 && peak_start < period_before
                    % keep peak_start
                elseif ~isempty(onset_loc)
                    peak_start = onset_loc;
                end

                % Resolve peak_end
                if peak_end == -1 && isempty(end_loc)
                    continue
                elseif peak_end ~= -1 && ~isempty(end_loc) && ...
                        peak_end - end_loc < 0 && peak_end > period_before
                    % keep peak_end
                elseif ~isempty(end_loc) && end_loc - period_before < interval
                    % keep peak_end
                elseif ~isempty(end_loc)
                    peak_end = end_loc;
                end

                this_peak_loc = [ ...
                    this_peak_ind - (0.2 * fs - peak_start) - 1.9 * fs, ...
                    this_peak_ind + (peak_end  - 0.2 * fs) - 1.9 * fs];
                all_peaks_loc = [all_peaks_loc; this_peak_loc]; %#ok<AGROW>
            end
            peaks_matrix = all_peaks_loc;
        end

        % ------------------------------------------------------------------
        %  Recording_data channel operations
        % ------------------------------------------------------------------

        function varargout = downsample_all_chn(recording_data_obj, varargin)
            downsample_function = @(signal, SR_wanted) SignalProcessing.downsample_one_channel( ...
                recording_data_obj, signal, SR_wanted);
            outputs = recording_data_obj.go_through_all_chns(downsample_function, varargin{:});
            if nargout == 0
                recording_data_obj.overwrite_channel_data(outputs, 'downsample_all_chn', varargin);
                recording_data_obj.Sampling_frequeny = varargin{:};
            elseif nargout == 1
                varargout{1} = outputs;
            elseif nargout == 2
                varargout{1} = outputs;
                varargout{2} = varargin{:};
            end
        end

        function downsamped = downsample_one_channel(recording_data_obj, signal, SR_wanted, varargin)
            if nargin == 3
                original_SR = recording_data_obj.Sampling_frequeny;
            else
                original_SR = varargin{1};
            end

            ratio_freq = original_SR / SR_wanted;
            if rem(ratio_freq, 1) == 0
                downsamped = downsample(signal, ratio_freq);
            else
                downsamped = resample(signal, SR_wanted, original_SR);
            end
        end

        function varargout = slice_data_all_chn(recording_data_obj, time_range, varargin)
            slice_function = @(data, time_range, varargin) SignalProcessing.slice_data_one_chn( ...
                recording_data_obj, data, time_range, varargin{:});
            sliced_data = recording_data_obj.go_through_all_chns(slice_function, time_range, varargin{:});
            if nargout == 0
                recording_data_obj.overwrite_channel_data(sliced_data, 'slice_data_all_chn', {time_range, varargin{:}});
            elseif nargout == 1
                varargout{1} = sliced_data;
            end
        end

        function sliced_data = slice_data_one_chn(recording_data_obj, data, time_range, varargin)
            if ~isempty(varargin)
                remove_from_original = varargin{1};
            else
                remove_from_original = 0;
            end
            fs = recording_data_obj.Sampling_frequeny;
            if time_range(1) == 0
                starting_ind = 1;
            else
                starting_ind = round(time_range(1) * fs);
            end
            end_ind = round(time_range(2) * fs);
            if remove_from_original == 1
                data(starting_ind+1:end_ind) = [];
                sliced_data = data;
            else
                sliced_data = data(starting_ind+1:end_ind);
            end
        end

        function outputs = calculate_bandpower_ratio_all_chn(recording_data_obj, power_range_wanted, varargin)
            applied_function = @(signal, power_range_wanted, varargin) SignalProcessing.calculate_bandpower_ratio_one( ...
                recording_data_obj, signal, power_range_wanted, varargin{:});
            outputs = recording_data_obj.go_through_all_chns(applied_function, power_range_wanted, varargin{:});
        end

        function power_ratio = calculate_bandpower_ratio_one(recording_data_obj, signal, power_range_wanted, varargin)
            if length(varargin) == 1
                background_range = varargin{1};
                fs = recording_data_obj.Sampling_frequeny;
            elseif length(varargin) == 2
                background_range = varargin{1};
                fs = varargin{2};
            else
                background_range = [1, 500];
                fs = recording_data_obj.Sampling_frequeny;
            end
            if ~isempty(background_range)
                power_all = bandpower(signal, fs, background_range);
                power_HFO = bandpower(signal, fs, power_range_wanted);
                power_ratio = power_HFO / power_all;
            else
                power_ratio = bandpower(signal, fs, power_range_wanted);
                power_ratio = pow2db(power_ratio);
            end
        end

        function output_all = power_range_over_time_all_chn(recording_data_obj, power_range_wanted, varargin)
            applied_function = @(data, freq_range, time_step, varargin) SignalProcessing.power_range_over_time_one( ...
                recording_data_obj, data, freq_range, time_step, varargin{:});
            output = recording_data_obj.go_through_all_chns(applied_function, power_range_wanted, varargin{:});
            if nargout == 1
                output_all = output;
            elseif nargout == 0
                recording_data_obj.output_temp = output;
            end
        end

        function output = power_range_over_time_one(recording_data_obj, data, freq_range, time_step, varargin)
            if isempty(varargin)
                background_range = [1, 200];
                fs = recording_data_obj.Sampling_frequeny;
            elseif length(varargin) == 1
                fs = recording_data_obj.Sampling_frequeny;
                background_range = varargin{1};
            elseif length(varargin) == 2
                fs = varargin{1};
                background_range = varargin{2};
            end
            all_power = [];
            all_time = [];
            total_time = length(data) / fs;
            current_time = 1 / fs;
            while current_time <= total_time - time_step
                start_idx = max(1, round(current_time * fs));
                end_idx = min(length(data), round((current_time + time_step) * fs));
                if end_idx <= start_idx
                    current_time = current_time + time_step;
                    continue
                end
                data_this_section = data(start_idx:end_idx);
                power_ratio = SignalProcessing.calculate_bandpower_ratio_one( ...
                    recording_data_obj, data_this_section, freq_range, background_range, fs);
                all_power = [all_power; power_ratio]; %#ok<AGROW>
                all_time = [all_time, current_time]; %#ok<AGROW>
                current_time = current_time + time_step;
            end
            output.all_power = all_power;
            output.all_time = all_time';
        end

        function all_outputs = loop_over_signal_by_section_one_chn(recording_data_obj, function_for_one_sec, ...
                data_one_chn, window_sz, overlap_sz, varargin)
            [fs, varargin] = SignalProcessing.pop_named_arg(varargin, 'spec_fs', recording_data_obj.Sampling_frequeny);
            all_outputs = cell(2, 1);
            all_outputs{1,1} = zeros(0, 2);
            all_outputs{2,1} = [];
            total_loc = length(data_one_chn);
            win_loc = round(window_sz * fs);
            shift_loc = round((window_sz - overlap_sz) * fs);
            starting_ind = 1;
            while (starting_ind + win_loc) < total_loc
                this_end_ind = starting_ind + win_loc;
                this_sec_data = data_one_chn(starting_ind:this_end_ind);
                this_out = function_for_one_sec(this_sec_data, fs, varargin{:});
                this_start_end = [starting_ind / fs, this_end_ind / fs];
                all_outputs{1,1} = [all_outputs{1,1}; this_start_end]; %#ok<AGROW>
                all_outputs{2,1} = [all_outputs{2,1}; this_out]; %#ok<AGROW>
                starting_ind = starting_ind + shift_loc;
            end
        end

        function outputs = find_the_best_baseline_all_chns(recording_data_obj, varargin)
            one_chn_function = @(data, percentage_original, percentage_overlap, varargin) SignalProcessing.find_the_best_baseline_one_chn( ...
                recording_data_obj, data, percentage_original, percentage_overlap, varargin{:});
            outputs = recording_data_obj.go_through_all_chns(one_chn_function, varargin{:});
        end

        function best_baseline_range = find_the_best_baseline_one_chn(recording_data_obj, data, ...
                percentage_original, percentage_overlap, varargin)
            function_for_one_sec = @(data, fs, method, varargin) SignalProcessing.analyze_one_piece_baseline( ...
                recording_data_obj, data, fs, method, varargin{:});
            all_outputs = SignalProcessing.loop_over_signal_by_section_one_chn( ...
                recording_data_obj, function_for_one_sec, data, percentage_original, percentage_overlap, varargin{:});
            [~, min_ind] = min(all_outputs{2,1});
            all_rngs = all_outputs{1,1};
            best_baseline_range = all_rngs(min_ind, :);
        end

        function output = analyze_one_piece_baseline(recording_data_obj, data, fs, method, varargin)
            switch method
                case 'std'
                    output = std(data);
                case 'freq_power'
                    output = bandpower(data, fs, varargin{1});
            end
        end

        function outputs = fft_all_chns(recording_data_obj, varargin)
            one_chn_function = @(data, varargin) SignalProcessing.fft_one_chn(recording_data_obj, data, varargin{:});
            outputs = recording_data_obj.go_through_all_chns(one_chn_function, varargin{:});
        end

        function this_fft = fft_one_chn(recording_data_obj, data, window_size, overlap, nfft)
            [~, f, t, ps] = spectrogram(data, recording_data_obj.Sampling_frequeny * window_size, ...
                recording_data_obj.Sampling_frequeny * overlap, recording_data_obj.Sampling_frequeny * nfft, ...
                recording_data_obj.Sampling_frequeny, 'yaxis');
            ps = pow2db(ps);
            this_fft.f = f;
            this_fft.t = t;
            this_fft.ps = ps;
            this_fft.trace = data;
            this_fft.fs = recording_data_obj.Sampling_frequeny;
        end

        function varargout = bring_to_baseline_all_chn(recording_data_obj, varargin)
            fs = recording_data_obj.Sampling_frequeny;
            one_chn_function = @(data) bring_to_baseline(data, fs);
            outputs = recording_data_obj.go_through_all_chns(one_chn_function);
            if nargout == 0
                recording_data_obj.overwrite_channel_data(outputs, 'bring_to_baseline_all_chn', {});
            elseif nargout == 1
                varargout{1} = outputs;
            end
        end

        function output = make_sweep_continuous(~, data)
            output = [];
            for num_sweep = 1:size(data, 2)
                this_sweep = data(:, num_sweep);
                output = [output, this_sweep']; %#ok<AGROW>
            end
        end

        function make_sweep_continuous_all_chn(recording_data_obj)
            one_chn_function = @(data) SignalProcessing.make_sweep_continuous(recording_data_obj, data);
            outputs = recording_data_obj.go_through_all_chns(one_chn_function);
            recording_data_obj.overwrite_channel_data(outputs, 'make_sweep_continuous_all_chn', {});
        end

        function output_all = detect_EPSC_IPSC_all_chn(recording_data_obj, varargin)
            one_chn_function = @(data, varargin) SignalProcessing.detect_EPSC_IPSC_one_trace( ...
                recording_data_obj, data, varargin{:});
            output = recording_data_obj.go_through_all_chns(one_chn_function, varargin{:});
            if nargout == 1
                output_all = output;
            elseif nargout == 0
                recording_data_obj.output_temp = output;
            end
        end

        function output = detect_EPSC_IPSC_one_trace(recording_data_obj, trace, membrane_test_V, Ra_cutoff, mode, varargin)
            trace = SignalProcessing.make_sweep_continuous(recording_data_obj, trace);
            fs = recording_data_obj.Sampling_frequeny;
            if strcmp(mode, 'I')
                trace = -1 * trace;
            end
            filtered_trace = SignalProcessing.filter_trace_bring_to_baseline(trace, fs);
            [pos_peak_matrix, neg_peak_matrix] = SignalProcessing.detect_spikes( ...
                recording_data_obj, filtered_trace, fs, 'std_threshold', 4, 'min_distance', 0.01, 'min_width', 0.008);
            time_threshold_Mtest = 0.015;
            amp_threshold_Mtest = ((membrane_test_V * 1e-3) / (Ra_cutoff * 1e6)) / 1e-12;
            [membrane_test_table, ~] = SignalProcessing.find_current_injection_membrane_test( ...
                pos_peak_matrix, neg_peak_matrix, time_threshold_Mtest, amp_threshold_Mtest, membrane_test_V);
            gauss_trace = lowpass_gauss(fs, 50, filtered_trace);
            [pos_peak_matrix, neg_peak_matrix] = SignalProcessing.detect_spikes(recording_data_obj, gauss_trace, fs, varargin{:});
            [~, peaks_filtered] = SignalProcessing.find_current_injection_membrane_test( ...
                pos_peak_matrix, neg_peak_matrix, time_threshold_Mtest * 2, amp_threshold_Mtest / 3, membrane_test_V);
            if strcmp(mode, 'I')
                trace = -1 * trace;
                peaks_filtered(:, 1) = -1 * peaks_filtered(:, 1);
                filtered_trace = -1 * gauss_trace;
            else
                filtered_trace = gauss_trace;
            end
            all_peaks = SignalProcessing.cut_out_EPSC(trace, fs, peaks_filtered, 0.03, 0.04);
            all_peaks_filtered = SignalProcessing.cut_out_EPSC(filtered_trace, fs, peaks_filtered, 0.02, 0.04);
            spike_rate = size(all_peaks, 1) / (length(trace) / fs);
            rise_decay_time_mat = SignalProcessing.calculate_rise_decay_time(all_peaks, 0.0183, fs, mode);
            [charge_transfer_mat, deltaQ_F, cumulative_charge_transfer] = SignalProcessing.calculate_charge_transfer( ...
                all_peaks, fs, spike_rate, mode);
            output.membrane_test_table = membrane_test_table;
            output.all_PSC_info = peaks_filtered;
            output.all_PSC_trace = all_peaks;
            output.all_PSC_trace_filt = all_peaks_filtered;
            output.filtered_trace = filtered_trace;
            output.spike_rate = spike_rate;
            output.PSC_amp = peaks_filtered(:, 4)';
            output.PSC_dur = peaks_filtered(:, 3)';
            output.PSC_interval = diff(peaks_filtered(:, 2))';
            output.PSC_rise_time = rise_decay_time_mat(:, 1)';
            output.PSC_decay_tau = rise_decay_time_mat(:, 2)';
            output.charge_transfer = charge_transfer_mat';
            output.deltaQ_F = deltaQ_F;
            output.cumulative_charge_transfer = cumulative_charge_transfer;
            output.original_trace = trace;
        end

        function [pos_peak_matrix, neg_peak_matrix] = detect_spikes(recording_data_obj, trace, varargin)
            mean_trace = mean(trace);
            fs = recording_data_obj.Sampling_frequeny;
            min_prominence = [];
            if any(strcmp(varargin, 'min_prominence'))
                check_spec = strcmp(varargin, 'min_prominence');
                ind_arg = find(check_spec == 1);
                min_prominence = varargin{ind_arg+1};
                varargin(ind_arg) = [];
                varargin(ind_arg) = [];
            elseif any(strcmp(varargin, 'std_threshold'))
                check_spec = strcmp(varargin, 'std_threshold');
                ind_arg = find(check_spec == 1);
                std_threshold = varargin{ind_arg+1};
                varargin(ind_arg) = [];
                varargin(ind_arg) = [];
                best_baseline_range = SignalProcessing.find_the_best_baseline_one_chn(recording_data_obj, trace, 7, 3, 'std');
                baseline_trace = trace(best_baseline_range(1) * fs : best_baseline_range(2) * fs);
                min_prominence = mean(baseline_trace) + (std_threshold * std(baseline_trace));
            end

            if any(strcmp(varargin, 'min_distance'))
                check_spec = strcmp(varargin, 'min_distance');
                ind_arg = find(check_spec == 1);
                min_distance = varargin{ind_arg+1};
                varargin(ind_arg) = [];
                varargin(ind_arg) = [];
            else
                min_distance = 0;
            end

            if any(strcmp(varargin, 'min_width'))
                check_spec = strcmp(varargin, 'min_width');
                ind_arg = find(check_spec == 1);
                min_width = varargin{ind_arg+1};
                varargin(ind_arg) = [];
                varargin(ind_arg) = [];
            else
                min_width = 0;
            end

            if isempty(min_prominence)
                error('Recording_data:detect_spikes:noThreshold', ...
                    'Must supply either ''min_prominence'' or ''std_threshold'' argument.');
            end
            [pos_pks, pos_locs, pos_w, pos_p] = findpeaks(trace, fs, 'MinPeakProminence', min_prominence, ...
                'MinPeakDistance', min_distance, 'MinPeakWidth', min_width);
            [neg_pks, neg_locs, neg_w, neg_p] = findpeaks(-1 * trace, fs, 'MinPeakProminence', min_prominence, ...
                'MinPeakDistance', min_distance, 'MinPeakWidth', min_width);

            pos_peak_matrix = [pos_pks' + mean_trace, pos_locs', pos_w', pos_p'];
            neg_peak_matrix = [-1 * neg_pks' + mean_trace, neg_locs', neg_w', neg_p'];
        end

    end % methods (Static)

    % ======================================================================
    %  Private helpers
    % ======================================================================
    methods (Static, Access = private)

        function [value, remaining] = pop_named_arg(args, key, default)
            idx = find(strcmp(args, key), 1);
            if isempty(idx)
                value = default;
                remaining = args;
            else
                value = args{idx + 1};
                remaining = args;
                remaining([idx, idx + 1]) = [];
            end
        end

        function filtered_trace = filter_trace_bring_to_baseline(trace, fs)
            mean_trace = mean(trace);
            trace = trace - mean_trace;
            filtered_trace = highpass(trace, 0.05, fs);
        end

        function all_peak_matrix = cut_out_EPSC(trace, fs, peak_table, time_before, time_after)
            all_peak_matrix = [];
            for peak = 1:size(peak_table, 1)
                this_peak_time = peak_table(peak, 2);
                this_peak_start = this_peak_time - time_before;
                this_peak_end = this_peak_time + time_after;
                if this_peak_start < 0 || this_peak_end > length(trace) / fs
                    this_peak = nan(1, time_before * fs + time_after * fs + 1);
                    all_peak_matrix = [all_peak_matrix; this_peak]; %#ok<AGROW>
                else
                    this_peak = trace(round(this_peak_start * fs) : round(this_peak_end * fs));
                    all_peak_matrix = [all_peak_matrix; this_peak]; %#ok<AGROW>
                end
            end
        end

        function [membrane_test_table, peaks_filtered] = find_current_injection_membrane_test( ...
                pos_peak_matrix, neg_peak_matrix, threshold_time, threshold_amp, current_injected_mV)
            membrane_test_table = [];
            peaks_filtered = [];
            if size(neg_peak_matrix, 1) == 0
                return
            end

            for num_peak = 1:size(neg_peak_matrix, 1)
                this_peak = neg_peak_matrix(num_peak, :);
                if isempty(pos_peak_matrix)
                    peaks_filtered = [peaks_filtered; this_peak]; %#ok<AGROW>
                    continue
                end
                diff_2vec = pos_peak_matrix(:, 2) - this_peak(2);
                abs_diff = abs(diff_2vec);
                min_diff = min(abs_diff);
                loc_min_diff = find(abs_diff == min_diff);

                pos_peak_this = pos_peak_matrix(loc_min_diff, :);
                amplitude_this = pos_peak_this(1) - this_peak(1);
                if min_diff <= threshold_time && amplitude_this > threshold_amp
                    Ra_this = ((current_injected_mV * 1e-3) / (amplitude_this * 1e-12)) / 1e6;
                    this_line = [pos_peak_this, this_peak, amplitude_this, Ra_this];
                    membrane_test_table = [membrane_test_table; this_line]; %#ok<AGROW>
                    pos_peak_matrix(loc_min_diff, :) = [];
                else
                    peaks_filtered = [peaks_filtered; this_peak]; %#ok<AGROW>
                end
            end
        end

        function rise_decay_time_mat = calculate_rise_decay_time(all_peaks, peak_time, fs, mode)
            rise_decay_time_mat = [];
            for peak = 1:size(all_peaks, 1)
                this_peak = all_peaks(peak, :);
                if strcmp(mode, 'E')
                    this_peak = this_peak * -1;
                end
                time_constant_mat = SignalProcessing.deal_with_one_peak(this_peak, peak_time, fs);
                if time_constant_mat(1) < 0 || time_constant_mat(2) < 0
                    this_empty = [nan, nan];
                    rise_decay_time_mat = [rise_decay_time_mat; this_empty]; %#ok<AGROW>
                    continue
                end
                rise_decay_time_mat = [rise_decay_time_mat; time_constant_mat]; %#ok<AGROW>
            end
        end

        function time_constant_mat = deal_with_one_peak(one_peak_trace, peak_time, fs)
            time_constant_mat = [];
            peak_ind = round(peak_time * fs);
            one_peak_trace = abs(one_peak_trace - mean(one_peak_trace));
            rising_phase = one_peak_trace(round(peak_ind - 0.01 * fs) : peak_ind);
            decay_phase = one_peak_trace(peak_ind : round(peak_ind + 0.03 * fs));
            threshold_mat = [0.2, 0.8];
            try
                [~, rise_time] = SignalProcessing.find_linear_fit_values(rising_phase, fs, threshold_mat, 'poly2');
                [~, tau_fit] = SignalProcessing.find_exp_fit_values(decay_phase, fs);
            catch
                rise_time = nan;
                tau_fit = nan;
            end
            time_constant_mat = [rise_time, tau_fit];
        end

        function [curve_fit_obj, dur_between_threshold] = find_linear_fit_values(trace, fs, threshold, fit_type)
            x_axis = 1/fs:1/fs:length(trace)/fs;
            x_value_start = x_axis(round(length(trace) / 2));
            curve_fit_obj = fit(x_axis', trace', fit_type);
            estimate_y_max = curve_fit_obj(x_axis(end));
            estimate_y_min = curve_fit_obj(x_axis(1));
            y_begin = estimate_y_min + (estimate_y_max - estimate_y_min) * threshold(1);
            y_end = estimate_y_min + (estimate_y_max - estimate_y_min) * threshold(2);
            find_time_begin = SignalProcessing.find_x_value_with_y(curve_fit_obj, y_begin, x_value_start);
            find_time_end = SignalProcessing.find_x_value_with_y(curve_fit_obj, y_end, x_value_start);
            dur_between_threshold = find_time_end - find_time_begin;
        end

        function [curve_fit_obj, tau_fit] = find_exp_fit_values(trace, fs)
            x_axis = 1/fs:1/fs:length(trace)/fs;
            curve_fit_obj = fit(x_axis', trace', 'exp1');
            tau_this = curve_fit_obj.b;
            tau_fit = -1 / tau_this;
        end

        function x_value = find_x_value_with_y(fit_object, y_value, x_value_start)
            fun = @(x) fit_object(x) - y_value;
            x_value = fzero(fun, x_value_start);
        end

        function [charge_transfer_mat, deltaQ_F, cumulative_charge_transfer] = calculate_charge_transfer(all_peaks, fs, spike_freq, mode)
            charge_transfer_mat = [];
            cumulative_charge_transfer = [];
            all_peaks_pos = [];
            for peak = 1:size(all_peaks, 1)
                this_peak = all_peaks(peak, :);
                if strcmp(mode, 'E')
                    this_peak = this_peak * -1;
                end
                this_peak_norm = this_peak - mean(this_peak(1:100));
                len_peak = length(this_peak_norm);
                x_axis = 1/fs:1/fs:length(this_peak)/fs;
                charge_transfer_this = trapz(x_axis, this_peak_norm);
                cum_charge_transfer = cumtrapz(x_axis, this_peak_norm);
                len_cum_trabsfer = length(cum_charge_transfer);
                if charge_transfer_this < 0
                    cumulative_charge_transfer = [cumulative_charge_transfer; nan(1, len_cum_trabsfer)]; %#ok<AGROW>
                    charge_transfer_mat = [charge_transfer_mat; nan]; %#ok<AGROW>
                    all_peaks_pos = [all_peaks_pos; nan(1, len_peak)]; %#ok<AGROW>
                else
                    cumulative_charge_transfer = [cumulative_charge_transfer; cum_charge_transfer]; %#ok<AGROW>
                    charge_transfer_mat = [charge_transfer_mat; charge_transfer_this]; %#ok<AGROW>
                    all_peaks_pos = [all_peaks_pos; this_peak_norm]; %#ok<AGROW>
                end
            end
            if isempty(all_peaks_pos)
                deltaQ_F = [];
                return
            end
            x_axis = 1/fs:1/fs:length(this_peak)/fs;
            average_PSC = mean(all_peaks_pos, 1, "omitnan");
            charge_transfer_average = trapz(x_axis, average_PSC);
            deltaQ_F = charge_transfer_average * spike_freq;
        end

        function b = gauss_filter_coeffs(fs, fco)
            a_coef = 3.011 * fco;
            N = ceil(0.398 * fs / fco);
            b = zeros(1, 2*N+1);
            for k = -N:N
                b(k+N+1) = 3.011 * (fco/fs) * exp(-pi * (a_coef * k / fs)^2);
            end
            b = b / sum(b);
        end

        function [peaks_matrix, adjusted_data] = detect_all_peaks_abs(data, ...
                baseline_section, fs, threshold_times_std, min_peak_dist, min_prom)
            %DETECT_ALL_PEAKS_ABS  Detect peaks on both sides of baseline.
            if nargin < 6; min_prom = 1; end
            if nargin < 5 || isempty(min_peak_dist); min_peak_dist = 0.01; end

            ref_region = data(round(baseline_section(1)) : round(baseline_section(2)));
            threshold  = threshold_times_std * std(ref_region) + mean(ref_region);

            pos_peak = SignalProcessing.detect_peak_one_side( data,  threshold, fs, min_prom, min_peak_dist);
            neg_peak = SignalProcessing.detect_peak_one_side(-data,  threshold, fs, min_prom, min_peak_dist);
            neg_peak(:, 2) = -neg_peak(:, 2);

            raw = [pos_peak; neg_peak];
            [~, idx] = sort(raw(:, 1));
            raw = raw(idx, :);

            if isempty(raw)
                peaks_matrix = [];
                adjusted_data = data;
                return
            end
            peaks_matrix = SignalProcessing.remove_peaks_too_close(raw, fs, min_peak_dist);
            adjusted_data = data;
        end

        function peak_mat = detect_peak_one_side(data, threshold, fs, min_prom, min_peak_dist)
            min_dist_samp = round(min_peak_dist * fs);
            [pks, locs] = findpeaks(data, ...
                'MinPeakHeight',      threshold, ...
                'MinPeakDistance',    min_dist_samp, ...
                'MinPeakProminence',  min_prom);
            if isempty(locs)
                peak_mat = zeros(0, 2);
            else
                peak_mat = [locs(:), pks(:)];
            end
        end

        function out = remove_peaks_too_close(peaks, fs, time_threshold)
            min_samp = round(time_threshold * fs);
            out = peaks(1, :);
            for k = 2:size(peaks, 1)
                if peaks(k,1) - out(end,1) >= min_samp
                    out(end+1, :) = peaks(k, :); %#ok<AGROW>
                end
            end
        end

        function [peak_on, peak_off] = deal_with_one_spike(smooth_peak, fs, ...
                interval, peak_ind, threshold_slope, grace_period_len)
            peak_on  = [];
            peak_off = [];
            all_slps_low = [];
            for a = 1:fs
                s = smooth_peak(a : a + interval - 1);
                all_slps_low(end+1) = (s(end) - s(1)) / interval; %#ok<AGROW>
            end
            baseline_slope = mean(all_slps_low);
            threshold_slp  = baseline_slope + threshold_slope * std(all_slps_low);

            % Search backward from peak for onset
            grace = 0;
            for a = peak_ind : -1 : interval + 1
                s = smooth_peak(a - interval + 1 : a);
                this_slp = (s(end) - s(1)) / interval;
                if abs(this_slp) < threshold_slp
                    grace = grace + 1;
                    if grace >= grace_period_len
                        peak_on = a;
                        break
                    end
                else
                    grace = 0;
                end
            end

            % Search forward from peak for offset
            grace = 0;
            for a = peak_ind : numel(smooth_peak) - interval
                s = smooth_peak(a : a + interval - 1);
                this_slp = (s(end) - s(1)) / interval;
                if abs(this_slp) < threshold_slp
                    grace = grace + 1;
                    if grace >= grace_period_len
                        peak_off = a;
                        break
                    end
                else
                    grace = 0;
                end
            end
        end

        function [peak_start, peak_end] = search_from_both_side(diff_sig, abs_sig, ...
                fs, area_threshold)
            peak_start = -1;
            peak_end   = -1;
            peak_ind   = round(0.2 * fs);  % expected peak at 200 ms mark

            for a = peak_ind : -1 : 1
                window = diff_sig(max(1, a-round(0.05*fs)) : a);
                if abs(trapz(window)) < area_threshold
                    peak_start = a;
                    break
                end
            end
            for a = peak_ind : numel(diff_sig)
                window = diff_sig(a : min(end, a+round(0.05*fs)));
                if abs(trapz(window)) < area_threshold
                    peak_end = a;
                    break
                end
            end
        end

    end % methods (Static, Access=private)

end

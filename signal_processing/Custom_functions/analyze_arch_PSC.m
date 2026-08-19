

function [output_results,plotting_function,recording_data_obj,info,avg_dim,plot_type]=analyze_arch_PSC(recording_data_obj,getinfo,stim_duration,stim_startimg_time,stim_int)
% get info should be either 1 or 0. 1 will only return questions for user
% inputs. 0 the program will analyze.
if getinfo==1
    output_results=[];
    plotting_function=[];
    recording_data_obj=[];
    info={'Duration of stimulation (s)','Starting Time (s)','Interval (s)'};
    avg_dim=[];
    plot_type=[];
else
    fs=recording_data_obj.Sampling_frequeny;
    chn_names=fieldnames(recording_data_obj.Data);
    num_sweeps=size(recording_data_obj.Data.(chn_names{1}),2);
    time_tags=generate_time_tags(stim_duration,stim_startimg_time,stim_int,num_sweeps);
    temp_PSC_values = recording_data_obj.output_temp;
    output_results=recording_data_obj.go_through_all_chns(@cut_out_PSC_one_chn,'pass_chn_name',1,temp_PSC_values,time_tags,fs);
    plotting_function=@plotting_function_partial_PSC;
    info=[];
    avg_dim=[nan;1;1;2;2;2;2;2;2;2;2;1;nan;nan;nan;nan];
    plot_type={nan;'line';'line';'box';'box';'box';'box';'box';'box';'box';'box';'line';nan;nan;nan;nan};
end
end

function output_one_chn=cut_out_PSC_one_chn(recording_data_one_chn,this_chn_name,temp_PSC_values,Time_period,fs)
    output_one_chn=[];
    total_time=(Time_period(1,2)-Time_period(1,1))*size(Time_period,1);
    [all_PSC_info,detection_ind]=find_peaks_in_period(temp_PSC_values.(this_chn_name).all_PSC_info,Time_period);
    output_one_chn.all_PSC_info=all_PSC_info;
    output_one_chn.all_PSC_trace=temp_PSC_values.(this_chn_name).all_PSC_trace(detection_ind,:);
    output_one_chn.all_PSC_trace_filt=temp_PSC_values.(this_chn_name).all_PSC_trace_filt(detection_ind,:);
    output_one_chn.spike_rate=size(output_one_chn.all_PSC_info,1)/total_time;
    output_one_chn.PSC_amp=output_one_chn.all_PSC_info(:,4)';
    output_one_chn.PSC_dur=output_one_chn.all_PSC_info(:,3)';
    output_one_chn.PSC_interval=diff(output_one_chn.all_PSC_info(:,2))';
    
    output_one_chn.PSC_rise_time=temp_PSC_values.(this_chn_name).PSC_rise_time(detection_ind);
    output_one_chn.PSC_decay_tau=temp_PSC_values.(this_chn_name).PSC_decay_tau(detection_ind);
    output_one_chn.charge_transfer=temp_PSC_values.(this_chn_name).charge_transfer(detection_ind);

    x_axis=1/fs:1/fs:size(output_one_chn.all_PSC_trace,2)/fs;
    average_PSC=mean(output_one_chn.all_PSC_trace,1,"omitnan");
    charge_transfer_average=trapz(x_axis,average_PSC);
    deltaQ_F=charge_transfer_average*output_one_chn.spike_rate;
    output_one_chn.deltaQ_F=deltaQ_F;
    output_one_chn.cumulative_charge_transfer=temp_PSC_values.(this_chn_name).cumulative_charge_transfer(detection_ind,:);

    output_one_chn.original_trace_continuous_filt=temp_PSC_values.(this_chn_name).filtered_trace;
    output_one_chn.original_trace_continuous=temp_PSC_values.(this_chn_name).original_trace;
    output_one_chn.stim_tags=Time_period;
    output_one_chn.fs=fs;
    function [peak_detected,detection_ind]=find_peaks_in_period(peak_mat,Time_period)
        % Extract peaks within the specified time period
        detection_ind=[];
        peak_detected=[];
        for rounds=1:size(Time_period,1)
            this_Time_period=Time_period(rounds,:);
            for peak=1:size(peak_mat,1)
                this_peak=peak_mat(peak,:);
                this_time=this_peak(2);
                if this_time>= this_Time_period(1) && this_time <= this_Time_period(2)
                    peak_detected = [peak_detected;this_peak];
                    detection_ind=[detection_ind;peak];
                end
            end
        end
    end
end


function plotting_function_partial_PSC(output_results)
    ann_chn=fieldnames(output_results);
    for chn = 1:length(ann_chn)
        this_chn_name=ann_chn{chn};
        this_chn_data=output_results.(this_chn_name);
        plot_one_chn(this_chn_data)
    end
    
end

function plot_one_chn(output_results_one_chn)
    fs=output_results_one_chn.fs;
    this_data=output_results_one_chn.original_trace_continuous;
    this_data_filt=output_results_one_chn.original_trace_continuous_filt;
    figure
    x_axis=1/fs:1/fs:length(this_data)/fs;
    ax1=subplot(2,1,1);
    plot(x_axis,this_data);
    ylabel('Current (pA)')
    ax2=subplot(2,1,2);
    hold on
    plot(x_axis,this_data_filt);
    plot(output_results_one_chn.all_PSC_info(:,2),output_results_one_chn.all_PSC_info(:,1),'*g')
    xlabel('time (s)')
    ylabel('Current (pA)')
    title(strcat('Spike rate per Second=',num2str(output_results_one_chn.spike_rate)))
    linkaxes([ax1,ax2],'x')

    figure
    all_peaks=output_results_one_chn.all_PSC_trace;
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


function time_tags=generate_time_tags(stim_duration,stim_startimg_time,stim_int,stim_num)
    % for time tag, each row contains 2 numbers, start and end time for
    % one round of opto. Number of rows correspond to number of
    % stimulations
    time_tags=[];
    for round=1:stim_num
        this_start= stim_startimg_time + (round - 1) * stim_int;
        this_end = this_start + stim_duration;
        this_tag=[this_start,this_end];
        time_tags=[time_tags;this_tag];
    end
end
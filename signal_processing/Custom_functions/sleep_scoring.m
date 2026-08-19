function [output_results,plotting_function,recording_data_obj,info,avg_dim,plot_type]=sleep_scoring(recording_data_obj,getinfo,EMG_chn_num,EEG_chn_num,EMG_range,theta_range,delta_range,time_step)
% get info should be either 1 or 0. 1 will only return questions for user
% inputs. 0 the program will analyze.
if getinfo==1
    output_results=[];
    plotting_function=[];
    recording_data_obj=[];
    info={'EMG channel number','EEG channel number','EMG frequency range; format [8,12]','theta frequency range; format [8,12]','gamma frequency range; format [8,12]','time step (s)'};
    avg_dim=[];
    plot_type=[];
else
    fs=recording_data_obj.Sampling_frequeny;
    % chn_names=fieldnames(recording_data_obj.Data);
    % num_sweeps=size(recording_data_obj.Data.(chn_names{1}),2);
    
    output_results=function_one_chn(recording_data_obj,EMG_chn_num,EEG_chn_num,EMG_range,theta_range,delta_range,fs,time_step);
    plotting_function=@plotting_function_this_analysis;
    info=[];
    avg_dim=[1;1;nan;1;1;2;nan];
    plot_type={'line';'line';nan;'line';'line';'box';nan};
end
end

function output_one_chn=function_one_chn(recording_data_obj,EMG_chn_num,EEG_chn_num,EMG_range,theta_range,delta_range,fs,time_step)
    output_one_chn={};
    this_data=recording_data_obj.Data;
    fields=fieldnames(this_data);
    EMG_chn_name=fields{EMG_chn_num};
    EEG_chn_name=fields{EEG_chn_num};
    EMG_data=this_data.(EMG_chn_name);
    EEG_data=this_data.(EEG_chn_name);
    % figure
    % plot(EMG_data)
    % figure
    % plot(EEG_data)

    % process EMG
    this_EMG_out=recording_data_obj.power_range_over_time_one(EMG_data,EMG_range,time_step,[]);
    
    % process EEG
    % theta
    this_EEG_theta=recording_data_obj.power_range_over_time_one(EEG_data,theta_range,time_step);
    % process EEG delta
    this_EEG_delta = recording_data_obj.power_range_over_time_one(EEG_data, delta_range, time_step);
    EEG_delta_db = recording_data_obj.power_range_over_time_one(EEG_data, delta_range, time_step,[]);
    [sleep_scoring,theta_delta_ratio]=determine_sleep_stage(this_EMG_out,this_EEG_delta,this_EEG_theta);
    total_time_per_stage=calculate_total_time_different_stages(sleep_scoring,time_step);
    
    output_one_chn.EMG_power=this_EMG_out.all_power';
    output_one_chn.theta_delta_ratio=theta_delta_ratio';
    output_one_chn.power_x_axis=this_EMG_out.all_time';
    output_one_chn.EEG_delta=EEG_delta_db';
    
    output_one_chn.sleep_scores=sleep_scoring';
    output_one_chn.total_time_per_stage = total_time_per_stage;
    output_one_chn.time_step=time_step;

    
end

function [sleep_scoring,theta_delta_ratio]=determine_sleep_stage(EMG_result,EEG_delta,EEG_theta)
% the output sleep scoring is a list of 0-3. 0:NREM 1:REM 2: quiet wake/ not too
% sure; 3: active wake.
    theta_delta_ratio=EEG_theta.all_power./EEG_delta.all_power;
    EMG_power=EMG_result.all_power;
    num_clusters_EMG = 3; % Number of clusters
    [EMG_clustering,~]=find_power_clustering(EMG_power,num_clusters_EMG);
% after k means is rearranged based on power, cluster 1 is the minimum power which means
% sleep. Cluster 2 is quiet wake, cluster 3 is active wake
    cluster_to_collect=1;
    [theta_delta_numbers,theta_delta_ind]=collect_theta_gamma_numbers_for_clustering(theta_delta_ratio,EMG_clustering,cluster_to_collect);
    num_clusters_EEG = 2; 
    [EEG_clustering,~]=find_power_clustering(theta_delta_numbers,num_clusters_EEG);
    for num=1:length(theta_delta_ind)
        this_theta_gamma_ind=theta_delta_ind(num);
        this_EEG_cluster=EEG_clustering(num);
        EMG_clustering(this_theta_gamma_ind)=this_EEG_cluster-1;
    end
    sleep_scoring=EMG_clustering; 
end

function [EMG_clustering,sorted_center]=find_power_clustering(EMG_power,num_clusters)

    [idx,Cent] = kmeans(EMG_power, num_clusters); 
    all_cluctering=idx;
    [sorted_center,i_cent]=sort(Cent);
    ind_find_all={};
    for clust=1:num_clusters
        ind_find=find(idx==i_cent(clust));
        all_cluctering(ind_find)=clust;
    end
    EMG_clustering=all_cluctering;
end

function [theta_gamma_numbers,theta_gamma_ind]=collect_theta_gamma_numbers_for_clustering(theta_gamma_ratio,EMG_clustering,cluster_to_collect)
theta_gamma_numbers=[];
theta_gamma_ind=[];
for ind=1:length(EMG_clustering)
    this_cluster=EMG_clustering(ind);
    if this_cluster==cluster_to_collect
        theta_gamma_numbers=[theta_gamma_numbers;theta_gamma_ratio(ind)];
        theta_gamma_ind=[theta_gamma_ind;ind];
    end
end

end

function total_time_per_stage=calculate_total_time_different_stages(Sleep_scores,time_step)
    total_time_per_stage=[];
    for stages=0:3
        ind_this_stage=find(Sleep_scores==stages);
        total_time_per_stage(stages+1) = length(ind_this_stage) * time_step;
    end
end


function plotting_function_this_analysis(output_one_chn)
    
    this_EMG_power=output_one_chn.EMG_power;
    this_theta_delta=output_one_chn.theta_delta_ratio;
    power_x_axis=output_one_chn.power_x_axis;
    power_delta=output_one_chn.EEG_delta.all_power;

    sleep_score=output_one_chn.sleep_scores;
    time_step=output_one_chn.time_step;
    figure
    ax1=subplot(4,1,1);
    hold on
    plt1=plot(power_x_axis,this_EMG_power,'k');
    % plot_background(sleep_score,time_step,ax1)
    title('EMG power')
    
    ax2=subplot(4,1,2);
    hold on
    plt2=plot(power_x_axis,this_theta_delta,'k');
    % plot_background(sleep_score,time_step,ax2)
    title('Theta/Delta power ratio')
    
    ax3=subplot(4,1,3);
    hold on
    plt3=plot(power_x_axis,power_delta,'k');
    % plot_background(sleep_score,time_step,ax3)
    title('Delta power')

    ax4=subplot(4,1,4);
    hold on
    plt4=plot(power_x_axis,sleep_score,'k');
    % plot_background(sleep_score,time_step,ax3)
    title('Vigilance states')
    ax4.YLim = [-0.5 3.5];%%% ADDED FG
    linkaxes([ax1 ax2 ax3 ax4],'x')
end

function plot_background(sleep_score,time_step,ax)

y_limits = ax.YLim;
color_mat=[0,0.5,0;0.5,0,0;0,0,0.5;0,0.5,0.5];
for epoch=1:length(sleep_score)
    this_score=sleep_score(epoch);
    x_start = (epoch-1)*time_step; 
    x_end = epoch*time_step;
    width = x_end - x_start;
    height = y_limits(2) - y_limits(1);
    
    % Draw the rectangle
    % Use 'FaceColor' for the background color and 'EdgeColor' to remove the border
    r = rectangle('Position', [x_start, y_limits(1), width, height], ...
                  'FaceColor',color_mat(this_score+1,:) , ... % Light gray color (RGB triplet)
                  'EdgeColor', 'none');
    
    % Ensure the plot line is on top of the rectangle
    uistack(r, 'bottom'); 
end

end
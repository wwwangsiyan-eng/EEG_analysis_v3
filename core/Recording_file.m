
% write cut out noise
classdef Recording_file < handle
    properties
        Recording_data
        Opto_info % class opto_info
        Pharmacology_info % class pharm_info dealing with drug timing
        Recording_info
    end
    
    methods
        %% initialization
        function obj = Recording_file(recording,opto_info,pharmacology_info,Recording_info)
            obj.Recording_data=recording;
            obj.Opto_info=opto_info;
            obj.Pharmacology_info=pharmacology_info;
            obj.Recording_info=Recording_info;
        end
        

       
        %% methods on oscillation 
        %Verify later
        
        function [corr_all_opto,lag_all_opto,max_lag_opto,chn_seq]=cross_corr_all_chns_opto(obj,ref_chn,time_range,full1_or_half0)
            % for corr_all_opto and lag_all_opto, dimention 1 is each
            % channel, d2 is each xcorr, d3 is each opto; for max_lag_opto,
            % each row is each opto, columns are channels.
            % for xcorr function, the second argument is the reference (meaning it is at 0)
            % for full_or_half, 1 is full, 0 is half
            if full1_or_half0==1
                all_opto=obj.generate_all_opto_timing(time_range);
            elseif full1_or_half0==0
                all_opto_all=obj.generate_all_opto_timing(time_range);
                all_opto_1=all_opto_all(1,:);
                all_opto_2=all_opto_all(2,:);
                new_1=fix((all_opto_1+all_opto_2)/2);
                all_opto=[new_1;all_opto_2];
            end
            corr_all_opto=[];
            lag_all_opto=[];
            max_lag_opto=[];
            
            fs=obj.Recording_info.Sampling_frequeny;
            for opto=1:size(all_opto,2)
                this_opto=all_opto(:,opto);
                [sliced_struct,~]=obj.slice_out_data_wanted(this_opto');
                ref_data=sliced_struct.(ref_chn);
                ref_power_bfroot=sum(ref_data.^2);

                chn_names=fieldnames(sliced_struct);

                all_corrs=[];
                all_lags=[];
                max_lags=[];

                chn_seq={};

                n_chn=length(chn_names);
                for chn=1:n_chn
                    this_chn=chn_names{chn};
                    if strcmp(this_chn,ref_chn)==1
                        continue
                    end
                    this_chn_data=sliced_struct.(this_chn);
                    this_power_bfroot=sum(this_chn_data.^2);
                    norm_factor=sqrt(ref_power_bfroot*this_power_bfroot);
                    [corrs,lags] = xcorr(this_chn_data,ref_data);
                    %normalize xcorr
                    corrs=corrs./norm_factor;
                    lags=lags/fs;
                    [~,max_corr_ind]=max(abs(corrs));
                    max_lag_this=lags(max_corr_ind);
                    max_lags=[max_lags,max_lag_this];

                    all_corrs=[all_corrs,corrs];
                    all_lags=[all_lags,lags'];
                    chn_seq=[chn_seq,{this_chn}];
                end
                
                corr_all_opto(:,:,opto)=all_corrs;
                lag_all_opto(:,:,opto)=all_lags;
                
                max_lag_opto=[max_lag_opto;max_lags];
            end
        end
        
        function [corr_all_ran,lag_all_ran,max_lag_ran,chn_seq]=cross_corr_all_chns_ran(obj,ref_chn,time_range,num_periods,len_period_loc)
            all_opto=obj.generate_all_opto_timing(time_range);
            opto_start=all_opto(1,1);
            
            corr_all_ran=[];
            lag_all_ran=[];
            max_lag_ran=[];
            
            fs=obj.Recording_info.Sampling_frequeny;
            if isempty(all_opto)
                start_inds=randi([time_range(1),time_range(2)],1,num_periods);
            else
                try
                    start_inds=randi(fix([time_range(1),opto_start]),1,num_periods);
                catch
                    display(obj.Recording_info.Date_record_str)
                    display([time_range(1),opto_start])
                end
            end
            for per=1:num_periods
                this_start_ind=start_inds(per);
                this_end_ind=this_start_ind+len_period_loc;
                [sliced_struct,~]=obj.slice_out_data_wanted([this_start_ind,this_end_ind]);
                
                ref_data=sliced_struct.(ref_chn);
                ref_power_bfroot=sum(ref_data.^2);

                chn_names=fieldnames(sliced_struct);

                all_corrs=[];
                all_lags=[];
                max_lags=[];

                chn_seq={};

                n_chn=length(chn_names);
                for chn=1:n_chn
                    this_chn=chn_names{chn};
                    if strcmp(this_chn,ref_chn)==1
                        continue
                    end
                    this_chn_data=sliced_struct.(this_chn);
                    this_power_bfroot=sum(this_chn_data.^2);
                    norm_factor=sqrt(ref_power_bfroot*this_power_bfroot);
                    
                    [corrs,lags] = xcorr(this_chn_data,ref_data);
                    %normalize xcorr
                    corrs=corrs./norm_factor;
                    lags=lags/fs;
                    [~,max_corr_ind]=max(abs(corrs));
                    max_lag_this=lags(max_corr_ind);
                    max_lags=[max_lags,max_lag_this];

                    all_corrs=[all_corrs,corrs];
                    all_lags=[all_lags,lags'];
                    chn_seq=[chn_seq,{this_chn}];
                end
                
                corr_all_ran(:,:,per)=all_corrs;
                lag_all_ran(:,:,per)=all_lags;
                
                max_lag_ran=[max_lag_ran;max_lags];
            end
            
        end
        
        function [power_matrix,freq_matrix,x_axis]=ictal_powerspec_one_section(obj,drug_time,time_before,time_after,sample_id,chn_name)
            all_ictal=obj.find_ictal_in_range(drug_time);
            fs=obj.Recording_info.Sampling_frequeny;
            for ictal = 1:size(all_ictal,2)
                time_range = all_ictal(:,ictal);
                time_start=time_range(1)-time_before*fs;
                time_end=time_range(2)+time_after*fs;
                this_ictal=obj.Recording_data.(chn_name)(time_start:time_end);% now only for EC. Generalize later
                [power_matrix,freq_matrix]=cwt(this_ictal,fs,'FrequencyLimits',[1 100]);
                x_axis = (time_start:1:time_end)/fs;


                save_file_name=strcat(sample_id,'_',num2str(ictal));
                current_folder=pwd;
                new_folder='Good Chirp';
                save_path=strcat(current_folder,'\',new_folder);
                save_file_name=strcat(save_path,'\',save_file_name);

                
                save(save_file_name,'power_matrix','freq_matrix','x_axis');

                figure
                subplot(2,1,1)
                plot(x_axis,this_ictal)
                axis tight
                title("Signal and Scalogram")
                xlabel("Time (s)")
                ylabel("Amplitude")
                subplot(2,1,2)
                surface(x_axis,freq_matrix,abs(power_matrix))
                axis tight
                shading flat
                xlabel("Time (s)")
                ylabel("Frequency (Hz)")
                set(gca,"yscale","log")
                yticks([1 10 20 100])
                colorbar
                save_fig_name=strcat(save_file_name,".fig");
                saveas(gcf,save_fig_name+'.fig')
                close
            end
        end
        
        function [power_matrix,freq_matrix,x_axis]=cwt_one_seizure(obj,drug_time,sei_num,if_plot,chn_name,freq_lim,time_after_onset)
            %time_after_onset is in seconds
            fs=obj.Recording_info.Sampling_frequeny;
            all_ictal=obj.find_ictal_in_range(drug_time);
            if nargin==6
                loc_range=all_ictal(:,sei_num);
            elseif nargin==7
                whole_range=all_ictal(:,sei_num);
                loc_range=[whole_range(1)+time_after_onset(1)*fs,whole_range(1)+time_after_onset(2)*fs];
            end
            plot_title=strcat('seizure ',num2str(sei_num));
            [power_matrix,freq_matrix,x_axis]=obj.cwt_one_section(loc_range,if_plot,chn_name,freq_lim,plot_title);
        end
        
        function [power_matrix,freq_matrix,x_axis]=cwt_one_section(obj,loc_range,if_plot,chn_name,freq_lim,plot_title)
            fs=obj.Recording_info.Sampling_frequeny;
            this_section=obj.Recording_data.(chn_name)(loc_range(1):loc_range(2));
            [power_matrix,freq_matrix]=cwt(this_section,fs,'FrequencyLimits',freq_lim);
            x_axis = (loc_range(1):loc_range(2))/fs;
            if if_plot==1
                figure
                subplot(2,1,1)
                plot(x_axis,this_section)
                axis tight
                title(plot_title)
                xlabel("Time (s)")
                ylabel("Amplitude")
                subplot(2,1,2)
                surface(x_axis,freq_matrix,abs(power_matrix))
                axis tight
                shading flat
                xlabel("Time (s)")
                ylabel("Frequency (Hz)")
                set(gca,"yscale","log")
            else
                return
            end
        end

        %% methods on ictals
        function [final_mat,opto_timing,sei_info,chn_seq]=find_sei_happen_during_opto(obj,time_range,include_off)
            % for final mat, row one is seizure onset loc; row 2 is seiure
            % index; row 3 is seizure onset time - opto onset time in terms of ind. 
            % Row 4 is seizure duration
            
            % for opto timing, first 2 rows are opto onset and end. row 3
            % indicate whether there is seizure during opto. row 3 is the
            % delay seizure onset time - opto onset time
            %when include_off is 1: time between 2 rounds of opto is
            %considered during opto. 
            
            % for opto_info, its the opto onset mat in terms of seconds.
            yes_or_no=obj.check_if_opto_in_time_range(time_range);
            if yes_or_no==0
                disp('there is no opto during time period')
                final_mat=[];
                opto_timing=[];
                sei_info=[];
                chn_seq=[];
                return
            end
            final_mat=[];
            sei_info=[];
            fs=obj.Recording_info.Sampling_frequeny;
            if ~isempty(obj.Seizures.on_off_mat)
                opto_timing=obj.generate_all_opto_timing(time_range);
                opto_timing=[opto_timing;zeros(2,size(opto_timing,2))];
                %loop over opto
                all_sei_onsets=[];
                all_sei_num=[];
                all_delay=[];
                all_dur=[];
                for opto=1:size(opto_timing,2)
                    this_opto_start=opto_timing(1,opto);
                    if include_off==1
                        this_opto_end=opto_timing(2,opto)+obj.Opto_info.Off_time_one_cycle*fs;
                    else
                        this_opto_end=opto_timing(2,opto);
                    end
                    %loop over seizures
                    [all_sei_loc,chn_seq]=obj.find_all_sei_onsets_and_ends();
                    simp_sei_on_off=obj.simplify_sei_on_off(all_sei_loc);
                    for sei=1:size(obj.Seizures.on_off_mat,2)
                        this_sei_onset=simp_sei_on_off(1,sei);
                        this_off=simp_sei_on_off(2,sei);
                        sei_dur=this_off-this_sei_onset;
                        if this_sei_onset>=this_opto_start && this_sei_onset<=this_opto_end
                            all_sei_onsets=[all_sei_onsets,this_sei_onset];
                            all_sei_num=[all_sei_num,sei];
                            all_delay=[all_delay,this_sei_onset-this_opto_start];
                            all_dur=[all_dur,sei_dur];
                            opto_timing(3,opto)=1;
                            opto_timing(4,opto)=this_sei_onset-this_opto_start;
                            this_sei=all_sei_loc(:,sei)/fs;
                            sei_info=[sei_info,this_sei];
                        end
                    end
                end
            elseif isempty(obj.Seizures.on_off_mat)
                opto_timing=obj.generate_all_opto_timing(time_range);
                opto_timing=[opto_timing;zeros(2,size(opto_timing,2))];
                all_sei_onsets=[];
                all_sei_num=[];
                all_delay=[];
                all_dur=[];
                sei_info=[];
                chn_seq=[];
            end
            if include_off==1
                opto_timing(2,:)=opto_timing(2,:)+obj.Opto_info.Off_time_one_cycle*fs;
            end
            final_mat=[all_sei_onsets;all_sei_num;all_delay;all_dur];
        end
        
        function final_mat=find_opto_during_sei(obj,time_range)
            
            % in final mat, there are seizures that has opto during it. 1st
            % row is seizure ind; 2nd row is sei onset, 3rd row is sei end;
            % 4th row is sei dur; 5th row is opto onset; 6th row is opto
            % end; 7th row is opto_onset-sei_onset 
            final_mat=[];
            
            [all_on_off,chn_names]=obj.find_all_sei_onset_end_piece_range(time_range);
            simp_sei_on_off=obj.simplify_sei_on_off(all_on_off);
            all_opto=obj.generate_all_opto_timing(time_range);
            if isempty(all_opto)
                return
            end
            for sei=1:size(simp_sei_on_off,2)
                this_sei_start=simp_sei_on_off(1,sei);
                this_sei_end=simp_sei_on_off(2,sei);
                sei_dur=this_sei_end-this_sei_start;
                
                all_opto_start=all_opto(1,:);
                all_diff=all_opto_start-this_sei_start;
                ind_pos=find(all_diff>=0);
                min_diff=min(all_diff(ind_pos));
                if isempty(min_diff)
                    continue
                end
                ind_opto=find(all_diff==min_diff);
                this_opto=all_opto(:,ind_opto);
                if this_sei_end-this_opto(1,1)>this_opto(2,1)-this_opto(1,1)
                    this_info=[sei;this_sei_start;this_sei_end;sei_dur;this_opto;this_opto(1,1)-this_sei_start];
                    final_mat=[final_mat,this_info];
                end
            end
        end
        
        function [final_mat,chn_seq]=find_baseline_sei(obj,time_range)
            fs=obj.Recording_info.Sampling_frequeny;
            if ~isempty(obj.Seizures.on_off_mat)
                final_mat=[];
                [final_mat_onset,~,~,chn_seq]=obj.find_sei_happen_during_opto(time_range,1);
                if ~isempty(final_mat_onset)
                    num_1=final_mat_onset(2,:);
                else
                    num_1=[];
                end

                final_mat_during=obj.find_opto_during_sei(time_range);
                if ~isempty(final_mat_during)
                    num_2=final_mat_during(1,:);
                else
                    num_2=[];
                end

                [all_sei_loc,~]=obj.find_all_sei_onset_end_piece_range(time_range);
                for sei=1:size(all_sei_loc,2)
                    this_sei=all_sei_loc(:,sei);
                    if any(find(num_1==sei)) || any(find(num_2==sei))
                        continue
                    else
                        final_mat=[final_mat,this_sei];
                    end
                end
            elseif isempty(obj.Seizures.on_off_mat)
                final_mat=[];
                chn_seq=[];
            end
            final_mat=final_mat/fs;
        end
        
        function num_of_sei=find_num_sei(obj)
            % find the total number of seizures
            if ~isempty(obj.Seizures.on_off_mat)
                num_of_sei=size(obj.Seizures.on_off_mat,2);
            elseif isempty(obj.Seizures.on_off_mat)
                num_of_sei=0;
            end
        end
        
        function [all_on_off,chn_names]=find_all_sei_onsets_and_ends(obj)
            % onsets and ends are based on loc instead of time.
            all_on_off=obj.Seizures.on_off_mat;
            chn_names=obj.Seizures.chn_seq;
        end
        
        function [all_on_off,chn_names]=find_all_sei_onset_end_piece_range(obj,time_range)
            final_on_off=[];
            time_start=time_range(1);
            time_end=time_range(2);
            
            [all_on_off,chn_names]=obj.find_all_sei_onsets_and_ends();
            for col=1:size(all_on_off,2)
                this_on=min(all_on_off(1:end-1,col));
                
                if this_on>time_start && this_on<time_end
                    final_on_off=[final_on_off,all_on_off(:,col)];
                end
            end
            all_on_off=final_on_off;
        end
        
        function simp_sei_on_off=simplify_sei_on_off(obj,all_on_off)
            simp_sei_on_off=[];
            if isempty(all_on_off)
                return
            end
            all_starts=all_on_off(1:end-1,:);
            min_start=min(all_starts,[],1);
            simp_sei_on_off=[simp_sei_on_off;min_start];
            simp_sei_on_off=[simp_sei_on_off;all_on_off(end,:)];
        end
        
        function num_ictal=num_ictal_in_range(obj,time_range)
            num_ictal=0;
            fs=obj.Recording_info.Sampling_frequeny;
            if ~isempty(obj.Seizures.on_off_mat)
                for sei=1:size(obj.Seizures.on_off_mat,2)
                    this_sei_onset=min(obj.Seizures.on_off_mat(:,sei));
                    if this_sei_onset>=time_range(1) && this_sei_onset<=time_range(2)
                        num_ictal=num_ictal+1;
                    end
                end
            elseif isempty(obj.Seizures.on_off_mat)
                num_ictal=0;
            end
        end

        function all_ictal=find_ictal_in_range(obj,time_range)
            all_ictal=[];
            fs=obj.Recording_info.Sampling_frequeny;
            if ~isempty(obj.Seizures.on_off_mat)
                for sei=1:size(obj.Seizures.on_off_mat,2)
                    this_sei_onset=min(obj.Seizures.on_off_mat(:,sei));
                    if this_sei_onset>=time_range(1) && this_sei_onset<=time_range(2)
                        all_ictal=[all_ictal,obj.Seizures.on_off_mat(:,sei)];
                    end
                end
            elseif isempty(obj.Seizures.on_off_mat)
                all_ictal=[];
            end
        end
        
        function sei_rate=sei_rate_opto_no_opto(obj,time_range,if_opto,include_off)% ictal rate per second
            % for if_opto, 1 for opto, 0 for no opto
            % sei_rate is seizure rate per second.
            % when if_opto==0, include_off must be 1.
            fs=obj.Recording_info.Sampling_frequeny;
            if if_opto==1
                [final_mat,~,~,~]=obj.find_sei_happen_during_opto(time_range,include_off);
                total_opto_time=obj.total_opto_time(time_range,include_off);
                sei_rate=size(final_mat,2)/total_opto_time;
                
            elseif if_opto==0
                [final_mat,~]=obj.find_baseline_sei(time_range);
                total_opto_time=obj.total_opto_time(time_range,1);
                total_time_range=(time_range(2)-time_range(1))/fs;
                total_time_baseline=total_time_range-total_opto_time;
                sei_rate=size(final_mat,2)/total_time_baseline;
            end
        end
        
        function [onset_mat,new_seq]=find_out_onset_region(obj,time_range,if_opto,include_off,ref_region,seq_wanted)
            fs=obj.Recording_info.Sampling_frequeny;
            ref_row = find(contains(seq_wanted,ref_region));
            if isempty(obj.Seizures.on_off_mat)
                onset_mat=[];
                new_seq=[];
                return
            end
            if if_opto==1
                [~,~,sei_info,chn_seq]=obj.find_sei_happen_during_opto(time_range,include_off);
                sei_onset_mat=sei_info(1:(end-1),:);
                if isempty(sei_onset_mat)
                    onset_mat=[];
                    new_seq=[];
                else
                    [arranged_mat,new_seq]=obj.arrange_sei_onset_according_to_seq(sei_onset_mat,chn_seq,seq_wanted);
                    onset_mat=obj.from_sei_on_off_to_onset_region(arranged_mat,ref_row);
                end
                
            elseif if_opto==0
                [sei_info,chn_seq]=obj.find_baseline_sei(time_range);
                sei_onset_mat=sei_info(1:(end-1),:);
                if isempty(sei_onset_mat)
                    onset_mat=[];
                    new_seq=[];
                else
                    [arranged_mat,new_seq]=obj.arrange_sei_onset_according_to_seq(sei_onset_mat,chn_seq,seq_wanted);
                    onset_mat=obj.from_sei_on_off_to_onset_region(arranged_mat,ref_row);
                end
            end
            if ~isempty(onset_mat)
                onset_mat=obj.filter_onset_mat_with_threshold(onset_mat',2,length(seq_wanted));
                onset_mat=onset_mat';
            end
        end
        
        function output_mat=filter_onset_mat_with_threshold(obj,onset_mat,threshold_second,chn_num)
            output_mat=[];
            fs=obj.Recording_info.Sampling_frequeny;
            threshold_loc=threshold_second;
            for rows=1:size(onset_mat,1)
                row_valid=1;
                for chn=(chn_num+1):size(onset_mat,2)
                    if abs(onset_mat(rows,chn))>threshold_loc
                        row_valid=0;
                        break
                    end
                end
                if row_valid==1
                    output_mat=[output_mat;onset_mat(rows,:)];
                end
            end
        end
        
        function onset_mat=from_sei_on_off_to_onset_region(obj,sei_onset_mat,ref_row)
            % indicate which channel in the all_on_of matrix is the onset.
            % for onset_mat, first three rows indictates the sequence, 
            % late rows indicate the delay from reference in terms of loc
            % not s
            
            seq_mat=obj.find_sequence_list(sei_onset_mat);
            ref_row_num=sei_onset_mat(ref_row,:);
            for row=1:size(sei_onset_mat,1)
                if row==ref_row
                    continue
                else
                    this_row=sei_onset_mat(row,:);
                    this_diff=this_row-ref_row_num;
                    seq_mat=[seq_mat;this_diff];
                end
            end
            onset_mat=seq_mat;
        end
        %Verify later
        function [all_EEG,chn_names]=ictal_triggered_average_EEG(obj,time_range,timeperiod)
            % all_EEG stores ictal triggered EEG of all three channels. the
            % third dimension corresponds to channel names. 1st dimension is
            % each data
            include_off=0;
            
            all_EEG=[];
            fs=obj.Recording_info.Sampling_frequeny;
            [final_mat,~,~,~]=obj.find_sei_happen_during_opto(time_range,include_off);
            
            [sliced_struct,starting_ind]=obj.slice_out_data_wanted(time_range);
            [combined_data,chn_seq]=obj.combine_data_from_struct_2_mat(sliced_struct);
            
            if isempty(final_mat)
                chn_names={};
                return
            end
            for sei=1:size(final_mat,2)
                this_sei_on=final_mat(1,sei);
                periof_start=this_sei_on-timeperiod*fs;
                interested_period=combined_data(:,periof_start-starting_ind:this_sei_on-1-starting_ind);
                all_EEG(sei,:,:)=interested_period';
            end
            chn_names=names_seq;
        end
        
        function per_ictal=ictal_over_time(obj,bin_size,time_range)
            % bin_size in terms of s
            % convert bin_size to loc
            per_ictal=[];
            fs=obj.Recording_info.Sampling_frequeny;
            bin_size_loc=bin_size*fs;
            time_len=time_range(2)-time_range(1);
            num_bins=fix(time_len/bin_size_loc);
            
            [all_on_off,~]=obj.find_all_sei_onsets_and_ends();
            simp_sei_on_off=obj.simplify_sei_on_off(all_on_off);
            % chn_names=fieldnames(obj.Recording_data);
            for bin=1:num_bins
                this_bin_count=0;
                this_bin_start=time_range(1)+(bin-1)*bin_size_loc;
                this_bin_end=this_bin_start+bin_size_loc;
                for sei=1:size(simp_sei_on_off,2)
                    this_on=simp_sei_on_off(1,sei);
                    if this_on>=this_bin_start && this_on<this_bin_end
                        this_bin_count=this_bin_count+1;
                    end
                end
                per_ictal=[per_ictal,this_bin_count];
            end
        end
        
        function boolean=check_if_there_is_sei(obj)
            if isempty(obj.Seizures.on_off_mat)
                boolean=0;
            else
                boolean=1;
            end
        end
        
        %% methods on interictal
        %verify the whole section
        function combined_peak_struct_filt=find_peak_combine_organized(obj,time_range,if_opto,include_off)
            % this function finds all the interictal and put their onset(col1),
            % end(col2), peak(col3), height(col4), if during opto (col5) and delay from spike onset to opto onset (col6) in the same matrix with peaks detected
            % during ictal removed. The unit is seconds.
            
            [peaks_deflec_time,peak_time_height]=obj.find_peaks_all_channels(time_range);
            combined_peak_struct=obj.combine_start_and_height(peaks_deflec_time,peak_time_height);
            combined_peak_struct_filt=obj.remove_spikes_during_ictal(combined_peak_struct);
            if ~exist('if_opto','var')
                return
            end
            if ~isa(obj.Opto_info,'opto_description')
                chn_names=fieldnames(combined_peak_struct_filt);
                for chn=1:size(chn_names,1)
                    this_chn_name=char(chn_names(chn,1));
                    all_spike_opto=obj.find_spikes_during_opto(combined_peak_struct_filt,1);
                    combined_peak_struct_filt=all_spike_opto;
                end
            else
                all_spike_opto=obj.find_spikes_during_opto(combined_peak_struct_filt,1);

                all_spike_opto_consider_off=obj.find_spikes_during_opto(combined_peak_struct_filt,include_off);
                chn_names=fieldnames(combined_peak_struct_filt);
                for chn=1:size(chn_names,1)
                    this_chn_name=char(chn_names(chn,1));

                    if if_opto==1
                        this_chn=all_spike_opto_consider_off.(this_chn_name);
                        opto_ind=find(this_chn(:,5)==1);
                        combined_peak_struct_filt.(this_chn_name)=this_chn(opto_ind,:);
                    elseif if_opto==0
                        this_chn=all_spike_opto.(this_chn_name);
                        opto_ind=find(this_chn(:,5)==0);
                        all_no_opto=this_chn(opto_ind,:);
                        %these are for if i only want 5s
                        if include_off==0
                            
                            opto_cycle=obj.Opto_info.On_time_one_cycle;
                            ind_keep=find(all_no_opto(:,6)<opto_cycle);
                            combined_peak_struct_filt.(this_chn_name)=all_no_opto(ind_keep,:);
                        elseif include_off==1
                            combined_peak_struct_filt.(this_chn_name)=all_no_opto;
                        end
                    end
                end
            end
            
        end
        
        function all_spike_opto=find_spikes_during_opto(obj,combined_peak_struct_filt,include_off)
            % all_spike_opto
            % return a list of spikes with indication if whether spike is
            % during opto. first 4 cols are the same as combined_peak_struct_filt,5th col 0 is not, 1 is during opto.
            % 6th col indicate the delay from opto onset to peak
            all_spike_opto=struct();
            all_opto=obj.generate_all_opto_timing();
            fs=obj.Recording_info.Sampling_frequeny;
            if include_off==1
                if isa(obj.Opto_info,'opto_description')
                    opto_off=obj.Opto_info.Off_time_one_cycle;
                    all_opto(2,:)=all_opto(2,:)+(opto_off)*fs;
                    opto_cycle=obj.Opto_info.Time_per_cycle*fs;
                end
            else
                opto_cycle=obj.Opto_info.On_time_one_cycle*fs;
            end
            
            chn_names=fieldnames(combined_peak_struct_filt);
            for chn=1:size(chn_names,1)
                this_chn_name=char(chn_names(chn,1));
                all_spike_opto.(this_chn_name)=[];
                
                this_chn_spikes=combined_peak_struct_filt.(this_chn_name);
                %add a col to spike list
                this_chn_spikes=[this_chn_spikes,zeros(size(this_chn_spikes,1),1),zeros(size(this_chn_spikes,1),1)-1];

                %loop through spikes
                for spike=1:size(this_chn_spikes,1)
                    this_spike=this_chn_spikes(spike,:);
                    
                    is_during_opto=0;
                    this_opto_start=-1;
                    for opto=1:size(all_opto,2)
                        this_start=all_opto(1,opto);
                        this_end=all_opto(2,opto);
                        if this_spike(1,1)>=this_start && this_spike(1,1)<=this_end
                            is_during_opto=1;
                            this_opto_start=this_start;
                            break
                        end
                    end
                    if is_during_opto==1
                        this_chn_spikes(spike,end-1)=1;
                        this_chn_spikes(spike,end)=this_spike(1,1)-this_opto_start;
                    elseif is_during_opto==0
                        if isa(obj.Opto_info,'opto_description')
                            this_chn_spikes(spike,end)=rem(this_spike(1,1),opto_cycle);
                        end
                    end
                end
                this_chn_spikes(:,1:3)=this_chn_spikes(:,1:3)/fs;
                if isa(obj.Opto_info,'opto_description')
                    this_chn_spikes(:,6)=this_chn_spikes(:,6)/fs;
                end
                all_spike_opto.(this_chn_name)=this_chn_spikes;
            end
        end
        
        function all_opto_spike=if_there_is_spike_each_opto(obj,combined_peak_struct_filt,time_range)

            all_opto=obj.generate_all_opto_timing();
            
            %append a row in all_opto
            all_opto_master=[all_opto;zeros(1,size(all_opto,2))];
            all_opto_spike=struct();
            
            chn_names=fieldnames(combined_peak_struct_filt);
            for chn=1:size(chn_names,1)
                this_chn_name=char(chn_names(chn,1));
                all_opto_spike.(this_chn_name)=[];
                
                all_opto=all_opto_master;
                this_chn_spikes=combined_peak_struct_filt.(this_chn_name);
                for opto=1:size(all_opto,2)
                    this_start=all_opto(1,opto);
                    this_end=all_opto(2,opto);
                    %loop through spikes
                    spike_count=0;
                    for spike=1:size(this_chn_spikes,1)
                        this_spike=this_chn_spikes(spike,:);

                        if this_spike(1,3)>this_start && this_spike(1,3)<this_end
                            spike_count=spike_count+1;
                        end
                    end
                    all_opto(3,opto)=spike_count;
                end
                all_opto=obj.filter_opto_sei_timing(all_opto,time_range);
                all_opto_spike.(this_chn_name)=all_opto;
            end
        end
        
        function [peaks_deflec_time,peak_time_height]=find_peaks_all_channels(obj,time_range)
            % peaks_deflec_time and peak_time_height are converted back to
            % absolute time instead of relative time from a selected period
            peaks_deflec_time=struct();
            peak_time_height=struct();
            fs=obj.Recording_info.Sampling_frequeny;
            [sliced_struct,starting_ind]=obj.slice_out_data_wanted(time_range);
            [combined_data,chn_seq]=obj.combine_data_from_struct_2_mat(sliced_struct);
%             
%             figure
            for chn=1:size(combined_data,1)
                this_chn_name=chn_seq{chn};
                this_data=combined_data(chn,:);
                [all_peaks_deflec,~,peaks_matrix]=detect_peak_first_deflection(this_data',fs);
                
                
                
%                 x_axis=1/fs:1/fs:(size(combined_data,2)/fs);
%                 eval(strcat('ax',num2str(chn),'=subplot(3,1,chn);'))
%                 hold on
%                 data_this=combined_data(chn,:);
%                 plot(x_axis,data_this)
%                 plot(all_peaks_deflec(:,1)./fs,zeros(length(all_peaks_deflec(:,1)),1),'*r')
%                 plot(peaks_matrix(:,1)./fs,peaks_matrix(:,2),'og')
%                 title(this_chn_name)
% 
                % compensate for slicing
                all_peaks_deflec=all_peaks_deflec+starting_ind;
                peaks_matrix(:,1)=peaks_matrix(:,1)+starting_ind;
                peaks_deflec_time.(this_chn_name)=all_peaks_deflec;
                peak_time_height.(this_chn_name)=peaks_matrix;
            end
%             linkaxes([ax1,ax2,ax3],'x')
%             [peaks_deflec_time,peak_time_height]=detect_peaks_all_3_channels(obj.Recording_data,fs);
        end
        
        function combined_peak_struct=combine_start_and_height(obj,peaks_deflec_time,peak_time_height)
            %combine peak_start_end and peak_height lists and take out
            %ambiguous peaks that has a start with no height or has height
            %and no start
            peaks_deflec_time=obj.filter_deflect_for_overlap(peaks_deflec_time);
            combined_peak_struct=struct();
            chn_names=fieldnames(peaks_deflec_time);
            for chn=1:size(chn_names,1)
                this_chn_name=char(chn_names(chn,1));
                deflect_this=peaks_deflec_time.(this_chn_name);
                height_this=peak_time_height.(this_chn_name);
                combined_peak_struct.(this_chn_name)=[];
                for peak=1:size(deflect_this,1)
                    peak_start=deflect_this(peak,1);
                    peak_dur=deflect_this(peak,2)-peak_start;
                    all_diff_this=height_this(:,1)-peak_start;
                    % find diff less than duration
                    selected_peaks=find(all_diff_this>0 & all_diff_this<peak_dur);
                    if size(selected_peaks,1)==1
                        this_peak_info=[deflect_this(peak,:),height_this(selected_peaks,:)];
                        combined_peak_struct.(this_chn_name)=[combined_peak_struct.(this_chn_name);this_peak_info];
                    elseif size(selected_peaks,1)>1
                        this_peak_info=[deflect_this(peak,:),max(height_this(selected_peaks,:))];
                        combined_peak_struct.(this_chn_name)=[combined_peak_struct.(this_chn_name);this_peak_info];
                    else
                        continue
                    end
                        
                end
            end
        end
        
        function filtered_deflec=filter_deflect_for_overlap(obj,peaks_deflec_time)
            filtered_deflec=struct();
            chn_names=fieldnames(peaks_deflec_time);
            for chn=1:size(chn_names,1)
                this_chn_name=char(chn_names(chn,1));
                deflect_this=peaks_deflec_time.(this_chn_name);
                filtered_deflec.(this_chn_name)=[];
                pre_start=0;
                pre_end=0;
                for peak=1:size(deflect_this,1)
                    this_start=deflect_this(peak,1);
                    this_end=deflect_this(peak,2);
                    
                    if (this_start>pre_start && this_start<pre_end) && this_end>pre_end
                        mid_point=round((this_start+pre_end)/2);
                        filtered_deflec.(this_chn_name)(end,2)=mid_point-1;
                        filtered_deflec.(this_chn_name)=[filtered_deflec.(this_chn_name);deflect_this(peak,:)];
                        filtered_deflec.(this_chn_name)(end,1)=mid_point+1;
                    elseif (this_start>pre_start && this_start<pre_end) && this_end<pre_end
                        continue
                    else
                        filtered_deflec.(this_chn_name)=[filtered_deflec.(this_chn_name);deflect_this(peak,:)];
                    end
                    pre_start=this_start;
                    pre_end=this_end;
                end
            end
        end
        
        function combined_peak_struct_filt=remove_spikes_during_ictal(obj,combined_peak_struct)
            combined_peak_struct_filt=struct();
            [all_on_off,chn_names]=obj.find_all_sei_onsets_and_ends();
            chn_names=fieldnames(combined_peak_struct);
            for chn=1:size(chn_names,1)
                this_chn_name=char(chn_names(chn,1));
                this_chn_data=combined_peak_struct.(this_chn_name);
                combined_peak_struct_filt.(this_chn_name)=[];
                for peak=1:size(this_chn_data,1)
                    this_peak_start=this_chn_data(peak,1);
                    this_peak_end=this_chn_data(peak,2);
                    
                    is_during=0;
                    for sei=1:size(all_on_off,2)
                        sei_start=min(all_on_off(1:end-1,sei));
                        sei_end=all_on_off(end,sei);
                        if (this_peak_start>=sei_start && this_peak_start<=sei_end) || (this_peak_end>=sei_start && this_peak_end<=sei_end)
                            is_during=1;
                            break
                        else
                            continue
                        end
                    end
                    
                    if is_during==0
                        combined_peak_struct_filt.(this_chn_name)=[combined_peak_struct_filt.(this_chn_name);this_chn_data(peak,:)];
                    end
                end
            end  
        end

        function interictal_rate_struct=interictal_rate_opto_noopto(obj,time_range,if_opto,include_off)
            % return a struct with the field name indicating the channels
            % while the number in each field indicating interictal rate in
            % terms of num of interictal per second
            fs=obj.Recording_info.Sampling_frequeny;
            combined_peak_struct_filt=obj.find_peak_combine_organized(time_range,if_opto,include_off);
            % find out num of spike each chn
            num_interictal=struct();
            fields=fieldnames(combined_peak_struct_filt);
            for field=1:length(fields)
                this_field_name=fields{field};
                this_field=combined_peak_struct_filt.(this_field_name);
                num_interictal.(this_field_name)=size(this_field,1);
            end
            sei_rate=struct();
            if if_opto==1
                total_opto_time=obj.total_opto_time(time_range,include_off);
                for field=1:length(fields)
                    this_field_name=fields{field};
                    this_field=num_interictal.(this_field_name);
                    sei_rate.(this_field_name)=this_field/total_opto_time;
                    
                end
                
            elseif if_opto==0
                total_opto_time=obj.total_opto_time(time_range,1);
                total_time_range=(time_range(2)-time_range(1))/fs;
                total_time_baseline=total_time_range-total_opto_time;
                for field=1:length(fields)
                    this_field_name=fields{field};
                    this_field=num_interictal.(this_field_name);
                    sei_rate.(this_field_name)=this_field/total_time_baseline;
                end
            end
            interictal_rate_struct=sei_rate;
        end
        
        function [onset_mat,onset_seq_cell,chn_seq]=find_out_spike_onset(obj,combined_peak_struct_filt,ref_chn_str,other_chn_seq)
            fields=fieldnames(combined_peak_struct_filt);
            
            % self check for channel name validity
            validity=1;
            for field=1:length(other_chn_seq)
                this_str=other_chn_seq{field};
                if any(contains(fields,this_str))
                    validity=1;
                else
                    validity=0;
                    break
                end
            end
            if ~any(contains(fields,ref_chn_str)) || validity==0
                onset_mat=[];
                disp('There is a problem in channel sequence or reference channel');
                return
            end
            
            
            ref_chn=combined_peak_struct_filt.(ref_chn_str);
            if isempty(ref_chn)
                disp('there is no spike in the ref region. please verify manually')
                onset_mat=[];
                onset_seq_cell=[];
                chn_seq=[];
                return
            end
            ref_onsets=ref_chn(:,1);
            
            combined_onsets=[];
            combined_onsets=[combined_onsets,ref_onsets];
            for field=1:length(other_chn_seq)
                this_field_name=other_chn_seq{field};
                if strcmp(this_field_name,ref_chn_str)==1
                    disp('There is a problem in channel sequence');
                    onset_mat=[];
                    return
                end
                
                this_field=combined_peak_struct_filt.(this_field_name);
                % check for if no spike was detected in one channel
                if isempty(this_field)
                    disp('there is no spike in this file. please verify manually')
                    onset_mat=[];
                    onset_seq_cell=[];
                    chn_seq=[];
                    return
                end
                this_onsets=this_field(:,1);
                diff_matrix=obj.find_each_nearest_from_other_list(ref_onsets,this_onsets);
                combined_onsets=[combined_onsets,diff_matrix(:,2)];
            end
            threshold_time=2;%s
            onset_mat=obj.filter_onset_diff_matrix(combined_onsets,threshold_time);
            
            
            %generate chn sequence
            chn_seq=[{ref_chn_str},other_chn_seq];
            onset_seq_cell={};
            for row=1:size(onset_mat,1)
                this_row=onset_mat(row,:);
                [~,idx_row] = sort(this_row);
                this_row_seq={};
                for id=idx_row
                    this_name=chn_seq(id);
                    this_row_seq=[this_row_seq,this_name];
                end
                onset_seq_cell=[onset_seq_cell;this_row_seq];
            end
            
            if isempty(onset_mat)
                onset_mat=[];
            else
                %generate delay between chns
                ref_col=onset_mat(:,1);
                for col=2:size(onset_mat,2)
                    this_col=onset_mat(:,col);
                    diff_chn=this_col-ref_col;
                    onset_mat=[onset_mat,diff_chn];
                end
            end
        end
        
        function spike_together_per=percent_spike_occur_together(obj,combined_peak_struct_filt,onset_mat)
            
            % find out the proportion of spikes happen together.
            % spike_together_per is a struct
            spike_together_per=struct();
            fields=fieldnames(combined_peak_struct_filt);
            num_together=size(onset_mat,1);
            for field=1:length(fields)
                this_field_name=fields{field};
                this_field=combined_peak_struct_filt.(this_field_name);
                num_this=size(this_field,1);
                this_proportion=num_together/num_this;
                spike_together_per.(this_field_name)=this_proportion;
            end
        end
        
        %percent onset from one channel
        %delay when onset from one channel
        
        function [all_EEG,chn_names]=interictal_triggered_average_EEG(obj,time_range,timeperiod)
            % all_EEG stores ictal triggered EEG of all three channels. the
            % tird dimension corresponds to channel names. 1st dimension is
            % each data
            include_off=0;
            
            all_EEG=[];
            fs=obj.Recording_info.Sampling_frequeny;
            combined_peak_struct_filt=obj.find_peak_combine_organized(time_range);
            final_mat=find_spikes_during_opto(combined_peak_struct_filt,include_off);
            
            [sliced_struct,starting_ind]=obj.slice_out_data_wanted(time_range);
            [combined_data,chn_seq]=obj.combine_data_from_struct_2_mat(sliced_struct);
            
            if isempty(final_mat)
                chn_names={};
                return
            end
            for sei=1:size(final_mat,2)
                this_sei_on=final_mat(1,sei);
                periof_start=this_sei_on-timeperiod*fs;
                interested_period=combined_data(:,periof_start-starting_ind:this_sei_on-1-starting_ind);
                all_EEG(sei,:,:)=interested_period';
                
            end
            chn_names=names_seq;
        end
        
        function per_interictal=interictal_over_time(obj,bin_size,time_range)
            % bin_size in terms of 
            % bin_size in terms of s
            % convert bin_size to loc
            per_interictal=struct();
            fs=obj.Recording_info.Sampling_frequeny;
            bin_size_loc=bin_size*fs;
            time_len=time_range(2)-time_range(1);
            num_bins=fix(time_len/bin_size_loc);
            
            combined_peak_struct_filt=obj.find_peak_combine_organized(time_range);
            chn_names=fieldnames(obj.Recording_data);
            for chn=1:length(chn_names)
                rhis_chn_per=[];
                this_chn=chn_names{chn};
                this_data=combined_peak_struct_filt.(this_chn);
                for bin=1:num_bins
                    this_bin_count=0;
                    this_bin_start=time_range(1)+(bin-1)*bin_size_loc;
                    this_bin_end=this_bin_start+bin_size_loc;
                    for spike=1:size(this_data,1)
                        this_on=this_data(spike,1);
                        if this_on>=this_bin_start && this_on<this_bin_end
                            this_bin_count=this_bin_count+1;
                        end
                    end
                    rhis_chn_per=[rhis_chn_per,this_bin_count];
                end
                per_interictal.(this_chn)=rhis_chn_per;
            end
        end
        
        function peak_refrac=histogram_refractory_per(obj,time_range,if_opto,include_off)
            combined_peak_struct_filt=obj.find_peak_combine_organized(time_range,if_opto,include_off);
            chn_names=fieldnames(obj.Recording_data);
            fs=obj.Recording_info.Sampling_frequeny;
            if include_off==1
                cut_off=obj.Opto_info.Time_per_cycle;%s
            elseif include_off==0
                cut_off=obj.Opto_info.On_time_one_cycle;%s
            end
            peak_refrac={};
            for chn=1:length(chn_names)
                this_chn_name=chn_names{chn};
                this_chn_data=combined_peak_struct_filt.(this_chn_name);
                this_peak_data=this_chn_data(:,3);
                refrac_this=[];
                for peak=1:length(this_peak_data)
                    this_peak=this_peak_data(peak);
                    all_peak_diff=this_peak_data-peak;
                    filtered_diff_ind=find(all_peak_diff<=cut_off);
                    peak_diff_keep=all_peak_diff(filtered_diff_ind);
                    peak_diff_keep=peak_diff_keep(peak_diff_keep>0);
                    refrac_this=[refrac_this;peak_diff_keep];
                end
                peak_refrac.(this_chn_name)=refrac_this;
            end
        end
        

        %% methods on visualization
        function plot_range_of_pieces(obj,time_range,plot_opto,plot_seizure,plot_interictal,chn)
            [sliced_struct,starting_ind]=obj.slice_out_data_wanted(time_range);
            [combined_data,chn_seq]=obj.combine_data_from_struct_2_mat(sliced_struct);
            
            fs=obj.Recording_info.Sampling_frequeny;
            
            % change this to a for loop
            figure
            hold on
            x_axis=1/fs:1/fs:(size(combined_data,2)/fs);
            if nargin==5
                nchm=size(combined_data,1);
                for num_chn=1:nchm
                    eval(strcat('ax',num2str(num_chn),'=subplot(',num2str(nchm),',1,',num2str(num_chn),');'))
                    
                    data_this=combined_data(num_chn,:);
                    plot(x_axis,data_this)
                    if plot_opto==1
                        obj.plot_all_opto(time_range,starting_ind,max(data_this))
                    end
                    if plot_seizure==1
                        obj.plot_seizures(time_range,starting_ind,min(data_this),chn_seq{num_chn,1})
                    end
                    if plot_interictal==1
                        obj.plot_interictal(time_range,starting_ind,chn_seq{num_chn,1})
                    end
                    plot_tags(obj.Recording_info.ABF_info)
                    title(chn_seq{num_chn,1})
                end
                
                link_str='[';
                for num_chn=1:nchm
                    link_str=strcat(link_str,strcat('ax',num2str(num_chn)));
                    if num_chn~=nchm
                        link_str=strcat(link_str,',');
                    else
                        link_str=strcat(link_str,']');
                    end
                end

                % plot tags

                linkaxes(eval(link_str),'x')
            
            elseif nargin==6
                chn_ind=find(strcmp(chn_seq,chn));
                hold on
                data_this=combined_data(chn_ind,:);
                plot(x_axis,data_this)
                if plot_opto==1
                    obj.plot_all_opto(time_range,starting_ind,max(data_this))
                end
                if plot_seizure==1
                    obj.plot_seizures(time_range,starting_ind,min(data_this),chn_seq{chn_ind,1})
                end
                if plot_interictal==1
                    obj.plot_interictal(time_range,starting_ind,chn_seq{chn_ind,1})
                end
                plot_tags(obj.Recording_info.ABF_info)
                title(chn_seq{chn_ind,1})
                
            end
        end

        
        function plot_seizures(obj,time_range,starting_ind,min_data,chn)
            %select for opto within the selected data range, mark opto as
            %the highest point of the trace
            [all_sei,chn_names]=obj.find_all_sei_onset_end_piece_range(time_range);
            index = find(strcmp(chn_names, chn));
            %convert to seconds
            fs=obj.Recording_info.Sampling_frequeny;
            
            all_sei=(all_sei-starting_ind)./fs;
            %plot opto as lines
            for sei=1:size(all_sei,2)
                plot(all_sei(index,sei),min_data,'*r')
                plot(all_sei(end,sei),min_data,'or')
            end
        end
        
        function plot_interictal(obj,time_range,starting_ind,chn_name)
            fs=obj.Recording_info.Sampling_frequeny;
            combined_peak_struct_filt=obj.find_peak_combine_organized(time_range);
            
            filtered_peak_start=combined_peak_struct_filt.(chn_name);
            if isempty(filtered_peak_start)
                return
            end
            filtered_peak_start(:,1:3)=filtered_peak_start(:,1:3)-starting_ind;
            %plot start as red
            plot(filtered_peak_start(:,1)./fs,zeros(size(filtered_peak_start,1),1),'*g')
            plot(filtered_peak_start(:,2)./fs,zeros(size(filtered_peak_start,1),1),'og')
            
            plot(filtered_peak_start(:,3)./fs,filtered_peak_start(:,4),'+g')
            
        end
        
        function plot_experiment_protocol(obj,time_range,plot_drug,plot_opto,plot_opto_protocol,plot_single_opto)
            fs=obj.Recording_info.Sampling_frequeny;
            time_range=time_range/1000;%convert to s;
            max_time=time_range(2);%convert to s
            normalization_factor=0.8/max_time;
            constant_factor=0.1;
            figure
            
            % plot main plot
            baseline_pos_whole=0.2;
            x_axis=annotation('arrow',[0.1,0.9],[baseline_pos_whole,baseline_pos_whole]);
            x_axis.LineWidth=4;
            
            % calibration bar for 30min
            bar_length=30*60*normalization_factor;
            bar_x=[0.9-bar_length,0.9];
            bar_y=[baseline_pos_whole-0.02,baseline_pos_whole-0.02];
            calibration_main=annotation('line',bar_x,bar_y);
            calibration_text=annotation('textbox',[bar_x(1),bar_y(1)-0.04,0.1,0.03],'string','30 min');
            calibration_text.EdgeColor='none';
            
            %plot drugs
            if plot_drug==1 && iscell(obj.Pharmacology_info)
                %normalize drug time
                drug_arrow_y=[baseline_pos_whole-0.12,baseline_pos_whole-0.07];
                drug_info=obj.Pharmacology_info;
                for drug=1:size(drug_info,1)
                    this_drug_name=drug_info{drug,1};
                    this_drug_time=drug_info{drug,2};
                    if this_drug_time>=time_range(1) && this_drug_time<=time_range(2)
                        drug_time_norm=(this_drug_time-time_range(1))*normalization_factor+constant_factor;
                        this_drug=annotation('textarrow',[drug_time_norm,drug_time_norm],drug_arrow_y,'String',this_drug_name);
                    end
                end
            end
            
            %plot opto
            if plot_opto==1 && isa(obj.Opto_info,'opto_description')
                opto_line_y=[baseline_pos_whole+0.02,baseline_pos_whole+0.02];
                all_opto_loc=obj.generate_all_opto_timing(time_range*1000);%convert back to ms
                all_opto=((all_opto_loc./fs)-time_range(1))*normalization_factor+constant_factor;
                for opto=1:size(all_opto,2)
                    this_opto=all_opto(:,opto);
                    this_opto=annotation('line',this_opto',opto_line_y);
                    this_opto.Color='blue';
                    this_opto.LineWidth=10;
                end
            end
            
            
            %plot a separate pannel for opto protocol
            if plot_opto_protocol==1 && isa(obj.Opto_info,'opto_description')
                
%                 separation1=annotation('line',,opto_line_y);
                
                baseline_pos_opto=0.5;% adjust according to main figure
                
                x_axis_opto=annotation('arrow',[0.1,0.9],[baseline_pos_opto,baseline_pos_opto]);
                x_axis_opto.LineWidth=4;
                
                
                all_opto_loc=obj.generate_all_opto_timing(time_range*1000);%convert back to ms
                num_cycles=obj.Opto_info.Num_cycles;
                one_round_on_off=all_opto_loc(:,1:num_cycles);
                this_end=(one_round_on_off(end,end)-one_round_on_off(1,1))/fs;
                this_norm_factor=0.6/this_end;
                this_constant_factor=0.2;
                
                all_opto=((one_round_on_off./fs)-one_round_on_off(1,1)/fs)*this_norm_factor+this_constant_factor;
                opto_line_y_opto=[baseline_pos_opto+0.02,baseline_pos_opto+0.02];
                for opto=1:size(all_opto,2)
                    this_opto=all_opto(:,opto);
                    this_opto=annotation('line',this_opto',opto_line_y_opto);
                    this_opto.Color='blue';
                    this_opto.LineWidth=20;
                end
                
                %calibration bar
                bar_length=30*this_norm_factor;
                bar_x=[0.9-bar_length,0.9];
                bar_y=[baseline_pos_opto-0.02,baseline_pos_opto-0.02];
                calibration_opto=annotation('line',bar_x,bar_y);
                calibration_text=annotation('textbox',[bar_x(1),bar_y(1)-0.04,0.1,0.03],'string','30 s');
                calibration_text.EdgeColor='none';
            end
            
            if plot_single_opto==1 && isa(obj.Opto_info,'opto_description')
                baseline_sin_opto=0.8;% adjust according to main figure
                
                x_axis_opto=annotation('arrow',[0.1,0.9],[baseline_sin_opto,baseline_sin_opto]);
                x_axis_opto.LineWidth=4;
                
                time_one_pulse=obj.Opto_info.One_pulse_on_time;
                opto_freq=obj.Opto_info.Frequency;
                opto_len=obj.Opto_info.On_time_one_cycle;
                opto_len_ms=opto_len*1000;
                num_pulses=opto_freq*opto_len;
                this_norm_factor=0.6/opto_len_ms;% in ms
                this_constant_factor=0.2;
                
                for pulse=1:num_pulses
                    this_start=(pulse-1)*(opto_len_ms/num_pulses);
                    this_end=this_start+time_one_pulse;
                    x_opto=[this_start,this_end];
                    x_opto=x_opto*this_norm_factor+this_constant_factor;
                    y_opto=[baseline_sin_opto+0.02,baseline_sin_opto+0.02];
                    this_opto=annotation('line',x_opto,y_opto);
                    this_opto.Color='blue';
                    this_opto.LineWidth=20;
                end
                
                %calibration bar
                bar_length=1000*this_norm_factor;
                bar_x=[0.9-bar_length,0.9];
                bar_y=[baseline_sin_opto-0.02,baseline_sin_opto-0.02];
                calibration_sin_opto=annotation('line',bar_x,bar_y);
                calibration_sin_text=annotation('textbox',[bar_x(1),bar_y(1)-0.04,0.1,0.03],'string','1 s');
                calibration_sin_text.EdgeColor='none';
            end

        end
        
        function plot_ictal(obj,ictal_num,plot_opto)
            [all_on_off,chn_names]=obj.find_all_sei_onsets_and_ends();
            this_on_off=all_on_off(:,ictal_num);
            fs=obj.Recording_info.Sampling_frequeny;
            
            this_sei_on=min(this_on_off);
            this_sei_end=max(this_on_off);
            
            n_chns=length(chn_names);
            % check if this seizure overlap with opto
            [if_duting_opto,opto_timing]=obj.check_if_time_range_during_opto([this_sei_on-(50*fs),this_sei_end+(50*fs)]);
            
            
            figure
            for chn=1:n_chns
                subplot(n_chns,1,chn)
                hold on
                this_chn_name=chn_names{chn};
                this_chn_all=obj.Recording_data.(this_chn_name);
                this_chn_data=this_chn_all(this_sei_on-(50*fs):this_sei_end+(50*fs));
                x_axis=1/fs:1/fs:length(this_chn_data)/fs;
                plot(x_axis,this_chn_data)
                % plot onset and end
                this_chn_on=this_on_off(chn,1);
                this_on=(this_chn_on-this_sei_on)/fs+50;
                this_end=length(this_chn_data)/fs-50;
                max_data=max(this_chn_data);
                min_data=min(this_chn_data);
                plot([this_on,this_on],[max_data,min_data],'r')
                plot([this_end,this_end],[max_data,min_data],'r')
                
                if if_duting_opto==1 && plot_opto==1
                    for n_op=1:size(opto_timing,2)
                        this_opto=(opto_timing(:,n_op)-(this_sei_on-(50*fs)))/fs;
                        plot(this_opto',[max_data,max_data],'g')
                    end
                end
            end
        end

        function plot_power_spectrum(obj,time_range)
            [sliced_struct,starting_ind]=obj.slice_out_data_wanted(time_range);
            [combined_data,chn_seq]=obj.combine_data_from_struct_2_mat(sliced_struct);
            
            fs=obj.Recording_info.Sampling_frequeny;
            
            figure
            hold on
            n_chn=size(combined_data,1);
            for chns=1:n_chn
                this_data=combined_data(chns,:);
                ax=subplot(n_chn,1,chns);
%                 pspectrum(this_data,fs,'spectrogram','FrequencyLimits',[1 40],'TimeResolution',1.5)
                draw_power_spectrum(ax,this_data',fs)
                this_chn_name=chn_seq{chns,1};
                title(this_chn_name)
            end
        end
        
        %% helper functions
        function filtered_list=filter_opto_sei_timing(obj,list_start,threshold)
            %filter list only keeping the cols with the first row bigger
            %than the threshold(1) and smaller than threshold(2)
            filtered_list=[];
            for col_num=1:size(list_start,2)
                if list_start(1,col_num)>threshold(1) && list_start(1,col_num)<threshold(2)
                    filtered_list=[filtered_list,list_start(:,col_num)];
                end
            end
        end
        
        function [mat_data,chn_seq]=combine_data_from_struct_2_mat(obj,struct_data)
            chn_seq=fieldnames(struct_data);
            
            combined_data=[];
            for chn_num=1:length(chn_seq)
                this_chn=chn_seq{chn_num};
                this_data=struct_data.(this_chn);
                combined_data=[combined_data;this_data'];
            end
            mat_data=combined_data;
        end
        
        function seq_mat=find_sequence_list(obj,list_num)
            %for loop on col,list must be row
            seq_mat=[];
            for cols=1:size(list_num,2)
                col_one=list_num(:,cols);
                col_seq=zeros(length(col_one),1);
                [~,i]=sort(col_one);
                for a=1:length(col_one)
                    col_seq(i(a))=a;
                end
                seq_mat=[seq_mat,col_seq];
            end
        end
        
        function [arranged_mat,new_seq]=arrange_sei_onset_according_to_seq(obj,onset_mat,chn_seq,seq_wanted)
            arranged_mat=[];
            new_seq=seq_wanted;
            for chn=1:length(seq_wanted)
                this_wanted=seq_wanted{chn};
                Index = find(contains(chn_seq,this_wanted));
                this_row=onset_mat(Index,:);
                arranged_mat=[arranged_mat;this_row];
            end
        end
        
        function diff_matrix=find_each_nearest_from_other_list(obj,ref_list,peak_deflec_chn2)%the first one the reference channel
            if size(ref_list,1)==0 || size(peak_deflec_chn2,1)==0
                diff_matrix=[];
                return
            end
            %reference channel means both channel will be compared to EC
            onset_chn1=ref_list;
            onset_chn2=peak_deflec_chn2;

            diff_matrix=[];

            for num_peak=1:size(onset_chn1,1)
                this_peak=onset_chn1(num_peak);
                diff_2vec=onset_chn2-this_peak;
                abs_diff=abs(diff_2vec);
                min_diff=min(abs_diff);
                loc_min_diff=find(abs_diff==min_diff);
                try
                    this_two=[this_peak,onset_chn2(loc_min_diff(1,1))];
                catch
                    disp(' ')
                end
                diff_matrix=[diff_matrix;this_two];
            end
        end
        
        function filtered_diff_matrix_3=filter_onset_diff_matrix(obj,diff_matrix_3,threshold_time)
            % filter with a time threshold between channels
            % first col of diff_matrix_3 must be the ref chn
            % threshold_time is in terms of seconds
            filtered_diff_matrix_3=[];
            threshold_loc=threshold_time;
            for spike=1:size(diff_matrix_3,1)
                this_row=diff_matrix_3(spike,:);
                ref_peak=this_row(1,1);
                validity_row=1;
                for col=2:length(this_row)
                    this_num=this_row(col);
                    this_diff=abs(this_num-ref_peak);
                    if this_diff>threshold_loc
                        validity_row=0;
                        break
                    end
                end
                if validity_row==1
                    filtered_diff_matrix_3=[filtered_diff_matrix_3;diff_matrix_3(spike,:)];
                elseif validity_row==0
                    continue
                end
            end
        end
        
        function [if_duting_opto,opto_timing]=check_if_time_range_during_opto(obj,time_range_checking)
            % time range format [start,end]. If this over lap with opto,
            % opto timing will be returned.
            
            all_opto=obj.generate_all_opto_timing();
            [if_duting_opto,opto_timing,~]=obj.check_if_time_range_during_another(time_range_checking,all_opto);
        end
        
        function [if_overlap,overlap_pos_per,overlapped_time]=check_if_time_range_during_another(obj,time_range_checking,another_ranges)
            overlap_pos_per=[];
            if_overlap=[];
            overlapped_time=[];
            for opto=1:size(another_ranges,2)
                this_opto=another_ranges(:,opto);
                if_overlap_this=0;
                if (time_range_checking(1)>this_opto(1) && time_range_checking(1)<this_opto(2)) || (time_range_checking(2)>this_opto(1) && time_range_checking(2)<this_opto(2)) || (this_opto(1)>time_range_checking(1) && this_opto(1)<time_range_checking(2))
                    overlap_pos_per=[overlap_pos_per,this_opto];
                    if_overlap_this=1;
                end
                if (time_range_checking(1)>this_opto(1) && time_range_checking(1)<this_opto(2)) && time_range_checking(2)<this_opto(2)
                    thisolp=[time_range_checking(1);time_range_checking(2)];
                    overlapped_time=[overlapped_time,thisolp];
                elseif (time_range_checking(1)>this_opto(1) && time_range_checking(1)<this_opto(2)) && time_range_checking(2)>this_opto(2)
                    thisolp=[time_range_checking(1);this_opto(2)];
                    overlapped_time=[overlapped_time,thisolp];
                elseif (time_range_checking(2)>this_opto(1) && time_range_checking(2)<this_opto(2)) && time_range_checking(1)<this_opto(1)
                    thisolp=[this_opto(1);time_range_checking(2)];
                    overlapped_time=[overlapped_time,thisolp];

                elseif (this_opto(1)>time_range_checking(1) && this_opto(1)<time_range_checking(2))
                    thisolp=[this_opto(1);this_opto(2)];
                    overlapped_time=[overlapped_time,thisolp];
                end
                if_overlap=[if_overlap,if_overlap_this];
            end

        end


        
    end
end


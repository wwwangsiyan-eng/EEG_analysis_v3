% next step: 1 find the best baseline 2 if spike is very long

function peaks_matrix=detect_peak_first_deflection(data,baseline_section,fs,threshold_times_std,min_peak_dist)
all_peaks_loc=[];
threshold_times_std=3;
spike_freq=10;
while spike_freq>1
    [peaks_matrix,adjusted_data]=SignalProcessing.detect_all_peaks_abs(data,threshold_times_std,fs);
    
    time=length(data)/fs;
    spike_freq=size(peaks_matrix,1)/time;
    threshold_times_std=threshold_times_std+0.2;
end

% figure
% hold on
% plot(adjusted_data)
% plot(peaks_matrix(:,1),peaks_matrix(:,2),'*r')
    
for peak=1:size(peaks_matrix,1)
    this_peak_ind=peaks_matrix(peak,1);
    
    if this_peak_ind<=2*fs || length(data)-this_peak_ind<=4*fs
        continue
    end
    period_before=2*fs;
    period_after=5*fs;
    try
        this_peak=adjusted_data(this_peak_ind-period_before:this_peak_ind+period_after-1);
    catch
        continue
    end
%     a=1;
    downsampled=this_peak;%=filter(b,a
%     b=zeros(1,0.1*fs)+3/4;,this_peak);
    abs_this_peak=abs(downsampled);
    differentiated=gradient(abs_this_peak);
    interval=0.15*fs;
    peak_ind=period_before;
    threshold_slope=3;
    grace_period_len=100;
    [onset_loc,end_loc]=deal_with_one_spike(downsampled,fs,interval,peak_ind,threshold_slope,grace_period_len);
    
    
    %search for threshold
%     if isempty(onset_loc)
%         figure
%         plot(this_peak)
%         figure
%         plot(downsampled)
%         continue
%     end


    area_threshold=20;
    done=0;
    while done==0 && area_threshold>1
        [peak_start,peak_end]=search_from_both_side(differentiated,abs_this_peak,fs,area_threshold);
        if peak_start==-1 || peak_start>2*fs || peak_end<2*fs
            area_threshold=area_threshold-2;
        else
            done=1;
        end
    end
    if peak_start==-1 && isempty(onset_loc)
        continue
    elseif peak_start~=-1 && ~isempty(onset_loc) && peak_start-onset_loc>0 && peak_start<period_before
        peak_start=peak_start;
    elseif ~isempty(onset_loc)
        peak_start=onset_loc;
    end
    
    if peak_end==-1 && isempty(end_loc)
        continue
    elseif peak_end~=-1 && ~isempty(end_loc) && peak_end-end_loc<0 && peak_end>period_before
        peak_end=peak_end;
    elseif ~isempty(end_loc) && end_loc-period_before<interval
        peak_end=peak_end;
    elseif ~isempty(end_loc)
        peak_end=end_loc;
    end
    %add 8000 to compensate for phase shift introduced by moving average
    %filter
    this_peak_loc=[this_peak_ind-(0.2*fs-peak_start)-1.9*fs,this_peak_ind+(peak_end-0.2*fs)-1.9*fs];

    all_peaks_loc=[all_peaks_loc;this_peak_loc];

    
%figure to check every single peak    
%     figure
%     subplot(2,1,1)
%     hold on
%     plot(abs(downsampled))
%     plot([peak_start,peak_start],[0,50])
%     plot([peak_end,peak_end],[0,50])
%     subplot(2,1,2)
%     hold on
%     x=1/5000:1/5000:length(this_peak)/5000;
%     plot(x,this_peak)
%     plot([0,1000/1000],[0,0])
%     plot([peak_start/5000,peak_start/5000],[-0.3,0.3])
%     plot([peak_end/5000,peak_end/5000],[-0.3,0.3])
%     a=1;
    
end


end

%%
function [peak_on,peak_off]=deal_with_one_spike(smooth_peak,fs,interval,peak_ind,threshold_slope,grace_period_len)
% a=1;
% b=zeros(1,1*fs)+1/4;
% smooth_peak=filter(b,a,this_peak);

%establish baseline
all_slps_low=[];
for a=1:1*fs
    %one from the beginning
    start_int=0+a;
    slope=find_slope(smooth_peak,start_int,interval);
    all_slps_low=[all_slps_low,slope];
    
    start_int=length(smooth_peak)-interval-a;
    slope=find_slope(smooth_peak,start_int,interval);
    all_slps_low=[all_slps_low,slope];
end

mean_slp=mean(all_slps_low);
std_slp=std(all_slps_low);

peak_on=find_slope_change_onset(smooth_peak,peak_ind,mean_slp,std_slp,interval,threshold_slope,grace_period_len);
peak_off=find_slope_change_end(smooth_peak,peak_ind,mean_slp,std_slp,interval,threshold_slope,grace_period_len);

% figure
% hold on
% plot(smooth_peak)
% if ~isempty(onset_loc)
%     plot([onset_loc,onset_loc],[-1,1])
% end
end

function slope=find_slope(this_peak,start_int,interval)
end_ind=start_int+interval;
start_num=this_peak(start_int);
end_num=this_peak(end_ind);
slope=abs(end_num-start_num);
end

function peak_on=find_slope_change_onset(this_peak,peak_ind,mean_slp,std_slp,interval,threshold,grace_period_len)
search_threshold=mean_slp+threshold*std_slp;
start_int=peak_ind-interval;
continue_search=1;
while continue_search==1 && start_int>1
    this_slope=find_slope(this_peak,start_int,interval);
    if this_slope<search_threshold
        reject=0;
        for rounds=1:grace_period_len
            this_start_ind=start_int-rounds;
            check_slope=find_slope(this_peak,this_start_ind,interval);
            if check_slope>search_threshold
                reject=1;
                break
            end
        end
        if reject==1
            continue_search=1;
            start_int=start_int-1;
        elseif reject==0
            peak_on=start_int+interval;
            continue_search=0;
        end
    else
        continue_search=1;
        start_int=start_int-1;
    end
end

if start_int==peak_ind-interval
    peak_on=[];
%     disp('there is no spike')
end
end

function peak_off=find_slope_change_end(this_peak,peak_ind,mean_slp,std_slp,interval,threshold,grace_period_len)
search_threshold=abs(mean_slp-threshold*std_slp);
start_int=peak_ind;
continue_search=1;
while continue_search==1 && start_int<length(this_peak)
    if start_int+interval>length(this_peak)
        peak_off=[];
        return
    end
    this_slope=find_slope(this_peak,start_int,interval);
    if this_slope<search_threshold
        reject=0;
        for rounds=1:grace_period_len
            this_start_ind=start_int+rounds;
            if this_start_ind+interval>length(this_peak)
                peak_off=[];
                return
            end
            check_slope=find_slope(this_peak,this_start_ind,interval);
            if check_slope>search_threshold
                reject=1;
                break
            end
        end
        if reject==1
            continue_search=1;
            start_int=start_int+1;
        elseif reject==0
            peak_off=start_int;
            continue_search=0;
        end
    else
        continue_search=1;
        start_int=start_int+1;
    end
end

if start_int==peak_ind
    peak_off=[];
%     disp('there is no spike')
end
end
%%
function [first_cross,last_cross]=search_from_both_side(differentiated_peak_abs,abs_data,fs,area_threshold)
baseline=abs_data(end-1*fs:end);
area_baseline=(trapz(baseline)/1*fs);

mean_baseline=mean(baseline);
std_baseline=std(baseline);

threshold=mean_baseline+area_threshold*0.2*std_baseline;

difference=abs_data-threshold;
all_crosses=[];

for i=1:length(difference)-1
    if difference(i)*difference(i+1)<0
        all_crosses=[all_crosses,i+1];
    end
end
if size(all_crosses,1)==0
    first_cross=-1;
    last_cross=-1;
    return 
else
    [first_cross,last_cross]=select_first_and_last_cross(all_crosses,abs_data,area_baseline);
end

a=1;
b=zeros(1,1*fs)+1/4;
smooth_diff=filter(b,a,differentiated_peak_abs);

while smooth_diff(first_cross)>0 && first_cross>1
    first_cross=first_cross-1;
end

while smooth_diff(last_cross)>0 && last_cross<length(abs_data)
    last_cross=last_cross+1;
end
end

function [first_cross,last_cross]=select_first_and_last_cross(all_crosses,abs_data,area_baseline)
first_cross=all_crosses(1);
last_cross=all_crosses(length(all_crosses));

while_ind=length(all_crosses);
continue_while=1;
while continue_while==1 && while_ind>2
    start_ind=all_crosses(while_ind-1);
    end_ind=all_crosses(while_ind);
    area_under_the_curve=trapz(abs_data(start_ind:end_ind))/(end_ind-start_ind);

    if area_under_the_curve<area_baseline
        while_ind=while_ind-2;
    else
        last_cross=all_crosses(while_ind);
        continue_while=0;
    end
end

while_ind=1;
continue_while=1;
while continue_while==1 && while_ind<length(all_crosses)-1
    start_ind=all_crosses(while_ind);
    end_ind=all_crosses(while_ind+1);
    area_under_the_curve=trapz(abs_data(start_ind:end_ind))/(end_ind-start_ind);
    if area_under_the_curve<area_baseline
        while_ind=while_ind+2;
    else
        first_cross=all_crosses(while_ind);
        continue_while=0;
    end
end
end

function [peaks_matrix_final,adjusted_data]=detect_all_peaks_abs(data,threshold_std,fs)
%detect peaks on both side. the side with peaks that has higher amplitude
%are positioned upward and the peaks on this side will be returned.
pos_data=data;
neg_data=-data;
threshold = threshold_std*std(data)+mean(data);
pos_peak=detect_peak_one_side(pos_data,threshold,fs);
neg_peak=detect_peak_one_side(neg_data,threshold,fs);
neg_peak(:,2)=-1*neg_peak(:,2);

mean_hi_pos=mean(pos_peak(:,2));
mean_hi_neg=mean(neg_peak(:,2));
if mean_hi_pos>mean_hi_neg || size(neg_peak,1)==0
    adjusted_data=pos_data;
elseif mean_hi_neg>mean_hi_pos || size(pos_peak,1)==0
    adjusted_data=neg_data;
else
    print('you have gotten a weird group of data because the peaks on each sides are exactly the same.')
end
peaks_matrix=[pos_peak;neg_peak];
[~,idx] = sort(peaks_matrix(:,1)); % sort just the first column
peaks_matrix = peaks_matrix(idx,:); 

if size(peaks_matrix,1)==0
    peaks_matrix_final=[];
    adjusted_data=data;
    return
end
% 
time_threshold=2;
peaks_matrix_final=remove_peaks_too_close(peaks_matrix,fs,time_threshold);
% peaks_matrix_final=peaks_matrix;
end

function peaks_matrix_final=remove_peaks_too_close(peaks_matrix,fs,time_threshold)
peaks_matrix_final=[];
peaks_matrix_final=[peaks_matrix_final;peaks_matrix(1,:)];
% remove those less than 2s away
for row=2:size(peaks_matrix,1)
    if peaks_matrix(row,1)-peaks_matrix_final(end,1)<time_threshold*fs
        if abs(peaks_matrix(row,2))>abs(peaks_matrix_final(end,2))
            peaks_matrix_final=peaks_matrix_final(1:end-1,:);
            peaks_matrix_final=[peaks_matrix_final;peaks_matrix(row,:)];
        elseif abs(peaks_matrix(row,2))<abs(peaks_matrix_final(end,2))
            continue
        end
    else
        peaks_matrix_final=[peaks_matrix_final;peaks_matrix(row,:)];
    end
end
end


function peak_matrix=detect_peak_one_side(data,threshold,fs)
%detect all peaks and return peak and locus of the peak in a matrix where
%column 1 is the locus and column 2 is the amplitude
[pks1, locs1] = findpeaks(data,'MinPeakDistance', 0.3*fs, 'MinPeakHeight', threshold);
peak_matrix = [locs1 pks1];
end
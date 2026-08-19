classdef opto_description
     properties
         Slice
         One_pulse_on_time
         Frequency
         On_time_one_cycle
         Off_time_one_cycle
         Num_cycles
         Current_light
         Round_opto
         Time_per_cycle
         
         Opto_onsets % sec
     end

     methods
         function obj = opto_description(slice,one_pulse_on_time,frequency,on_time_one_cycle,off_time_one_cycle,num_cycles,current_light,opto_onsets)
            obj.Slice=slice; % main class
            obj.One_pulse_on_time=one_pulse_on_time; % duration of each light pulse
            obj.Frequency=frequency; % No. of pulses per s
            obj.On_time_one_cycle=on_time_one_cycle; % s
            obj.Off_time_one_cycle=off_time_one_cycle; %s
            obj.Num_cycles=num_cycles; % if -1 indicates opto cycle ;ast to the end of recording
            obj.Current_light=current_light;
            obj.Time_per_cycle=on_time_one_cycle+off_time_one_cycle;
            obj.Round_opto=length(opto_onsets);
            obj.Opto_onsets=opto_onsets; % the beginning of the whole opto protocol in s
         end

         function all_opto=generate_all_opto_timing(obj,unit,include_off,time_range)
            % all timing are in term of loc instead of timing
            % generates all opto onsets and offsets, does not include off
            % between ONs

            % unit should be either 'loc' or 'sec'
            fs=obj.Slice.Recording_data.Sampling_frequeny;
            opto_ons=obj.Opto_onsets*fs;
            
            opto_one_round=obj.generate_opto_onset_locs();
            if nargin>2 && include_off==1
                opto_one_round(2,:)= opto_one_round(2,:)+obj.Off_time_one_cycle;
            end
            
            all_opto=[];
            for op=1:length(opto_ons)
                this_op=opto_ons(op);
                this_round=opto_one_round*fs+this_op;
                % for rd=1:size(this_round,2)
                %     this_round(:,rd)=this_round(:,rd)+0.09*fs*(rd-1);
                % end
                all_opto=[all_opto,this_round];
            end

            if nargin>3 && ~isempty(time_range)
                all_opto=obj.Slice.filter_opto_sei_timing(all_opto,time_range);
            end

            if strcmp(unit,'sec')
                all_opto=all_opto/fs;
            end
         end
         
         function opto_on_off=generate_opto_onset_locs(obj)
             opto_on_off=[];
             for rounds=0:obj.Num_cycles-1
                 this_on=rounds*obj.Time_per_cycle;
                 this_off=this_on+obj.On_time_one_cycle;
                 this_on_off=[this_on;this_off];
                 opto_on_off=[opto_on_off,this_on_off];
             end
         end
         
         function descrip=full_description(obj)
             disp('Opto information for this slice is as follow:')
             disp("Opto goes in "+num2str(obj.Time_per_cycle)+"s cycles")
             disp("In total there are "+num2str(obj.Num_cycles)+" cycles")
             disp("Each opto cycle contain "+num2str(obj.On_time_one_cycle)+"s on time at the beginning of the cycle followed by "+num2str(obj.Off_time_one_cycle)+"s off")
             disp("Each light pulse is "+num2str(obj.One_pulse_on_time)+"ms long")
             disp("Current for light is "+num2str(obj.Current_light)+"mA. In order to find the power you need to read the Doric booklet")
             disp("Frequency of stimulation is "+num2str(obj.Frequency)+"Hz")
             disp("The above protocol is repeated "+num2str(obj.Round_opto)+" times.")
             descrip=sprintf('%s \n%s \n%s \n%s \n%s \n%s \n%s \n%s','Opto information for this slice is as follow:',"Opto goes in "+num2str(obj.Time_per_cycle)+"s cycles","In total there are "+num2str(obj.Num_cycles)+" cycles","Each opto cycle contain "+num2str(obj.On_time_one_cycle)+"s on time at the beginning of the cycle followed by "+num2str(obj.Off_time_one_cycle)+"s off"...
                 ,"Each light pulse is "+num2str(obj.One_pulse_on_time)+"ms long","Current for light is "+num2str(obj.Current_light)+"mA. In order to find the power you need to read the Doric booklet","Frequency of stimulation is "+num2str(obj.Frequency)+"Hz","The above protocol is repeated "+num2str(obj.Round_opto)+" times.");
             
         end
         
         function opto_time=total_opto_time(obj,time_range,include_off)
             %find out duration of all optos, the unit is second
             all_opto=generate_all_opto_timing(obj,'sec',include_off,time_range);
             if isempty(all_opto)
                 opto_time=0;
                 return
             end
             if include_off==0
                 on_one=obj.On_time_one_cycle;
             elseif include_off==1
                 on_one=obj.Time_per_cycle;
             end
             opto_time=size(all_opto,2)*on_one;
         end

         function opto_time_range=generate_opto_time_ranges(obj,unit,time_range)
             %genrate start and end time for each round of opto. Timing for
             %15 cycles
             fs=obj.Slice.Recording_data.Sampling_frequeny;
             opto_time_range=[];
             opto_onsets=obj.Opto_onsets;
             opto_time_per_round=obj.Num_cycles*obj.Time_per_cycle;
             for round=1:length(opto_onsets)
                 this_on=opto_onsets(round);
                 this_off=this_on+opto_time_per_round;
                 this_data=[this_on;this_off];
                 opto_time_range=[opto_time_range,this_data];
             end
             if nargin>2
                 opto_time_range=obj.Slice.filter_opto_sei_timing(opto_time_range*fs,time_range);
             end
             if strcmp(unit,'sec')
                opto_time_range=opto_time_range/fs;
             end
         end

         function yes_or_no=check_if_opto_in_time_range(obj,time_range)
             opto_time_range=obj.generate_opto_time_ranges('loc',time_range);
             if isempty(opto_time_range)
                 yes_or_no=0;
             else
                 yes_or_no=1;
             end
         end
         %%

         function outputs=go_through_all_optos(obj,function_for_one_chn,varargin)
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
             else
                time_range=[];
             end

             if any(strcmp(varargin,'InclOff'))
                check_spec=strcmp(varargin,'InclOff');
                ind_arg=find(check_spec==1);
                include_off=varargin{ind_arg+1};
                varargin(ind_arg)=[];
                varargin(ind_arg)=[];
             else
                include_off=0;
             end

             if any(strcmp(varargin,'Unit'))
                check_spec=strcmp(varargin,'Unit');
                ind_arg=find(check_spec==1);
                unit=varargin{ind_arg+1};
                varargin(ind_arg)=[];
                varargin(ind_arg)=[];
             else
                 unit='sec';
             end
             

             if any(strcmp(varargin,'pass_opto_no'))
                check_spec=strcmp(varargin,'pass_opto_no');
                ind_arg=find(check_spec==1);
                loop_pass=varargin{ind_arg+1};
                varargin(ind_arg)=[];
                varargin(ind_arg)=[];
             else
                 loop_pass=0;
             end
             all_opto=obj.generate_all_opto_timing(unit,include_off,time_range);
             for op=1:size(all_opto,2)
                 this_opto_timing=all_opto(:,op);
                 if loop_pass==0
                     thisoutputs=function_for_one_chn(this_opto_timing,varargin{:});
                 else
                     thisoutputs=function_for_one_chn(this_opto_timing,op,varargin{:});
                 end
                 outputs=[outputs,thisoutputs];
             end
         end

         function outputs=find_freq_power_opto_all_chn(obj,power_range_wanted,varargin)
             
             % for varargin, 'TimeRange','InclOff','spec_input' can
             % be specified by name

             % background_range and fs can be put in at the right sequence
             %outputs=obj.Opto_info.find_freq_power_opto_all_chn(power_range_wanted,background_range,fs);
             applied_function=@(signal,power_range_wanted,varargin)obj.find_freq_power_opto_one_chn(signal,power_range_wanted,varargin{:});
             outputs=obj.Slice.Recording_data.go_through_all_chns(applied_function,power_range_wanted,varargin{:});
         end

         function outputs=find_freq_power_opto_one_chn(obj,varargin)
             applied_function=@(time_range,varargin)obj.slice_out_data_calculate_power(time_range,varargin{:});
             outputs=obj.go_through_all_optos(applied_function,varargin{:});
         end

         function this_power=slice_out_data_calculate_power(obj,time_range,varargin)
             data=varargin{1};
             power_range_wanted=varargin{2};
             varargin(1:2)=[];
             sliced_data=obj.Slice.Recording_data.slice_data_one_chn(data,time_range,0);
             this_power=obj.Slice.Recording_data.calculate_bandpower_ratio_one(sliced_data,power_range_wanted,varargin{:});
         end
         
         function subplt_hdls=plot_all_opto(obj,subplt_hdls)

             % figure_hdl=figure;
             % hold on
             % subplt_handles=a.Recording_data.plot_all_chns([],figure_hdl);
             % subplt_handles=a.Opto_info.plot_all_opto(subplt_handles);
             applied_function=@(this_chn_data,chn_name,subplt_hdls)obj.plot_opto_one_chn(this_chn_data,chn_name,subplt_hdls);
             subplt_hdls=obj.Slice.Recording_data.go_through_all_chns(applied_function,subplt_hdls,'pass_chn_name',1);
         end

         function thissubplt_hdls_with_opto=plot_opto_one_chn(obj,this_chn_data,chn_name,subplt_hdls)
             y_value=max(this_chn_data);
             thissubplt_hdls=subplt_hdls.(chn_name);
             applied_function=@(this_opto_timing,subplt_hdls_one_chn,y_value)obj.plot_one_opto(this_opto_timing,subplt_hdls_one_chn,y_value);
             opto_hdls=obj.go_through_all_optos(applied_function,thissubplt_hdls,y_value);
             thissubplt_hdls{3}={opto_hdls};
             thissubplt_hdls_with_opto=thissubplt_hdls;
         end

         function opto_hdls_one_chn_out=plot_one_opto(obj,this_opto_timing,subplt_hdls_one_chn,y_value)
             hold(subplt_hdls_one_chn{1},'on')
             this_opto=plot(subplt_hdls_one_chn{1},this_opto_timing,[y_value,y_value],'b');
             if length(subplt_hdls_one_chn)>=3
                 subplt_hdls_one_chn{3}=[subplt_hdls_one_chn{3},this_opto];
             elseif length(subplt_hdls_one_chn)<3
                 subplt_hdls_one_chn{3}=[];
                 subplt_hdls_one_chn{3}=[subplt_hdls_one_chn{3},this_opto];
             end
             opto_hdls_one_chn_out=subplt_hdls_one_chn{3};
         end
     end
end
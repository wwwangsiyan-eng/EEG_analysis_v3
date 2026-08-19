function [data_struct,fs,all_tags,this_path,chn_wanted,chn_names]=loading_abf(input_bundle)

% chn_wanted is a list of numbers indicating which channel is wanted
% chn_names is a cell array of strings the same length as chn_wanted
% indicating the naming of the chns
% tis path is a string showing the path to the .abf file.

    chn_wanted=input_bundle{1};
    chn_names=input_bundle{2};
    
    this_path=input_bundle{3};
    data_struct=struct();
    [this_data,samp_interval,Rec_info]=abfload(this_path);
    if isempty(chn_wanted) || isempty(chn_names)
        chn_names=Rec_info.recChNames;
        chn_wanted=1:length(chn_names);  
    end
    fs=1000000/round(samp_interval);
    all_tags=Rec_info.tags;
    for chn=1:length(chn_names)
        this_name=chn_names{chn};
        this_name = strrep(this_name,' ','');
        chn_names{chn}=this_name;
        data_struct.(this_name)=double(squeeze(this_data(:,chn_wanted(chn),:)));
    end
end

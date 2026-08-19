function [data_struct,fs,all_tags,this_path,chn_wanted,chn_names]=loading_rhd(input_bundle)

% chn_wanted is a list of numbers indicating which channel is wanted
% indicating the naming of the chns
% this path is a string showing the path to the .abf file.
chn_wanted=input_bundle{1};
this_path=input_bundle{3};

data_struct=struct();
[amplifier_channels,amplifier_data,fs,all_tags]=read_Intan_RHD2000_file(this_path);
if isempty(chn_wanted)
    chn_wanted=[1:length(amplifier_channels)];
end

valid_names=convert_chn_name_to_valid(amplifier_channels);

chn_names=valid_names(chn_wanted);

for i=1:length(chn_wanted)
    chn=chn_wanted(i);
    this_name=chn_names{i};
    this_chn_data=amplifier_data(chn,:);
    data_struct.(this_name)=double(this_chn_data');
end
end

function valid_names=convert_chn_name_to_valid(amplifier_channels)
valid_names=[];
all_names={amplifier_channels.custom_channel_name};
for chn=1:length(all_names)
    this_name=all_names{chn};
    this_valid_name = strrep(this_name, '-', '_');
    valid_names{chn} = this_valid_name;
end
end
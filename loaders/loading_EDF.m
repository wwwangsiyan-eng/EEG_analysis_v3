function [data_struct,fs,all_tags,this_path,chn_wanted,chn_names]=loading_EDF(input_bundle)

% chn_wanted is a list of numbers indicating which channel is wanted
% indicating the naming of the chns
% this path is a string showing the path to the .abf file.
chn_wanted=input_bundle{1};
this_path=input_bundle{3};
%read_Intan_RHD2000_file
data_struct=struct();
info = edfinfo(this_path);
fs=info.NumSamples(1)/seconds(info.DataRecordDuration);
if isempty(chn_wanted)
    chn_wanted=[1:info.NumSignals];
end
[this_data,annotations] = edfread(this_path);
all_tags=annotations;
chn_names=this_data.Properties.VariableNames;
chn_names=chn_names(chn_wanted);
for chn=1:length(chn_names)
    this_name=chn_names{chn};
    this_chn_data=this_data.(this_name);
    this_chn_data=[this_chn_data{:}];
    this_chn_data=reshape(this_chn_data,[],1);
    data_struct.(this_name)=double(this_chn_data);
end
end
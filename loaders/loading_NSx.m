function [data_struct,fs,all_tags,this_path,chn_wanted,chn_names]=loading_NSx(input_bundle)

% chn_wanted is a list of numbers indicating which channel is wanted
% indicating the naming of the chns
% this path is a string showing the path to the .abf file.
chn_wanted=input_bundle{1};
chn_names=input_bundle{2};
this_path=input_bundle{3};

data_struct=struct();
if isempty(chn_wanted)
    NSx_output=openNSx(this_path,'sec','uV');
else
    NSx_output=openNSx(this_path, 'channels', chn_wanted, 'sec','uV');
end

fs=NSx_output.MetaTags.SamplingFreq;
this_data=NSx_output.Data;
all_tags={};
if isempty(chn_names)
    chn_names={NSx_output.ElectrodesInfo(:).Label};
end
for chn=1:length(chn_names)
    this_name=deblank(chn_names{chn});
    this_chn_data=this_data(chn,:);
    this_chn_data=reshape(this_chn_data,[],1);
    data_struct.(this_name)=double(this_chn_data);
end
end
function result_mat=go_through_all_files(all_paths,func_one_slice,drug_names_cell,varargin)
%unit is always s or per s
result_mat=[];
for path=1:size(all_paths,2)
    this_path=all_paths{1,path}{1,1};
    this_slice=load(this_path);
    sample_id=find_sample_id(this_path);
    this_slice=this_slice.(sample_id);
    this_slice=this_slice.self_check_function();
    if isempty(varargin)
        this_out=func_one_slice(this_slice,drug_names_cell);
    else
        this_out=func_one_slice(this_slice,drug_names_cell,varargin);
    end
    result_mat=[result_mat;this_out]; %#ok<AGROW>
end
end

function sample_id = find_sample_id(file_path)
%FIND_SAMPLE_ID  Return the name of the first variable in a .mat file.
%   This is used to retrieve the Recording_data or Recording_file object
%   stored under an arbitrary variable name.
    info = whos('-file', file_path);
    if isempty(info)
        error('go_through_all_files:emptyMat', ...
              'No variables found in file: %s', file_path);
    end
    sample_id = info(1).name;
end
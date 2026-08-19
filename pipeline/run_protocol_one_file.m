function this_save_path=run_protocol_one_file(this_path,analysis_protocol)
%RUN_PROTOCOL_ONE_FILE  Process a single recording file through the analysis pipeline.
%   this_path         – cell array of file paths (one entry per recording segment).
%   analysis_protocol – protocol cell array as loaded by project_processor.
%   Returns this_save_path, the full path of the saved Analysis .mat file.
    if isempty(this_path) || (iscell(this_path) && isempty(this_path{1}))
        error('run_protocol_one_file:emptyPath', 'this_path must not be empty.');
    end
    this_Recording_data=Recording_data(0,[],[],this_path);
    Opto_info=[];
    Pharmacology_info=[];
    Recording_info_obj=[];
    this_EEG=Recording_file(this_Recording_data,Opto_info,Pharmacology_info,Recording_info_obj);
    
    this_analysis=Analysis(this_EEG,analysis_protocol);
    this_analysis.do_the_analysis;

    % Build save path using fileparts (robust to any extension length)
    [parent, base_name, ~] = fileparts(this_path{1});
    this_save_path = fullfile(parent, [base_name, '_Analysis']);
    save(this_save_path,'this_analysis','-v7.3');
end

function [data_struct,fs,all_tags,this_path,chn_wanted,chn_names]=loading_NLX_NCS(input_bundle)

% chn_wanted is a list of numbers indicating which channel is wanted
% chn_names is a cell array of strings the same length as chn_wanted
% indicating the naming of the chns
% tis path is a string showing the path to the .abf file.

    chn_wanted=input_bundle{1};
    chn_names=input_bundle{2};
    
    this_path=input_bundle{3};
    data_struct=struct();
    ensure_neuralynx_importer_available();
    [SampleFrequencies,Samples] = read_nlx_samples(this_path);

    if isempty(chn_names)
        [folder,file_name,ext]=fileparts(this_path);
        chn_names={file_name(1:5)};
    end
    all_tags=[];
    fs=SampleFrequencies(1,1);

    data_struct.(chn_names{1})=double(Samples(:));
end

function ensure_neuralynx_importer_available()
    persistent importer_configured

    if isequal(importer_configured, true)
        return
    end

    app_root = getenv('EEG_APP_ROOT');
    if isempty(app_root) || ~isfolder(app_root)
        startup_path = which('startup');
        if ~isempty(startup_path)
            app_root = fileparts(startup_path);
        elseif isfolder(fullfile(pwd, 'third_party'))
            app_root = pwd;
        else
            importer_configured = true;
            return
        end
    end

    importer_dir = fullfile(app_root, 'third_party', 'NeuralynxImport');
    mex_path = fullfile(importer_dir, ['Nlx2MatCSC.' mexext]);
    if isfolder(importer_dir) && isfile(mex_path)
        addpath(importer_dir, '-begin');
    end

    importer_configured = true;
end

function [sample_frequencies, samples] = read_nlx_samples(file_path)
    try
        [sample_frequencies, samples] = Nlx2MatCSC(file_path, [0,0,1,0,1], 0, 1, 1);
        return
    catch ME
        if ~strcmp(ME.identifier, 'MATLAB:UndefinedFunction') && ...
                ~contains(ME.message, 'Execution of script Nlx2MatCSC as a function is not supported')
            rethrow(ME)
        end
    end

    [sample_frequencies, samples] = read_nlx_samples_fallback(file_path);
end

function [sample_frequencies, samples] = read_nlx_samples_fallback(file_path)
    fid = fopen(file_path, 'r', 'ieee-le');
    if fid == -1
        error('loading_NLX_NCS:fileOpenFailed', ...
            'Could not open Neuralynx file: %s', file_path);
    end
    cleaner = onCleanup(@() fclose(fid)); %#ok<NASGU>

    header_bytes = 16 * 1024;
    record_bytes = 8 + 4 + 4 + 4 + 512 * 2;

    fseek(fid, 0, 'eof');
    file_bytes = ftell(fid);
    payload_bytes = file_bytes - header_bytes;
    if payload_bytes < 0 || mod(payload_bytes, record_bytes) ~= 0
        error('loading_NLX_NCS:invalidFileSize', ...
            'Unexpected Neuralynx CSC file size: %s', file_path);
    end

    record_count = payload_bytes / record_bytes;
    fseek(fid, header_bytes, 'bof');
    raw = fread(fid, payload_bytes, '*uint8');
    if numel(raw) ~= payload_bytes
        error('loading_NLX_NCS:shortRead', ...
            'Failed to read full Neuralynx CSC payload: %s', file_path);
    end

    raw = reshape(raw, record_bytes, record_count);
    freq_bytes = raw(13:16, :);
    valid_bytes = raw(17:20, :);
    sample_bytes = raw(21:end, :);

    sample_frequencies = double(typecast(freq_bytes(:), 'uint32'));
    valid_samples = double(typecast(valid_bytes(:), 'uint32'));
    sample_matrix = typecast(sample_bytes(:), 'int16');
    sample_matrix = reshape(sample_matrix, 512, record_count);

    if any(valid_samples > 512)
        error('loading_NLX_NCS:invalidRecord', ...
            'Encountered invalid Neuralynx record in: %s', file_path);
    end

    trimmed = cell(record_count, 1);
    for rec = 1:record_count
        trimmed{rec} = sample_matrix(1:valid_samples(rec), rec);
    end
    samples = vertcat(trimmed{:});
    samples = reshape(samples, [], 1);
end

% function chn_names=convert_vec_to_name(Chn_nums)
% chn_names={};
% for chn_n=1:length(Chn_nums)
%     this_chn=Chn_nums(chn_n);
%     this_name=strcat('chn',num2str(this_chn));
%     chn_names=[chn_names,this_name];
% end
% 
% 
% end
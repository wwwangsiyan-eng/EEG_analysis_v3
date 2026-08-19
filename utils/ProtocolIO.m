classdef ProtocolIO
%PROTOCOLIO  Load, save, discover and normalize protocol definitions.
%
%   Supported file formats:
%     - Legacy MAT protocol (name_protocol + all_operations)
%     - JSON protocol (name_protocol + steps)

    methods (Static)

        function paths = find_protocol_files(folder_name)
            %FIND_PROTOCOL_FILES  Return Nx2 cell {filename, fullpath} of valid protocol files.
            paths = {};
            if ~isfolder(folder_name)
                return
            end

            entries = dir(folder_name);
            row = 1;
            for k = 1:numel(entries)
                name = entries(k).name;
                if entries(k).isdir || startsWith(name, '.')
                    continue
                end

                fullp = fullfile(entries(k).folder, name);
                if ProtocolIO.is_protocol_file(fullp)
                    paths(row, 1) = {name};
                    paths(row, 2) = {fullp};
                    row = row + 1;
                end
            end
        end

        function tf = is_protocol_file(file_path)
            %IS_PROTOCOL_FILE  True when file can be normalized to a valid protocol struct.
            tf = false;
            if ~isfile(file_path)
                return
            end
            try
                ProtocolIO.load_protocol_file(file_path);
                tf = true;
            catch
                tf = false;
            end
        end

        function protocol = load_protocol_file(file_path)
            %LOAD_PROTOCOL_FILE  Load protocol from .mat or .json.
            [~, ~, ext] = fileparts(file_path);
            ext = lower(ext);
            if strcmp(ext, '.json')
                raw = jsondecode(fileread(file_path));
                protocol = ProtocolIO.normalize_protocol(raw);
            elseif strcmp(ext, '.mat')
                raw = load(file_path);
                protocol = ProtocolIO.normalize_mat_protocol(raw);
            else
                error('ProtocolIO:unsupportedExtension', ...
                    'Unsupported protocol extension: %s', ext);
            end
        end

        function save_json_protocol(protocol, file_path)
            %SAVE_JSON_PROTOCOL  Save normalized protocol struct to JSON.
            normalized = ProtocolIO.normalize_protocol(protocol);
            payload = jsonencode(normalized, 'PrettyPrint', true);
            fid = fopen(file_path, 'w');
            if fid == -1
                error('ProtocolIO:saveFailed', 'Failed to open protocol file for writing: %s', file_path);
            end
            cleaner = onCleanup(@() fclose(fid)); %#ok<NASGU>
            fwrite(fid, payload, 'char');
        end

        function protocol = normalize_mat_protocol(raw)
            %NORMALIZE_MAT_PROTOCOL  Normalize legacy MAT payload into canonical protocol struct.
            if isfield(raw, 'protocol') && isstruct(raw.protocol)
                protocol = ProtocolIO.normalize_protocol(raw.protocol);
                return
            end

            protocol = raw;
            if isfield(protocol, 'steps')
                protocol = ProtocolIO.normalize_protocol(protocol);
                return
            end

            if ~isfield(protocol, 'name_protocol') || ~isfield(protocol, 'all_operations')
                error('ProtocolIO:invalidMatProtocol', ...
                    'MAT file must contain protocol fields name_protocol and all_operations.');
            end

            protocol = ProtocolIO.normalize_protocol(protocol);
        end

        function protocol = normalize_protocol(protocol)
            %NORMALIZE_PROTOCOL  Canonicalize protocol fields for execution.
            if ~isstruct(protocol)
                error('ProtocolIO:invalidProtocol', 'Protocol must be a struct.');
            end

            if ~isfield(protocol, 'name_protocol') || isempty(protocol.name_protocol)
                error('ProtocolIO:missingName', 'Protocol must define name_protocol.');
            end

            protocol.name_protocol = char(string(protocol.name_protocol));
            if ~isvarname(protocol.name_protocol)
                error('ProtocolIO:invalidName', ...
                    'Protocol name must be a valid MATLAB identifier: %s', protocol.name_protocol);
            end

            if isfield(protocol, 'steps')
                protocol.steps = ProtocolIO.normalize_steps(protocol.steps);
            elseif isfield(protocol, 'all_operations')
                protocol.all_operations = ProtocolIO.normalize_all_operations(protocol.all_operations);
                protocol.steps = ProtocolIO.legacy_to_steps(protocol.all_operations);
            else
                error('ProtocolIO:missingSteps', ...
                    'Protocol must provide either steps or all_operations.');
            end
        end

        function steps = legacy_to_steps(all_operations)
            %LEGACY_TO_STEPS  Convert all_operations rows to canonical step structs.
            all_operations = ProtocolIO.normalize_all_operations(all_operations);
            steps = repmat(struct('target', '', 'method', '', 'args', []), size(all_operations, 1), 1);
            for i = 1:size(all_operations, 1)
                steps(i).target = all_operations{i, 1};
                steps(i).method = all_operations{i, 2};
                steps(i).args = sprintf('$legacyargs:%s', all_operations{i, 3});
            end
        end

        function all_operations = normalize_all_operations(all_operations)
            %NORMALIZE_ALL_OPERATIONS  Validate legacy cell format.
            if ~iscell(all_operations) || size(all_operations, 2) ~= 3
                error('ProtocolIO:invalidAllOperations', ...
                    'all_operations must be a cell array with 3 columns [obj, method, args].');
            end

            for r = 1:size(all_operations, 1)
                all_operations{r, 1} = char(string(all_operations{r, 1}));
                all_operations{r, 2} = char(string(all_operations{r, 2}));
                if isempty(all_operations{r, 1}) || isempty(all_operations{r, 2})
                    error('ProtocolIO:emptyLegacyStep', ...
                        'Legacy protocol step target/method cannot be empty at row %d.', r);
                end
            end
        end

        function steps = normalize_steps(steps)
            %NORMALIZE_STEPS  Validate and normalize DAG-style protocol steps.
            if isempty(steps)
                steps = repmat(ProtocolIO.empty_step_template(), 0, 1);
                return
            end

            if iscell(steps)
                raw_steps = steps(:);
            elseif isstruct(steps)
                raw_steps = num2cell(steps(:));
            else
                error('ProtocolIO:invalidSteps', 'steps must be a struct array or cell array of structs.');
            end

            normalized = repmat(ProtocolIO.empty_step_template(), numel(raw_steps), 1);
            for i = 1:numel(raw_steps)
                if ~isstruct(raw_steps{i})
                    error('ProtocolIO:invalidSteps', 'Each step must be a struct.');
                end
                normalized(i) = ProtocolIO.normalize_one_step(raw_steps{i}, i); %#ok<AGROW>
            end
            steps = normalized;
        end

        function step = normalize_one_step(step, idx)
            %NORMALIZE_ONE_STEP  Normalize one step object.
            out = ProtocolIO.empty_step_template();

            if isfield(step, 'type') && strcmpi(string(step.type), 'branch')
                out.type = 'branch';
                if ~isfield(step, 'branches') || isempty(step.branches)
                    error('ProtocolIO:invalidBranchStep', ...
                        'Branch step at index %d must define non-empty branches.', idx);
                end
                out.branches = ProtocolIO.normalize_branches(step.branches, idx);
                step = out;
                return
            end

            if isfield(step, 'object') && ~isfield(step, 'target')
                step.target = step.object;
            end
            if ~isfield(step, 'target') || ~isfield(step, 'method')
                error('ProtocolIO:invalidStep', ...
                    'Step at index %d must define target and method.', idx);
            end

            out.target = char(string(step.target));
            out.method = char(string(step.method));
            if isempty(out.target) || isempty(out.method)
                error('ProtocolIO:invalidStep', ...
                    'Step at index %d has empty target/method.', idx);
            end

            if ~isfield(step, 'args')
                out.args = {};
            else
                out.args = step.args;
            end
            step = out;
        end

        function branches = normalize_branches(branches, step_idx)
            %NORMALIZE_BRANCHES  Validate branch array in branch step.
            if iscell(branches)
                branches = [branches{:}]';
            end
            if ~isstruct(branches)
                error('ProtocolIO:invalidBranchStep', ...
                    'branches in step %d must be a struct array.', step_idx);
            end

            for b = 1:numel(branches)
                if ~isfield(branches(b), 'name') || ~isfield(branches(b), 'steps')
                    error('ProtocolIO:invalidBranchStep', ...
                        'Branch %d in step %d must define name and steps.', b, step_idx);
                end
                branches(b).name = char(string(branches(b).name));
                if isempty(branches(b).name)
                    error('ProtocolIO:invalidBranchStep', ...
                        'Branch %d in step %d has empty name.', b, step_idx);
                end
                branches(b).steps = ProtocolIO.normalize_steps(branches(b).steps);
            end
        end

        function step = empty_step_template()
            step = struct( ...
                'type', 'action', ...
                'target', '', ...
                'method', '', ...
                'args', {{}}, ...
                'branches', struct([]));
        end

    end
end

classdef main_job_distributer < handle
%MAIN_JOB_DISTRIBUTER  Sequentially dispatches file-processing batch jobs.
%
%   Submits one batch job at a time via MATLAB's batch(), polls for
%   completion via a timer (timer_job), and watches for newly-appearing
%   files via a second idle-phase timer (timer_file).
%
%   Design notes
%   ------------
%   * Only one batch job is in flight at a time per instance.  Separate
%     project_processor objects (one per project) each own their own
%     main_job_distributer, so multiple projects ARE safe to run
%     concurrently – they do not share state.
%   * The is_processing flag prevents the race condition where both
%     timer_job and timer_file could call deal_with_next_file() on the
%     same tick after a transition from all_finished=1 to 0.
%
%   Usage
%   -----
%       jd = main_job_distributer(folder_name, mode, protocol);
%       % ... runs automatically ...
%       jd.delete();   % stop all timers and cancel any running job
%
%   See also: project_processor, run_protocol_one_file

    properties
        folder_name             % Nx1 cell of folder paths to watch
        files_processed         % Nx2 cell {name, fullpath} – finished files
        files_not_processed     % Mx2 cell {name, fullpath} – queued files
        files_fail_to_process   % Kx2 cell {name, fullpath} – failed files
        files_detected          % union of the three above (for new-file diff)
        all_finished            % logical: true when queue is empty

        timer_job               % polls active batch job state every 2 s
        timer_file              % polls for new files (idle mode only) every 5 s

        this_job                % current parallel.Job handle (or empty struct before first)
        all_processed_file_path % cell of output save paths

        analysis_protocol       % protocol definition passed to run_protocol_one_file
        this_batch_path         % input file paths for the current batch
        this_batch_fullpath     % file-info rows (Nx2) matching this_batch_path
        mode                    % 'indiv' or 'conti'
        max_files               % maximum files to queue (Inf = unlimited)
    end

    properties (Access = private)
        is_processing  % true while a batch job is in flight – prevents double dispatch
    end

    % ======================================================================
    methods
    % ======================================================================

        function obj = main_job_distributer(folder_name, mode, analysis_protocol, varargin)
            %MAIN_JOB_DISTRIBUTER  Constructor.
            %
            %   Positional varargin forms (detected automatically):
            %     ()                                    – fresh scan, no limit
            %     (max_files)                           – fresh scan, cap queue
            %     (proc, not_proc, fail)                – resume, no limit
            %     (proc, not_proc, fail, max_files)     – resume, cap queue
            %
            %   max_files is identified as the trailing numeric scalar.
            obj.folder_name       = folder_name;
            obj.mode              = mode;
            obj.analysis_protocol = analysis_protocol;
            obj.is_processing     = false;
            obj.all_finished      = false;

            % Extract optional trailing max_files numeric scalar
            if ~isempty(varargin) && isnumeric(varargin{end}) && isscalar(varargin{end})
                obj.max_files = varargin{end};
                varargin      = varargin(1:end-1);  % strip from positional args
            else
                obj.max_files = Inf;
            end

            if isempty(varargin)
                filtered_info         = obj.scan_all_folders();
                obj.files_processed   = {};
                obj.files_not_processed = filtered_info;
                obj.files_fail_to_process = {};
            else
                obj.files_processed       = varargin{1};
                obj.files_not_processed   = varargin{2};
                obj.files_fail_to_process = varargin{3};
            end

            % Enforce file-count limit
            if isfinite(obj.max_files) && size(obj.files_not_processed, 1) > obj.max_files
                obj.files_not_processed = obj.files_not_processed(1:obj.max_files, :);
            end

            obj.all_processed_file_path = {};

            % Sentinel job struct so check_progress() is a no-op before the
            % first real batch job is submitted.
            obj.this_job = struct('State', '__init__');

            % Timer: poll batch job state every 2 seconds
            obj.timer_job = timer( ...
                'Period',        2, ...
                'ExecutionMode', 'fixedRate', ...
                'TimerFcn',      @(~,~) obj.check_progress());
            start(obj.timer_job);

            % Timer: check for newly-added files (started only when idle)
            obj.timer_file = timer( ...
                'Period',        5, ...
                'ExecutionMode', 'fixedRate', ...
                'TimerFcn',      @(~,~) obj.check_for_new_files());
            % timer_file is started by deal_with_next_file when queue empties.

            obj.deal_with_next_file();
        end

        % ------------------------------------------------------------------
        function check_progress(obj)
            %CHECK_PROGRESS  Timer callback: inspect the current batch job state.
            state = obj.this_job.State;
            if strcmp(state, '__init__')
                return  % Still before the first real submission
            end

            if strcmp(state, 'failed') || ...
               (isobject(obj.this_job) && ~isempty(obj.this_job.Tasks) && ...
                ~isempty(obj.this_job.Tasks(1).Error))
                % ---- Job failed ----
                err = '';
                try
                    err = getReport(obj.this_job.Tasks(1).Error);
                catch
                end
                warning('main_job_distributer:jobFailed', ...
                    'Batch job failed for:\n  %s\n%s', ...
                    strjoin(obj.this_batch_path(:)', '\n  '), err);
                obj.files_fail_to_process = [obj.files_fail_to_process; ...
                                             obj.this_batch_fullpath];
                obj.is_processing = false;
                obj.check_for_new_files();
                obj.deal_with_next_file();

            elseif strcmp(state, 'finished')
                % ---- Job finished successfully ----
                try
                    out = fetchOutputs(obj.this_job);
                    save_path = out{1, 1};
                catch ME
                    warning('main_job_distributer:fetchFailed', ...
                        'Could not fetch outputs: %s', ME.message);
                    save_path = '';
                end
                obj.all_processed_file_path = [obj.all_processed_file_path; {save_path}];
                obj.files_processed = [obj.files_processed; obj.this_batch_fullpath];
                obj.is_processing = false;
                obj.check_for_new_files();
                obj.deal_with_next_file();
            end
            % States 'running', 'queued', 'pending' – nothing to do yet.
        end

        % ------------------------------------------------------------------
        function check_for_new_files(obj)
            %CHECK_FOR_NEW_FILES  Timer callback and helper: detect newly-added files.
            obj.files_detected = [obj.files_processed; ...
                                  obj.files_not_processed; ...
                                  obj.files_fail_to_process];
            all_on_disk = obj.scan_all_folders();
            new_files   = obj.rows_in_a_not_in_b(all_on_disk, obj.files_detected);
            if isempty(new_files)
                return
            end
            obj.files_not_processed = [obj.files_not_processed; new_files];
            if obj.all_finished
                obj.all_finished = false;
                obj.deal_with_next_file();
            end
            % If not all_finished the new files are queued and will be
            % picked up naturally when the current job finishes.
        end

        % ------------------------------------------------------------------
        function deal_with_next_file(obj)
            %DEAL_WITH_NEXT_FILE  Submit the next queued file to batch().
            %   Uses is_processing flag to guarantee at most one job in flight.
            if obj.is_processing
                return  % A job is already running; do nothing.
            end

            if isempty(obj.files_not_processed)
                obj.all_finished = true;
                if strcmp(obj.timer_file.Running, 'off')
                    start(obj.timer_file);  % watch for new files while idle
                end
                return
            end

            % Stop the new-file watcher while actively processing
            if strcmp(obj.timer_file.Running, 'on')
                stop(obj.timer_file);
            end

            [obj.this_batch_path, obj.this_batch_fullpath] = obj.pick_next_batch();
            obj.is_processing = true;

            try
                [worker_root, worker_paths] = obj.worker_path_config();
                obj.this_job = batch( ...
                    'run_protocol_one_file', 1, ...
                    {obj.this_batch_path, obj.analysis_protocol}, ...
                    'Pool', 0, ...
                    'CurrentFolder', worker_root, ...
                    'AutoAttachFiles', false, ...
                    'AdditionalPaths', worker_paths);   % run against repo files so MEX loaders resolve on workers
            catch ME
                warning('main_job_distributer:submitFailed', ...
                    'batch() submission failed: %s', ME.message);
                obj.files_fail_to_process = [obj.files_fail_to_process; ...
                                             obj.this_batch_fullpath];
                obj.is_processing = false;
                obj.deal_with_next_file();  % skip and try the next file
            end
        end

        % ------------------------------------------------------------------
        function delete(obj)
            %DELETE  Stop timers and cancel any running job before destruction.
            obj.stop_and_delete_timer(obj.timer_job);
            obj.stop_and_delete_timer(obj.timer_file);
            if isobject(obj.this_job) && isvalid(obj.this_job)
                try; cancel(obj.this_job); catch; end
                try; delete(obj.this_job);  catch; end
            end
        end

    end % public methods

    % ======================================================================
    methods (Access = private)
    % ======================================================================

        function all_files = scan_all_folders(obj)
            %SCAN_ALL_FOLDERS  Return Nx2 cell of {name, fullpath} for all
            %   non-.mat files across all watched folders.
            all_files = {};
            for k = 1:size(obj.folder_name, 1)
                this_folder = obj.folder_name{k};
                info = FileUtils.filter_folder(this_folder, []);
                all_files = [all_files; info]; %#ok<AGROW>
            end
            % Remove .mat files (they are output artifacts, not inputs)
            if ~isempty(all_files)
                is_mat = endsWith(all_files(:, 1), '.mat');
                all_files = all_files(~is_mat, :);
            end
        end

        function [path_this_round, info_this_round] = pick_next_batch(obj)
            %PICK_NEXT_BATCH  Pop the next file (or folder group in 'conti' mode).
            not_processed = obj.files_not_processed;
            next_full     = not_processed{1, 2};
            [next_folder, next_base, ~] = fileparts(next_full);

            path_this_round = {next_full};
            info_this_round = not_processed(1, :);
            not_processed   = not_processed(2:end, :);

            if strcmp(obj.mode, 'conti') && ~isempty(not_processed)
                % Group all files in the same folder with the same base-name suffix
                keep_mask = true(size(not_processed, 1), 1);
                for k = 1:size(not_processed, 1)
                    [this_folder, this_base, ~] = fileparts(not_processed{k, 2});
                    same_suffix = strcmp(this_base(max(1,end-3):end), ...
                                        next_base(max(1,end-3):end));
                    same_folder = strcmp(this_folder, next_folder);
                    if same_suffix && same_folder
                        path_this_round{end+1, 1} = not_processed{k, 2}; %#ok<AGROW>
                        info_this_round = [info_this_round; not_processed(k, :)]; %#ok<AGROW>
                        keep_mask(k) = false;
                    end
                end
                not_processed = not_processed(keep_mask, :);
            end
            obj.files_not_processed = not_processed;
        end

        function a_not_in_b = rows_in_a_not_in_b(~, a, b)
            %ROWS_IN_A_NOT_IN_B  Return rows of a whose full-path is absent in b.
            %   Uses ismember for O(n+m) complexity instead of O(n*m) loops.
            if isempty(a)
                a_not_in_b = {};
                return
            end
            if isempty(b)
                a_not_in_b = a;
                return
            end
            in_b = ismember(a(:, 2), b(:, 2));
            a_not_in_b = a(~in_b, :);
        end

        function stop_and_delete_timer(~, t)
            %STOP_AND_DELETE_TIMER  Safely stop and destroy a timer if valid.
            if ~isempty(t) && isvalid(t)
                if strcmp(t.Running, 'on')
                    stop(t);
                end
                delete(t);
            end
        end

        function [worker_root, worker_paths] = worker_path_config(~)
            %WORKER_PATH_CONFIG  Build a deterministic repo-backed path set for batch workers.
            worker_root = getenv('EEG_APP_ROOT');
            if isempty(worker_root) || ~isfolder(worker_root)
                worker_root = fileparts(fileparts(mfilename('fullpath')));
            end

            worker_paths = {
                worker_root
                fullfile(worker_root, 'core')
                fullfile(worker_root, 'loaders')
                fullfile(worker_root, 'signal_processing')
                fullfile(worker_root, 'pipeline')
                fullfile(worker_root, 'utils')
                fullfile(worker_root, 'plotting')
                fullfile(worker_root, 'stats')
                fullfile(worker_root, 'Custom_functions')
                fullfile(worker_root, 'third_party', 'abfload')
                fullfile(worker_root, 'third_party', 'NeuralynxImport')
                fullfile(worker_root, 'third_party', 'IntanRHD')
                fullfile(worker_root, 'third_party', 'BlackrockNSx')
                fullfile(worker_root, 'gui')
            };
            worker_paths = worker_paths(~cellfun('isempty', worker_paths));
            worker_paths = worker_paths(cellfun(@isfolder, worker_paths));
        end

    end % private methods
end

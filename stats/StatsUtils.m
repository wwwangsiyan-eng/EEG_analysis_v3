classdef StatsUtils
%STATSUTILS  Static methods for statistical testing and comparison.
%
%   Usage:
%       [h, p, stats] = StatsUtils.compare_groups(data_struct);

    methods (Static)

        function [h, p, stats, c] = compare_groups(data_to_be_compared)
            %COMPARE_GROUPS  Interactively choose and run a pairwise or multi-group test.
            %
            %   data_to_be_compared – struct with one field per group, each field
            %                         containing a column vector of observations.
            %
            %   Returns h, p, stats (as returned by the chosen test) and c (multcompare).

            cat_names = fieldnames(data_to_be_compared);
            h = []; p = []; stats = []; c = [];

            if numel(cat_names) == 2
                % Two-group tests
                test_choice = StatsUtils.select_from_list({'t-test', 'ranksum'});
                switch test_choice
                    case 't-test'
                        [h, p, ~, stats] = ttest2( ...
                            data_to_be_compared.(cat_names{1}), ...
                            data_to_be_compared.(cat_names{2}));
                    case 'ranksum'
                        [p, h, stats] = ranksum( ...
                            data_to_be_compared.(cat_names{1}), ...
                            data_to_be_compared.(cat_names{2}));
                end

            elseif numel(cat_names) > 2
                % Multi-group tests
                test_choice = StatsUtils.select_from_list({'anova1', 'kruskalwallis'});

                [all_data, all_labels] = StatsUtils.prepare_group_vectors(data_to_be_compared, cat_names);

                switch test_choice
                    case 'anova1'
                        [p, ~, stats] = anova1(all_data, all_labels, 'off');
                    case 'kruskalwallis'
                        [p, ~, stats] = kruskalwallis(all_data, all_labels, 'off');
                end
                h = p < 0.05;
                if ~isempty(stats)
                    c = multcompare(stats);
                end
            end
        end

        function [h, p, stats, c, test_used] = compare_groups_auto(data_to_be_compared, test_choice)
            %COMPARE_GROUPS_AUTO  Non-interactive group comparison for pipeline usage.
            %
            %   test_choice can be:
            %       'auto' (default), 't-test', 'ranksum', 'anova1', 'kruskalwallis'

            if nargin < 2 || isempty(test_choice)
                test_choice = 'auto';
            end

            cat_names = fieldnames(data_to_be_compared);
            n_groups = numel(cat_names);

            h = [];
            p = [];
            stats = [];
            c = [];
            test_used = '';

            if n_groups < 2
                return
            end

            if strcmpi(test_choice, 'auto')
                if n_groups == 2
                    test_choice = 'ranksum';
                else
                    test_choice = 'kruskalwallis';
                end
            end

            switch lower(test_choice)
                case 't-test'
                    [h, p, ~, stats] = ttest2( ...
                        data_to_be_compared.(cat_names{1}), ...
                        data_to_be_compared.(cat_names{2}));
                    test_used = 't-test';

                case 'ranksum'
                    [p, h, stats] = ranksum( ...
                        data_to_be_compared.(cat_names{1}), ...
                        data_to_be_compared.(cat_names{2}));
                    test_used = 'ranksum';

                case 'anova1'
                    [all_data, all_labels] = StatsUtils.prepare_group_vectors(data_to_be_compared, cat_names);
                    [p, ~, stats] = anova1(all_data, all_labels, 'off');
                    h = p < 0.05;
                    if ~isempty(stats)
                        c = multcompare(stats);
                    end
                    test_used = 'anova1';

                case 'kruskalwallis'
                    [all_data, all_labels] = StatsUtils.prepare_group_vectors(data_to_be_compared, cat_names);
                    [p, ~, stats] = kruskalwallis(all_data, all_labels, 'off');
                    h = p < 0.05;
                    if ~isempty(stats)
                        c = multcompare(stats);
                    end
                    test_used = 'kruskalwallis';

                otherwise
                    error('StatsUtils:invalidTestChoice', 'Unknown test choice: %s', test_choice);
            end
        end

    end % methods (Static)

    methods (Static, Access = private)

        function [all_data, all_labels] = prepare_group_vectors(data_to_be_compared, cat_names)
            %PREPARE_GROUP_VECTORS  Flatten group vectors and build labels for n-group tests.
            all_data = [];
            all_labels = {};
            for k = 1:numel(cat_names)
                d = data_to_be_compared.(cat_names{k});
                d = d(:);
                d = d(~isnan(d));
                all_data = [all_data; d]; %#ok<AGROW>
                all_labels = [all_labels; repmat(cat_names(k), numel(d), 1)]; %#ok<AGROW>
            end
        end

        function selected = select_from_list(options)
            %SELECT_FROM_LIST  Show a dropdown and return the chosen string.
            if numel(options) == 1
                selected = options{1};
                return
            end
            options_with_prompt = [{'-- select --'}, options(:)'];
            fig = uifigure('Name', 'Select test', 'Position', [400 400 300 120]);
            dd  = uidropdown(fig, 'Items', options_with_prompt, ...
                'Position', [20 60 260 30]);
            btn = uibutton(fig, 'Text', 'OK', 'Position', [100 20 100 30], ...
                'ButtonPushedFcn', @(~,~) delete(fig));
            waitfor(fig);
            selected = dd.Value;
        end

    end
end

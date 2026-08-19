function determine_execute_statistical_test(data_to_be_compared)
%DETERMINE_EXECUTE_STATISTICAL_TEST  Wrapper – delegates to StatsUtils.compare_groups.
    StatsUtils.compare_groups(data_to_be_compared);
end

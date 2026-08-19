classdef Recording_info
    properties
        Sampling_frequeny   % int – Hz
        Type_electrode      % str
        Date_record_str     % str
        ABF_info
    end

    methods
        function obj = Recording_info(sampling_frequeny, type_electrode, date_record_str, aBF_info)
            obj.Sampling_frequeny  = sampling_frequeny;
            obj.Type_electrode     = type_electrode;
            obj.Date_record_str    = date_record_str;
            obj.ABF_info           = aBF_info;
        end

        function descrip = full_description(obj)
            %FULL_DESCRIPTION  Return and display a human-readable summary.
            line1 = sprintf('Recorded at %d Hz with %s', ...
                obj.Sampling_frequeny, obj.Type_electrode);
            disp(line1);
            descrip = line1;
        end
    end
end
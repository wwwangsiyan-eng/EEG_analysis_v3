classdef FileLoaderFactory
%FILELOADERFACTORY  Static factory that returns a loading function handle
%   based on file extension.
%
%   Usage:
%       loader = FileLoaderFactory.get_loader('.abf');
%       [data, fs, tags, path, chn_wanted, chn_names] = loader(input_bundle);
%
%   Supported extensions:
%       .abf  – Axon Binary Format (pClamp / Axopatch)
%       .edf  – European Data Format (human EEG)
%       .ncs  – Neuralynx Continuous Signal
%       .ns*  – Blackrock NSx (ns1–ns6)
%       .rhd  – Intan RHD2000

    methods (Static)

        function func_handle = get_loader(file_type)
            %GET_LOADER  Return function handle for the given file extension.
            %   Returns [] and emits a warning for unknown extensions.
            switch lower(file_type)
                case '.abf'
                    func_handle = @loading_abf;
                case '.edf'
                    func_handle = @loading_EDF;
                case '.ncs'
                    func_handle = @loading_NLX_NCS;
                case {'.ns1', '.ns2', '.ns3', '.ns4', '.ns5', '.ns6', '.ns'}
                    func_handle = @loading_NSx;
                case '.rhd'
                    func_handle = @loading_rhd;
                otherwise
                    func_handle = [];
                    warning('FileLoaderFactory:unknownFormat', ...
                        'No loader registered for file type "%s".', file_type);
            end
        end

    end
end

function loading_func_handle = determine_loading_function(file_type)
%DETERMINE_LOADING_FUNCTION  Wrapper – delegates to FileLoaderFactory.get_loader.
    loading_func_handle = FileLoaderFactory.get_loader(file_type);
end
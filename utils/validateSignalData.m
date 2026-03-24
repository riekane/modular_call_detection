function validateSignalData(data)
% Validate required fields for signal data files.
required = {'sig','fs'};
missing = required(~isfield(data, required));
if ~isempty(missing)
    error('Signal file is missing required field(s): %s', strjoin(missing, ', '));
end
if ~isnumeric(data.sig) || ndims(data.sig) ~= 2 || isempty(data.sig)
    error('sig must be a non-empty numeric 2-D matrix [samples x channels].');
end
if ~isreal(data.sig) || any(~isfinite(data.sig(:)))
    error('sig must contain finite real numeric values only.');
end
if ~isscalar(data.fs) || ~isnumeric(data.fs) || ~isfinite(data.fs) || data.fs <= 0
    error('fs must be a finite positive numeric scalar.');
end
if isfield(data, 'sig_t') && ~isempty(data.sig_t)
    if ~isnumeric(data.sig_t) || numel(data.sig_t) ~= size(data.sig,1)
        error('sig_t must match the number of rows in sig when provided.');
    end
end
end

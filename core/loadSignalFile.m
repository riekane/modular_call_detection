function data = loadSignalFile(filePath)
% Load a raw signal file and normalize it into the internal data structure.
% Supported inputs:
%   - .mat : must contain at least sig and fs
%   - .wav : audio is read with audioread/audioinfo and converted to app data

if ~(ischar(filePath) || isstring(filePath))
    error('filePath must be a character vector or string scalar.');
end
filePath = char(filePath);

if ~isfile(filePath)
    error('Signal file not found: %s', filePath);
end

[~, ~, ext] = fileparts(filePath);
ext = lower(ext);

switch ext
    case '.mat'
        raw = load(filePath);
        data = raw;
        data.source_type = 'mat';
        data.source_fullfile = filePath;

    case '.wav'
        info = audioinfo(filePath);
        [sig, fs] = audioread(filePath);
        if isvector(sig)
            sig = sig(:);
        end

        data = struct();
        data.sig = double(sig);
        data.fs = double(fs);
        data.sig_t = (0:size(sig,1)-1)' ./ data.fs;
        data.num_ch_in_file = size(sig, 2);
        data.chsel = 1;
        data.source_type = 'wav';
        data.source_fullfile = filePath;
        data.audio_info = info;

        metadata = struct();
        metadata.NumChannels = info.NumChannels;
        metadata.SampleRate = info.SampleRate;
        metadata.TotalSamples = info.TotalSamples;
        metadata.Duration = info.Duration;
        metadata.BitsPerSample = info.BitsPerSample;
        if isfield(info, 'CompressionMethod')
            metadata.CompressionMethod = info.CompressionMethod;
        end
        if isfield(info, 'Artist')
            metadata.Artist = info.Artist;
        end
        if isfield(info, 'Comment')
            metadata.Comment = info.Comment;
        end
        if isfield(info, 'Title')
            metadata.Title = info.Title;
        end
        data.metadata = metadata;

    otherwise
        error('Unsupported signal file type: %s. Supported types are .mat and .wav', ext);
end

% Backfill fields expected elsewhere in the app.
if ~isfield(data, 'sig_t') || isempty(data.sig_t)
    data.sig_t = (0:size(data.sig,1)-1)' ./ data.fs;
else
    data.sig_t = data.sig_t(:);
end

if ~isfield(data, 'num_ch_in_file') || isempty(data.num_ch_in_file)
    data.num_ch_in_file = size(data.sig, 2);
end

if ~isfield(data, 'chsel') || isempty(data.chsel) || ~isscalar(data.chsel)
    data.chsel = 1;
end
end

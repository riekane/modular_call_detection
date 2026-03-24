function track = loadTrackFile(signalFileName, fps, defaultTrackPath)
% Load bat track file and infer valid track time interval.
track = [];
if nargin < 3 || isempty(defaultTrackPath)
    defaultTrackPath = pwd;
end
suggested = regexprep(signalFileName, '_mic_data', '_bat_pos');
[file, path] = uigetfile(fullfile(defaultTrackPath, '*.mat'), 'Select matching bat position file', fullfile(defaultTrackPath, suggested));
if isequal(file, 0)
    return;
end

raw = load(fullfile(path, file));
if ~isfield(raw, 'bat_pos') || isempty(raw.bat_pos) || ~iscell(raw.bat_pos) || isempty(raw.bat_pos{1})
    error('Selected track file must contain bat_pos{1}.');
end

firstValid = find(isfinite(raw.bat_pos{1}(:,1)), 1, 'first');
lastValid = find(isfinite(raw.bat_pos{1}(:,1)), 1, 'last');
if isempty(firstValid) || isempty(lastValid)
    error('Selected track file contains no valid bat positions.');
end

track = struct();
track.fname = file;
track.pname = path;
track.fs = fps;
track.time = [firstValid lastValid] / fps;
end

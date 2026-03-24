classdef CallDetectionApp < handle
    % Modular call detection and annotation app for multichannel mic data.
    %
    % Usage:
    %   addpath(genpath('modular_call_detection'));
    %   app = CallDetectionApp();
    %
    % Optional name-value:
    %   app = CallDetectionApp('SignalPath', 'C:\Data\Mic', ...
    %                          'DetectionPath', 'C:\Data\Detections', ...
    %                          'TrackPath', 'C:\Data\Tracks');

    properties
        Data struct = struct()
        Settings struct
        State struct
        UI struct
    end

    methods
        function obj = CallDetectionApp(varargin)
            obj.Settings = defaultSettings();
            obj.State = struct( ...
                'HasLoadedFile', false, ...
                'CurrentChannel', 1, ...
                'LastXLimMs', [], ...
                'IsUpdatingPlots', false, ...
                'LoadedSignalFile', '', ...
                'LoadedSignalPath', '' ...
            );

            obj.parseInputs(varargin{:});
            obj.buildUI();
            obj.refreshEnabledState();
            obj.setStatus('Ready. Load a microphone data file to begin.');
        end

        function delete(obj)
            figs = {'MainFigure','OverviewFigure'};
            for i = 1:numel(figs)
                if isfield(obj.UI, figs{i}) && ishghandle(obj.UI.(figs{i}))
                    try %#ok<TRYNC>
                        delete(obj.UI.(figs{i}));
                    end
                end
            end
        end

        function parseInputs(obj, varargin)
            if mod(numel(varargin), 2) ~= 0
                error('Inputs must be name-value pairs.');
            end
            for k = 1:2:numel(varargin)
                name = lower(string(varargin{k}));
                value = varargin{k+1};
                switch name
                    case "signalpath"
                        obj.Settings.Paths.Signal = value;
                    case "detectionpath"
                        obj.Settings.Paths.Detection = value;
                    case "trackpath"
                        obj.Settings.Paths.Track = value;
                    otherwise
                        error('Unknown parameter: %s', varargin{k});
                end
            end
        end

        function buildUI(obj)
            obj.UI = createMainFigure(obj);
            overview = createOverviewFigure(obj);
            obj.UI.OverviewFigure = overview.Figure;
            obj.UI.OverviewAxes = overview.Axes;
            obj.updateTitle();
        end

        function onClose(obj, ~, ~)
            delete(obj);
        end

        function onLoadFile(obj, ~, ~)
            [file, path] = uigetfile({ ...
                '*.mat;*.wav', 'Signal files (*.mat, *.wav)'; ...
                '*.mat', 'MAT-files (*.mat)'; ...
                '*.wav', 'WAV files (*.wav)'}, ...
                'Select microphone data file', obj.Settings.Paths.Signal);
            if isequal(file, 0)
                obj.setStatus('Load cancelled.');
                return;
            end

            try
                data = loadSignalFile(fullfile(path, file));
                validateSignalData(data);
            catch ME
                errordlg(ME.message, 'Load error', 'modal');
                obj.setStatus('Load failed.');
                return;
            end

            obj.Settings.Paths.Signal = path;
            obj.Data = obj.normalizeLoadedData(data, file, path);
            obj.State.HasLoadedFile = true;
            obj.State.LoadedSignalFile = file;
            obj.State.LoadedSignalPath = path;

            [~, signalBaseName, ~] = fileparts(file);
            detPath = fullfile(obj.Settings.Paths.Detection, [signalBaseName '_detected.mat']);
            if isfile(detPath)
                try
                    det = loadDetectionFile(detPath);
                    obj.applyLoadedDetection(det);
                    obj.setStatus(sprintf('Loaded signal and prior detections: %s', file));
                catch ME
                    warning('Could not load detection file: %s', ME.message);
                    obj.setStatus(sprintf('Loaded signal. Prior detection file could not be read: %s', file));
                end
            else
                if isfield(obj.Data, 'source_type')
                    obj.setStatus(sprintf('Loaded %s signal file: %s', upper(obj.Data.source_type), file));
                else
                    obj.setStatus(sprintf('Loaded signal file: %s', file));
                end
            end

            obj.State.CurrentChannel = min(max(1, obj.State.CurrentChannel), obj.Data.NumChannels);
            obj.UI.ChannelEdit.String = num2str(obj.State.CurrentChannel);
            obj.updateTitle();
            obj.refreshEnabledState();
            obj.updateOverview();
            obj.updatePlots(true);
        end

        function data = normalizeLoadedData(~, data, file, path)
            data.FileName = file;
            data.FilePath = path;
            data.NumChannels = size(data.sig, 2);
            data.num_ch_in_file = data.NumChannels;

            if ~isfield(data, 'sig_t') || isempty(data.sig_t)
                data.sig_t = (0:size(data.sig,1)-1)' ./ data.fs;
            else
                data.sig_t = data.sig_t(:);
            end

            if ~isfield(data, 'sig_rough') || ~isfield(data, 'sig_rough_t') || ~isfield(data, 'shift_gap') ...
                    || size(data.sig_rough,2) ~= data.NumChannels
                [data.sig_rough, data.sig_rough_t, data.shift_gap] = ...
                    buildRoughSignal(data.sig, data.fs, defaultSettings().Display.DecimationLength);
            end

            if ~isfield(data, 'chsel') || isempty(data.chsel) || ~isscalar(data.chsel)
                data.chsel = min(max(round(data.NumChannels/2),1), data.NumChannels);
            end

            if ~isfield(data, 'call')
                data.call = struct([]);
            end
            if ~isfield(data, 'aux_data')
                data.aux_data = struct([]);
            end
        end

        function applyLoadedDetection(obj, det)
            fieldsToCopy = {'call','aux_data','track','chsel','sig_rough','sig_rough_t','shift_gap','num_ch_in_file'};
            for i = 1:numel(fieldsToCopy)
                f = fieldsToCopy{i};
                if isfield(det, f)
                    obj.Data.(f) = det.(f);
                end
            end
            if isfield(obj.Data, 'chsel') && ~isempty(obj.Data.chsel)
                obj.State.CurrentChannel = obj.Data.chsel;
            elseif isfield(obj.Data, 'call') && ~isempty(obj.Data.call)
                obj.State.CurrentChannel = obj.Data.call(1).channel_marked;
            end
        end

        function onDetectCalls(obj, ~, ~)
            if ~obj.guardHasFile(), return; end

            if isfield(obj.Data, 'call') && ~isempty(obj.Data.call)
                choice = questdlg('Detections already exist. Replace them with a new run on the current channel?', ...
                    'Existing detections', 'Replace', 'Keep existing', 'Cancel', 'Keep existing');
                if ~strcmp(choice, 'Replace')
                    obj.setStatus('Detection left unchanged.');
                    return;
                end
            end

            try
                currentSignal = obj.Data.sig(:, obj.State.CurrentChannel);
                locs = detectCallsThreshold(currentSignal, obj.Data.fs, obj.Settings.Detection);
                obj.Data = buildCallStruct(obj.Data, locs, obj.State.CurrentChannel, obj.Settings.Detection);
                obj.Data.chsel = obj.State.CurrentChannel;
                obj.updatePlots(false);
                obj.updateOverview();
                obj.setStatus(sprintf('Detected %d call(s) on channel %d.', numel(locs), obj.State.CurrentChannel));
            catch ME
                errordlg(ME.message, 'Detection error', 'modal');
                obj.setStatus('Detection failed.');
            end
        end

        function onNextChannel(obj, ~, ~)
            if ~obj.guardHasFile(), return; end
            obj.State.CurrentChannel = obj.State.CurrentChannel + 1;
            if obj.State.CurrentChannel > obj.Data.NumChannels
                obj.State.CurrentChannel = 1;
            end
            obj.Data.chsel = obj.State.CurrentChannel;
            obj.UI.ChannelEdit.String = num2str(obj.State.CurrentChannel);
            obj.updatePlots(false);
            obj.updateOverview();
            obj.setStatus(sprintf('Viewing channel %d.', obj.State.CurrentChannel));
        end

        function onPreviousChannel(obj, ~, ~)
            if ~obj.guardHasFile(), return; end
            obj.State.CurrentChannel = obj.State.CurrentChannel - 1;
            if obj.State.CurrentChannel < 1
                obj.State.CurrentChannel = obj.Data.NumChannels;
            end
            obj.Data.chsel = obj.State.CurrentChannel;
            obj.UI.ChannelEdit.String = num2str(obj.State.CurrentChannel);
            obj.updatePlots(false);
            obj.updateOverview();
            obj.setStatus(sprintf('Viewing channel %d.', obj.State.CurrentChannel));
        end

        function onChannelEdited(obj, ~, ~)
            if ~obj.guardHasFile(), return; end
            value = str2double(obj.UI.ChannelEdit.String);
            if isnan(value) || ~isfinite(value)
                obj.UI.ChannelEdit.String = num2str(obj.State.CurrentChannel);
                return;
            end
            value = round(value);
            value = min(max(1, value), obj.Data.NumChannels);
            obj.State.CurrentChannel = value;
            obj.Data.chsel = value;
            obj.UI.ChannelEdit.String = num2str(value);
            obj.updatePlots(false);
            obj.updateOverview();
            obj.setStatus(sprintf('Viewing channel %d.', value));
        end

        function onAddMark(obj, ~, ~)
            if ~obj.guardHasFile(), return; end
            if isempty(obj.Data.call)
                obj.Data.call = struct([]);
                obj.Data.aux_data = struct([]);
            end

            figure(obj.UI.MainFigure);
            axes(obj.UI.AxesSpectrogram); %#ok<LAXES>
            [xMs, ~] = ginput(1);
            if isempty(xMs)
                obj.setStatus('Add mark cancelled.');
                return;
            end

            targetIdx = round((xMs/1e3) * obj.Data.fs);
            tol = round(obj.Settings.Detection.AddMarkToleranceSec * obj.Data.fs);
            searchIdx = max(1, targetIdx-floor(tol/2)) : min(size(obj.Data.sig,1), targetIdx+floor(tol/2));
            [~, localPeak] = max(abs(obj.Data.sig(searchIdx, obj.State.CurrentChannel)));
            peakIdx = searchIdx(localPeak);

            if ~isempty(obj.Data.call)
                if any(abs([obj.Data.call.locs] - peakIdx) < tol)
                    obj.setStatus('A nearby mark already exists.');
                    return;
                end
            end

            [callEntry, auxEntry] = createSingleCallEntry(obj.Data, peakIdx, obj.State.CurrentChannel, obj.Settings.Detection);
            obj.Data.call(end+1) = callEntry;
            obj.Data.aux_data(end+1) = auxEntry;
            obj.sortCalls();
            obj.updatePlots(false);
            obj.updateOverview();
            obj.setStatus(sprintf('Added mark at %.3f ms.', peakIdx/obj.Data.fs*1e3));
        end

        function onRemoveMarks(obj, ~, ~)
            if ~obj.guardHasFile(), return; end
            if isempty(obj.Data.call)
                obj.setStatus('No marks to remove.');
                return;
            end

            figure(obj.UI.MainFigure);
            axes(obj.UI.AxesSpectrogram); %#ok<LAXES>
            cp1 = get(obj.UI.AxesSpectrogram, 'CurrentPoint');
            rbbox;
            cp2 = get(obj.UI.AxesSpectrogram, 'CurrentPoint');

            x1 = min(cp1(1,1), cp2(1,1));
            x2 = max(cp1(1,1), cp2(1,1));
            idx1 = round((x1/1e3) * obj.Data.fs);
            idx2 = round((x2/1e3) * obj.Data.fs);

            locs = [obj.Data.call.locs];
            keep = ~(locs >= idx1 & locs <= idx2);
            removed = nnz(~keep);
            obj.Data.call = obj.Data.call(keep);
            obj.Data.aux_data = obj.Data.aux_data(keep);
            obj.updatePlots(false);
            obj.updateOverview();
            obj.setStatus(sprintf('Removed %d mark(s).', removed));
        end

        function onLoadTrack(obj, ~, ~)
            if ~obj.guardHasFile(), return; end
            fps = str2double(obj.UI.VideoFpsEdit.String);
            if isnan(fps) || fps <= 0
                errordlg('Video FPS must be a positive number.', 'Invalid FPS', 'modal');
                return;
            end
            try
                track = loadTrackFile(obj.Data.FileName, fps, obj.Settings.Paths.Track);
            catch ME
                errordlg(ME.message, 'Track error', 'modal');
                return;
            end
            if isempty(track)
                obj.setStatus('Track load cancelled.');
                return;
            end
            obj.Data.track = track;
            obj.Settings.Paths.Track = track.pname;
            obj.updatePlots(false);
            obj.updateOverview();
            obj.setStatus(sprintf('Loaded track file: %s', track.fname));
        end

        function onSave(obj, ~, ~)
            if ~obj.guardHasFile(), return; end
            if isempty(obj.Data.call)
                errordlg('No calls are available to save.', 'Nothing to save', 'modal');
                return;
            end
            obj.sortCalls();
            [~, signalBaseName, ~] = fileparts(obj.Data.FileName);
            defaultName = [signalBaseName '_detected.mat'];
            [file, path] = uiputfile('*.mat', 'Save detection results', fullfile(obj.Settings.Paths.Detection, defaultName));
            if isequal(file, 0)
                obj.setStatus('Save cancelled.');
                return;
            end
            saveDetectionResults(fullfile(path, file), obj.Data);
            obj.Settings.Paths.Detection = path;
            obj.setStatus(sprintf('Saved detections to %s', fullfile(path, file)));
        end

        function updatePlots(obj, resetView)
            if ~obj.guardHasFileSilently(), return; end
            if obj.State.IsUpdatingPlots, return; end
            obj.State.IsUpdatingPlots = true;
            try
                xLimBefore = [];
                if ishghandle(obj.UI.AxesSpectrogram)
                    xLimBefore = xlim(obj.UI.AxesSpectrogram);
                end
                plotDetailViews(obj.UI, obj.Data, obj.State.CurrentChannel, obj.Settings, resetView, xLimBefore);
                drawnow limitrate;
            catch ME
                warning('Plot update failed: %s', ME.message);
            end
            obj.State.IsUpdatingPlots = false;
        end

        function updateOverview(obj)
            if ~obj.guardHasFileSilently(), return; end
            try
                plotOverviewChannels(obj.UI.OverviewAxes, obj.Data, obj.State.CurrentChannel);
            catch ME
                warning('Overview update failed: %s', ME.message);
            end
        end

        function refreshEnabledState(obj)
            state = ternary(obj.State.HasLoadedFile, 'on', 'off');
            controls = {'ButtonDetect','ButtonPrev','ButtonNext','ButtonAdd','ButtonRemove','ButtonLoadTrack','ButtonSave','ChannelEdit','VideoFpsEdit','CaxisSlider'};
            for i = 1:numel(controls)
                if isfield(obj.UI, controls{i}) && ishghandle(obj.UI.(controls{i}))
                    set(obj.UI.(controls{i}), 'Enable', state);
                end
            end
        end

        function updateTitle(obj)
            baseName = 'Modular Call Detection';
            if obj.State.HasLoadedFile && ~isempty(obj.State.LoadedSignalFile)
                name = sprintf('%s - %s', baseName, obj.State.LoadedSignalFile);
            else
                name = baseName;
            end
            if isfield(obj.UI, 'MainFigure') && ishghandle(obj.UI.MainFigure)
                set(obj.UI.MainFigure, 'Name', name);
            end
            if isfield(obj.UI, 'OverviewFigure') && ishghandle(obj.UI.OverviewFigure)
                set(obj.UI.OverviewFigure, 'Name', [name ' (Overview)']);
            end
        end

        function setStatus(obj, txt)
            if isfield(obj.UI, 'StatusText') && ishghandle(obj.UI.StatusText)
                set(obj.UI.StatusText, 'String', txt);
            end
        end

        function tf = guardHasFile(obj)
            tf = obj.State.HasLoadedFile;
            if ~tf
                errordlg('Load a signal file first.', 'No file loaded', 'modal');
            end
        end

        function tf = guardHasFileSilently(obj)
            tf = obj.State.HasLoadedFile;
        end

        function sortCalls(obj)
            if isempty(obj.Data.call)
                return;
            end
            [~, ix] = sort([obj.Data.call.locs]);
            obj.Data.call = obj.Data.call(ix);
            if ~isempty(obj.Data.aux_data)
                obj.Data.aux_data = obj.Data.aux_data(ix);
            end
        end
    end
end

function result = ternary(cond, a, b)
if cond
    result = a;
else
    result = b;
end
end

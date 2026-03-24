function locs = detectCallsThreshold(signal, fs, settings)
% Interactive threshold detector using an absolute-value envelope.
%
% Returns sample indices of detected call peaks.

signal = signal(:);
if nargin < 3 || isempty(settings)
    settings = defaultSettings().Detection;
end

defaults = {num2str(settings.MinPulseIntervalMs), '', num2str(settings.EnvelopeWindowSamples)};
answer = inputdlg({ ...
    'Minimum pulse interval (ms):', ...
    'Peak threshold (blank = click interactively):', ...
    'Envelope smoothing window (samples):'}, ...
    'Detection settings', 1, defaults);

if isempty(answer)
    locs = [];
    return;
end

minPulseIntervalMs = str2double(answer{1});
manualThreshold = str2double(answer{2});
envWindow = round(str2double(answer{3}));

if isnan(minPulseIntervalMs) || minPulseIntervalMs <= 0
    error('Minimum pulse interval must be a positive number.');
end
if isnan(envWindow) || envWindow < 1
    envWindow = settings.EnvelopeWindowSamples;
end

env = movmean(abs(signal), envWindow);
minPeakDistance = max(1, round((minPulseIntervalMs / 1e3) * fs));

if isnan(manualThreshold)
    fig = figure('Name', 'Interactive threshold selection', 'NumberTitle', 'off', ...
        'Color', 'w', 'ToolBar', 'figure');
    plot(env, 'k');
    grid on;
    xlabel('Sample');
    ylabel('Smoothed |signal|');
    title({'Click the desired threshold level.', 'Close window or press Enter to cancel.'});
    [~, y] = ginput(1);
    if isempty(y)
        close(fig);
        locs = [];
        return;
    end
    manualThreshold = y;
    hold on;
    yline(manualThreshold, 'r--', 'Threshold', 'LineWidth', 1.2);
    drawnow;
    selection = questdlg('Use this threshold?', 'Confirm threshold', 'Yes', 'No', 'Yes');
    close(fig);
    if ~strcmp(selection, 'Yes')
        locs = [];
        return;
    end
end

[~, locs] = findpeaks(env, 'MinPeakHeight', manualThreshold, 'MinPeakDistance', minPeakDistance);
locs = unique(locs(:)');
end

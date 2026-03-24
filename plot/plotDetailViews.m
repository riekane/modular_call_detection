function plotDetailViews(ui, data, currentChannel, settings, resetView, prevXLim)
% Draw spectrogram and waveform for the current channel.
if nargin < 5, resetView = false; end
if nargin < 6, prevXLim = []; end

signal = data.sig(:, currentChannel);
fullXMs = [data.sig_t(1) data.sig_t(end)] * 1e3;

if resetView || isempty(prevXLim) || any(~isfinite(prevXLim))
    xLimMs = fullXMs;
else
    xLimMs = prevXLim;
    xLimMs(1) = max(fullXMs(1), xLimMs(1));
    xLimMs(2) = min(fullXMs(2), xLimMs(2));
    if xLimMs(2) <= xLimMs(1)
        xLimMs = fullXMs;
    end
end

idxStart = max(1, floor((xLimMs(1)/1e3) * data.fs));
idxEnd = min(size(data.sig,1), ceil((xLimMs(2)/1e3) * data.fs));
idxRange = idxStart:idxEnd;
segment = signal(idxRange);

segmentLength = numel(segment);
fftLen = max(settings.Display.MinFFTLength, 2^nextpow2(max(settings.Display.MinFFTLength, round(segmentLength / settings.Display.TargetSpectrogramBins))));
overlap = round(settings.Display.SpectrogramOverlapFraction * fftLen);
[~, F, T, P] = spectrogram(segment, fftLen, overlap, fftLen, data.fs);
Pdb = 10*log10(abs(P) + eps);

cla(ui.AxesSpectrogram);
imagesc(ui.AxesSpectrogram, T*1e3 + (idxRange(1)-1)/data.fs*1e3, F/1e3, Pdb);
axis(ui.AxesSpectrogram, 'xy');
colormap(ui.AxesSpectrogram, turbo);
xlabel(ui.AxesSpectrogram, 'Time (ms)');
ylabel(ui.AxesSpectrogram, 'Frequency (kHz)');
title(ui.AxesSpectrogram, sprintf('Spectrogram - Channel %d', currentChannel));

if ~isempty(Pdb)
    cMin = min(Pdb(:));
    cMax = max(Pdb(:));
    sliderVal = get(ui.CaxisSlider, 'Value');
    caxis(ui.AxesSpectrogram, [cMin + sliderVal*(cMax-cMin), cMax]);
end
xlim(ui.AxesSpectrogram, xLimMs);
hold(ui.AxesSpectrogram, 'on');

if ~isempty(data.call)
    locMs = [data.call.locs] / data.fs * 1e3;
    plot(ui.AxesSpectrogram, locMs, repmat(50, size(locMs)), 'm*', 'MarkerSize', 7, 'LineWidth', 1);
    [~, ix] = sort([data.call.locs]);
    text(ui.AxesSpectrogram, locMs(ix), repmat(100, size(ix)), string(1:numel(ix)), ...
        'Color', 'm', 'FontWeight', 'bold', 'BackgroundColor', 'w', 'FontSize', 9);
    text(ui.AxesSpectrogram, locMs(ix), repmat(110, size(ix)), string([data.call(ix).channel_marked]), ...
        'Color', 'b', 'FontWeight', 'bold', 'BackgroundColor', 'w', 'FontSize', 9);
end

if isfield(data, 'track')
    xline(ui.AxesSpectrogram, data.track.time(1)*1e3, 'm-', 'Track start', 'LineWidth', 1.3);
    xline(ui.AxesSpectrogram, data.track.time(2)*1e3, 'm-', 'Track end', 'LineWidth', 1.3);
end
hold(ui.AxesSpectrogram, 'off');

cla(ui.AxesTimeSeries);
plot(ui.AxesTimeSeries, data.sig_t*1e3, signal, 'k', 'LineWidth', 0.8);
grid(ui.AxesTimeSeries, 'on');
xlabel(ui.AxesTimeSeries, 'Time (ms)');
ylabel(ui.AxesTimeSeries, 'Amplitude');
title(ui.AxesTimeSeries, sprintf('Waveform - Channel %d', currentChannel));
xlim(ui.AxesTimeSeries, xLimMs);
hold(ui.AxesTimeSeries, 'on');
if ~isempty(data.call)
    locMs = [data.call.locs] / data.fs * 1e3;
    plot(ui.AxesTimeSeries, locMs, zeros(size(locMs)), 'm*', 'MarkerSize', 7, 'LineWidth', 1);
end
if isfield(data, 'track')
    xline(ui.AxesTimeSeries, data.track.time(1)*1e3, 'r-', 'LineWidth', 1.3);
    xline(ui.AxesTimeSeries, data.track.time(2)*1e3, 'r-', 'LineWidth', 1.3);
end
hold(ui.AxesTimeSeries, 'off');

linkaxes([ui.AxesSpectrogram ui.AxesTimeSeries], 'x');
end

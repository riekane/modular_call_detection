function bounds = estimateCallBounds(signal, ~)
% Estimate call start/end indices within a local extraction window.

signal = signal(:);
if isempty(signal)
    bounds = [1 1];
    return;
end

powerSignal = smoothdata(signal.^2, 'movmean', min(10, max(3, numel(signal))));
powerDb = smoothdata(10*log10(powerSignal + eps), 'movmean', min(50, max(5, floor(numel(signal)/8))));

baselineCount = min(250, numel(powerDb));
baseline = mean(powerDb(1:baselineCount));
[peakValue, peakIdx] = max(powerDb);

if peakValue - baseline > 6
    startLevel = baseline + 3;
    endLevel = baseline + 1;
else
    startLevel = baseline;
    endLevel = baseline;
end

startIdx = find(diff(sign(powerDb(1:peakIdx) - startLevel)) == 2, 1, 'last');
endIdxRel = find(diff(sign(powerDb(peakIdx:end) - endLevel)) == -2, 1, 'first');

if isempty(startIdx)
    startIdx = max(1, round(numel(signal)*0.1));
else
    startIdx = startIdx + 1;
end

if isempty(endIdxRel)
    endIdx = max(startIdx+1, round(numel(signal)*0.9));
else
    endIdx = peakIdx + endIdxRel - 1;
end

segment = signal(startIdx:endIdx);
if ~isempty(segment)
    tailEnv = smoothdata(segment.^2, 'movmean', max(3, round(numel(segment)/4)));
    [tailMax, tailPeakIdx] = max(tailEnv);
    tailDrop = find(tailEnv(tailPeakIdx:end) < tailMax * 1e-3, 1, 'first');
    if ~isempty(tailDrop)
        endIdx = min(numel(signal), startIdx + tailPeakIdx + tailDrop - 2);
    end
end

bounds = [max(1,startIdx), min(numel(signal), endIdx)];
if bounds(2) < bounds(1)
    bounds(2) = bounds(1);
end
end

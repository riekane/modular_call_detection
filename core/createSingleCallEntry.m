function [callEntry, auxEntry] = createSingleCallEntry(data, peakIndex, channel, settings)
% Build one call entry and its auxiliary extraction data.
if nargin < 4 || isempty(settings)
    settings = defaultSettings().Detection;
end

halfWindow = max(1, round(settings.EstimationWindowSec * data.fs));
extIdx = max(1, peakIndex-halfWindow) : min(size(data.sig,1), peakIndex+halfWindow);
callIdx = estimateCallBounds(data.sig(extIdx, channel), data.fs);

callEntry = emptyCallTemplate();
callEntry.locs = peakIndex;
callEntry.channel_marked = channel;
callEntry.bandwidth_ch = channel;
callEntry.duration_ch = channel;
callEntry.call_start_idx = extIdx(1) + callIdx(1) - 1;
callEntry.call_end_idx = extIdx(1) + callIdx(2) - 1;

auxEntry = struct('ext_idx', extIdx, 'call_idx', callIdx);
end

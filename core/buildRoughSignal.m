function [sigRough, sigRoughT, shiftGap] = buildRoughSignal(sig, fs, decimationLength)
% Build compressed per-channel envelope for overview plotting.
if nargin < 3 || isempty(decimationLength)
    decimationLength = 1000;
end

nBlocks = floor(size(sig,1) / decimationLength);
if nBlocks < 1
    sigRough = max(abs(sig), [], 1);
    sigRough = reshape(sigRough, 1, []);
    sigRoughT = 0;
else
    trimmed = sig(1:nBlocks*decimationLength, :);
    sigRough = zeros(nBlocks, size(sig,2));
    for ch = 1:size(sig,2)
        reshaped = reshape(trimmed(:,ch), decimationLength, []);
        sigRough(:,ch) = max(abs(reshaped), [], 1)';
    end
    sigRoughT = (0:nBlocks-1)' * decimationLength / fs;
end

shiftGap = ceil(max(sigRough(:)) / 0.01) * 0.01;
if ~isfinite(shiftGap) || shiftGap <= 0
    shiftGap = 1;
end
end

function outPath = make_demo_mic_file(outDir)
% Create a synthetic multichannel demo file for quick testing.
if nargin < 1 || isempty(outDir)
    outDir = pwd;
end
if ~exist(outDir, 'dir')
    mkdir(outDir);
end

fs = 250000;
durationSec = 2.5;
t = (0:1/fs:durationSec-1/fs)';
n = numel(t);
nCh = 4;

sig = 0.01 * randn(n, nCh);
callTimes = [0.25 0.62 1.05 1.45 1.90 2.15];
f0 = 45000;

for i = 1:numel(callTimes)
    center = round(callTimes(i) * fs);
    width = round(0.003 * fs);
    idx = max(1, center-width) : min(n, center+width);
    tt = ((idx - center) ./ fs)';
    burst = sin(2*pi*(f0 + 6000*sin(2*pi*80*tt)).*tt) .* hann(numel(idx));
    burst = burst(:);
    for ch = 1:nCh
        gain = 0.7 + 0.25*rand();
        delay = randi([-25 25]);
        idx2 = idx + delay;
        valid = idx2 >= 1 & idx2 <= n;
        sig(idx2(valid), ch) = sig(idx2(valid), ch) + gain * burst(valid);
    end
end

out.fname = 'demo_mic_data.mat'; %#ok<STRNU>
out.sig = sig;
out.fs = fs;
out.sig_t = t;
outPath = fullfile(outDir, 'demo_mic_data.mat');
save(outPath, '-struct', 'out');
fprintf('Demo file written to: %s\n', outPath);
end

function saveDetectionResults(filePath, data)
% Save detections in a compact interoperable structure.
out = struct();
out.fname = data.FileName;
out.pname = data.FilePath;
out.fs = data.fs;
out.num_ch_in_file = data.NumChannels;
out.chsel = data.chsel;
out.sig_rough = data.sig_rough;
out.sig_rough_t = data.sig_rough_t;
out.shift_gap = data.shift_gap;
out.call = data.call;
out.aux_data = data.aux_data;
if isfield(data, 'track')
    out.track = data.track;
end
save(filePath, '-struct', 'out');
end

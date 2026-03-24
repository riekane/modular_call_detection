function data = buildCallStruct(data, locs, selectedChannel, settings)
% Build standardized call and aux_data structures.
if nargin < 4 || isempty(settings)
    settings = defaultSettings().Detection;
end

if isempty(locs)
    data.call = struct([]);
    data.aux_data = struct([]);
    return;
end

n = numel(locs);
data.call = repmat(emptyCallTemplate(), n, 1);
data.aux_data = repmat(struct('ext_idx', [], 'call_idx', []), n, 1);

for i = 1:n
    [callEntry, auxEntry] = createSingleCallEntry(data, locs(i), selectedChannel, settings);
    data.call(i) = callEntry;
    data.aux_data(i) = auxEntry;
end
end

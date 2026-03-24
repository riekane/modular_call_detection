function plotOverviewChannels(ax, data, currentChannel)
% Draw stacked rough signals for all channels.
cla(ax);
if isempty(data.sig_rough)
    title(ax, 'No overview available');
    return;
end

offsets = (1:size(data.sig_rough,2)) .* data.shift_gap;
stacked = data.sig_rough + offsets;
plot(ax, data.sig_rough_t, stacked, 'LineWidth', 0.75);
grid(ax, 'on');
xlabel(ax, 'Time (s)');
ylabel(ax, 'Channel');
title(ax, 'Overview of all channels');

xlim(ax, data.sig_rough_t([1 end]));
yticks(ax, (1:data.NumChannels) .* data.shift_gap);
yticklabels(ax, channelLabelStrings(data.NumChannels));
ylim(ax, [0 (data.NumChannels + 1) * data.shift_gap]);

hold(ax, 'on');
yLine = currentChannel * data.shift_gap;
plot(ax, [data.sig_rough_t(1) data.sig_rough_t(end)], [yLine yLine], '--k', 'LineWidth', 1.4);

if isfield(data, 'track')
    xline(ax, data.track.time(1), 'm-', 'Track start', 'LineWidth', 1.4, 'LabelOrientation', 'horizontal');
    xline(ax, data.track.time(2), 'm-', 'Track end', 'LineWidth', 1.4, 'LabelOrientation', 'horizontal');
end
hold(ax, 'off');
end

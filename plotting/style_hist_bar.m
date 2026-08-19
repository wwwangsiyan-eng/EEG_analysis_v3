function style_hist_bar(plot_handle)
if nargin==0
    plot_handle=gca;
end
plot_handle.XAxis.TickLength = [0 0];
plot_handle.YAxis.TickLength = [0 0];
plot_handle.LineWidth=1;
set(plot_handle,'XAxisLocation','bottom', 'box','off')

all_axis=plot_handle.Children;
for axis=1:length(all_axis)
    this_axis=all_axis(axis);
    if isa(this_axis,'matlab.graphics.chart.primitive.Bar')
        this_axis.FaceColor='k';
    else
        this_axis.Color='k';
    end
    this_axis.LineWidth=1;

end

set(plot_handle,'color','none')
end
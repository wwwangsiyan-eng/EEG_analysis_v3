function style_box_plot(plot_handle)
if nargin==0
    plot_handle=gca;
end
plot_handle.XAxis.TickLength = [0 0];
plot_handle.YAxis.TickLength = [0 0];
plot_handle.LineWidth=1;
set(plot_handle,'XAxisLocation','bottom', 'box','off')

%set the color and width for box
box_handle = findobj(plot_handle,'Tag','Box');
box_handle.Color='k';
box_handle.LineWidth=1;

mean_handle = findobj(plot_handle, 'type', 'line', 'Tag', 'Median');
mean_handle.Color='k';
mean_handle.LineWidth=1;

ourlier_handle=findobj(plot_handle, 'type', 'line','Tag', 'Outliers');
for j = 1:numel(ourlier_handle)
    ourlier_handle(j).MarkerEdgeColor = 'k';
    ourlier_handle(j).LineWidth=1;
end
set(plot_handle,'color','none')
end
function [all_ax,fig]=display_data_with_figure(num_plots,data_for_table)
    all_ax=[];
    fig = uifigure('Position',[100 100 1200 700]);
    g = uigridlayout(fig,[num_plots,2]);
    
    for num=1:num_plots
        % Create a plot for each dataset
        ax = uiaxes(g);
        ax.Layout.Row = num;
        ax.Layout.Column = 1;
        all_ax=[all_ax,ax];
    end

    % Create a table for each plot
    uit = uitable(g, 'Data', data_for_table);
    uit.Layout.Row = [1,num_plots];
    uit.Layout.Column = 2;
end
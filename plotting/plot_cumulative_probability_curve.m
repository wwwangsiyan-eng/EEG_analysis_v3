function plot_cumulative_probability_curve(data_struct,colors)
% data_struct has to be a struct with each field being one curve to be
% plotted. Each field has to be one col
    figure

    fields = fieldnames(data_struct);
    hold on; % Prepare to plot multiple curves
    for i = 1:length(fields)
        this_color=colors{i};
        curveData = data_struct.(fields{i});
        sorted_data=sort(curveData);
        sorted_data=rmmissing(sorted_data);
        ranks_data=1/length(sorted_data):1/length(sorted_data):1;
        plot(sorted_data,ranks_data',this_color, 'DisplayName', fields{i}); % Plot each curve
    end
    hold off; % Release the hold on the current figure
    legend show; % Display legend for the curves
    set(gcf,'renderer','painters')
    figure
    hold on
    for data = 1:length(fields)
        this_color=colors{data};
        this_name=fields{data};
        histData = data_struct.(this_name);
        data_len=length(histData);
        
        histogram(histData,'Normalization','probability','FaceColor',this_color,'FaceAlpha',0.5)
        title(strcat(this_name,' n=',num2str(data_len)))
        set(gcf,'renderer','painters')
        legend show;
    end
end



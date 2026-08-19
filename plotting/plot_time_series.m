function plot_time_series(data_struct,fs,y_label)
all_names=fieldnames(data_struct);
for a=1:length(all_names)
    this_name=all_names{a};
    this_data=data_struct.(this_name);
    figure
    ax1=subplot(2,1,1);
    hold on
    for b=1:size(this_data,1)
        this_line=this_data(b,:);
        this_x=1/fs:1/fs:length(this_line)/fs;
        plot(this_x,this_line)
    end
    ylabel(y_label)
    ax2=subplot(2,1,2);
    mean_trace=mean(this_data,1,'omitnan');
    x_axis=1/fs:1/fs:length(mean_trace)/fs;
    stderror = std(this_data,1,'omitnan') / sqrt(size(this_data,1));
    top_trace=mean_trace+stderror;
    bot_trace=mean_trace-stderror;

    fill([x_axis, fliplr(x_axis)], [bot_trace, fliplr(top_trace)], [.5 .5 .5], EdgeColor='none');
    hold on
    plot(x_axis,mean_trace,'k')
    plot(x_axis,top_trace,'k')
    plot(x_axis,bot_trace,'k')
    linkaxes([ax1,ax2],'x')
    title(this_name)
end
end
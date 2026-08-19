function plot_averaged_line_one_trace(data_struct_mean,data_struct_error,fs,colors)
%only plots one layer in the struct
all_names=fieldnames(data_struct_mean);
figure

for a=1:length(all_names)
    this_color=colors;
    this_name=all_names{a};
    
    subplot(length(all_names),1,a);
    hold on
    mean_trace=data_struct_mean.(this_name);
    x_axis=1/fs:1/fs:length(mean_trace)/fs;
    stderror = data_struct_error.(this_name);
    top_trace=mean_trace+stderror;
    bot_trace=mean_trace-stderror;

    fill([x_axis, fliplr(x_axis)], [bot_trace, fliplr(top_trace)], this_color,'FaceAlpha',0.5,EdgeColor='none');

    plot(x_axis,mean_trace,this_color)
    plot(x_axis,top_trace,this_color)
    plot(x_axis,bot_trace,this_color)
    title(this_name)
    set(gcf,'renderer','painters')
end

end
function plot_box_with_stats_multiple_cat(organized_data,organized_cat,data_for_points,colors,y_label,file_seq,stats_summary)
if nargin < 7
    stats_summary = [];
end

data_table=organize_data_for_table_display(data_for_points,file_seq);
[all_ax,this_fig]=display_data_with_figure(3,data_table);
hold(all_ax,'on')
set(this_fig,'renderer','painters')
% violinplot
ax_violin=all_ax(1);
cat_names=fieldnames(data_for_points);
for cat=1:length(cat_names)
    this_cat_name=cat_names{cat};
    this_data=data_for_points.(this_cat_name);
    violin_obj(cat)=violinplot(ax_violin,cat,this_data);
    violin_obj(cat).FaceColor=colors{cat};
    plot_individual_points_onebar(ax_violin,this_data,cat)
end

ylabel(ax_violin,y_label)
xticks(ax_violin,1:length(cat_names))
xticklabels(ax_violin,cat_names);

% boxplot
ax_box=all_ax(2);
boxplot_obj=boxplot(ax_box,organized_data,organized_cat);
% set(ax_box,'renderer','painters')
ylabel(ax_box,y_label)
xlabel=ax_box.XTickLabels;
x_tick=ax_box.XTick;
cat_names=fieldnames(data_for_points);
box_lines = findobj(boxplot_obj, 'Tag', 'Box');
for a=1:length(cat_names)
    set(box_lines(a), 'Color', colors{a});
    this_cat_name=cat_names{a};
    search_ind=strcmp(xlabel,this_cat_name);
    cat_ind=find(search_ind==1);
    this_x_tick=x_tick(cat_ind);
    this_data=data_for_points.(this_cat_name);
    plot_individual_points_onebar(ax_box,this_data,this_x_tick)
end

%bar plot
ax_bar=all_ax(3);
[data_organized_for_bar,error_for_bar]=organize_data_for_bar(data_for_points);

for a=1:length(cat_names)
    this_cat_name=cat_names{a};
    this_data=data_for_points.(this_cat_name);
    this_mean=data_organized_for_bar(a);
    this_error=error_for_bar(a);
    bar_obj=bar(ax_bar,categorical({this_cat_name}),this_mean);
    errorbar(ax_bar,categorical({this_cat_name}),this_mean, this_error, 'Color', 'k'); 
    bar_obj.FaceColor=colors{a};
    
    plot_individual_points_onebar(ax_bar,this_data,a)
end

if isstruct(stats_summary) && isfield(stats_summary,'p') && ~isempty(stats_summary.p)
    this_fig.Name = sprintf('Statistical test (%s), p = %.4g', stats_summary.test_used, stats_summary.p);
end

end

function centile = comp_percentile(data,value)
    
    value = value(:);
    
    nless = sum(data < value);
    nequal = sum(data == value);
    centile = 100 * (nless + 0.5.*nequal) / length(data);
    
end

function data_table=organize_data_for_table_display(data_for_points,file_seq)
    data_struct=[];
    cat_names=fieldnames(data_for_points);
    max_length=find_length(data_for_points);
    for a=1:length(cat_names)
        this_cat_name=cat_names{a};
        this_data=data_for_points.(this_cat_name);
        this_file_list=file_seq.(this_cat_name);
        this_length=length(this_data);
        length_diff=max_length-this_length;
        this_data=[this_data;nan(length_diff,1)];
        this_names=[this_file_list;cell(length_diff,1)];
        data_struct(:).(strcat(this_cat_name,'_filelist'))=this_names;
        data_struct(:).(this_cat_name)=this_data;

    end
    data_table=struct2table(data_struct);
end

function max_length=find_length(data_for_points)
    cat_names=fieldnames(data_for_points);
    max_length=0;
    for a=1:length(cat_names)
        this_cat_name=cat_names{a};
        this_data=data_for_points.(this_cat_name);
        this_length=length(this_data);
        if this_length>max_length
            max_length=this_length;
        end
    end

end

function plot_individual_points_onebar(this_axis,this_data,xticks)
    for point=1:length(this_data)
        this_y=this_data(point);
        centile = comp_percentile(this_data,this_y);
        probability_point=centile/100;
        if probability_point>0.5
            probability_point=1-probability_point;
        end
        this_x=xticks+(rand-0.5)*probability_point;
        
        plot(this_axis,this_x,this_y,'ok')
    end
end

function [data_organized_for_bar,error_for_bar]=organize_data_for_bar(data_for_points)
    data_organized_for_bar=[];
    error_for_bar=[];
    cat_names=fieldnames(data_for_points);
    
    for a=1:length(cat_names)
        this_cat_name=cat_names{a};
        this_data=data_for_points.(this_cat_name);
        mean_this=mean(this_data);
        SEM = std(this_data)/sqrt(length(this_data));
        data_organized_for_bar=[data_organized_for_bar,mean_this];
        error_for_bar=[error_for_bar,SEM];
    end
end
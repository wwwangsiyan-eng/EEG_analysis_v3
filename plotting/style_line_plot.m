function style_line_plot(plot_handle)
if nargin==0
    plot_handle=gca;
end
XT = plot_handle.XTick;
YT=plot_handle.YTick;
h = findobj(plot_handle,'Type','line');

all_axis=plot_handle.Children;
for axis=1:length(all_axis)
    this_axis=all_axis(axis);
    if isa(this_axis,'matlab.graphics.chart.primitive.Bar')
        this_axis.FaceColor='k';
    elseif isa(this_axis,'matlab.graphics.chart.primitive.Scatter')
        this_axis.MarkerEdgeColor ='r';
    else
        % this_axis.Color ='k';
    end
    this_axis.LineWidth=1;

end


if length(XT)>=3
    X_begin=XT(end-1);
    % X_begin=round_last_digits(X_begin);
    X_end=XT(end);
    % X_end=round_last_digits(X_end);
    x_diff=X_end-X_begin;

else
    disp('I cannot do it')
    return
end

if length(XT)>=3
    Y_begin=YT(1);
    % Y_begin=round_last_digits(Y_begin);
    Y_end=YT(2);
    % Y_end=round_last_digits(Y_end);
    y_diff=Y_end-Y_begin;
    
else
    disp('I cannot do it')
    return
end
x_name=plot_handle.XLabel.String;
y_name=plot_handle.YLabel.String;
unit_x=get_unit_from_text(x_name);
unit_y=get_unit_from_text(y_name);

x_label=strcat(num2str(x_diff),' ',unit_x);
Y_label=strcat(num2str(y_diff),' ',unit_y);

x_labelX=X_begin+(0.5*x_diff);
x_labelY=Y_begin;

y_labelX=X_end;
y_labelY=Y_end-(0.5*y_diff);

hold on
plot(plot_handle,[X_end; X_end], [Y_begin; Y_end], '-k',  [X_begin; X_end], [Y_begin; Y_begin], '-k', 'LineWidth', 1)
hold off
x_label_handle=text(plot_handle,x_labelX,x_labelY, x_label, 'HorizontalAlignment','center','Interpreter', 'latex');
%x_labelY=x_labelY-0.5*x_label_handle.Extent(4);
%x_label_handle.Position=[x_labelX,x_labelY];
set(x_label_handle,'VerticalAlignment','top');
y_label_handle=text(plot_handle,y_labelX,y_labelY, Y_label, 'HorizontalAlignment','center','Interpreter', 'latex');

set(y_label_handle,'Rotation',90);
set(y_label_handle,'VerticalAlignment','top');
% y_labelX=y_labelX+0.5*y_label_handle.Extent(3);
% y_label_handle.Position=[y_labelX,y_labelY];
% set(gca, 'XTick', [10:2:34], 'XTickLabel',  {[] 12:2:32 []})    % Used temporarily to get the ‘text’ positions correct
set(plot_handle, 'Visible', 'off')
end

function unit_found=get_unit_from_text(str_axis)
loc_brac_front=strfind(str_axis,'(');
loc_brac_back=strfind(str_axis,')');
if ~isempty(loc_brac_front) && ~isempty(loc_brac_back)
    brac_before=loc_brac_front(end);
    brac_back=loc_brac_back(end);
else
    unit_found=nan;
    return
end
if brac_before<brac_back
    unit_found=str_axis(brac_before+1:brac_back-1);
else
    unit_found=nan;
    return
end
end

function number_round=round_last_digits(number_before) 
[n_integer,n_decimal]=find_num_dig(number_before);
if n_decimal>0
    number_round=round(number_before,n_decimal-1);
elseif n_decimal==0
    number_round=round(number_before,-1*(n_integer-1));
end
end

function [n_integer,n_decimal]=find_num_dig(this_number)
if this_number==0
    n_integer=0;
    n_decimal=0;
    return
end
n_integer=fix(log10(abs(this_number)));

n_decimal=countdecimal(this_number);


end

function [N_decimal] = countdecimal(value)
max_round_dec = 15;
for N_decimal = 0:max_round_dec
    val = rem(value,10^(-N_decimal));
    if val == 0
        return
    end
end
end
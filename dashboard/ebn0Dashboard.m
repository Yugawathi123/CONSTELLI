function ui = ebn0Dashboard()
% Interactive SIMULATION of the blind Eb/N0 estimator. Choose a link, press Run, compare with the truth.
%   setup_paths; ebn0Dashboard
% Returns the controls so that tests/test_dashboard.m can press the buttons.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'source'), fullfile(root,'solution'), fullfile(root,'tests'));
% Laid out like a bench instrument: traces on top, settings along the bottom, readings on the right.
paper = [.93 .95 .97];  white = [1 1 1];  ink = [.10 .13 .20];  soft = [.36 .40 .47];  navy = [.07 .16 .33];
blue = [.05 .38 .85];  orange = [.82 .34 .04];  teal = [0 .50 .50];  violet = [.45 .27 .72];  green = [.04 .50 .30];
weak = [.86 .22 .20];  fair = [.95 .68 .10];  good = [.16 .66 .36];           % gauge zones: up to 6 dB (counts double), 6 to 10, above 10
face = 'Bahnschrift';
ui.fig = uifigure('Name','Eb/N0 estimator (Simulation)', 'Position',[40 50 1320 780], 'Color',paper);  theme(ui.fig,'light');
main = uigridlayout(ui.fig, [3 2], 'RowHeight',{50,'1x',122}, 'ColumnWidth',{'1x',318}, 'BackgroundColor',paper, ...
                    'Padding',[16 12 16 12], 'RowSpacing',10, 'ColumnSpacing',16);

bar = place(uigridlayout(main, [1 6], 'ColumnWidth',{'fit',104,'1x',110,96,140}, 'Padding',[14 9 10 9], 'BackgroundColor',navy), 1, [1 2]);
text(bar, 'Eb/N0 estimator', 22, white);
tag(text(bar, 'SIMULATION', 13, white), orange);
ui.status = text(bar, '', 13, [.80 .87 .97]);  ui.status.HorizontalAlignment = 'right';
ui.animate = uicheckbox(bar, 'Text','Play replay', 'Value',true, 'FontName',face, 'FontSize',13, 'FontColor',white, ...
    'Tooltip','After each run, show the finished result block by block.');
ui.save = uibutton(bar, 'Text','Save plot', 'Enable','off', 'FontName',face, 'ButtonPushedFcn',@savePlot);
ui.csv  = uibutton(bar, 'Text','Export results.csv', 'Enable','off', 'FontName',face, 'ButtonPushedFcn',@saveCsv);

plots = place(uigridlayout(main, [2 1], 'RowHeight',{'2.4x','1x'}, 'Padding',[0 0 0 0], 'RowSpacing',6, 'BackgroundColor',paper), 2, 1);
ui.axLink = uiaxes(plots);  ui.axPower = uiaxes(plots);

% Readings: ours beside the baseline, then every block
read = place(uigridlayout(main, [8 3], 'RowHeight',{22,34,22,22,22,22,112,'1x'}, 'ColumnWidth',{'1x',88,88}, 'Padding',[0 0 0 0], ...
                          'RowSpacing',3, 'ColumnSpacing',6, 'BackgroundColor',paper), 2, 2);
text(read, 'Error, dB', 12, soft);  tag(text(read, 'Ours', 13, white), blue);  tag(text(read, 'M2M4', 13, white), orange);
text(read, 'Weighted RMS', 13, ink);  ui.rms = right(text(read, '-', 22, blue));  ui.base = right(text(read, '-', 22, orange));
text(read, 'Bias (mean)', 13, ink);   ui.bias = right(text(read, '-', 14, ink));  ui.baseBias = right(text(read, '-', 14, ink));
text(read, 'Worst block', 13, ink);   ui.worst = right(text(read, '-', 14, ink));  ui.baseWorst = right(text(read, '-', 14, ink));
text(read, 'Time on this PC', 13, ink);  ui.time = right(text(read, '-', 14, ink));  ui.time.Layout.Column = [2 3];
ui.now = place(text(read, '', 13, white), 6, [1 3]);  tag(ui.now, navy);
ui.gauge = place(uigauge(read, 'semicircular', 'Limits',[0 22], 'MajorTicks',[2 6 10 15 20], 'ScaleColors',{weak,fair,good}, ...
    'ScaleColorLimits',[0 6; 6 10; 10 22], 'BackgroundColor',white, 'FontName',face, 'FontSize',11), 7, [1 3]);
ui.table = uitable(read, 'ColumnName',{'Block','True','Ours','1 sigma','Error'}, 'RowName',{}, 'ColumnWidth',{48,'1x','1x','1x','1x'}, ...
                   'ColumnFormat',{'char','char','char','char','char'}, 'FontName',face, 'FontSize',12, 'BackgroundColor',[white; .955 .955 .94]);
ui.table.Layout.Row = 8;  ui.table.Layout.Column = [1 3];
addStyle(ui.table, uistyle('HorizontalAlignment','right'));

% Settings: name above control, in signal-chain order (transmitter, channel, receiver)
box = place(uipanel(main, 'BorderType','line', 'BorderColor',[.74 .74 .71], 'BackgroundColor',white), 3, [1 2]);
set1 = uigridlayout(box, [3 9], 'RowHeight',{22,18,30}, 'ColumnWidth',{96,104,'1x','1x','1x','1x',116,96,130}, ...
                    'Padding',[14 12 14 10], 'RowSpacing',4, 'ColumnSpacing',14, 'BackgroundColor',white);
group('Link', [1 3], blue);  group('Channel', [4 5], violet);  group('Receiver gain', [6 7], orange);  group('Repeat', 8, teal);
ui.mod     = control(1, 'Modulation', @uidropdown, 'Items',{'BPSK','QPSK','PCM/FM'}, 'Value','QPSK');
ui.profile = control(2, 'Profile', @uidropdown, 'Items',{'Constant','Ramp','Steps'}, 'Value','Steps', 'ValueChangedFcn',@newProfile);
ui.ebn0    = control(3, 'Eb/N0 values, dB', @uieditfield, 'Value','12 5 10', ...
                     'Tooltip','Constant: one value. Ramp: start and end. Steps: 2 to 6 values, equal lengths.');
ui.cfo     = control(4, 'Carrier offset, %', @uispinner, 'Limits',[-2 2], 'Step',0.1, 'Value',-1.5, ...
                     'Tooltip','Percent of the bit rate');
ui.shaped  = control(5, 'Noise', @uicheckbox, 'Text','Shaped by IF filter', 'Value',true);
ui.gain    = control(6, 'Gain step, dB', @uispinner, 'Limits',[-12 12], 'Step',1, 'Value',6);
ui.gainAt  = control(7, 'At block', @uispinner, 'Limits',[0.5 19.5], 'Step',0.5, 'Value',8.4);
ui.seed    = control(8, 'Random seed', @uispinner, 'Limits',[0 1e6], 'Step',1, 'Value',2);
ui.run  = uibutton(set1, 'Text','Run', 'FontName',face, 'FontSize',17, 'FontColor','w', 'FontWeight','bold', 'BackgroundColor',green, 'ButtonPushedFcn',@runOnce);
ui.run.Layout.Row = [1 3];  ui.run.Layout.Column = 9;
last = [];
runOnce();                                                   % open with a worked example, not empty axes

    function h = place(h, row, col)
        h.Layout.Row = row;  h.Layout.Column = col;
    end

    function h = text(parent, txt, size, color)
        h = uilabel(parent, 'Text',txt, 'FontName',face, 'FontSize',size, 'FontColor',color);
    end

    function h = right(h)
        h.HorizontalAlignment = 'right';
    end

    function tag(h, color)
        set(h, 'BackgroundColor',color, 'HorizontalAlignment','center', 'FontWeight','bold');
    end

    function group(txt, col, color)
        tag(place(text(set1, txt, 13, white), 1, col), color);
    end

    function c = control(col, txt, make, varargin)
        place(text(set1, txt, 13, ink), 2, col);
        c = place(make(set1, varargin{:}, 'FontName',face, 'FontSize',14), 3, col);
    end

    function newProfile(~,~)
        examples = {'10','4 16','12 5 10'};
        ui.ebn0.Value = examples{strcmp(ui.profile.Items, ui.profile.Value)};
    end

    function runOnce(varargin)
        ui.status.Text = 'Running...';  ui.run.Enable = 'off';  drawnow;
        again = onCleanup(@() enableRun());
        try
            v = str2double(split(strtrim(string(ui.ebn0.Value)))).';
            want = struct('Constant',[1 1], 'Ramp',[2 2], 'Steps',[2 6]).(ui.profile.Value);
            assert(all(isfinite(v)) && numel(v) >= want(1) && numel(v) <= want(2), ...
                '%s needs %s value(s), separated by spaces.', ui.profile.Value, strjoin(string(unique(want)),' to '));
            assert(all(v >= 2 & v <= 20), 'Eb/N0 values must be between 2 and 20 dB.');
            switch ui.profile.Value
                case 'Constant', t = v*ones(1,20);
                case 'Ramp',     t = linspace(v(1), v(2), 20);
                case 'Steps',    t = v(ceil((1:20)*numel(v)/20));
            end
            name = strrep(ui.mod.Value,'/','');  sps = 8;  a = 0.35;
            rng(ui.seed.Value, 'twister');
            [r, truth] = makeSignal(name, sps, a, t, struct('cfo',ui.cfo.Value/100, 'timing',rand-0.5, ...
                'gainStep_dB',ui.gain.Value, 'gainPos',ui.gainAt.Value/20, 'shaped',ui.shaped.Value));
            ui.save.Enable = 'off';  ui.csv.Enable = 'off';
            busy = uiprogressdlg(ui.fig, 'Title','Estimating', 'Message',"Finding Eb/N0 of 20 " + ui.mod.Value + " blocks", 'Indeterminate','on');
            closeBusy = onCleanup(@() delete(busy));                    % also closes it if the estimator fails
            tic;  o = estimateBlocks(r, name, sps, a);  sec = toc;      % IQ and metadata only, never the truth
            delete(busy);
            show(r, truth, o, smoothProfile(o.info.m2m4, name), sps, sec);
        catch e
            if ~isvalid(ui.fig), return; end                            % window closed during a run
            ui.status.Text = e.message;
        end
    end

    function enableRun()
        if isvalid(ui.fig), ui.run.Enable = 'on'; end
    end

    function show(r, truth, o, base, sps, sec)
        b = (0:19).';  step = ui.gain.Value;  at = ui.gainAt.Value - 0.5;      % block centres sit on whole numbers
        ax = ui.axLink;  delete(allchild(ax));  hold(ax,'on');           % cla would leave hidden items behind
        for z = {[-90 6],weak; [6 10],fair; [10 90],good}.'
            fill(ax, [-.5 19.5 19.5 -.5], z{1}([1 1 2 2]), z{2}, 'FaceAlpha',0.10, 'EdgeColor','none', 'HandleVisibility','off');
        end
        fill(ax, [b; flipud(b)], [o.est-o.sig; flipud(o.est+o.sig)], blue, 'FaceAlpha',0.25, 'EdgeColor','none', 'DisplayName','Ours, 1 sigma');
        plot(ax, b, truth, '-', 'Color',ink, 'LineWidth',3.5, 'DisplayName','True');
        plot(ax, b, base, '--', 'Color',orange, 'LineWidth',1.6, 'DisplayName','M2M4, smoothed');
        plot(ax, b, o.raw, 'o', 'Color',blue, 'MarkerSize',7, 'MarkerFaceColor',[.72 .86 1], 'DisplayName','Ours, per block');
        plot(ax, b, o.est, '-', 'Color',[.20 .62 1], 'LineWidth',2, 'DisplayName','Ours, smoothed');
        dress(ax, 'Eb/N0, dB');  all = [truth; base; o.raw];  ylim(ax, [floor(min(all))-1, ceil(max(all))+1]);
        legend(ax, 'Orientation','horizontal', 'Location','northoutside', 'Box','off', 'FontName',face, 'FontSize',10);
        ax.Legend.FontWeight = 'normal';
        ax = ui.axPower;  delete(allchild(ax));  hold(ax,'on');  p = 10*log10(mean(reshape(abs(r).^2, 1024*sps, []))).';
        low = floor(min(p))-1;  fill(ax, [b; 19; 0], [p; low; low], teal, 'FaceAlpha',0.25, 'EdgeColor','none');
        plot(ax, b, p, '-', 'Color',teal, 'LineWidth',2.2);
        dress(ax, 'Received power, dB');  ylim(ax, [low, ceil(max(p))+1]);  xlabel(ax, 'Block');
        if step ~= 0
            xline(ui.axLink, at, ':', 'Color',soft, 'LineWidth',1.2, 'HandleVisibility','off');
            xline(ax, at, ':', sprintf('gain %+g dB', step), 'Color',soft, 'LineWidth',1.2, 'FontName',face, 'LabelOrientation','horizontal', ...
                  'LabelVerticalAlignment','bottom');
        end
        rows = [compose('%d',b) compose('%.2f',[truth o.est o.sig]) compose('%+.2f',o.est-truth)];  removeStyle(ui.table);
        addStyle(ui.table, uistyle('HorizontalAlignment','right'));
        if ui.animate.Value, replay(rows, o.est); end
        if ~isvalid(ui.fig), return; end
        ui.table.Data = rows;  ui.gauge.Value = max(min(o.est(20),22),0);  ui.now.Text = sprintf('Block 19:  %.2f dB', o.est(20));
        e = abs(o.est - truth);  shade = {e<0.2,[.82 .95 .86]; e>=0.2&e<0.5,[1 .92 .72]; e>=0.5,[.98 .80 .78]};
        for i = 1:3
            k = find(shade{i,1});  if ~isempty(k), addStyle(ui.table, uistyle('BackgroundColor',shade{i,2}), 'cell', [k 5*ones(numel(k),1)]); end
        end
        [ui.rms.Text, ui.bias.Text, ui.worst.Text] = errors(o.est, truth);
        [ui.base.Text, ui.baseBias.Text, ui.baseWorst.Text] = errors(base, truth);
        ui.time.Text = sprintf('%.2f s', sec);
        bad = unique(o.flag(o.flag ~= ""));
        ui.status.Text = sprintf('Done. %s, seed %d. No warnings.', ui.mod.Value, ui.seed.Value);
        if ~isempty(bad), ui.status.Text = "Warning: " + strjoin(bad, ', '); end
        last = table(repmat("simulation",20,1), b, o.est, o.sig, 'VariableNames',{'file','block','ebn0_db','uncertainty_db'});
        ui.save.Enable = 'on';  ui.csv.Enable = 'on';
    end

    function replay(rows, est)
        % Uncovers the finished plots from left to right. Nothing is computed here.
        len = 4;  shown = 0;  axs = [ui.axLink ui.axPower];           % seconds
        for h = [ui.rms ui.bias ui.worst ui.base ui.baseBias ui.baseWorst ui.time], h.Text = '-'; end
        ui.table.Data = cell(0,5);  ui.status.Text = 'Replay of the finished simulation';
        for i = 2:-1:1
            y = axs(i).YLim;  hold(axs(i),'on');
            cover(i) = patch(axs(i), [-.5 19.5 19.5 -.5], y([1 1 2 2]), white, 'EdgeColor','none', 'HandleVisibility','off');
            edge(i) = plot(axs(i), [-.5 -.5], y, '-', 'Color',violet, 'LineWidth',2.5, 'HandleVisibility','off');
        end
        clock = tic;  t = 0;
        while t < 1 && isvalid(ui.fig)
            t = min(toc(clock)/len, 1);  x = -0.5 + 20*t;
            set(cover, 'XData',[x 19.5 19.5 x]);  set(edge, 'XData',[x x]);
            k = min(floor(x+0.5)+1, 20);                              % block under the cursor
            ui.gauge.Value = max(min(interp1(0:19, est, min(max(x,0),19)), 22), 0);
            if k > shown
                shown = k;  ui.table.Data = rows(1:k,:);  scroll(ui.table,'bottom');
                ui.now.Text = sprintf('Block %d:  %.2f dB', k-1, est(k));
            end
            pause(0.02);
        end
        if isvalid(ui.fig), delete([cover edge]);  scroll(ui.table,'top'); end
    end

    function dress(ax, name)
        hold(ax,'off');  set(ax, 'Color',white, 'FontName',face, 'FontSize',12, 'XColor',soft, 'YColor',soft, 'XLim',[-0.5 19.5], ...
            'XTick',0:19, 'TickLength',[0 0], 'Box','on', 'XGrid','off', 'YGrid','on', 'GridColor',[.6 .6 .58]);
        ylabel(ax, name, 'Color',ink);  ax.Toolbar.Visible = 'off';
    end

    function [rmsTxt, biasTxt, worstTxt] = errors(x, truth)
        e = x - truth;  [~, w] = max(abs(e));
        rmsTxt = sprintf('%.3f', psScore(x, truth, ones(20,1)).rms);  biasTxt = sprintf('%+.3f', mean(e));
        worstTxt = sprintf('%+.2f at %d', e(w), w-1);
    end

    function f = stamped(folder, ext)
        f = fullfile(root, 'results', folder, ['dashboard_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')) ext]);
        if ~isfolder(fileparts(f)), mkdir(fileparts(f)); end
    end

    function savePlot(~,~)
        f = stamped('plots','.png');  exportapp(ui.fig, f);  ui.status.Text = "Saved " + f;
    end

    function saveCsv(~,~)
        f = stamped('data','_results.csv');  writetable(last, f);  ui.status.Text = "Saved " + f;
    end
end

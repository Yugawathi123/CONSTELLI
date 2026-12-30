function log = liveMonitor(source, modName, opt)
% Live link-margin monitor. Close the window to stop.
%   liveMonitor('sim', 'QPSK')                  simulated radio, no hardware needed
%   liveMonitor('sdr', 'BPSK')                  ADALM-Pluto loopback (see hardware/README.md)
%   liveMonitor('file', 'path/to/NAME.json')    replay of one recording
% opt (all optional): .bitRate (100e3), .nReads (inf), .threshold (6 dB), .visible, .radio (see radioLink)
% Reading samples never waits for the estimator: estimates run in the background. If they fall behind,
% whole stretches are skipped on the display (counted as "skipped"), but no samples are dropped.
if nargin < 1, source = 'sim'; end
if nargin < 2, modName = 'QPSK'; end
if nargin < 3, opt = struct; end
o = struct('bitRate',100e3, 'nReads',inf, 'threshold',6, 'visible','on', 'radio',struct);
for f = fieldnames(opt).', o.(f{1}) = opt.(f{1}); end
switch source
    case 'file', [link, d] = fileLink(modName);  modName = d.mod;  open = @() link;
    case 'sdr',  d = demoWaveform(modName, o.bitRate);  open = @() radioLink(d, 'pluto', o.radio);
    case 'sim',  d = demoWaveform(modName, o.bitRate);  open = @() radioLink(d, 'fake', o.radio);
    otherwise,   error('source must be sim, sdr or file');
end
tBlock = 1024/d.bitRate;  nMax = 20;                      % most estimates waiting at once
log = struct('n',[], 'raw',[], 'est',[], 'sig',[], 'flag',strings(0,1), 'S_dB',[], 'known',[], ...
             'delay',[], 'lost',0, 'skipped',0, 'reads',0);
H = drawWindow(modName, o);  drawnow;  if isfield(d,'clean'), warmUp(d); end
link = open();  closeLink = onCleanup(link.close);         % start the radio last, so nothing overflows
job = {};  hint = [];  isFM = strcmp(modName,'PCMFM');  start = tic;  drawn = 0;
while (log.reads < o.nReads || ~isempty(job)) && isvalid(H.fig)
    if log.reads < o.nReads
        [x, info] = link.read();
        if isempty(x), o.nReads = log.reads;  continue; end
        log.reads = log.reads + 1;  log.lost = log.lost + info.lost;
        limit = nMax;  if isFM && isempty(hint), limit = 1; end   % the first PCM/FM lock is slow
        if numel(job) < limit
            fut = parfeval(backgroundPool, @estimateBlocks, 1, x, modName, d.sps, d.rolloff, hint);
            job{end+1} = struct('f',fut, 'n',(log.reads-1)*10 + (1:10).', 'known',info.known, 't',toc(start)); %#ok<AGROW>
        else
            log.skipped = log.skipped + 1;
        end
    else
        wait(job{1}.f);
    end
    while ~isempty(job) && strcmp(job{1}.f.State, 'finished')
        r = fetchOutputs(job{1}.f);  hint = [];
        if all(r.flag == ""), hint = r.info; end
        for i = 1:numel(r.raw)                            % past blocks only: no look-ahead
            log.raw(end+1,1) = r.raw(i);  log.flag(end+1,1) = r.flag(i);  log.S_dB(end+1,1) = r.S_dB(i);
            j = find(log.flag(max(1,end-19):end) == "") + max(0,numel(log.raw)-20);
            if r.flag(i) ~= "", e = r.raw(i);  s = r.sig(i);
            else, [e, s] = smoothProfile(log.raw(j), modName); end
            log.est(end+1,1) = e(end);  log.sig(end+1,1) = s(end);
        end
        log.n = [log.n; job{1}.n];  log.known = [log.known; job{1}.known];
        log.delay(end+1,1) = toc(start) - job{1}.t;  job(1) = [];
    end
    if toc(start) - drawn > 0.15 && ~isempty(log.n), draw(H, log, o, tBlock, source);  drawn = toc(start); end
end
if isvalid(H.fig) && ~isempty(log.n), draw(H, log, o, tBlock, source); end
end

function warmUp(d)
% The first call on each background worker is slow, so make it before any samples are streaming.
x = d.clean(1:10*1024*d.sps);  x = x + 0.2*max(abs(x))*complex(randn(size(x)), randn(size(x)));
for i = backgroundPool().NumWorkers:-1:1, f(i) = parfeval(backgroundPool, @estimateBlocks, 1, x, d.mod, d.sps, d.rolloff); end
wait(f);
end

function H = drawWindow(modName, o)
H.fig = figure('Name','Eb/N0 link monitor', 'NumberTitle','off', 'Visible',o.visible, 'Color','w', 'Position',[100 100 1000 620]);
if exist('theme','file') || exist('theme','builtin'), theme(H.fig, 'light'); end
H.big = annotation(H.fig, 'textbox', [0.07 0.86 0.4 0.12], 'EdgeColor','none', 'FontSize',30, 'FontWeight','bold');
H.txt = annotation(H.fig, 'textbox', [0.47 0.86 0.5 0.12], 'EdgeColor','none', 'FontSize',12);
H.ax = axes(H.fig, 'Position',[0.07 0.36 0.9 0.48]);  hold(H.ax,'on');  grid(H.ax,'on');
H.band = plot(H.ax, NaN, NaN, '-', 'Color',[0.55 0.75 0.95]);
H.known = plot(H.ax, NaN, NaN, 'k-', 'LineWidth',1.5);
H.raw = plot(H.ax, NaN, NaN, '.', 'Color',[0.6 0.6 0.6]);
H.est = plot(H.ax, NaN, NaN, '-', 'Color',[0 0.35 0.75], 'LineWidth',2);
H.bad = plot(H.ax, NaN, NaN, 'x', 'Color',[0.8 0.1 0.1]);
yline(H.ax, o.threshold, '--', 'Threshold', 'Color',[0.75 0.35 0]);
ylim(H.ax, [0 22]);  ylabel(H.ax, 'Eb/N0 (dB)');  title(H.ax, [strrep(modName,'PCMFM','PCM/FM') ': blind estimate, one point per 1,024 bits']);
legend([H.known H.raw H.est H.band H.bad], {'Known-bit reference','Raw blocks','Blind estimate','\pm1\sigma','Not trusted'}, ...
       'Location','southwest', 'Orientation','horizontal', 'AutoUpdate','off');
H.ax2 = axes(H.fig, 'Position',[0.07 0.09 0.9 0.18]);  H.pow = plot(H.ax2, NaN, NaN, 'Color',[0.3 0.3 0.3]);  grid(H.ax2,'on');
ylabel(H.ax2, 'Signal (dB)');  xlabel(H.ax2, 'Block');
end

function draw(H, log, o, tBlock, source)
j = max(1, numel(log.n)-399):numel(log.n);  n = log.n(j);  e = log.est(j);  s = log.sig(j);  bad = log.flag(j) ~= "";
gap = [diff(n) > 1; false];                               % do not draw lines across skipped stretches
z = log.known(j);  z(gap) = NaN;  set(H.known, 'XData',n, 'YData',z);  set(H.raw, 'XData',n, 'YData',log.raw(j));
g = e;  g(bad | gap) = NaN;  set(H.est, 'XData',n, 'YData',g);  set(H.bad, 'XData',n(bad), 'YData',max(e(bad),0));
set(H.band, 'XData',[n; NaN; n], 'YData',[g-s; NaN; g+s]);
z = log.S_dB(j);  z(gap) = NaN;  set(H.pow, 'XData',n, 'YData',z);
w = [n(1) max(n(end), n(1)+50)];  xlim(H.ax, w);  xlim(H.ax2, w);
if bad(end)
    set(H.big, 'String',sprintf('%.1f dB ?', e(end)), 'Color',[0.6 0.6 0.6]);  why = "NOT TRUSTED: " + log.flag(end);
else
    set(H.big, 'String',sprintf('%.1f \\pm %.2f dB', e(end), s(end)), 'Color',[0 0.35 0.75]);
    k = max(1,numel(e)-19):numel(e);  k = k(~bad(k));  why = explainChange(e(k), log.S_dB(j(k)));
    [p, ~] = smoothProfile(log.raw(j(k)), 'BPSK');
    if numel(p) > 4
        slope = p(end) - p(end-1);  t = (o.threshold - p(end))/slope*tBlock;
        if abs(slope) > 0.02 && t > 0 && t < 60, why = why + sprintf(" | reaches %g dB in about %.1f s", o.threshold, t); end
    end
end
set(H.txt, 'String',{char(why), sprintf('source: %s | sample-loss events: %d | skipped on display: %d | delay %.2f s', ...
    source, log.lost, log.skipped, log.delay(end))});
drawnow limitrate
end

function [link, d] = fileLink(file)
m = jsondecode(fileread(file));  [p, name] = fileparts(file);
d = struct('mod',regexprep(upper(m.modulation),'[^A-Z]',''), 'sps',round(m.sample_rate_hz/m.bit_rate_bps), ...
           'rolloff',0, 'bitRate',m.bit_rate_bps);
if isfield(m,'rolloff'), d.rolloff = m.rolloff; end
q = dir(fullfile(p, [name '.*']));  q = q(~endsWith({q.name}, '.json'));  assert(~isempty(q), 'No IQ file beside %s', file);
r = readIQ(fullfile(p, q(1).name), m.num_samples);  L = 10*1024*d.sps;  i = 0;
link = struct('read',@read, 'close',@() [], 'fs',m.sample_rate_hz);
    function [x, info] = read()
        x = [];  info = struct('lost',false, 'block',(i*10+(0:9)).', 'known',NaN(10,1));
        if (i+1)*L <= numel(r), x = r(i*L+(1:L));  i = i + 1;  pause(L/m.sample_rate_hz); end
    end
end

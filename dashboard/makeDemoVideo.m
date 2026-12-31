function makeDemoVideo(part)
% Builds the captioned demo video docs/EbN0_Demo_Video.mp4 from the real code (simulation only).
%   setup_paths; makeDemoVideo            everything, one part after another
%   makeDemoVideo("dash2")                one part only, so parts can run in separate MATLAB sessions
%                                         (dash and live alone: they show processing times)
%   makeDemoVideo("join")                 puts the finished parts together
% Every number on screen is computed here or read from the saved step8 evidence log.
parts = ["theory" "dash1" "dash2" "dash3" "live" "results"];
if nargin < 1, for p = [parts "join"], makeDemoVideo(p); end, return; end
root = setup_paths();  work = fullfile(tempdir, 'ebn0_video');  here = fullfile(work, part);
W = 1920;  Hb = 920;  Hc = 160;  fps = 15;  face = 'Bahnschrift';                % frame = body above caption bar
navy = [.07 .16 .33];  paper = [.93 .95 .97];  ink = [.10 .13 .20];  soft = [.36 .40 .47];
blue = [.05 .38 .85];  orange = [.82 .34 .04];  green = [.04 .50 .30];  red = [.80 .15 .15];  grey = [.65 .68 .72];
if part == "join", joinParts(); return; end
if ~isfolder(here), mkdir(here); end
delete(fullfile(here, '*.png'));                                                 % frames of an earlier run of this script
shots = struct('file',{}, 'sec',{});  lastCap = "";  strip = [];
switch part
    case "theory",  theory();
    case "dash1",   dash(1);
    case "dash2",   dash(2);
    case "dash3",   dash(3);
    case "live",    live();
    case "results", results();
end
save(fullfile(here, 'shots.mat'), 'shots');  fprintf('%s: %d frames, %.0f s\n', part, numel(shots), sum([shots.sec]));

    function theory()
        f = page('');  rectangle('Position',[0 0 W Hb], 'FaceColor',navy, 'EdgeColor','none');
        put(W/2, 300, 'Blind Eb/N0 Estimator', 96, 'w', 'center');
        put(W/2, 430, 'BPSK, QPSK and PCM/FM telemetry', 48, [.80 .87 .97], 'center');
        put(W/2, 560, 'INGENIUM''27  |  Defence, CONSTELLI  |  Problem PS-01', 36, [.80 .87 .97], 'center');
        put(W/2, 690, '  SIMULATION DEMO  ', 40, 'w', 'center', 'BackgroundColor',orange);
        emit(grab(f), "A link-quality reading made without knowing the transmitted bits", "Everything in this video is simulation. The radio hardware has not been tested yet.", 6);

        rng(1);  f = page('What is Eb/N0?');  db = [15 3];  name = {'Strong link, Eb/N0 = 15 dB','Weak link, Eb/N0 = 3 dB'};  col = {green,red};
        for i = 1:2
            z = exp(1j*pi/4*(2*randi(4,1500,1)-1)) + sqrt(10^(-db(i)/10)/4)*(randn(1500,1)+1j*randn(1500,1));     % QPSK: Es = 2 Eb = 1
            ax = cloud(f, [.10+(i-1)*.46 .14 .34 .68], z, col{i});  title(ax, name{i});
        end
        emit(grab(f), "Eb/N0 compares the energy of one bit with the noise. High: four clear points. Low: they blur and bits go wrong.", ...
            "It tells a ground station how healthy a telemetry link is. We measure it without knowing which bits were sent.", 11);

        f = page('The problem');
        card(60, 'Given in the metadata', green, {'Modulation','Bit rate, 100 kbps to 1 Mbps','8 or 10 samples per bit','RRC roll-off (BPSK, QPSK)'});
        card(670, 'Not given', red, {'The transmitted bits','Amplitude','Carrier offset (up to 2%) and phase','Timing phase','PCM/FM index and pulse shape'});
        card(1280, 'Must survive', orange, {'2 to 20 dB: constant, ramp, steps','Gain steps, even inside a block','Noise shaped by an IF filter','Double weight at 6 dB and below'});
        emit(grab(f), "Task: report Eb/N0 for every block of 1,024 bits, 20 blocks per file", "A wrong reading leads to wrong decisions in a flight test, so the estimate must stay accurate as the link changes.");

        f = page('How the estimator works');
        name = {'1  Gain steps','2  Synchronise','3  Soft bits','4  Subtract','5  Smooth','6  Trust check'};
        what = {{'Find power jumps,','level each side'},{'Matched filter,','timing, carrier'},{'EM for PSK,','BCJR for PCM/FM'}, ...
                {'Rebuild the signal,','measure what is left'},{'Constant, ramp','and step pieces'},{'Flag bad input,','widen the error bar'}};
        for i = 1:6
            x = 45 + (i-1)*310;
            rectangle('Position',[x 330 280 260], 'FaceColor','w', 'EdgeColor',blue, 'LineWidth',3, 'Curvature',.08);
            put(x+140, 395, name{i}, 34, blue, 'center');  put(x+140, 500, what{i}, 28, ink, 'center');
            if i < 6, put(x+295, 460, '>', 40, soft, 'center'); end
        end
        put(W/2, 230, 'IQ samples + metadata', 34, soft, 'center');  put(W/2, 690, 'Eb/N0 and its 1-sigma error, one row per block', 34, soft, 'center');
        emit(grab(f), "Main idea: rebuild the clean signal, subtract it, and measure the noise that is left", "Six steps. The next scenes show each one on a real simulated signal.");

        % Steps 1 to 3 use one QPSK file with steps, a gain step, carrier offset and shaped noise
        rng(2);  sps = 8;  a = .35;  t = [12*ones(1,6) 5*ones(1,7) 10*ones(1,7)];
        opt = struct('cfo',-.015, 'timing',.3, 'gainStep_dB',6, 'gainPos',8.4/20, 'shaped',true);
        [r, truth] = makeSignal('QPSK', sps, a, t, opt);  o = estimateBlocks(r, 'QPSK', sps, a);  N = numel(r);  n = (0:N-1).';
        at = round(opt.gainPos*N)+1;  [miss, j] = min(abs(o.info.steps - at));
        p = 10*log10(mean(reshape(abs(r).^2, 128, []))).';  x = ((1:numel(p)).'-.5)*128/(1024*sps);
        f = page('Step 1 of 6: gain-step finder');
        ax = chart(f, [.06 .14 .55 .68], 'Block', 'Received power, dB');  plot(ax, x, p, 'Color',grey);
        hold(ax,'on');  xline(ax, o.info.steps(j)/(1024*sps), 'Color',red, 'LineWidth',4);  xlim(ax, [0 20]);
        ax = chart(f, [.68 .14 .29 .68], 'Block (zoom)', '');  q = 32;  pz = 10*log10(mean(reshape(abs(r).^2, q, []))).';  xz = ((1:numel(pz)).'-.5)*q/(1024*sps);
        k = abs(xz-8.4) < .12;  plot(ax, xz(k), pz(k), '.-', 'Color',grey, 'MarkerSize',18);  hold(ax,'on');
        xline(ax, o.info.steps(j)/(1024*sps), 'Color',red, 'LineWidth',4);  xlim(ax, 8.4+[-.12 .12]);
        emit(grab(f), "The receiver gain jumps by 6 dB in the middle of block 8. The red line is where the code found it.", ...
            sprintf("Found %d samples from the true position. Each side is scaled to the same level, so a gain step does not look like a link change.", miss));

        L = 2*sps;  h = rrcPulse((-12*L:12*L).'/L, a);  hz = zeros(N,1);  hz(1:12*L+1) = h(12*L+1:end);  hz(end-12*L+1:end) = h(1:12*L);
        H = real(fft(hz));  fq = [0:N/2-1, -N/2:-1].'/N;                          % same filter and sampling as estimatePSK
        z = ifft(fft(r.*exp(-2j*pi*o.info.cfo/sps*n)).*H.*exp(2j*pi*fq*o.info.timing*sps));  z = z(L/2+1:L:end);
        v = 1:6*512;  raw = r(L/2+1:L:end);  z4 = raw(v);  F = abs(fft(z4.^4, 2^16));  ff = (0:2^16-1).'/2^16;  ff(ff>=.5) = ff(ff>=.5)-1;
        [ff, i] = sort(ff);  ph = angle(-mean(z(v).^4))/4;  zz = z(v)*exp(-1j*ph);  zz = zz/sqrt(mean(abs(zz).^2));
        f = page('Step 2 of 6: matched filter, timing and carrier');
        cloud(f, [.05 .14 .26 .68], raw(v)/sqrt(mean(abs(raw(v)).^2)), soft);  title('Before');
        ax = chart(f, [.375 .14 .26 .68], 'Carrier offset, % of bit rate', '');  plot(ax, ff/4/2*100, F(i)/max(F), 'Color',blue, 'LineWidth',2);
        hold(ax,'on');  xlim(ax, [-3 3]);  title(ax, '4th power of the signal');  ax.YTick = [];
        cloud(f, [.70 .14 .26 .68], zz, blue);  title('After');
        emit(grab(f), "Raising QPSK to the 4th power removes the bits and leaves one peak at the carrier offset", ...
            sprintf("Offset found: %.3f%% of the bit rate, true value %.3f%%. BPSK uses the 2nd power. After correction the four QPSK points appear.", o.info.cfo*100, opt.cfo*100));

        b = 10;  s = z(b*512+(1:512));  s = s/sqrt(mean(abs(s).^2));  [db, soft4, amp, u] = emSteps(s);
        assert(abs(db(end) - o.raw(b+1)) < .05, 'EM shown in the video differs from estimatePSK');
        for it = [1 2 3 4 6 10 20 60]
            f = page('Step 3 of 6: EM soft decisions (BPSK and QPSK)');
            ax = cloud(f, [.06 .14 .34 .68], u(:,it), blue);  hold(ax,'on');  g = soft4(:,it)*amp(it);  plot(ax, real(g), imag(g), '.', 'Color',orange, 'MarkerSize',14);
            title(ax, 'Blue: received.  Orange: soft guess');
            ax = chart(f, [.50 .14 .46 .68], 'Iteration', 'Eb/N0, dB');  plot(ax, 1:it, db(1:it), 'o-', 'Color',blue, 'LineWidth',3, 'MarkerFaceColor',blue);  hold(ax,'on');
            yline(ax, truth(b+1), '--', 'True', 'Color',ink, 'LineWidth',2, 'FontSize',20);  xlim(ax, [0 61]);  ylim(ax, [min(db)-.3 max([db; truth(b+1)])+.3]);
            sec = 1;  if it == 60, sec = 7; elseif it == 1, sec = 3; end
            emit(grab(f), "At low Eb/N0 many bits are uncertain, so the code uses probabilities, not hard 0/1 decisions", ...
                sprintf("Guess bits, measure signal and noise, repeat. Block %d settles at %.2f dB, true %.2f dB.", b, db(end), truth(b+1)), sec);
        end

        % PCM/FM file: index and pulse shape differ from the usual ones, and the noise is shaped
        rng(5);  fmo = struct('cfo',.01, 'timing',.2, 'gainStep_dB',[], 'gainPos',[], 'shaped',true, 'h',.68, 'premod',.7);
        [y, ty, ref] = makeSignal('PCMFM', sps, 0, 8*ones(1,20), fmo);  fm = estimateBlocks(y, 'PCMFM', sps, 0);
        f = page('Step 3 of 6: BCJR for PCM/FM');
        ax = chart(f, [.06 .14 .40 .68], 'Bit', 'Signal phase, turns');  hold(ax,'on');  m = 7;
        for i = 0:2^m-1, plot(ax, 0:m, [0 cumsum(2*(dec2bin(i,m)-'0')-1)]*fm.info.h/2, 'Color',[.80 .83 .87]); end
        plot(ax, 0:m, [0 cumsum(2*ref.bits(1:m).'-1)]*fm.info.h/2, 'Color',blue, 'LineWidth',5);  title(ax, 'All bit paths (grey), sent path (blue)');
        ax = chart(f, [.56 .14 .40 .68], 'Time inside one bit', 'Phase, turns');
        plot(ax, (0:sps-1)/sps, unwrap(angle(fm.info.pulse))/(2*pi), 'LineWidth',3);  title(ax, 'Learned shape, 8 bit patterns');
        emit(grab(f), "In PCM/FM each bit turns the phase up or down. BCJR weighs every possible path, not only the best one.", ...
            sprintf("Index and pulse shape are not given, so both are learned from the signal: first guess %.3f, final %.4f, true %.2f.", fm.info.h0, fm.info.h, fmo.h), 12);

        f = page('Step 4 of 6: rebuild, subtract, measure');  g = soft4(:,end)*amp(end);
        ax = cloud(f, [.05 .14 .26 .68], u(:,end), blue);  title(ax, 'Received');
        ax = cloud(f, [.375 .14 .26 .68], g, orange);  title(ax, 'Rebuilt signal');
        ax = cloud(f, [.70 .14 .26 .68], u(:,end)-g, soft);  title(ax, 'What is left: noise');
        emit(grab(f), "Received minus rebuilt signal leaves the noise", "Eb/N0 comes from the rebuilt signal power and the power of this remainder. Same QPSK block as before.");

        [fs1, Ps] = spec(ref.clean, sps);  [~, Pn] = spec(ref.noise, sps);  top = max(Ps);
        f = page('Step 4 of 6: noise is measured inside the main band');
        ax = chart(f, [.06 .14 .58 .68], 'Frequency / bit rate', 'Power density, dB');  hold(ax,'on');
        fill(ax, [-.55 .55 .55 -.55], [-60 -60 5 5], green, 'FaceAlpha',.12, 'EdgeColor','none');
        plot(ax, fs1, Ps-top, 'Color',blue, 'LineWidth',2);  plot(ax, fs1, Pn-top, 'Color',orange, 'LineWidth',2);  xlim(ax, [-3 3]);  ylim(ax, [-60 5]);
        legend(ax, {'Main band','Signal','Shaped noise'}, 'Location','northeast', 'FontSize',20);
        axes(f.UserData);  e1 = mean(fm.raw);  e2 = mean(fm.info.m2m4);
        put(1300, 260, 'Average reading, 20 blocks', 30, soft);
        put(1300, 370, sprintf('True      %.2f dB', ty(1)), 46, ink);  put(1300, 480, sprintf('Ours      %.2f dB', e1), 46, blue);  put(1300, 590, sprintf('M2M4   %.2f dB', e2), 46, orange);
        emit(grab(f), "An IF filter weakens the noise outside the main band. Counting that part makes the link look too good.", ...
            sprintf("PCM/FM file: M2M4, the standard moment method, is off by %+.2f dB. Measuring only in-band noise is off by %+.2f dB.", e2-ty(1), e1-ty(1)), 12);

        rng(4);  opt.gainStep_dB = -4;  [r2, t2] = makeSignal('BPSK', sps, a, linspace(4,16,20), opt);  o2 = estimateBlocks(r2, 'BPSK', sps, a);
        for full = [false true]
            f = page('Step 5 of 6: profile smoother');  c = {o truth 'QPSK, steps'; o2 t2 'BPSK, ramp'};
            for i = 1:2
                ax = chart(f, [.06+(i-1)*.48 .14 .42 .68], 'Block', 'Eb/N0, dB');  hold(ax,'on');  plot(ax, 0:19, c{i,2}, 'Color',ink, 'LineWidth',6);
                plot(ax, 0:19, c{i,1}.raw, 'o', 'Color',blue, 'MarkerSize',12, 'MarkerFaceColor',[.72 .86 1]);  names = {'True','Per block'};
                if full, plot(ax, 0:19, c{i,1}.est, 'Color',[.20 .62 1], 'LineWidth',3);  names{3} = 'Smoothed'; end
                legend(ax, names, 'Location','best', 'FontSize',20);  title(ax, c{i,3});  xlim(ax, [-.5 19.5]);
            end
            e = @(v,t) rms(v-t);
            if ~full, emit(grab(f), "One block has only 1,024 bits, so single readings scatter even with a perfect method", "Neighbouring blocks hold extra information."); else
            emit(grab(f), "The smoother fits constant, ramp and step pieces, and every extra piece must earn its place", ...
                sprintf("RMS error here: QPSK %.2f to %.2f dB, BPSK %.2f to %.2f dB. Real steps stay sharp.", e(o.raw,truth), e(o.est,truth), e(o2.raw,t2), e(o2.est,t2))); end
        end

        rng(3);  base = struct('cfo',-.012, 'timing',.3, 'gainStep_dB',5, 'gainPos',.47, 'shaped',false);  x = makeSignal('QPSK', 8, .3, 10*ones(1,20), base);
        lim = .6*sqrt(mean(abs(x).^2));  cut = complex(max(min(real(x),lim),-lim), max(min(imag(x),lim),-lim));
        c = {'Good QPSK signal',x,'QPSK'; 'Noise only, no signal',complex(randn(163840,1),randn(163840,1)),'QPSK'; 'QPSK labelled as BPSK',x,'BPSK'; ...
             'Clipped samples',cut,'QPSK'; '699 samples lost',x([1:80000 80700:end]),'QPSK'};
        f = page('Step 6 of 6: trust check');  head = {'Input','Blocks flagged','Reason given'};  px = [120 760 1130];
        for j = 1:3, put(px(j), 190, head{j}, 34, soft); end
        for i = 1:5
            q = estimateBlocks(c{i,2}, c{i,3}, 8, .3);  bad = q.flag(q.flag ~= "");  col = red;  why = strjoin(unique(bad), ', ');
            if isempty(bad), col = green;  why = "none, reading is trusted"; end
            assert(isempty(bad) == (i==1), 'trust check scene is wrong');
            rectangle('Position',[80 230+(i-1)*125 1760 105], 'FaceColor','w', 'EdgeColor',col, 'LineWidth',2);
            put(px(1), 282+(i-1)*125, c{i,1}, 34, ink);  put(px(2), 282+(i-1)*125, sprintf('%d of %d', numel(bad), numel(q.flag)), 34, col);  put(px(3), 282+(i-1)*125, why, 30, col);
        end
        emit(grab(f), "Bad input is flagged, not reported as a good reading", "A number is still written, because a missing block costs 10 dB, but its error bar is widened to at least 3 dB.", 11);

        % Innovation: one more row per frame. The checks stop the build if a saved result changes.
        ev = fileread(fullfile(root,'results','logs','step8_evidence_20261230_204337_509.txt'));  lg = fileread(fullfile(root,'docs','experiment_log.md'));
        assert(contains(ev,'6.094') && contains(ev,'0.060') && contains(ev,'all 66.7') && contains(ev,'0 of 5760') && contains(lg,'max 0.00115') && contains(lg,'235 of 240 after'));
        c = {'Noise shaped by a filter','Measure noise only inside the signal band','PCM/FM error: M2M4 6.09 dB, ours 0.06 dB'; ...
             'Unknown PCM/FM transmitter','Learn its index and pulse shape','Index error at most 0.0012 in 60 files'; ...
             'Gain jumps inside a block','Locate each jump and level both sides','235 of 240 short gain dips found'; ...
             'How sure is the reading?','Give an error bar with every block','66.7% inside 1 sigma, ideal is 68.3%'; ...
             'Wrong or lost signal','Flag the block and say why','0 false flags in 5,760 good blocks'};
        for k = 1:5
            f = page('Our innovation');  head = {'Problem','What we added','Result in simulation'};  px = [120 620 1270];
            for j = 1:3, put(px(j), 190, head{j}, 34, soft); end
            for i = 1:k
                y = 282+(i-1)*125;  rectangle('Position',[80 y-52 1760 105], 'FaceColor','w', 'EdgeColor',blue, 'LineWidth',2);
                put(px(1), y, c{i,1}, 32, ink);  put(px(2), y, c{i,2}, 32, blue);  put(px(3), y, c{i,3}, 29, green);
            end
            emit(grab(f), "One method for all three modulations, built around the problems that fool simple methods", ...
                "EM, BCJR and M2M4 are known tools. New here: how we combine them, and the five additions in this table.", 4.5 + 5*(k==5));
        end
    end

    function dash(k)
        % The real dashboard, with only the replay clock changed: one captured frame per block
        src = fileread(fullfile(root, 'dashboard', 'ebn0Dashboard.m'));
        swap = {'t = min(toc(clock)/len, 1);','t = min(t + 1/20, 1);'; 'pause(0.02);','feval(getappdata(0,''ebn0Shot''));'; ...
                'root = fileparts(fileparts(mfilename(''fullpath'')));',['root = ''' root ''';']; 'function ui = ebn0Dashboard()','function ui = ebn0DashboardVideo()'};
        for i = 1:4, assert(contains(src, swap{i,1}), 'ebn0Dashboard changed: update makeDemoVideo');  src = strrep(src, swap{i,1}, swap{i,2}); end
        w = fopen(fullfile(here, 'ebn0DashboardVideo.m'), 'w', 'n', 'UTF-8');  fwrite(w, src, 'char');  fclose(w);  addpath(here);
        setappdata(0, 'ebn0Shot', @() []);  ui = ebn0DashboardVideo();  tidy = onCleanup(@() delete(ui.fig));
        set1 = {'BPSK','Constant','3',1,false,0,8.4,1; 'QPSK','Steps','12 5 10',-1.5,true,6,8.4,2; 'PCM/FM','Ramp','4 16',1.5,true,-4,12.3,3};
        names = {'mod','profile','ebn0','cfo','shaped','gain','gainAt','seed'};
        for i = 1:8, ui.(names{i}).Value = set1{k,i}; end
        intro = ["Dashboard run 1: BPSK, constant 3 dB, a weak link"  "Dashboard run 2: QPSK, steps 12, 5, 10 dB with a +6 dB gain step"  "Dashboard run 3: PCM/FM, ramp from 4 to 16 dB with a -4 dB gain step"];
        note = ["Settings are at the bottom: link, channel, receiver gain and random seed. Blocks at 6 dB and below count double in the score." ...
                "Watch block 8: received power jumps (lower plot), but the Eb/N0 reading must not move." ...
                "The noise is shaped by an IF filter. Watch the orange M2M4 line drift away from the black true line."];
        ui.animate.Value = false;  ui.run.ButtonPushedFcn(ui.run, []);            % first call is slow, so time the second one
        ui.animate.Value = true;  count = 0;  setappdata(0, 'ebn0Shot', @shot);  ui.run.ButtonPushedFcn(ui.run, []);
        assert(count == 20 && startsWith(ui.status.Text, 'Done'), 'dashboard run failed: %s', ui.status.Text);
        tell = ["Low Eb/N0 is the hard case. With white noise and no gain step, M2M4 does well here too."  "The gain step did not move the reading. M2M4 is just as good on this easy file; the average over 288 files is shown later."  "Our reading follows the ramp. M2M4 reads too high because it counts the weaker noise outside the main band."];
        emit(fit(getframe(ui.fig).cdata), sprintf("Weighted RMS error: ours %s dB, M2M4 %s dB. Worst block: ours %s", ui.rms.Text, ui.base.Text, ui.worst.Text), tell(k), 9);
        function shot()
            drawnow;  count = count + 1;  sec = .5;  if count == 1, sec = 7; end
            emit(fit(getframe(ui.fig).cdata), intro(k), note(k), sec);
        end
    end

    function live()
        % Records the real liveMonitor window. 10 kbps instead of 100 kbps, so that people can follow it.
        img = {};  txt = strings(0);  rng(7);
        tm = timer('ExecutionMode','fixedSpacing', 'Period',.4, 'TimerFcn',@look);  tidy = onCleanup(@() delete(tm));  start(tm);
        log1 = liveMonitor('sim', 'QPSK', struct('bitRate',10e3, 'nReads',26, 'radio',struct('dropAt',23)));  look();  stop(tm);
        close(findall(0, 'Type','figure', 'Name','Eb/N0 link monitor'));
        fprintf('%s\n', unique(txt, 'stable'));  fprintf('known-bit difference rms %.3f dB\n', rms(log1.est(log1.flag=="")-log1.known(log1.flag==""), 'omitnan'));
        head = "Link monitor with a simulated radio, updated block by block";
        base = "Blue: blind estimate. Black: reference from known bits. Slowed to 10 kbps so that you can follow it.";
        stop1 = {'gain step',"Transmit gain changed: signal power moves, the Eb/N0 reading holds","The monitor reports a gain step and says the link is unchanged."; ...
                 'noise fell',"The monitor says why the reading moved: here the noise fell","It compares the change in signal power with the change in Eb/N0."; ...
                 'sample-loss events: 1',"Samples were dropped on purpose: the loss counter at the top right goes to 1","The link lines up with the block edges again and the reading carries on."};
        used = false(3,1);
        for i = 1:numel(img)
            emit(fit(img{i}), head, base, .5 + 5*(i==1));
            for j = find(~used).'
                if contains(txt(i), stop1{j,1}), used(j) = true;  emit(fit(img{i}), stop1{j,2}, stop1{j,3}, 7); end
            end
        end
        assert(all(used), 'live scene missed: %s', strjoin(string(stop1(~used,1)), ', '));
        function look(varargin)
            w = findall(0, 'Type','figure', 'Name','Eb/N0 link monitor');  if isempty(w), return; end
            if w.Position(3) < 1400
                w.Position = [20 50 1500 900];  q = findall(w, '-property','FontSize');
                for i1 = 1:numel(q), q(i1).FontSize = q(i1).FontSize*1.35; end
            end
            q = findall(w, 'Type','textboxshape');  s = string({});
            for i1 = 1:numel(q), s = [s; string(q(i1).String(:))]; end %#ok<AGROW>
            if all(s == ""), return; end                                          % still warming up
            img{end+1} = getframe(w).cdata;  txt(end+1) = strjoin(s, ' | ');
        end
    end

    function results()
        d = fullfile(here, 'files');  if ~isfolder(d), mkdir(d); end
        copyfile(fullfile(root,'conformance','*_noisy.*'), d);  out = fullfile(here, 'results.csv');  if isfile(out), delete(out); end
        said = splitlines(strtrim(string(evalc('T = run_solution(d, out);'))));  T = readtable(out, 'TextType','string');
        want = str2double(extractBetween(T.file, '_', 'dB_'));  assert(height(T) == 120);
        f = page('Standard command and results.csv');
        rectangle('Position',[60 150 1090 700], 'FaceColor',[.10 .12 .16], 'EdgeColor','none');
        put(90, 200, '>> run_solution(''path/to/files'')', 28, [.6 .9 .6], 'left', 'FontName','Consolas');
        said = said(contains(said, "blocks,"));  put(90, 430, cellstr(said), 24, 'w', 'left', 'FontName','Consolas');
        put(1200, 180, 'results.csv', 34, blue);  rows = compose('%-15s %2d  %7.4f  %.4f', T.file(1:14), T.block(1:14), T.ebn0_db(1:14), T.uncertainty_db(1:14));
        put(1200, 520, [{'file, block, ebn0_db, uncertainty_db'}; cellstr(rows); {'...'}], 25, ink, 'left', 'FontName','Consolas');
        emit(grab(f), "One command turns a folder of recordings into results.csv, 20 rows per file", ...
            sprintf("Shown: the six noisy Phase 1 files at 4 and 14 dB. Largest error over all 120 blocks: %.2f dB from the set value.", max(abs(T.ebn0_db-want))), 11);

        stamp = 'step8_evidence_20261230_204337_509';  t = fileread(fullfile(root, 'results','logs',[stamp '.txt']));
        f = page('Benchmark: 288 unseen simulated files, 5,760 blocks');  px = [120 760 1010 1260 1520 1730];
        head = {'Weighted RMS error, dB','BPSK','QPSK','PCM/FM','All','Worst'};  for j = 1:6, put(px(j), 220, head{j}, 34, soft); end
        for i = 1:3
            m = {'M2M4, smoothed','Ours, per block','Ours, smoothed'};  col = {orange,ink,blue};
            v = str2double(regexp(regexp(t, [m{i} '[^\n]*'], 'match', 'once'), '\d+\.\d+', 'match'));      % BPSK QPSK FM All Penalty Score Worst
            rectangle('Position',[80 270+(i-1)*150 1760 120], 'FaceColor','w', 'EdgeColor',col{i}, 'LineWidth',2);  put(px(1), 330+(i-1)*150, m{i}, 38, col{i});
            q = {'%.3f','%.3f','%.3f','%.3f','%.2f'};  v = v([1:4 7]);  for j = 1:5, put(px(j+1), 330+(i-1)*150, sprintf(q{j}, v(j)), 40, col{i}); end
        end
        put(120, 780, 'M2M4 error in PCM/FM comes mostly from shaped noise. With white noise it is 0.641 dB, against 0.063 dB for ours.', 30, soft);
        assert(contains(t, '0.641') && contains(t, '0.063'));
        emit(grab(f), sprintf("Overall error %.3f dB, no bias penalty, worst block %.2f dB", v(4), v(5)), "Files with random modulation, profile, gain steps, offsets and noise shape, not used for tuning.", 11);
        f = picture('RMS error against true Eb/N0', [stamp '_fig2.png']);
        emit(f, "Ours, per block (triangles) sits near the limit for one block with known bits (grey line)", "Smoothing over neighbouring blocks brings the error down to about 0.04 to 0.09 dB from 2 to 20 dB.", 10);
        f = picture('Bias against true Eb/N0', [stamp '_fig1.png']);
        emit(f, "The average error stays within 0.03 dB in every 2 dB group", "The scoring rule adds a penalty only outside 1 dB. Note that the three vertical scales differ.", 9);
        f = picture('Is the uncertainty honest?', [stamp '_fig3.png']);
        emit(f, "The reported error bars match reality: 66.7% of blocks fall inside 1 sigma, ideal 68.3%", "BPSK bars are slightly too narrow (61.1%).", 9);

        f = page('Summary');
        card(60, 'Algorithms', blue, {'Gain-step finder','Matched filter, timing, carrier','EM soft decisions (BPSK, QPSK)','BCJR with learned index (PCM/FM)','In-band remainder','Profile smoother'});
        card(670, 'Features', green, {'One estimator for all modulations','1-sigma error for every block','Trust flag with a reason','Says why the reading moved','Dashboard and live monitor','results.csv in one command'});
        card(1280, 'Not done yet', orange, {'Test on ADALM-Pluto hardware','(driver is written, not run)','Test on the organisers'' files','PCM/FM is slower: about 6 s','per file, PSK about 0.6 s','(measured on our PC)'});
        emit(grab(f), "A blind Eb/N0 reading that calibrates itself, says how sure it is, and explains why it moved", "Simulation complete. Next step: coaxial loopback on real radio hardware.", 12);
    end

    function joinParts()
        final = fullfile(root, 'docs', 'EbN0_Demo_Video.mp4');  tmp = fullfile(work, 'joined.mp4');  total = 0;
        vid = VideoWriter(tmp, 'MPEG-4');  vid.FrameRate = fps;  vid.Quality = 90;  open(vid);
        for p1 = parts
            q = load(fullfile(work, p1, 'shots.mat')).shots;  fprintf('%-8s starts at %d:%02d\n', p1, floor(total/60), floor(mod(total,60)));
            for s1 = q
                im = imread(fullfile(work, p1, s1.file));  k1 = max(1, round(s1.sec*fps));  total = total + k1/fps;
                for i1 = 1:k1, writeVideo(vid, im); end
            end
        end
        close(vid);  movefile(tmp, final, 'f');  fprintf('%s, %d:%02d\n', final, floor(total/60), floor(mod(total,60)));
    end

    function emit(body, line1, line2, sec)
        % Saves one frame. Without sec, it stays long enough to read the caption.
        if nargin < 4, sec = max(6, 3 + strlength(line1 + line2)/16); end
        if line1 + line2 ~= lastCap
            f = figure('Visible','off', 'Units','pixels', 'Position',[0 0 W Hc], 'Color',navy, 'InvertHardcopy','off');
            axes(f, 'Position',[0 0 1 1], 'XLim',[0 W], 'YLim',[0 Hc], 'YDir','reverse', 'Visible','off');  hold on
            big = put(W/2, 50, line1, 38, 'w', 'center');  small = put(W/2, 112, line2, 28, [.80 .87 .97], 'center');
            for h1 = [big small], drawnow;  while h1.Extent(3) > W-60, h1.FontSize = h1.FontSize - 1; end, end
            strip = grab(f);  lastCap = line1 + line2;
        end
        name = sprintf('%04d.png', numel(shots)+1);  imwrite([body; strip], fullfile(here, name));
        shots(end+1) = struct('file',name, 'sec',sec);
    end

    function f = page(name)
        f = figure('Visible','off', 'Units','pixels', 'Position',[0 0 W Hb], 'Color',paper, 'InvertHardcopy','off');  theme(f, 'light');  f.Color = paper;
        f.UserData = axes(f, 'Position',[0 0 1 1], 'XLim',[0 W], 'YLim',[0 Hb], 'YDir','reverse', 'Visible','off');  hold on
        if ~isempty(name), put(60, 70, name, 50, navy); end
    end

    function h = put(x, y, txt, px, col, align, varargin)
        if nargin < 6, align = 'left'; end
        h = text(x, y, txt, 'FontUnits','pixels', 'FontSize',px, 'FontName',face, 'Color',col, 'HorizontalAlignment',align, 'Interpreter','none', varargin{:});
    end

    function card(x, name, col, items)
        rectangle('Position',[x 190 580 620], 'FaceColor','w', 'EdgeColor',col, 'LineWidth',2);
        rectangle('Position',[x 190 580 90], 'FaceColor',col, 'EdgeColor','none');  put(x+290, 235, name, 38, 'w', 'center');
        for i = 1:numel(items), put(x+35, 340+(i-1)*82, items{i}, 32, ink); end
    end

    function ax = chart(f, pos, xname, yname)
        ax = axes(f, 'Position',pos, 'FontName',face, 'FontUnits','pixels', 'FontSize',24, 'Box','on', 'XGrid','on', 'YGrid','on', 'Color','w', 'NextPlot','add');
        xlabel(ax, xname);  ylabel(ax, yname);
    end

    function ax = cloud(f, pos, z, col)
        ax = chart(f, pos, 'I', 'Q');  plot(ax, real(z), imag(z), '.', 'Color',col, 'MarkerSize',7);  axis(ax, 'equal');  xlim(ax, [-2 2]);  ylim(ax, [-2 2]);
    end

    function im = grab(f)
        im = print(f, '-RGBImage', '-r96');  im = resize(im, f.Position(4), W);  close(f);
    end

    function im = picture(name, file)
        im = grab(page(name));  p = imread(fullfile(root, 'results','plots', file));  s = min(1800/size(p,2), 760/size(p,1));
        p = resize(p, round(size(p,1)*s), round(size(p,2)*s));  x = floor((W-size(p,2))/2);  im(130+(1:size(p,1)), x+(1:size(p,2)), :) = p;
    end

    function im = fit(p)
        s = min(W/size(p,2), Hb/size(p,1));  p = resize(p, floor(size(p,1)*s), floor(size(p,2)*s));
        im = repmat(uint8(reshape(paper*255,1,1,3)), Hb, W);  y = floor((Hb-size(p,1))/2);  x = floor((W-size(p,2))/2);
        im(y+(1:size(p,1)), x+(1:size(p,2)), :) = p;
    end

    function q = resize(p, h, w)
        if size(p,1) == h && size(p,2) == w, q = p;  return; end
        q = zeros(h, w, 3, 'uint8');  [X, Y] = meshgrid(linspace(1,size(p,2),w), linspace(1,size(p,1),h));
        for c = 1:3, q(:,:,c) = uint8(interp2(double(p(:,:,c)), X, Y, 'cubic')); end
    end
end

function [db, S, A1, V] = emSteps(z)
% emSNR of estimatePSK (QPSK), keeping every iteration for display
P = mean(abs(z).^2);  A = sqrt(.8*P);  N0 = .2*P;  n = numel(z);  ph = angle(-mean(z.^4))/4;
for it = 60:-1:1, db(it,1) = 0; end
for it = 1:60
    v = z*exp(-1j*ph);  g = sqrt(2)*A/N0;  s = (tanh(g*real(v)) + 1j*tanh(g*imag(v)))/sqrt(2);
    C = sum(v.*conj(s));  ph = ph + angle(C);  A = abs(C)/n;  N0 = max(P-A^2, 1e-6*P);
    db(it) = 10*log10((A^2/N0*(1-1.5/n) - 1/n)/2);  S(:,it) = s;  A1(it) = A;  V(:,it) = v; %#ok<AGROW>
end
end

function [f, p] = spec(x, sps)
% Average power spectrum in dB, frequency in bit rates
M = 512;  X = reshape(x(1:floor(numel(x)/M)*M), M, []).*(.5-.5*cos(2*pi*(0:M-1).'/M));
p = 10*log10(fftshift(mean(abs(fft(X)).^2, 2)));  f = (-M/2:M/2-1).'/M*sps;
end

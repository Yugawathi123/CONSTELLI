% STEP 7: can the FM index be found from the signal alone? True values 0.66 to 0.74.
% "before BCJR" is the first estimate, from groups of 3 bits. "final" is after soft bit detection.
if ~exist('seed','var'), seed = 3001; end
if ~exist('nEach','var'), nEach = 12; end
run = startRun('step7_fm_index', seed, 'PCM/FM index estimation, true index 0.66-0.74');
hs = 0.66:0.02:0.74;  k = 0;
for a = 1:numel(hs)
    for i = 1:nEach                                          % half without, half with a transmit filter
        k = k + 1;  c = randomCase(i-1, seed+k-1, 'PCMFM');  c.opt.h = hs(a);  c.opt.premod = 0.7*mod(i,2);
        if i <= 3, c.trueDb = 2*ones(1,20); end              % the hardest link, always included
        C(k) = c; %#ok<SAGROW>
    end
end
for i = k:-1:1, job(i) = parfeval(backgroundPool, @oneFile, 1, C(i)); end
o = fetchOutputs(job);  h = arrayfun(@(c) c.opt.h, C);  pm = arrayfun(@(c) c.opt.premod, C) > 0;
E0 = [o.h0] - h;  E1 = [o.h] - h;  T = [o.truth];  R = [o.raw];  S = [o.est];
fprintf('%-22s %22s %22s %16s\n', '', 'before BCJR: rms, max', 'final: rms, max', 'Eb/N0 raw, smooth');
for a = hs, row(sprintf('index %.2f',a), abs(h-a)<1e-6, E0, E1, T, R, S); end
row('no transmit filter', ~pm, E0, E1, T, R, S);  row('with filter 0.7', pm, E0, E1, T, R, S);
row('constant 2 dB link', all(T==2), E0, E1, T, R, S);  row('all', true(size(h)), E0, E1, T, R, S);
[~, w] = max(abs(S(:)-T(:)));  [b, i] = ind2sub(size(T), w);
fprintf('Worst block: seed %d block %d, index %.2f, filter %g, true %.2f, raw %.2f, smoothed %.2f\n', ...
    C(i).seed, b-1, h(i), C(i).opt.premod, T(w), R(w), S(w));
close all;  figure('Visible','off');  plot(h-0.002, h+E0, 'o', h+0.002, h+E1, 'x', hs, hs, 'k-');  grid on;
legend('Before BCJR','Final','True','Location','northwest');  xlabel('True FM index');  ylabel('Estimated FM index');
title('PCM/FM index estimated from the signal (simulation)');
finishRun(run, sprintf('%d files: index error before BCJR rms %.4f max %.4f, final rms %.5f max %.5f, Eb/N0 smoothed score %.3f dB', ...
    k, rms(E0), max(abs(E0)), rms(E1), max(abs(E1)), psScore(S,T,3*ones(size(T))).total), ...
    struct('index',h, 'before',[o.h0], 'final',[o.h], 'filter',pm, 'truth',T, 'raw',R, 'est',S));

function row(name, k, E0, E1, T, R, S)
sc = @(X) psScore(X(:,k), T(:,k), 3*ones(size(T(:,k)))).rms;
fprintf('%-22s %11.4f %10.4f %11.5f %10.5f %9.3f %6.3f\n', name, rms(E0(k)), max(abs(E0(k))), rms(E1(k)), max(abs(E1(k))), sc(R), sc(S));
end

function o = oneFile(c)
rng(c.seed + 5e6, 'threefry');  [r, t] = makeSignal('PCMFM', c.sps, 0, c.trueDb, c.opt);
e = estimateBlocks(r, 'PCMFM', c.sps, 0);
o = struct('truth',t, 'raw',e.raw, 'est',e.est, 'h0',e.info.h0, 'h',e.info.h);
end

% STEP 5: all three modulations, random files, bias and RMS curves, official Phase 2 score.
% Set nFiles or seed before running to change them, e.g.  nFiles = 300; seed = 5; step5_curves
if ~exist('nFiles','var'), nFiles = 90; end
if ~exist('seed','var'), seed = 21; end
close all;  rng(seed);  run = startRun('step5_curves', seed, sprintf('All three modulations, %d random files', nFiles));
mods = {'BPSK','QPSK','PCMFM'};  c = cell(nFiles,1);
for i = 1:nFiles                                      % 1-2 gain steps, white or shaped noise, any FM filter
    u = 2 + 18*rand(1,4);  k = sort(randperm(16,2)) + 2;
    switch mod(floor((i-1)/3), 3)
        case 0, t = u(1)*ones(1,20);
        case 1, t = linspace(u(1), u(2), 20);
        case 2, t = [u(1)*ones(1,k(1)), u(2)*ones(1,k(2)-k(1)), u(3)*ones(1,20-k(2))];
    end
    ng = randi(2);  fl = [0 0.7 1];
    c{i} = struct('mod',mods{mod(i-1,3)+1}, 'sps',8+2*(rand<0.5), 'a',0.25+0.25*rand, 't',t, 'seed',randi(1e9), ...
        'opt',struct('cfo',0.04*rand-0.02, 'timing',rand-0.5, 'gainStep_dB',12*rand(1,ng)-6, ...
                     'gainPos',sort(0.05+0.9*rand(1,ng)), 'shaped',rand<0.4, 'premod',fl(randi(3))));
end
for i = nFiles:-1:1, f(i) = parfeval(backgroundPool, @oneFile, 1, c{i}); end
o = fetchOutputs(f, 'UniformOutput', false);
T = [];  R = [];  S = [];  U = [];  M = [];  F = strings(0,1);
for i = 1:nFiles
    T = [T; c{i}.t(:)]; R = [R; o{i}.raw]; S = [S; o{i}.est]; U = [U; o{i}.sig]; F = [F; o{i}.flag]; %#ok<AGROW>
    M = [M; (mod(i-1,3)+1)*ones(20,1)]; %#ok<AGROW>
end
e = S - T;  w = 1 + (T <= 6);  score = @(x,k) sqrt(sum(w(k).*x(k).^2)/sum(w(k)));  all1 = true(size(T));
band = min(floor((T-2)/2)+1, 9);  bias = nan(3,9);  rmsB = bias;  few = 0;
for m = 1:3
    for b = 1:9
        k = M==m & band==b;  if ~any(k), few = few + 1; continue; end
        bias(m,b) = mean(e(k));  rmsB(m,b) = sqrt(mean(e(k).^2));
    end
end
pen = 0.2*nnz(abs(bias) > 1);
figure('Position',[100 100 900 620]);  mid = 3:2:19;
subplot(2,1,1);  plot(mid, bias.', '-o', 'LineWidth',1.5);  grid on;  ylabel('Mean error (dB)');  legend('BPSK','QPSK','PCM/FM','Location','best');
title(sprintf('Simulation, %d files: bias (penalty limit is \\pm1 dB)', nFiles));
subplot(2,1,2);  plot(mid, rmsB.', '-o', 'LineWidth',1.5);  grid on;  xlabel('True Eb/N0 (dB)');  ylabel('RMS error (dB)');  title('RMS error');
result = sprintf(['Score E = %.3f dB (penalties %.1f). Raw %.3f, BPSK %.3f, QPSK %.3f, PCM/FM %.3f, at 6 dB and below %.3f, ' ...
    'worst block %.2f, largest bias %.3f, inside 1 sigma %.0f%%, false flags %d, empty groups %d'], score(e,all1)+pen, pen, score(R-T,all1), ...
    score(e,M==1), score(e,M==2), score(e,M==3), score(e,T<=6), max(abs(e)), max(abs(bias(:))), 100*mean(abs(e)<U), nnz(F ~= ""), few);
finishRun(run, result, struct('truth',T, 'raw',R, 'est',S, 'sig',U, 'mod',M, 'flag',F, 'bias',bias, 'rmsBand',rmsB));

function o = oneFile(c)
rng(c.seed, 'threefry');  r = makeSignal(c.mod, c.sps, c.a, c.t, c.opt);
o = estimateBlocks(r, c.mod, c.sps, c.a);
end

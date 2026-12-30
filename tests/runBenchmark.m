function out = runBenchmark(name, firstSeed, nFiles, change)
% Scores the BPSK/QPSK estimator and the M2M4 baseline on nFiles random files (one seed per file).
% Tuning seeds start at 1001. Reporting seeds start at 900001 and are never used for tuning.
% Baseline: matched filter + M2M4 on exactly the same synchronised symbols, then the same smoother.
run = startRun(name, firstSeed, change);
for i = nFiles:-1:1, C(i) = randomCase(i-1, firstSeed+i-1); end
for i = nFiles:-1:1, job(i) = parfeval(backgroundPool, @oneFile, 1, C(i)); end
o = fetchOutputs(job);
T = [o.truth];  R = [o.raw];  S = [o.est];  U = [o.sig];  Q = [o.m2m4];  Q2 = [o.m2m4Est];
M = repmat(strcmp({C.mod},'QPSK'), 20, 1);
names = {'EM raw','EM smoothed','M2M4 raw','M2M4 smoothed'};  E = {R, S, Q, Q2};
fprintf('%d files, %d blocks. All values in dB.\n%-14s %7s %8s %7s %7s %7s %7s\n', nFiles, numel(T), ...
    'Method','RMS','Penalty','Score','BPSK','QPSK','Worst');
for k = 4:-1:1, s(k) = psScore(E{k}, T, M); end
for k = 1:4
    b = psScore(E{k}(~M), T(~M), M(~M));  q = psScore(E{k}(M), T(M), M(M));
    fprintf('%-14s %7.3f %8.1f %7.3f %7.3f %7.3f %7.2f\n', names{k}, s(k).rms, s(k).penalties, s(k).total, ...
        b.rms, q.rms, max(abs(E{k}(:)-T(:))));
end
kinds = {C.kind};  nGain = arrayfun(@(c) numel(c.opt.gainPos), C);  shaped = arrayfun(@(c) c.opt.shaped, C);
disp('EM weighted RMS by condition:');
for k = {'constant','ramp','step'}, show(k{1}, strcmp(kinds,k{1})); end
for k = 0:3, show(sprintf('%d gain steps',k), nGain==k); end
show('white noise', ~shaped);  show('shaped noise', shaped);
show('8 samples/bit', [C.sps]==8);  show('10 samples/bit', [C.sps]==10);
fprintf('Largest group bias (EM smoothed): %.3f dB. Inside 1 sigma: %.0f%%. Flagged blocks: %d\n', ...
    max(abs(s(2).groupBias)), 100*mean(abs(S(:)-T(:)) < U(:)), nnz([o.flag] ~= ""));
for k = 1:2
    fprintf('Worst 5 blocks (%s):\n', names{k});
    [~, w] = sort(abs(E{k}(:)-T(:)), 'descend');
    for j = w(1:5).'
        [b, i] = ind2sub(size(T), j);  c = C(i);
        fprintf('  seed %d block %d: %s %s sps %d shaped %d, true %.2f raw %.2f smoothed %.2f; gain steps at block [%s] of [%s] dB\n', ...
            c.seed, b-1, c.mod, c.kind, c.sps, c.opt.shaped, T(j), R(j), S(j), ...
            num2str(20*c.opt.gainPos,'%.2f '), num2str(c.opt.gainStep_dB,'%.1f '));
    end
end
close all;  figure('Visible','off');
plot(T(:), Q2(:)-T(:), '.', T(:), S(:)-T(:), '.');  grid on;
legend('M2M4 smoothed','EM smoothed','Location','best');
xlabel('True Eb/N0 (dB)');  ylabel('Error (dB)');  title(sprintf('Block errors, %d files (simulation)', nFiles));
result = sprintf('%d files: EM smoothed score %.3f dB (raw %.3f), M2M4 smoothed %.3f dB (raw %.3f), EM worst block %.2f dB', ...
    nFiles, s(2).total, s(1).total, s(4).total, s(3).total, max(abs(S(:)-T(:))));
out = struct('cases',{C}, 'truth',T, 'raw',R, 'est',S, 'sig',U, 'm2m4Raw',Q, 'm2m4Est',Q2);
finishRun(run, result, out);

    function show(txt, k)
        if ~any(k), return; end
        fprintf('  %-16s raw %.3f, smoothed %.3f\n', txt, psScore(R(:,k),T(:,k),M(:,k)).rms, psScore(S(:,k),T(:,k),M(:,k)).rms);
    end
end

function o = oneFile(c)
rng(c.seed + 5e6, 'threefry');                                       % bits, phase and noise depend only on the file's seed
[r, truth] = makeSignal(c.mod, c.sps, c.rolloff, c.trueDb, c.opt);
b = estimateBlocks(r, c.mod, c.sps, c.rolloff);          % IQ and metadata only
o = struct('truth',truth, 'raw',b.raw, 'est',b.est, 'sig',b.sig, 'flag',b.flag, ...
           'm2m4',b.info.m2m4, 'm2m4Est',smoothProfile(b.info.m2m4, c.mod));
end

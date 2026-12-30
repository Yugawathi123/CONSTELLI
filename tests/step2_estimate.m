% STEP 2: estimate Eb/N0 of a constant 10 dB link
clear; close all; rng(1);
run = startRun('step2_estimate', 1, 'Original step script, current estimator');
opt = struct('cfo',0.01, 'timing',0.3, 'gainStep_dB',0, 'gainPos',0.5, 'shaped',false);
[r, truth] = makeSignal('BPSK', 8, 0.35, 10*ones(1,20), opt);
[raw, info] = estimatePSK(r, 'BPSK', 8, 0.35);
result = sprintf('Mean estimate %.2f dB (true 10), timing %.3f (true 0.300), carrier offset %.5f (true 0.01000)', ...
                 mean(raw), info.timing, info.cfo);
finishRun(run, result, struct('truth',truth, 'raw',raw, 'info',info, 'opt',opt));

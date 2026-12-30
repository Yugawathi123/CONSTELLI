% STEP 1: make one BPSK signal and look at it
clear; close all; rng(1);
run = startRun('step1_generate', 1, 'Original step script, current estimator');
opt = struct('cfo',0.01, 'timing',0.3, 'gainStep_dB',0, 'gainPos',0.5, 'shaped',false);
[r, truth] = makeSignal('BPSK', 8, 0.35, 10*ones(1,20), opt);
figure; plot(real(r(1:400))); grid on; xlabel('Sample'); ylabel('I'); title('Received BPSK, 10 dB (simulation)');
finishRun(run, sprintf('Samples: %d (expected 163840)', numel(r)), struct('r',r, 'truth',truth, 'opt',opt));

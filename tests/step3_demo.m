% STEP 3: changing link + gain step + shaped noise. This is the demo plot.
clear; close all; rng(2);
run = startRun('step3_demo', 2, 'Original step script, current estimator');
modName = 'QPSK';  sps = 8;  rolloff = 0.35;
trueDb = [12*ones(1,6), 5*ones(1,5), linspace(6,16,9)];      % steady, drop, ramp
opt = struct('cfo',-0.015, 'timing',-0.2, 'gainStep_dB',6, 'gainPos',0.42, 'shaped',true);
[r, truth] = makeSignal(modName, sps, rolloff, trueDb, opt);
raw = estimatePSK(r, modName, sps, rolloff);
[est, sig] = smoothProfile(raw, modName);
e = est - truth;  w = 1 + (truth <= 6);
score = sqrt(sum(w.*e.^2)/sum(w));
figure;
subplot(2,1,1); plot(0:19, 10*log10(mean(reshape(abs(r).^2, 1024*sps, []),1)), '-s'); grid on;
ylabel('Received power (dB)'); title('Received power jumps with gain...');
subplot(2,1,2); b = 0:19;
plot(b, truth, 'k-', b, raw, 'o', b, est, 'r--', 'LineWidth', 1.2); grid on;
legend('True','Raw estimate','Smoothed','Location','best');
xlabel('Block'); ylabel('Eb/N0 (dB)'); title(sprintf('...but Eb/N0 stays correct. RMS error %.3f dB', score));
csvName = fullfile(run.root,'results','data',[run.id '.csv']);
fid = fopen(csvName,'w'); fprintf(fid,'file,block,ebn0_db,uncertainty_db\n');
for i = 1:20, fprintf(fid,'demo,%d,%.4f,%.4f\n', i-1, est(i), sig(i)); end
fclose(fid);
finishRun(run, sprintf('Weighted RMS error: %.3f dB', score), struct('truth',truth, 'raw',raw, 'est',est, 'sig',sig, 'opt',opt));

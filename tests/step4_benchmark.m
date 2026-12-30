% STEP 4: many random files, scored with the problem-statement formula
clear; close all; rng(7);
run = startRun('step4_benchmark', 7, 'Original step script, current estimator');
nFiles = 60;  T = [];  R = [];  S = [];  M = [];
mods = {'BPSK','QPSK'};
for i = 1:nFiles
    modName = mods{mod(i,2)+1};  spsList = [8 10];  sps = spsList(randi(2));
    a = 0.25 + 0.25*rand;  u = 2 + 18*rand(1,2);
    switch mod(floor(i/2),3)
        case 0, t = u(1)*ones(1,20);
        case 1, t = linspace(u(1), u(2), 20);
        case 2, c = randi([4 16]);  t = [u(1)*ones(1,c), u(2)*ones(1,20-c)];
    end
    opt = struct('cfo',0.04*rand-0.02, 'timing',rand-0.5, 'gainStep_dB',12*rand-6, ...
                 'gainPos',0.05+0.9*rand, 'shaped',rand<0.4);
    [r, truth] = makeSignal(modName, sps, a, t, opt);
    raw = estimatePSK(r, modName, sps, a);
    T = [T; truth]; R = [R; raw]; S = [S; smoothProfile(raw, modName)]; M = [M; mod(i,2)*ones(20,1)]; %#ok<AGROW>
end
w = 1 + (T <= 6);  rmsw = @(e,k) sqrt(sum(w(k).*e(k).^2)/sum(w(k)));  all1 = true(size(T));
result = sprintf('Raw %.3f dB, smoothed %.3f dB, BPSK %.3f dB, QPSK %.3f dB, worst block %.2f dB', ...
    rmsw(R-T,all1), rmsw(S-T,all1), rmsw(S-T,M==0), rmsw(S-T,M==1), max(abs(S-T)));
figure; plot(T, S-T, '.'); grid on; xlabel('True Eb/N0 (dB)'); ylabel('Error (dB)'); title('Error of every block (simulation)');
finishRun(run, result, struct('truth',T, 'raw',R, 'est',S, 'isQPSK',M));

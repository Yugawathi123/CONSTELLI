% STEP 8: evidence for the report. All three modulations against M2M4, with the uncertainty check.
% Set seed, nEach or change before running. Tune on seeds 5001+, report on 950001+ (never used for tuning; 930001+ exposed the gain-dip fault).
if ~exist('nEach','var'), nEach = 96; end               % 96 files cover every condition once
if ~exist('seed','var'), seed = 950001; end
if ~exist('change','var'), change = 'Final evidence, all modulations'; end
close all;  run = startRun('step8_evidence', seed, change);
mods = {'BPSK','QPSK','PCMFM'};  label = {'BPSK','QPSK','PCM/FM'};  filt = [0 0.7 1];
nF = 3*nEach;
for i = nF:-1:1
    m = ceil(i/nEach);  j = i - (m-1)*nEach;
    q = randomCase(j-1, seed + i - 1, mods{m});         % a different seed for every file
    q.opt.h = 0.7;  q.opt.premod = filt(mod(j-1,3)+1);  % PSK ignores both
    C(i) = q;
end
for i = nF:-1:1, job(i) = parfeval(backgroundPool, @oneFile, 1, C(i)); end
o = fetchOutputs(job);
T = [o.truth];  M = repmat(ceil((1:nF)/nEach), 20, 1);
E = {[o.m2m4], [o.m2m4Est], [o.raw], [o.est]};  U = [o.sig];  F = [o.flag];
names = {'M2M4, per block','M2M4, smoothed','Ours, per block','Ours, smoothed'};
fprintf('%d files, %d blocks. Weighted RMS in dB; score = RMS + bias penalties.\n', nF, numel(T));
fprintf('%-16s %7s %7s %7s %7s %8s %7s %7s\n', 'Method', 'BPSK','QPSK','PCM/FM','All','Penalty','Score','Worst');
summary = zeros(4,7);
for k = 1:4
    for m = 1:3, summary(k,m) = psScore(E{k}(M==m), T(M==m), M(M==m)).rms; end
    s(k) = psScore(E{k}, T, M);  summary(k,4:7) = [s(k).rms s(k).penalties s(k).total max(abs(E{k}(:)-T(:)))]; %#ok<SAGROW>
    fprintf('%-16s %7.3f %7.3f %7.3f %7.3f %8.1f %7.3f %7.2f\n', names{k}, summary(k,:));
end
% Same table split by noise type, because M2M4 cannot see shaped noise in PCM/FM
shaped = repmat(arrayfun(@(c) c.opt.shaped, C), 20, 1);
nGain = repmat(arrayfun(@(c) numel(c.opt.gainPos), C), 20, 1);
kind = repmat(string({C.kind}), 20, 1);
cond = {'no gain step',nGain==0; '1 to 3 gain steps',nGain>0; ...
        'BPSK/QPSK, white',M<3&~shaped; 'BPSK/QPSK, shaped',M<3&shaped; 'PCM/FM, white',M==3&~shaped; 'PCM/FM, shaped',M==3&shaped; ...
        'constant link',kind=="constant"; 'ramp',kind=="ramp"; 'steps',kind=="step"; ...
        'true 2 to 6 dB',T<=6; 'true above 6 dB',T>6};
byCond = zeros(size(cond,1),4);
fprintf('\n%-18s %16s %16s %16s %16s\n', 'Condition', names{:});
for i = 1:size(cond,1)
    for k = 1:4, z = cond{i,2};  byCond(i,k) = psScore(E{k}(z), T(z), M(z)).rms; end
    fprintf('%-18s %16.3f %16.3f %16.3f %16.3f\n', cond{i,1}, byCond(i,:));
end
band = min(floor((T-2)/2)+1, 9);  bias = nan(3,9,4);  rmsB = bias;
for k = 1:4
    for m = 1:3
        for b = 1:9
            z = M==m & band==b;  e = E{k}(z) - T(z);
            if ~isempty(e), bias(m,b,k) = mean(e);  rmsB(m,b,k) = sqrt(mean(e.^2)); end
        end
    end
end
% Uncertainty: an honest 1-sigma holds the truth 68.3% of the time, 2-sigma 95.4%
z = abs(E{4}-T)./U;  cover = nan(4,2);
for m = 1:4, q = M==m | m==4;  cover(m,:) = 100*[mean(z(q)<1) mean(z(q)<2)]; end
fprintf('\nInside 1 sigma / 2 sigma (ideal 68.3 / 95.4%%): BPSK %.1f / %.1f, QPSK %.1f / %.1f, PCM/FM %.1f / %.1f, all %.1f / %.1f\n', cover.');
fprintf('Largest group bias: ours %.3f dB, M2M4 smoothed %.3f dB. Falsely flagged blocks: %d of %d\n', ...
    max(abs(bias(:,:,4)),[],'all'), max(abs(bias(:,:,2)),[],'all'), nnz(F ~= ""), numel(F));
[~, w] = sort(abs(E{4}(:)-T(:)), 'descend');
disp('Worst 5 blocks (ours, smoothed):');
for j = w(1:5).'
    [b, i] = ind2sub(size(T), j);
    fprintf('  seed %d block %d: %s %s, true %.2f, per block %.2f, smoothed %.2f\n', C(i).seed, b-1, C(i).mod, C(i).kind, T(j), E{3}(j), E{4}(j));
end

blue = [37 125 224]/255;  orange = [244 114 48]/255;  grey = [.45 .45 .43];  mid = 3:2:19;
figure('Position',[50 50 1150 420]);  tiledlayout(1,3,'TileSpacing','compact');
for m = 1:3
    nexttile;  plot(mid, bias(m,:,2), '--s', mid, bias(m,:,4), '-o', 'LineWidth',2, 'MarkerSize',7);  colororder([orange; blue]);
    grid on;  yline(0,'Color',grey,'HandleVisibility','off');  title(label{m});  xlabel('True Eb/N0 (dB)');  xlim([2 20]);
    if m == 1, ylabel('Mean error (dB)');  legend('M2M4','Ours','Location','best'); end
end
sgtitle(sprintf('Bias against true Eb/N0, simulation, %d files per modulation (vertical scales differ)', nEach));
figure('Position',[50 50 1150 420]);  tiledlayout(1,3,'TileSpacing','compact');  g = 10.^(mid/10);
for m = 1:3
    lim = 4.343*sqrt(((1+(m==2)) + 2./g)/1024);
    nexttile;  semilogy(mid, rmsB(m,:,2), '--s', mid, rmsB(m,:,4), '-o', mid, rmsB(m,:,3), ':^', mid, lim, 'LineWidth',2, 'MarkerSize',7);
    colororder([orange; blue; blue; grey]);  grid on;  title(label{m});  xlabel('True Eb/N0 (dB)');  xlim([2 20]);  ylim([0.02 5]);
    yticks([.02 .05 .1 .2 .5 1 2 5]);
    if m == 1, ylabel('RMS error (dB), log scale');  legend('M2M4 smoothed','Ours, smoothed','Ours, per block','Limit for one block with known bits','Location','northeast'); end
end
sgtitle(sprintf('RMS error against true Eb/N0, simulation, %d files per modulation', nEach));
figure('Position',[50 50 700 420]);  x = 0:0.05:3;  hold on;
plot(100*erf(x/sqrt(2)), 100*mean(z(:) < x), 'Color',blue, 'LineWidth',2);  plot([0 100],[0 100],'--','Color',grey,'LineWidth',1.5);
grid on;  axis([0 100 0 100]);  axis square;  legend('Ours','Ideal','Location','southeast');
xlabel('Blocks that should be inside the error bar (%)');  ylabel('Blocks that are inside (%)');  title('Are the error bars honest? (simulation)');
result = sprintf(['%d files: ours score %.3f dB (BPSK %.3f, QPSK %.3f, PCM/FM %.3f), M2M4 smoothed score %.3f dB, worst block %.2f dB, ' ...
    'largest group bias %.3f dB, inside 1 sigma %.1f%%'], nF, s(4).total, summary(4,1:3), s(2).total, summary(4,7), max(abs(bias(:,:,4)),[],'all'), cover(4,1));
finishRun(run, result, struct('cases',{C}, 'truth',T, 'mod',M, 'names',{names}, 'est',{E}, 'sig',U, 'flag',F, 'summary',summary, ...
    'condNames',{cond(:,1)}, 'byCond',byCond, 'bias',bias, 'rmsBand',rmsB, 'cover',cover));

function o = oneFile(c)
rng(c.seed + 5e6, 'threefry');
[r, truth] = makeSignal(c.mod, c.sps, c.rolloff, c.trueDb, c.opt);
b = estimateBlocks(r, c.mod, c.sps, c.rolloff);         % IQ and metadata only
o = struct('truth',truth, 'raw',b.raw, 'est',b.est, 'sig',b.sig, 'flag',b.flag, ...
           'm2m4',b.info.m2m4, 'm2m4Est',smoothProfile(b.info.m2m4, c.mod));
end

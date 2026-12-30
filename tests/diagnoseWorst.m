function d = diagnoseWorst(runName)
% Explains the worst blocks of a runBenchmark result by comparing with two "cheats" used only here:
%  known bits  : the best any estimator could do on that block with one sample per symbol
%  known shape : our raw estimates, smoothed with the true profile shape (where the steps are)
root = setup_paths();
b = load(fullfile(root,'results','data',[runName '.mat']));  C = b.cases;  n = numel(C);
run = startRun('diagnose_worst', C(1).seed, ['Worst-block diagnosis of ' runName]);
for i = n:-1:1, job(i) = parfeval(backgroundPool, @knownBits, 1, C(i)); end
G = fetchOutputs(job);  G = reshape(G, 20, n);
T = b.truth;  M = repmat(strcmp({C.mod},'QPSK'),20,1);  O = T;  Gs = T;
for i = 1:n
    O(:,i) = knownShape(b.raw(:,i), C(i));  Gs(:,i) = smoothProfile(G(:,i), C(i).mod);
end
rmsOf = @(x) psScore(x, T, M).rms;
fprintf('Weighted RMS (dB): ours raw %.3f, known bits raw %.3f\n', rmsOf(b.raw), rmsOf(G));
fprintf('                   ours smoothed %.3f, known bits smoothed %.3f, known shape %.3f\n', rmsOf(b.est), rmsOf(Gs), rmsOf(O));
c = corrcoef(b.raw(:)-T(:), G(:)-T(:));
fprintf('Correlation of our raw error with the known-bit error: %.2f\n', c(1,2));
X = {b.raw, b.est};  names = {'raw','smoothed'};
for k = 1:2
    fprintf('Worst 5 %s:\n', names{k});  [~, w] = sort(abs(X{k}(:)-T(:)), 'descend');
    for j = w(1:5).'
        [r, i] = ind2sub(size(T), j);
        fprintf('  seed %d block %2d (%s): error raw %+.2f, known bits %+.2f, smoothed %+.2f, known shape %+.2f\n', ...
            C(i).seed, r-1, C(i).kind, b.raw(j)-T(j), G(j)-T(j), b.est(j)-T(j), O(j)-T(j));
    end
end
result = sprintf('Raw: ours %.3f, known bits %.3f. Smoothed: ours %.3f, known shape %.3f dB', rmsOf(b.raw), rmsOf(G), rmsOf(b.est), rmsOf(O));
d = struct('knownBits',G, 'knownShape',O);  close all;  finishRun(run, result, d);
end

function g = knownBits(c)
rng(c.seed + 5e6, 'threefry');                               % same signal as in runBenchmark
[~, ~, ref] = makeSignal(c.mod, c.sps, c.rolloff, c.trueDb, c.opt);
K = 1 + strcmp(c.mod,'QPSK');  L = K*c.sps;  N = numel(ref.clean);  f = [0:N/2-1, -N/2:-1].'/N;
hz = zeros(N,1);  h = rrcPulse((-12*L:12*L).'/L, c.rolloff);  hz(1:12*L+1) = h(12*L+1:end);  hz(end-12*L+1:end) = h(1:12*L);
turn = exp(-2j*pi*c.opt.cfo/c.sps*(0:N-1).')./ref.gain;
H = real(fft(hz)).*exp(2j*pi*f*c.opt.timing*c.sps);
s = ifft(fft(ref.clean.*turn).*H);  w = ifft(fft(ref.noise.*turn).*H);
s = reshape(s(L/2+1:L:end), [], 20);  z = s + reshape(w(L/2+1:L:end), [], 20);
A = sum(z.*conj(s))./sum(abs(s).^2);
g = 10*log10(mean(abs(A.*s).^2)./mean(abs(z-A.*s).^2)/K).';
end

function out = knownShape(raw, c)
t = c.trueDb(:);  out = raw;
if strcmp(c.kind,'ramp'), x = (1:20).';  out = polyval(polyfit(x, raw, 1), x);  return; end
piece = cumsum([1; diff(t) ~= 0]);
for p = 1:piece(end), out(piece==p) = mean(raw(piece==p)); end
end

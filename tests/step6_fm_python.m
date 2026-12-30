% STEP 6: MATLAB and Python PCM/FM estimators on identical IQ files (needs .venv, see README).
% Half of the files come from each generator. FM index 0.7, no filter: what the Python version assumes.
% Set seed or nFiles before running to change them.
if ~exist('nFiles','var'), nFiles = 32; end
if ~exist('seed','var'), seed = 2001; end
run = startRun('step6_fm_python', seed, 'PCM/FM: MATLAB against Python on identical IQ');
d = tempname;  mkdir(d);  half = nFiles/2;  tidy = onCleanup(@() rmdir(d,'s'));   % temporary IQ; the seeds make it again
for i = 1:half
    c = randomCase(i-1, seed+i-1, 'PCMFM');  c.opt.h = 0.7;  c.opt.premod = 0;
    [r, t] = makeSignal('PCMFM', c.sps, 0, c.trueDb, c.opt);  base = fullfile(d, sprintf('matlab_%d', c.seed));
    writeIQ(base, r, struct('sample_rate_hz',c.sps*1e5, 'modulation','PCM/FM', 'bit_rate_bps',1e5));
    writematrix(t, [base '.truth'], 'FileType','text');
end
py = fullfile(run.root,'.venv','Scripts','python.exe');  assert(isfile(py), 'No .venv, see README');
[bad, txt] = system(sprintf('"%s" "%s" "%s" %d %d', py, fullfile(run.root,'tests','fm_reference.py'), d, seed+1000, half));
assert(bad == 0, 'Python failed: %s', txt);
f = dir(fullfile(d,'*.json'));  names = erase({f.name}, '.json');  n = numel(f);
for i = n:-1:1, job(i) = parfeval(backgroundPool, @oneFile, 1, fullfile(d,names{i})); end
o = fetchOutputs(job);  T = [o.truth];  R = [o.raw];  P = [o.py];  D = R - P;
sc = @(X,k) psScore(X(:,k), T(:,k), 3*ones(size(T(:,k)))).rms;
fprintf('%-18s %8s %8s %10s %10s\n', 'IQ made by', 'MATLAB', 'Python', 'rms diff', 'max diff');
for g = {'matlab','python'}
    k = startsWith(names, g{1});  x = D(:,k);
    fprintf('%-18s %8.3f %8.3f %10.3f %10.3f\n', g{1}, sc(R,k), sc(P,k), rms(x(:)), max(abs(x(:))));
end
[~, w] = sort(abs(D(:)), 'descend');
for j = w(1:8).'
    [b, i] = ind2sub(size(D), j);
    fprintf('  %s block %2d: true %.2f, MATLAB %.2f, Python %.2f\n', names{i}, b-1, T(j), R(j), P(j));
end
close all;  figure('Visible','off');  plot(T(:), D(:), '.');  grid on;  yline([-0.05 0.05], '--');
xlabel('True Eb/N0 (dB)');  ylabel('MATLAB - Python (dB)');  title('PCM/FM raw estimates on identical IQ (simulation)');
finishRun(run, sprintf(['%d files: %.1f%% of blocks agree within 0.05 dB, rms difference %.3f, largest %.3f dB. ' ...
    'Raw weighted RMS error: MATLAB %.3f, Python %.3f dB'], n, 100*mean(abs(D(:))<=0.05), rms(D(:)), max(abs(D(:))), sc(R,1:n), sc(P,1:n)), ...
    struct('truth',T, 'matlab',R, 'python',P, 'names',{names}));

function o = oneFile(base)
m = jsondecode(fileread([base '.json']));  r = readIQ([base '.bin'], m.num_samples);
e = estimateBlocks(r, 'PCMFM', m.sample_rate_hz/m.bit_rate_bps, 0);
o = struct('truth',readmatrix([base '.truth'],'FileType','text'), 'raw',e.raw, 'py',readmatrix([base '.pyraw'],'FileType','text'));
end

% Quick self-check of every part. Stops with an error if anything is out of limits (about 1 minute).
%   matlab -batch "setup_paths; test_all"
rng(3);  base = struct('cfo',-0.012, 'timing',0.3, 'gainStep_dB',5, 'gainPos',0.47, 'shaped',true);
link = [4*ones(1,7) 12*ones(1,6) linspace(12,6,7)];
for m = {'BPSK','QPSK','PCMFM'}                       % accuracy with gain step, shaped noise, step and ramp
    for sps = [8 10]
        [r, t] = makeSignal(m{1}, sps, 0.3, link, base);  o = estimateBlocks(r, m{1}, sps, 0.3);
        e = rms(o.est - t);  fprintf('%s %2d samples/bit: RMS error %.3f dB\n', m{1}, sps, e);
        assert(e < 0.3 && all(o.flag == ""), 'accuracy or false alarm');
        o2 = estimateBlocks(r*0.01, m{1}, sps, 0.3);  assert(max(abs(o2.est-o.est)) < 0.01, 'amplitude changes the reading');
    end
end
base.shaped = false;                                  % bad input must be flagged, not reported as fine
noise = complex(randn(163840,1), randn(163840,1));
good = makeSignal('QPSK', 8, 0.3, 10*ones(1,20), base);
for c = {'BPSK','QPSK','PCMFM'}
    o = estimateBlocks(noise, c{1}, 8, 0.3);  fprintf('noise only as %s: %d/20 flagged\n', c{1}, nnz(o.flag ~= ""));
    assert(mean(o.flag ~= "") > 0.9);
end
other = makeSignal('BPSK', 8, 0.3, 10*ones(1,20), base);
for c = {'BPSK','PCMFM','QPSK','PCMFM'; 'QPSK','QPSK','BPSK','BPSK'}
    x = good;  if strcmp(c{2},'BPSK'), x = other; end
    o = estimateBlocks(x, c{1}, 8, 0.3);  fprintf('%s labelled %s: %d/20 flagged\n', c{2}, c{1}, nnz(o.flag ~= ""));
    assert(mean(o.flag ~= "") > 0.9, 'wrong modulation missed');
end
top = 0.6*sqrt(mean(abs(good).^2));  q = complex(max(min(real(good),top),-top), max(min(imag(good),top),-top));
o = estimateBlocks(q, 'QPSK', 8, 0.3);  assert(any(o.flag == "clipping"), 'clipping missed');
fm = makeSignal('PCMFM', 8, 0, 10*ones(1,20), base);
for c = {'QPSK','PCMFM'}
    x = good;  if strcmp(c{1},'PCMFM'), x = fm; end
    o = estimateBlocks(x([1:80000 80700:end]), c{1}, 8, 0.3);
    fprintf('%s with 699 samples lost: %d/%d flagged\n', c{1}, nnz(o.flag ~= ""), numel(o.flag));
    assert(any(o.flag ~= ""), 'sample loss missed');
end
for m = {'BPSK','QPSK','PCMFM'}                       % gain drops and comes back inside one block
    dip = base;  dip.gainStep_dB = [-3.5 3.5];  dip.gainPos = [2.60 2.88]/20;
    x = makeSignal(m{1}, 10, 0.4, 15.5*ones(1,20), dip);  o = estimateBlocks(x, m{1}, 10, 0.4);
    fprintf('%s gain dip inside block 2: error %+.2f dB\n', m{1}, o.raw(3)-15.5);
    assert(abs(o.raw(3)-15.5) < 0.8, 'gain dip missed');
end
assert(contains(explainChange([10*ones(1,9) 10*ones(1,5)], [zeros(1,9) -6*ones(1,5)]), 'gain step'));
assert(contains(explainChange([10*ones(1,9) 5*ones(1,5)], zeros(1,14)), 'noise rose'));
assert(contains(explainChange([10*ones(1,9) 5*ones(1,5)], [zeros(1,9) -5*ones(1,5)]), 'signal faded'));
d = tempname;  makeConformance(d);                    % files out and back in through the standard command
T = run_solution(d, fullfile(d,'results.csv'));  T = T(contains(T.file,'noisy'),:);
want = str2double(extractBetween(T.file, '_', 'dB_'));  assert(height(T) == 120 && max(abs(T.ebn0_db-want)) < 0.6);
rmdir(d, 's');
disp('ALL TESTS PASSED');

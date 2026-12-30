function s = psScore(est, truth, modIdx)
% Score from the problem statement: weighted RMS error + bias penalties.
% modIdx : modulation number of each block (any integers). NaN/Inf counts as missing.
est = est(:);  truth = truth(:);  modIdx = modIdx(:);
e = est - truth;  e(~isfinite(e)) = 10;          % missing block = 10 dB error
w = 1 + (truth <= 6);
s.rms = sqrt(sum(w.*e.^2)/sum(w));
band = min(floor((truth-2)/2), 8);               % 2-4, 4-6, ... 18-20 dB (20 goes in the last)
[g, s.groupMod, s.groupBand] = findgroups(modIdx, band);
s.groupBias  = splitapply(@mean, e, g);
s.groupCount = splitapply(@numel, e, g);
s.penalties = 0.2*sum(abs(s.groupBias) > 1);
s.total = s.rms + s.penalties;
end

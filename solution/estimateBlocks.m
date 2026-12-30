function out = estimateBlocks(r, modName, sps, rolloff, hint)
% One call for all three modulations. Everything except `raw` and `est` is for display and review.
if nargin < 5, hint = []; end
if strcmp(modName, 'PCMFM')
    [raw, info] = estimateFM(r, sps, hint);
else
    [raw, info] = estimatePSK(r, modName, sps, rolloff);
end
[est, sig] = smoothProfile(raw, modName);
flag = trustCheck(r, modName, sps, raw, info);
bad = flag ~= "";                            % never report a doubtful block as certain
sig(bad) = max([sig(bad), abs(raw(bad)-info.m2m4(bad)), 3*ones(nnz(bad),1)], [], 2);
out = struct('raw',raw, 'est',est, 'sig',sig, 'flag',flag, 'S_dB',info.S_dB(:), 'info',info);
end

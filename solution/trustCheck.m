function flag = trustCheck(r, modName, sps, raw, info)
% Says why a block should not be trusted ("" = fine). The Eb/N0 value itself is still reported.
nB = numel(raw);  flag = strings(nB,1);  B = 1024*sps;
R = reshape(r(1:nB*B), B, nB);
g = 10.^(max(raw,0)/10);  c = 1 + strcmp(modName,'QPSK');
s = 4.343*sqrt((c + 2./g)/1024);             % expected spread of one block
d = raw - info.m2m4;                         % main estimate against the second opinion
if strcmp(modName, 'PCMFM')
    v = 6*sqrt(2/B)*(1 + sps./g).^2;         % envelope method on unfiltered samples: very noisy at low Eb/N0
    odd = d > 5 + 4.343*v | d < -9 - 4.343*v;   % a DC spike makes it read low, shaped noise up to ~6 dB high
else
    odd = abs(d) > 12*s;
end
flag(odd) = "methods disagree";
if strcmp(modName, 'PCMFM')                  % FM has constant amplitude, so the learned pulse must too
    a = abs(info.pulse(:));
    if std(a)/mean(a) > 0.03 + 0.12/sqrt(mean(g)*nB), flag(:) = "signal does not look like PCM/FM"; end
end
if isfield(info,'jump') && info.jump > 0.12, flag(:) = "timing jump (samples lost?)"; end   % normal files stay below 0.06
flag(raw < 0) = "no lock";                   % below the 2-20 dB range: noise only or wrong settings
flag(clipped(real(R)) | clipped(imag(R))) = "clipping";
end

function c = clipped(x)
% Clipping piles samples up exactly at the limit. A clean strong signal also touches its peak often,
% so the pile must also be larger than everything in the 5% just below the peak.
x = abs(x);  top = max(x(:));  at = x >= top*(1-1e-6);
c = (mean(at) > 0.01 & mean(at) > mean(x >= 0.95*top & ~at)).';
end

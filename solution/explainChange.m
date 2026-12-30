function txt = explainChange(est, S_dB)
% Why did the reading move between the last two groups of blocks? Valid only with fixed receiver gain.
est = est(:);  S_dB = S_dB(:);  n = numel(est);
if n < 6, txt = "collecting data"; return; end
j = n-3:n;  i = max(1,n-9):n-6;  if isempty(i), i = 1; end
dE = mean(est(j)) - mean(est(i));  dS = mean(S_dB(j)) - mean(S_dB(i));  dN = dS - dE;
if abs(dE) < 0.7
    if abs(dS) < 0.7, txt = "steady"; else, txt = sprintf("gain step (%+.1f dB), link unchanged", dS); end
elseif abs(dS) < 0.35*abs(dE)
    if dE < 0, txt = sprintf("noise rose %.1f dB", dN); else, txt = sprintf("noise fell %.1f dB", -dN); end
elseif abs(dN) < 0.35*abs(dE)
    if dE < 0, txt = sprintf("signal faded %.1f dB", -dS); else, txt = sprintf("signal rose %.1f dB", dS); end
else
    txt = sprintf("signal %+.1f dB and noise %+.1f dB", dS, dN);
end
end

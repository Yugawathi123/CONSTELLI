function steps = findGainSteps(r, sps)
% Sample positions where the total received power jumps.
q = 4*sps;  M = floor(numel(r)/q);
y = log(mean(reshape(abs(r(1:M*q)).^2, q, M), 1)).';
s = median(abs(diff(y)))/0.6745/sqrt(2);
steps = splitAt(y, 1, M, s);
for i = 1:numel(steps)                       % refine to the exact sample
    j = steps(i);
    m1 = mean(exp(y(max(1,j-12):max(1,j-2))));
    m2 = mean(exp(y(min(M,j+2):min(M,j+12))));
    a = max(1,(j-4)*q);  b = min(numel(r),(j+3)*q);  p = abs(r(a:b)).^2;
    [~, k] = max(cumsum((-log(m1)-p/m1) - (-log(m2)-p/m2)));
    steps(i) = a + k;
end
end

function out = splitAt(y, a, b, s)
j = findJump(y, a, b, s);  out = [];
if j > 0, out = [splitAt(y,a,j-1,s); j; splitAt(y,j,b,s)]; end
end

function j = findJump(y, a, b, s)
% First group after the clearest jump between a and b, or 0
j = 0;  n = b - a + 1;
if n < 24, return; end
c = cumsum(y(a:b));  k = (8:n-8).';
d = c(k)./k - (c(end)-c(k))./(n-k);
[z, i] = max(abs(d).*sqrt(k.*(n-k)/n)/s);
if z > 6.5 && abs(d(i)) > 0.15, j = a + k(i); return; end
% A short dip (down, then up again) averages out over a long stretch, so look at overlapping halves too
h = ceil(n/2);
for lo = [a, a+floor(n/4), b-h+1]
    j = findJump(y, lo, lo+h-1, s);  if j > 0, return; end
end
end

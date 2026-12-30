function [out, sig] = smoothProfile(raw, modName)
% Fits constant / ramp / step pieces; every extra piece costs a penalty.
% Penalties 11 (new piece) and 5 (ramp) were tuned on seeds 1001-1240. Lower values
% let one unlucky block pass as a real step.
raw = raw(:);  n = numel(raw);  k = (1:n).';
g = 10.^(raw/10);  c = 1 + strcmp(modName,'QPSK');
s = 4.343*sqrt((c + 2./g)/1024 .* (1 + 2*exp(-g/1.2)));   % 1-sigma per block
w = 1./s.^2;  best = [0; inf(n,1)];  from = zeros(n,1);  ramp = false(n,1);
for j = 1:n
    for i = 1:j
        [c0, c1] = fitPiece(raw(i:j), w(i:j), k(i:j));
        [v, t] = min([c0, c1 + 5]);
        if j-i+1 < 4, v = c0; t = 1; end
        v = v + best(i) + 11*(i>1);
        if v < best(j+1), best(j+1) = v; from(j) = i; ramp(j) = t==2; end
    end
end
out = zeros(n,1);  sig = out;  j = n;
while j > 0
    i = from(j);  q = i:j;
    [~, ~, mu, sl, x, W] = fitPiece(raw(q), w(q), k(q));
    out(q) = mu + ramp(j)*sl*x;
    sig(q) = sqrt(1/W + ramp(j)*x.^2/max(sum(w(q).*x.^2), eps));
    j = i - 1;
end
% The formula assumes the pieces are in the right place. They are estimated too, so the real error is
% about 10% larger (measured on tuning seeds 5001-5288, where it puts 68% of blocks inside 1 sigma).
sig = 1.10*sig;
end

function [c0, c1, mu, sl, x, W] = fitPiece(y, w, k)
W = sum(w);  mu = sum(w.*y)/W;  x = k - sum(w.*k)/W;
c0 = sum(w.*(y-mu).^2);  sx = sum(w.*x.^2);  sl = 0;
if sx > 0, sl = sum(w.*x.*y)/sx; end
c1 = c0 - sl^2*sx;
end

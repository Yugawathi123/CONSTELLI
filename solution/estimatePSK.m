function [raw_dB, info] = estimatePSK(r, modName, sps, rolloff)
% Blind Eb/N0 for each 1,024-bit block. Never receives the true value.
nB = floor(numel(r)/(1024*sps));
r = double(r(1:nB*1024*sps));  r = r(:);  N = numel(r);  n = (0:N-1).';
K = 1 + strcmp(modName,'QPSK');  L = K*sps;
f = [0:ceil(N/2)-1, -floor(N/2):-1].'/N;
steps = findGainSteps(r, sps);

% 1) Matched filter (passes only the main band)
h = rrcPulse((-12*L:12*L).'/L, rolloff);
hz = zeros(N,1);  hz(1:12*L+1) = h(12*L+1:end);  hz(end-12*L+1:end) = h(1:12*L);
H = real(fft(hz));
y = ifft(fft(r).*H);

% 2) Level each side of every gain step
m = ones(N,1);  e = [1; steps(:); N+1];
for i = 1:numel(e)-1
    v = e(i):e(i+1)-1;  m(v) = 1/sqrt(mean(abs(y(v)).^2));
end

% 3) Timing, from the symbol-rate line of |y|^2
c = sum(reshape(abs(y.*m).^2 .* exp(-2j*pi*n/L), [], nB), 1);
k = 1:nB-1;  cs = cumsum(c);                 % does the timing shift part-way? (samples lost)
jump = max([0, abs(angle(cs(k).*conj(cs(end)-cs(k))))/(2*pi).*sqrt(k.*(nB-k)/nB)]);
c = sum(c);
tau = mod(-angle(c)/(2*pi)*L, L) - L/2;

% 4) Carrier offset, from the 2nd-power (BPSK) or 4th-power (QPSK) line
cfo = 0;
for pass = 1:2
    z = sampleSymbols(r, H, f, n, cfo, tau, L);
    cfo = cfo + carrierLine(z.*m(L/2+1:L:end), K)/L;
end
z = sampleSymbols(r, H, f, n, cfo, tau, L);

% 5) One EM estimate per block
raw_dB = zeros(nB,1);  S_dB = raw_dB;  m2m4 = raw_dB;  B = 1024*sps;
for b = 0:nB-1
    in = steps(steps > b*B+8*sps & steps < (b+1)*B-8*sps);  Pz = 1;
    ed = [b*B+1; in(:); (b+1)*B+1];  zb = [];
    for i = 1:numel(ed)-1
        if ed(i+1)-ed(i) < 64*sps, continue; end
        k0 = ceil((ed(i)-1-L/2)/L) + 4*(i>1);
        k1 = floor((ed(i+1)-1-L/2)/L) - 4*(i<numel(ed)-1);
        k0 = max(k0, 3);  k1 = min(k1, numel(z)-4);
        s = z(k0+1:k1+1);  Pz = mean(abs(s).^2);  zb = [zb; s/sqrt(Pz)]; %#ok<AGROW>
    end
    [snr, u] = emSNR(zb, K);
    j = levelJump(u);                        % small gain step missed earlier?
    if j > 0
        zb = [zb(1:j)/mean(u(1:j)); zb(j+1:end)/mean(u(j+1:end))];
        snr = emSNR(zb, K);
    end
    raw_dB(b+1) = 10*log10(max(snr/K, 0.3)); % Es/N0 -> Eb/N0
    S_dB(b+1) = 10*log10(Pz*max(snr,0.3)/(1+max(snr,0.3)));          % received signal power
    M2 = mean(abs(zb).^2);  S = sqrt(max(2*M2^2 - mean(abs(zb).^4), 0));
    m2m4(b+1) = 10*log10(max(S/max(M2-S, 1e-6*M2)/K, 0.3));          % independent second opinion
end
info = struct('timing', tau/sps, 'cfo', cfo*sps, 'steps', steps, 'S_dB', S_dB, 'm2m4', m2m4, 'jump', jump);
end

function z = sampleSymbols(r, H, f, n, cfo, tau, L)
y = ifft(fft(r.*exp(-2j*pi*cfo*n)).*H.*exp(2j*pi*f*tau));
z = y(L/2+1:L:end);
end

function fr = carrierLine(z, K)
Z = 2^19;  P = 2*K;  F = abs(fft(z.^P, Z));
fq = (0:Z-1).'/Z;  fq(fq>=0.5) = fq(fq>=0.5) - 1;
F(abs(fq) > 0.022*K*P) = 0;
[~, i] = max(F);
a = F(mod(i-2,Z)+1);  b = F(i);  c = F(mod(i,Z)+1);
fr = (fq(i) + 0.5*(a-c)/(a-2*b+c)/Z)/P;
end

function [snr, u] = emSNR(z, K)
% Soft decisions: guess symbols -> measure amplitude and noise -> repeat
P = mean(abs(z).^2);  A = sqrt(0.8*P);  N0 = 0.2*P;  n = numel(z);
if K == 1, ph = angle(mean(z.^2))/2; else, ph = angle(-mean(z.^4))/4; end
for it = 1:60
    v = z*exp(-1j*ph);
    if K == 1
        s = tanh(2*A*real(v)/N0);
    else
        g = sqrt(2)*A/N0;  s = (tanh(g*real(v)) + 1j*tanh(g*imag(v)))/sqrt(2);
    end
    C = sum(v.*conj(s));
    ph = ph + angle(C);
    A  = abs(C)/n;                           % signal amplitude
    N0 = max(P - A^2, 1e-6*P);               % what is left is noise
end
snr = A^2/N0*(1 - 1.5/n) - 1/n;
u = real(v.*conj(s))./max(mean(abs(s).^2), eps);   % amplitude seen by each symbol
end

function j = levelJump(u)
% Last symbol before a jump in signal amplitude, or 0 if there is none
n = numel(u);  k = (8:n-8).';  c = cumsum(u);
d = c(k)./k - (c(n)-c(k))./(n-k);
[t, i] = max(abs(d).*sqrt(k.*(n-k)/n)/std(diff(u))*sqrt(2));
j = 0;  if t > 4.5, j = k(i); end
end

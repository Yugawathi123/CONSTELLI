function [raw_dB, info] = estimateFM(r, sps, hint)
% Blind Eb/N0 of PCM/FM for each 1,024-bit block. Never receives the true value.
% The FM index and pulse shape are not given, so both are learned from the signal itself.
% hint : optional info struct from the previous stretch of the same signal (live use, faster)
nB = floor(numel(r)/(1024*sps));  nb = 1024*nB;  N = nb*sps;
r = double(r(1:N));  r = r(:);  n = (0:N-1).';
steps = findGainSteps(r, sps);

% 1) Level each side of every gain step
m = ones(N,1);  e = [1; steps(:); N+1];
for i = 1:numel(e)-1, v = e(i):e(i+1)-1;  m(v) = 1/sqrt(mean(abs(r(v)).^2)); end
x = r.*m;

% 2) Rough timing, carrier offset and FM index
plan = [32 32 32 128 512 1024; 5 5 5 5 4 8];                              % span in bits; passes
if nargin > 2 && ~isempty(hint)
    tau = hint.timing*sps;  f = hint.cfo/sps;  h = hint.h;  plan = [128 1024; 2 4];
else
    [tau, f, h] = acquire(x, sps, nB);
end
h0 = h;                                      % index found before any bit decisions, kept for review
fq = [0:ceil(N/2)-1, -floor(N/2):-1].'/N;
y = ifft(fft(x).*exp(2j*pi*fq*tau));

% 3) Soft decisions -> rebuild the signal -> measure -> repeat, over longer and longer spans
bn = [0:512*sps-1, -512*sps:-1].'/1024;  inBand = abs(bn) < 0.55;    % main band, in bit rates
Y = reshape(y, [], nB);  M2 = mean(abs(Y).^2);
S = sqrt(max(2*M2.^2 - mean(abs(Y).^4), (0.1*M2).^2));               % constant-envelope start value
m2m4 = 10*log10(S*sps./max(M2-S, 1e-6*M2)).';                        % second opinion; reads high if noise is shaped
A = sqrt(S);  N0 = max(M2-S, 0.01*M2);
b3 = 2*(dec2bin(0:7) - '0') - 1;                                     % (previous, this, next) bit
T = exp(1j*pi*h*(0:sps-1).'/sps*b3(:,2).');                          % waveform of one bit, per pattern
if nargin > 2 && ~isempty(hint), T = hint.pulse; end
u = (b3(:,2).'+3)/2;  p1 = 0.5*ones(1,nb);  k = 0:nb-1;
P = 0;  phi = [];
for stage = plan
    if stage(1) == 32 || P == 0                                                % the first index guess is rough, so the
        Pnew = phaseGrid(h);                                         % grid is checked again after 5 and 10 passes
        if Pnew == P, continue; end
        P = Pnew;  phi = [];
    end
    q = round(h*P);
    Ls = stage(1);  ns = nb/Ls;  blk = ceil((1:ns)*Ls/1024);
    if isempty(phi), phi = zeros(1,ns);
    else
        % Start from the phase found on the shorter spans. Starting blind can land midway between
        % two grid phases, and then half of the block locks to one and half to the other.
        j = Ls/last;  cnt = reshape(sum(reshape(p1,last,[]),1), j, ns);
        cnt = [zeros(1,ns); cumsum(cnt(1:end-1,:),1)];
        phi = angle(sum(exp(1j*P*(reshape(phi,j,ns) - 2*pi*(h-q/P)*cnt)),1))/P;
    end
    last = Ls;
    for it = 1:stage(2)
        tilt = exp(1j*pi*h*k);
        yd = reshape(y.*exp(-2j*pi*f*n), sps, nb);  V = yd.*tilt;
        pp = [0.5 p1(1:end-1)];  pn = [p1(2:end) 0.5];
        W = pick(pp, b3(:,1)).*pick(pn, b3(:,3));                    % how likely each neighbour pair is
        c = reshape([zeros(1,ns); cumsum(reshape(p1,Ls,ns))], Ls+1, ns);  c = c(1:Ls,:);
        rot = exp(-1j*(phi + 2*pi*(h-q/P)*c));  rot = rot(:).';
        C8 = W.*(T'*V).*rot;
        cu = [sum(C8(u==1,:),1); sum(C8(u==2,:),1)];
        [E, p1] = bcjr(cu, 2*A(blk)./N0(blk), P, q, Ls, ns);

        % carrier phase, carrier offset and FM index from the leftover phase
        d = reshape(sum(cu.*conj(E),1), Ls, ns);  C = sum(d,1);  phi = phi + angle(C);
        A = max(accumarray(blk.', abs(C).').'/(1024*sps), 1e-3);
        res = imag(d.*exp(-1j*angle(C)));  w = 1./N0(blk);
        k1 = repmat((0:Ls-1).' - (Ls-1)/2, 1, ns);  k2 = c - (0:Ls-1).'/2;  mk = mean(k2,1);  k2 = k2 - mk;
        wa = w.*A(blk)*sps;  o = @(a,b,z) sum(sum(a.*b,1).*z);
        G = [o(k1,k1,wa) o(k1,k2,wa); o(k1,k2,wa) o(k2,k2,wa)];
        g = (G + 1e-6*trace(G)*eye(2)) \ [o(k1,res,w); o(k2,res,w)];  % k2 is all zero on the first pass
        f = f + g(1)/(2*pi*sps);  h = h + g(2)/(2*pi);
        k0 = (0:ns-1)*Ls;                                            % f and h turn the whole file, so
        phi = phi - g(1)*(k0 + (Ls-1)/2) + g(2)*(k0/2 - mk);         % move each span's phase with them

        % rebuild the signal, subtract it, and measure what is left inside the main band
        E8 = W.*E(u,:);
        R = T*(E8.*conj(rot));  ang = exp(1j*angle(C(ceil((k+0.5)/Ls))));  R = R.*ang;
        if Ls > 32                                                   % learn the pulse shape
            wk = 1./N0(ceil((k+0.5)/1024));  Ak = A(ceil((k+0.5)/1024));
            pu = [1-p1; p1];
            T = ((V.*rot.*conj(ang).*wk.*Ak)*E8') ./ max(sum(W.*pu(u,:).*wk.*Ak.^2, 2).', eps);
            T = T/sqrt(mean(abs(T(:)).^2));
        end
        Sg = R.*conj(tilt);  AA = repelem(A,1024);
        yd(:,[1 2 end-1 end]) = AA([1 2 end-1 end]).*Sg(:,[1 2 end-1 end]);  % file edges are incomplete
        Yb = ifft(fft(reshape(yd,[],nB)).*inBand);  Sm = reshape(Sg,[],nB);  Sb = ifft(fft(Sm).*inBand);
        ps = mean(abs(Sm).^2);  pb = mean(abs(Sb).^2);
        left = mean(abs(Yb).^2) - 2*A.*mean(real(Yb.*conj(Sb))) + A.^2.*(pb + max(1-ps,0).*pb./ps);
        N0 = max(left, 1e-6)/mean(inBand);

        if Ls == 1024 && it >= stage(2)-4                                     % exact gain on each side of a step
            ed = [0; steps(:)-1-tau; N];
            for i = find(diff(ed).' > 0)
                for b = unique([floor(ed(i)/(1024*sps)), floor((ed(i+1)-1)/(1024*sps))])
                    lo = max(ed(i), b*1024*sps);  hi = min(ed(i+1), (b+1)*1024*sps);
                    if b < 0 || b >= nB || hi-lo < 32*sps || hi-lo > 1023*sps, continue; end
                    v = floor(lo)+1:floor(hi);
                    y(v) = y(v)*A(b+1)/max(abs(sum(yd(v).*conj(Sg(v))))/sum(abs(Sg(v)).^2), 0.2);
                end
            end
        end
    end
end
raw_dB = 10*log10(max(A.^2*sps./N0, 0.3)).';
D = ifft(fft(Sm).*inBand.*(2j*pi*bn));       % how far each block sits from the rebuilt signal in time (bits)
dt = sum(real(conj(D).*(Yb - A.*Sb)))./(A.*sum(abs(D).^2));
k = 1:nB-1;  cs = cumsum(dt);                % does that shift part-way? (samples lost)
jump = max([0, abs(cs(k)./k - (cs(end)-cs(k))./(nB-k)).*sqrt(k.*(nB-k)/nB)]);
info = struct('timing',tau/sps, 'cfo',f*sps, 'steps',steps, 'h',h, 'h0',h0, 'pulse',T, ...
              'm2m4',m2m4, 'jump',jump, 'S_dB', 20*log10(A./m(1024*sps*(1:nB)).').');
end

function P = phaseGrid(h)
% Phase steps per turn in the trellis: 10 fits the usual index 0.7, others get the grid that fits best
P = 10;
if abs(h - round(h*P)/P) > 0.01
    [~, i] = min(abs(h - round(h*(10:20))./(10:20)));  P = i + 9;
end
end

function w = pick(p, b)
% Probability that a neighbour bit equals b (+1/-1), for every bit
w = (b > 0).*p + (b < 0).*(1-p);
end

function [E, p1] = bcjr(cu, g, P, q, L, ns)
% Weighs every bit path. E: mean phase phasor for bit 0 and bit 1. p1: chance that the bit is 1.
pe = exp(-2j*pi*(0:P-1).'/P);  g = reshape(repmat(g,L,1),1,[]);
G0 = real(pe*cu(1,:)).*g;  G1 = real(pe*cu(2,:)).*g;
t = max(max(G0,[],1), max(G1,[],1));
G0 = permute(reshape(exp(max(G0-t,-60)),P,L,ns),[1 3 2]);  G1 = permute(reshape(exp(max(G1-t,-60)),P,L,ns),[1 3 2]);
from = mod((0:P-1)-q, P)+1;  to = mod((0:P-1)+q, P)+1;
a = zeros(P,ns,L);  a(:,:,1) = 1/P;  be = ones(P,ns)/P;  post = zeros(P,ns,L,2);
for k = 1:L-1
    z = a(:,:,k).*G1(:,:,k);  z = a(:,:,k).*G0(:,:,k) + z(from,:);  a(:,:,k+1) = max(z./sum(z,1), 1e-30);   % floors stop 0/0 on clean signals
end
for k = L:-1:1
    z0 = G0(:,:,k).*be;  z1 = G1(:,:,k).*be(to,:);
    post(:,:,k,1) = z0;  post(:,:,k,2) = z1;
    be = z0 + z1;  be = max(be./sum(be,1), 1e-30);
end
post = post.*a;  post = post./sum(post,[1 4]);
post = reshape(permute(post,[1 3 2 4]), P, L*ns, 2);
E = [pe'*post(:,:,1); pe'*post(:,:,2)];
p1 = sum(post(:,:,2),1);
end

function [tau, f, h] = acquire(x, sps, nB)
% Best timing, carrier offset and FM index, judged on groups of 3 bits (needs no carrier phase)
N = numel(x);  fq = [0:ceil(N/2)-1, -floor(N/2):-1].'/N;  X = fft(x).*(abs(fq)*sps < 0.8);
row = reshape((1:200).' + 1024*(0:nB-1), 1, []);             % 200 bits per block are enough
best = -inf;
for t0 = (-0.5:0.125:0.375)*sps
    Z = shifted(X, fq, t0, sps, row);
    for f0 = [-0.015 0 0.015]
        for h0 = [0.55 0.7 0.85]
            v = score(Z, f0, h0, sps);  if v > best, best = v; p = [t0 f0 h0]; end
        end
    end
end
d = [sps/16 0.007 0.07];  s = zeros(1,3);
for pass = 1:4                                               % climb to the peak, one unknown at a time
    for i = 1:3
        if i < 3, Z = shifted(X, fq, p(1), sps, row); end
        for j = 1:3
            w = p;  w(i) = w(i) + (j-2)*d(i);
            if i == 1, Z = shifted(X, fq, w(1), sps, row); end
            s(j) = score(Z, w(2), w(3), sps);
        end
        p(i) = p(i) + max(min(0.5*d(i)*(s(1)-s(3))/min(s(1)-2*s(2)+s(3), -eps), d(i)), -d(i));
    end
    if pass > 1, d = d/2; end
end
tau = p(1);  f = p(2)/sps;  h = p(3);
end

function Z = shifted(X, fq, tau, sps, row)
Z = reshape(ifft(X.*exp(2j*pi*fq*tau)), sps, []);  Z = Z(:,row);
end

function v = score(Z, f, h, sps)
% f in cycles per bit
t = (0:sps-1).'/sps;  c = (exp(1j*pi*h*t*[-1 1]).*exp(2j*pi*f*t))'*Z;
a = exp(-1j*(pi*h*[-1; 1] + 2*pi*f));  b3 = dec2bin(0:7) - '0' + 1;  v = zeros(1, size(c,2)-2);
for i = 1:8
    j = b3(i,:);
    v = max(v, abs(c(j(1),1:end-2) + c(j(2),2:end-1)*a(j(1)) + c(j(3),3:end)*a(j(1))*a(j(2))));
end
v = sum(v.^2);
end

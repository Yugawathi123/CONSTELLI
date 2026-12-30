function [r, truth, ref] = makeSignal(modName, sps, rolloff, ebn0_dB, opt)
% Test signal: one block of 1,024 bits per entry of ebn0_dB, with known Eb/N0.
% modName : 'BPSK', 'QPSK' or 'PCMFM' (rolloff is ignored for PCMFM)
% opt     : struct with .cfo (fraction of bit rate), .timing (fraction of bit),
%           .gainStep_dB, .gainPos (0..1 of file, vectors allowed), .shaped (true/false)
%   optional: .bits (0/1), .phase (rad), .h (FM index, 0.7), .premod (filter cutoff / bit rate, 0 = none)
% ref     : struct with .bits, .clean (noise-free samples), .noise (added noise, same scale), .gain
nBits = 1024*numel(ebn0_dB);  N = nBits*sps;  n = (0:N-1).';
bits = getOpt(opt, 'bits', []);
if isempty(bits), bits = randi([0 1], nBits, 1); end
bits = double(bits(:));
assert(numel(bits) == nBits, 'Need %d bits, got %d', nBits, numel(bits));
tau = opt.timing*sps;
if strcmp(modName, 'PCMFM')
    K = 1;  L = sps;  rolloff = 0.5;         % rolloff only sets the shaped-noise width below
    x = fmWave(2*bits-1, sps, tau, getOpt(opt,'h',0.7), getOpt(opt,'premod',0));
else
    if strcmp(modName, 'BPSK')
        K = 1;  a = complex(2*bits - 1);
    else
        K = 2;  a = ((2*bits(1:2:end)-1) + 1j*(2*bits(2:2:end)-1))/sqrt(2);
    end
    L = K*sps;                               % samples per symbol
    up = zeros(N,1);  up(1:L:end) = a;  span = 20;
    p = rrcPulse(((-span*L:span*L).' - L/2 - tau)/L, rolloff);
    x = fastConv(up, p);  x = x(span*L + (1:N));
    x = x/sqrt(mean(abs(x).^2));             % signal power = 1
end
w = (randn(N,1) + 1j*randn(N,1))/sqrt(2);    % noise power = 1
if opt.shaped                                % weaker noise outside the main band
    fc = min(1.5*(1+rolloff)/2/L, 0.45);  m = (-150:150).';
    h = 2*fc*ones(301,1);  k = m ~= 0;  h(k) = sin(2*pi*fc*m(k))./(pi*m(k));
    h = h.*(0.42 + 0.5*cos(pi*m/150) + 0.08*cos(2*pi*m/150));
    w = fastConv(w, h/sum(h));  w = w(150 + (1:N));
end
sigma = sqrt(sps ./ 10.^(ebn0_dB(:).'/10));  % the key scaling line
sigma = reshape(repmat(sigma, 1024*sps, 1), [], 1);
ph = getOpt(opt, 'phase', []);  if isempty(ph), ph = 2*pi*rand; end
g = 3.7*ones(N,1);                           % unknown amplitude + gain steps
for i = 1:numel(opt.gainStep_dB)
    v = round(opt.gainPos(i)*N)+1:N;  g(v) = g(v)*10^(opt.gainStep_dB(i)/20);
end
ref = struct('bits', bits, 'clean', g.*x.*exp(1j*(2*pi*opt.cfo/sps*n + ph)), 'noise', g.*sigma.*w, 'gain', g);
r = ref.clean + ref.noise;
truth = ebn0_dB(:);
end

function x = fmWave(b, sps, tau, h, premod)
% Phase moves by +/- pi*h per bit. One random bit is added at each end for the timing shift.
e = 2*randi([0 1],2,1) - 1;  b = [e(1); b; e(2)];
N = (numel(b)-2)*sps;  t = ((0:N-1).' - tau)/sps;  k = floor(t);
c = [0; cumsum(b)];  ph = pi*h*(c(k+2) + b(k+2).*(t-k));
if premod > 0                                % smooth the frequency, as a transmitter filter does
    f = [0:ceil(N/2)-1, -floor(N/2):-1].'/N*sps;
    d = [ph(1); diff(ph)];  ph = cumsum(real(ifft(fft(d).*exp(-log(2)/2*(f/premod).^2))));
end
x = exp(1j*ph);
end

function v = getOpt(s, name, v)
if isfield(s, name), v = s.(name); end
end

function y = fastConv(a, b)
M = numel(a) + numel(b) - 1;
y = ifft(fft(a, M).*fft(b, M));
end

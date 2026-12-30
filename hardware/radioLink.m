function link = radioLink(d, radio, opt)
% Plays the demo waveform and returns received stretches of 10 blocks, lined up with the block edges.
%   link = radioLink(d, 'pluto')   ADALM-Pluto: TX -> 30 dB or more fixed attenuator -> RX
%   link = radioLink(d, 'fake')    simulated radio: receiver noise, DC spike, 12-bit ADC, real-time pace
% opt (all optional): .txGain (dB, <= 0), .rxGain (dB), .centerHz, .dropAt (fake: read number that loses
%   samples), .pace (fake: false = as fast as possible)
% [x, info] = link.read();  info.lost, info.block (position in the cycle), info.known (known-bit Eb/N0)
% The known bits are used only for lining up, drop checks and the reference line, never by the estimator.
if nargin < 3, opt = struct; end
o = struct('txGain',-10, 'rxGain',20, 'centerHz',915e6, 'dropAt',0, 'pace',true);
for f = fieldnames(opt).', o.(f{1}) = opt.(f{1}); end
fs = d.sps*d.bitRate;  L = 10*1024*d.sps;  N = numel(d.tx);  B = 1024*d.sps;
if strcmp(radio, 'pluto')
    assert(~isempty(which('sdrrx')), 'Install "Communications Toolbox Support Package for Analog Devices ADALM-Pluto Radio"');
    tx = sdrtx('Pluto', 'CenterFrequency',o.centerHz, 'BasebandSampleRate',fs, 'Gain',o.txGain);
    rx = sdrrx('Pluto', 'CenterFrequency',o.centerHz, 'BasebandSampleRate',fs, 'SamplesPerFrame',L, ...
               'GainSource','Manual', 'Gain',o.rxGain, 'OutputDataType','double');   % AGC off, gain fixed
    transmitRepeat(tx, d.tx);
    for i = 1:5, rx(); end                           % let filters and buffers settle
    get = @() plutoRead(rx);  stop = @() cellfun(@release, {rx, tx});
else
    get = @fakeRead;  stop = @() [];
end
pos = NaN;  buf = zeros(0,1);  nRead = 0;  at = randi(N) - 1;  t0 = [];  sent = 0;
F = conj(fft(d.clean));  f = [0:B/2-1, -B/2:-1].'/B*d.sps;
w = 0.55;  if ~strcmp(d.mod,'PCMFM'), w = (1+d.rolloff)/2/(1 + strcmp(d.mod,'QPSK')); end
link = struct('read',@read, 'close',stop, 'fs',fs);

    function [x, info] = read()
        lost = false;
        while true
            while numel(buf) < L
                [y, bad] = get();  lost = lost || bad;
                if bad, pos = NaN;  buf = zeros(0,1); end
                buf = [buf; y]; %#ok<AGROW>
            end
            x = buf(1:L);
            if ~isnan(pos)
                k = mod(pos + (0:L-1).', N) + 1;  z = x.*exp(-2j*pi*d.shift*(k-1));  c = d.clean(k);
                Z = reshape(z,B,10);  C = reshape(c,B,10);
                j = find(abs(sum(conj(C).*Z)) < 0.15*sqrt(sum(abs(C).^2).*sum(abs(Z).^2)), 1, 'last');
                if isempty(j), break; end                            % every block is still lined up
                lost = true;  pos = NaN;  buf = buf(j*B+1:end);  continue
            end
            q = ifft(fft(x.*exp(-2j*pi*d.shift*(0:L-1).'), N).*F);   % find where in the cycle we are
            [m, i] = max(abs(q));
            if m < 0.15*norm(x)*norm(d.clean)*sqrt(L/N)              % no signal, for example cable unplugged
                pos = NaN;  buf = buf(L+1:end);  z = x.*exp(-2j*pi*d.shift*(0:L-1).');
                info = struct('lost',true, 'block',NaN(10,1), 'known',NaN(10,1));  x = z;  return
            end
            p = mod(1-i, N);  skip = mod(-p, L);  buf = buf(skip+1:end);  pos = mod(p+skip, N);
        end
        buf = buf(L+1:end);  b = mod(pos/B + (0:9).', N/B);
        info = struct('lost',lost, 'block',b, 'known',knownBits(z, c, d.gain(k)));
        pos = mod(pos + L, N);  x = z;
    end

    function v = knownBits(z, c, g)
        z = reshape(z./g, B, 10);  c = reshape(c./g, B, 10);
        a = sum(conj(c).*z)./sum(abs(c).^2);  E = fft(z - a.*c)/B;  in = abs(f) < w;
        v = 10*log10(sum(abs(a.*c).^2)/B*d.sps./(sum(abs(E(in,:)).^2)/mean(in))).';
    end

    function [y, bad] = fakeRead()
        nRead = nRead + 1;  bad = false;  if isempty(t0), t0 = tic; end
        if nRead == o.dropAt, at = at + 3000; end                    % lost without any warning flag
        y = d.tx(mod(at + (0:L-1).', N) + 1);  at = at + L;
        y = 0.5*exp(0.7j)*y + 0.02 + 6e-4*(randn(L,1) + 1j*randn(L,1));
        y = (min(max(round(real(y)*2048),-2048),2047) + 1j*min(max(round(imag(y)*2048),-2048),2047))/2048;
        sent = sent + L;
        if o.pace, pause(sent/fs - toc(t0)); end
    end
end

function [y, bad] = plutoRead(rx)
[y, valid, over] = rx();
bad = over || ~valid;
if ~valid, y = zeros(0,1); end
end

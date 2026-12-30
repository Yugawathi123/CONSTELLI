function d = demoWaveform(modName, bitRate)
% Demo cycle: steady 10 dB -> step to 4 dB -> TX gain steps at 4 dB -> ramp to 16 dB -> steady 16 dB.
% Calibrated noise is added here, in software. The radio only plays the result in a loop.
d = struct('mod',modName, 'sps',8, 'rolloff',0.35, 'bitRate',bitRate);
d.truth = [10*ones(1,40), 4*ones(1,80), linspace(4,16,40), 16*ones(1,20)];
n = numel(d.truth);
opt = struct('cfo',0, 'timing',0, 'phase',0, 'gainStep_dB',[-6 6], 'gainPos',([70 95]+0.5)/n, 'shaped',false);
s = rng(11);  [x, ~, ref] = makeSignal(modName, d.sps, d.rolloff, d.truth, opt);  rng(s);
c = 0.2/max(sqrt(movmean(abs(x).^2, 8192)));         % headroom, so noise peaks do not clip the DAC
d.shift = 1.5/d.sps;                                 % keeps the radio's DC spike outside the signal band
turn = exp(2j*pi*d.shift*(0:numel(x)-1).');
d.tx = c*x.*turn;  d.clean = c*ref.clean;  d.gain = ref.gain/ref.gain(1);
d.clipped = mean(abs(real(d.tx)) > 1 | abs(imag(d.tx)) > 1);
end

function makeConformance(outDir, bits, cfg)
% Phase 1: each modulation at 4 and 14 dB, saved as a noise-free and a noisy file.
%   makeConformance()                      -> conformance/, own random bits
%   makeConformance(outDir, bits, cfg)     -> bits and fixed parameters from the organisers' pack
% cfg may set: bit_rate_bps, sps, rolloff, cfo, timing, phase, h, premod (see makeSignal)
root = fileparts(fileparts(mfilename('fullpath')));
if nargin < 1 || isempty(outDir), outDir = fullfile(root,'conformance'); end
if nargin < 2, bits = []; end
p = struct('bit_rate_bps',100e3, 'sps',8, 'rolloff',0.35, 'cfo',0, 'timing',0, 'phase',0, 'h',0.7, 'premod',0);
if nargin > 2, for f = fieldnames(cfg).', p.(f{1}) = cfg.(f{1}); end, end
if ~isfolder(outDir), mkdir(outDir); end
opt = struct('cfo',p.cfo, 'timing',p.timing, 'phase',p.phase, 'h',p.h, 'premod',p.premod, ...
             'gainStep_dB',[], 'gainPos',[], 'shaped',false, 'bits',bits);
nB = 20;  if ~isempty(bits), nB = numel(bits)/1024;  assert(mod(nB,1) == 0, 'Bit count must be a multiple of 1,024'); end
for name = {'BPSK','QPSK','PCMFM'}
    for e = [4 14]
        [r, ~, ref] = makeSignal(name{1}, p.sps, p.rolloff, e*ones(1,nB), opt);
        got = 10*log10(mean(abs(ref.clean).^2)*p.sps/mean(abs(ref.noise).^2));
        assert(abs(got-e) < 0.2, '%s: calibration is %.3f dB, wanted %d dB', name{1}, got, e);
        meta = struct('sample_rate_hz',p.sps*p.bit_rate_bps, 'modulation',strrep(name{1},'PCMFM','PCM/FM'), ...
                      'bit_rate_bps',p.bit_rate_bps);
        if ~strcmp(name{1},'PCMFM'), meta.rolloff = p.rolloff; end
        base = fullfile(outDir, sprintf('%s_%02ddB', name{1}, e));
        writeIQ([base '_clean'], ref.clean, meta);  writeIQ([base '_noisy'], r, meta);
        fprintf('%s %2d dB: added noise gives %.3f dB\n', name{1}, e, got);
    end
end
end

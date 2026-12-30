function c = randomCase(i, seed, modName)
% One random test file covering the problem-statement ranges.
% i picks modulation, profile, oversampling, noise type and gain-step count in turn,
% so every combination gets a fair share. seed fixes everything that is random.
% modName (optional) fixes the modulation, e.g. 'PCMFM'.
rng(seed, 'twister');
mods = {'BPSK','QPSK'};  kinds = {'constant','ramp','step'};  spsList = [8 10];
c = struct('seed',seed);
c.mod  = mods{mod(i,2)+1};
if nargin > 2, c.mod = modName; end
c.kind = kinds{mod(floor(i/2),3)+1};
c.sps  = spsList(mod(floor(i/6),2)+1);
c.rolloff = 0.25 + 0.25*rand;
switch c.kind
    case 'constant', t = (2+18*rand)*ones(1,20);
    case 'ramp',     t = linspace(2+18*rand, 2+18*rand, 20);
    case 'step'                                  % 1 to 3 changes, at least 3 blocks apart
        ok = false;
        while ~ok, cut = sort(randperm(14, randi(3)) + 2);  ok = all(diff(cut) >= 3); end
        e = [0 cut 20];  t = zeros(1,20);
        for j = 1:numel(e)-1, t(e(j)+1:e(j+1)) = 2 + 18*rand; end
end
c.trueDb = t;
nGain = mod(floor(i/24),4);                      % 0 to 3 steps, 1 to 8 dB up or down
c.opt = struct('cfo',0.04*rand-0.02, 'timing',rand-0.5, ...
    'gainStep_dB',sign(rand(1,nGain)-0.5).*(1+7*rand(1,nGain)), ...
    'gainPos',0.02+0.96*rand(1,nGain), 'shaped',mod(floor(i/12),2)==1);
end

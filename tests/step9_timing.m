% STEP 9: processing time for one 20-block file, one file at a time on this PC. Not a real-time claim.
if ~exist('seed','var'), seed = 960001; end
run = startRun('step9_timing', seed, 'Processing time per file');
mods = {'BPSK','QPSK','PCMFM'};  sec = zeros(5,3);
for m = 1:3
    for i = 0:5                                   % i = 0 warms MATLAB up and is not counted
        c = randomCase(6*i, seed+i, mods{m});  r = makeSignal(c.mod, c.sps, c.rolloff, c.trueDb, c.opt);
        tic;  estimateBlocks(r, c.mod, c.sps, c.rolloff);  t = toc;  if i > 0, sec(i,m) = t; end
    end
end
finishRun(run, sprintf('Median seconds per file: BPSK %.2f, QPSK %.2f, PCM/FM %.2f (MATLAB %s)', median(sec), version('-release')), struct('sec',sec));

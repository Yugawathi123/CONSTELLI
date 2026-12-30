% Proves the estimator sees only IQ samples and allowed metadata.
root = setup_paths();
% Argument lists: IQ, modulation, samples per bit, roll-off. "hint" is the estimator's own earlier output.
want = {'estimateBlocks','(r, modName, sps, rolloff, hint)'; 'estimatePSK','(r, modName, sps, rolloff)'; ...
        'estimateFM','(r, sps, hint)'; 'findGainSteps','(r, sps)'; 'smoothProfile','(raw, modName)'; ...
        'trustCheck','(r, modName, sps, raw, info)'};
for i = 1:size(want,1)
    txt = fileread(fullfile(root,'solution',[want{i,1} '.m']));
    assert(contains(extractBefore(txt, newline), [want{i,1} want{i,2}]), '%s: inputs changed', want{i,1});
    % No hidden route to the truth: no shared state, file reads or generator calls
    bad = regexp(regexprep(txt,'%[^\n]*',''), ['\<(global|persistent|evalin|assignin|load|fopen|fileread|readtable|' ...
        'getenv|getappdata|rand\w*|rng|makeSignal|randomCase|truth)\>'], 'match');
    assert(isempty(bad), '%s uses %s', want{i,1}, strjoin(bad,', '));
end
% Everything it calls is one of the files above, the pulse shape, or base MATLAB
[used, prod] = matlab.codetools.requiredFilesAndProducts('estimateBlocks');
[~, used] = cellfun(@fileparts, used, 'UniformOutput', false);
assert(isempty(setdiff(used, [want(:,1).' {'rrcPulse'}])), 'unexpected file used');
assert(isscalar(prod) && strcmp(prod.Name,'MATLAB'), 'needs a toolbox');
% Same IQ gives the same answer after the case description is gone; loudness and phase are not clues
c = randomCase(27, 27);  r = makeSignal(c.mod, c.sps, c.rolloff, c.trueDb, c.opt);
name = c.mod;  sps = c.sps;  a = c.rolloff;
o1 = estimateBlocks(r, name, sps, a);  clear c;  rng(99);
o2 = estimateBlocks(r, name, sps, a);  assert(isequal(o1.est, o2.est));
o3 = estimateBlocks(0.01*exp(1.234j)*r, name, sps, a);  assert(max(abs(o1.est - o3.est)) < 1e-6);
disp('test_inputs passed');

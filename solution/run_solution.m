function T = run_solution(inDir, outFile)
% Standard command: estimates every recording in inDir and writes one results.csv.
%   run_solution('path/to/hidden_set')                    -> results/results.csv
%   run_solution('path/to/hidden_set', 'my_results.csv')
% Each recording is NAME.json (sample_rate_hz, num_samples, modulation, bit_rate_bps, rolloff)
% beside NAME.npy / .bin / .iq / .cf32 / .c64 / .fc32 / .dat / .raw
% Every recording gets exactly 20 rows (blocks 0 to 19) and every number is finite.
% An older results file is never overwritten: it is renamed with its own date first.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'source'), fullfile(root,'solution'));
if nargin < 2, outFile = fullfile(root,'results','results.csv'); end
assert(isfolder(inDir), 'Folder not found: %s', inDir);
files = dir(inDir);  [~, names, x] = fileparts({files(~[files.isdir]).name});
names = unique(names(ismember(lower(x), [{'.json'} iqTypes()])));   % IQ without metadata still gets rows
assert(~isempty(names), 'No recordings in %s', inDir);
T = cell(numel(names),1);  failed = 0;
for i = 1:numel(names)
    name = names{i};
    try
        m = jsondecode(fileread(fullfile(inDir, [name '.json'])));
        modName = regexprep(upper(m.modulation), '[^A-Z]', '');
        assert(any(strcmp(modName, {'BPSK','QPSK','PCMFM'})), 'Unknown modulation "%s"', m.modulation);
        sps = m.sample_rate_hz/m.bit_rate_bps;
        assert(abs(sps-round(sps)) < 1e-6, 'Samples per bit is %.4f, not a whole number', sps);
        a = 0;  if ~strcmp(modName,'PCMFM'), a = m.rolloff; end
        o = estimateBlocks(readIQ(findIQ(inDir,name), m.num_samples), modName, round(sps), a);
        est = o.est;  sig = o.sig;  flag = o.flag;
    catch e
        % A missing block costs 10 dB, so a mid-range value with a large error bar is written instead.
        warning('run_solution:failed', '%s FAILED, placeholder rows written: %s', name, e.message);
        est = 11*ones(20,1);  sig = 5*ones(20,1);  flag = repmat("failed",20,1);  failed = failed + 1;
    end
    [est, sig, flag] = twentyRows(est, sig, flag);  n = 20;
    T{i} = table(repmat(string(name),n,1), (0:n-1).', round(est,4), round(sig,4), ...
                 'VariableNames', {'file','block','ebn0_db','uncertainty_db'});
    note = unique(flag(flag ~= ""));  if isempty(note), note = "ok"; end
    fprintf('%-30s %2d blocks, %5.1f to %5.1f dB, %s\n', name, n, min(est), max(est), strjoin(note, ', '));
end
T = vertcat(T{:});
if isfile(outFile)
    d = dir(outFile);  [p, f, x] = fileparts(outFile);
    old = fullfile(p, [f '_' char(datetime(d.datenum,'ConvertFrom','datenum','Format','yyyyMMdd_HHmmss')) x]);
    while isfile(old), old = strrep(old, x, ['_b' x]); end          % two runs in the same second
    movefile(outFile, old);  fprintf('Older results kept as %s\n', old);
end
writetable(T, outFile);
fprintf('%d files (%d failed) -> %s\n', numel(names), failed, outFile);
end

function [est, sig, flag] = twentyRows(est, sig, flag)
% Short, long or broken results still become 20 finite rows.
bad = ~isfinite(est) | ~isfinite(sig);  est(bad) = 11;  sig(bad) = 5;  flag(bad) = "failed";
n = numel(est);
if n ~= 20, warning('run_solution:blocks', 'Expected 20 blocks, got %d', n); end
est(n+1:20,1) = 11;  sig(n+1:20,1) = 5;  flag(n+1:20,1) = "failed";
est = est(1:20);  sig = sig(1:20);  flag = flag(1:20);
end

function x = iqTypes()
x = {'.npy','.bin','.iq','.cf32','.c64','.fc32','.dat','.raw'};
end

function f = findIQ(d, name)
for x = iqTypes()
    f = fullfile(d, [name x{1}]);  if isfile(f), return; end
end
error('No IQ file found for %s', name);
end

% Feeds run_solution good, damaged and wrongly labelled recordings. Uses only a temporary folder.
setup_paths;  d = tempname;  mkdir(d);  tidy = onCleanup(@() rmdir(d,'s'));  warning('off','run_solution:failed');  warning('off','run_solution:blocks');
rng(77);  opt = struct('cfo',0.01, 'timing',0.2, 'gainStep_dB',4, 'gainPos',0.5, 'shaped',false);
meta = struct('sample_rate_hz',8e5, 'modulation','QPSK', 'bit_rate_bps',1e5, 'rolloff',0.35);
r = makeSignal('QPSK', 8, 0.35, 10*ones(1,20), opt);  fm = makeSignal('PCMFM', 8, 0, 10*ones(1,20), opt);
fmMeta = rmfield(meta,'rolloff');  fmMeta.modulation = 'PCM/FM';
writeIQ(fullfile(d,'good_psk'), r, meta);  writeIQ(fullfile(d,'good_fm'), fm, fmMeta);
wrong = meta;  wrong.modulation = 'BPSK';  writeIQ(fullfile(d,'wrong_label'), r, wrong);
writeIQ(fullfile(d,'no_rolloff'), r, rmfield(meta,'rolloff'));
x = r;  x(500) = NaN;                 writeIQ(fullfile(d,'has_nan'), x, meta);
writeIQ(fullfile(d,'silent'), 0*r, meta);  writeIQ(fullfile(d,'short'), r(1:8192*12), meta);
writeIQ(fullfile(d,'bad_json'), r, meta);   put(fullfile(d,'bad_json.json'), '{"sample_rate_hz": 8e5,');
writeIQ(fullfile(d,'cut_off'), r, meta);    put(fullfile(d,'cut_off.bin'), 'only a few bytes');
writeIQ(fullfile(d,'no_meta'), r, meta);    delete(fullfile(d,'no_meta.json'));
writeIQ(fullfile(d,'no_iq'), r, meta);      delete(fullfile(d,'no_iq.bin'));
% the same good signal as int16 pairs, and as a NumPy file written by hand
s = 8000/max(abs(r));  put(fullfile(d,'as_int16.raw'), typecast(int16(reshape([real(r) imag(r)].'*s,1,[])),'uint8'));
copyfile(fullfile(d,'good_psk.json'), fullfile(d,'as_int16.json'));  copyfile(fullfile(d,'good_psk.json'), fullfile(d,'as_npy.json'));
h = sprintf('{''descr'': ''<c8'', ''fortran_order'': False, ''shape'': (%d,), }', numel(r));  h = [h repmat(' ',1,117-numel(h)) newline];
put(fullfile(d,'as_npy.npy'), [uint8([147 'NUMPY' 1 0]) typecast(uint16(numel(h)),'uint8') uint8(h) typecast(single(reshape([real(r) imag(r)].',1,[])),'uint8')]);

out = fullfile(d,'out.csv');  run_solution(d, out);  T = readtable(out, 'TextType','string');  G = groupcounts(T,'file');
assert(isequal(T.Properties.VariableNames, {'file','block','ebn0_db','uncertainty_db'}), 'wrong columns');
assert(height(G) == 13 && all(G.GroupCount == 20), 'every recording needs 20 rows');
assert(isequal(T.block, repmat((0:19).',13,1)), 'blocks must run 0 to 19');
assert(all(isfinite(T.ebn0_db)) && all(isfinite(T.uncertainty_db) & T.uncertainty_db > 0), 'not finite');
get = @(n) T(T.file == n,:);
for n = ["good_psk" "good_fm" "as_int16" "as_npy"], assert(rms(get(n).ebn0_db - 10) < 0.2, '%s inaccurate', n); end
k = get("short");  assert(rms(k.ebn0_db(1:12) - 10) < 0.2 && all(k.uncertainty_db(13:20) == 5), 'short file: good blocks must survive');
for n = ["wrong_label" "silent" "has_nan" "bad_json" "cut_off" "no_meta" "no_iq" "no_rolloff"]
    assert(mean(get(n).uncertainty_db >= 3) >= 0.9, '%s reported as certain', n);
end
before = fileread(out);  run_solution(d, out);  old = dir(fullfile(d,'out_*.csv'));
assert(isscalar(old) && strcmp(fileread(fullfile(d,old.name)), before), 'older results were lost');
disp('test_solution passed');

function put(file, bytes)
fid = fopen(file,'w');  fwrite(fid, bytes);  fclose(fid);
end

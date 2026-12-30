function r = readIQ(file, nSamples)
% Reads complex baseband samples: .npy (complex64/complex128) or raw interleaved I,Q (float32, int16, float64).
fid = fopen(file, 'r', 'l');  assert(fid > 0, 'Cannot open %s', file);
done = onCleanup(@() fclose(fid));
type = '';
if endsWith(lower(file), '.npy')
    b = fread(fid, 8, 'uint8=>double');  assert(isequal(b(1:6).', [147 'NUMPY']), 'Not a .npy file: %s', file);
    if b(7) == 1, len = fread(fid,1,'uint16'); else, len = fread(fid,1,'uint32'); end
    head = fread(fid, len, 'uint8=>char').';
    if contains(head,'<c8'), type = 'single'; elseif contains(head,'<c16'), type = 'double'; end
    assert(~isempty(type), 'Unsupported .npy data type: %s', head);
else
    d = dir(file);
    switch d.bytes/nSamples
        case 8,  type = 'single';
        case 4,  type = 'int16';
        case 16, type = 'double';
        otherwise, error('%s: %d bytes does not match num_samples = %d', file, d.bytes, nSamples);
    end
end
v = fread(fid, [2 inf], [type '=>double']);
r = complex(v(1,:), v(2,:)).';
assert(numel(r) == nSamples, '%s holds %d samples, metadata says %d', file, numel(r), nSamples);
assert(all(isfinite(v(:))), '%s contains NaN or Inf', file);
end

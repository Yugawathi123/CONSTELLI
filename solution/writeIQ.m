function writeIQ(base, r, meta)
% Saves base.bin (interleaved float32 I,Q = complex64) and base.json (metadata)
fid = fopen([base '.bin'], 'w', 'l');  assert(fid > 0, 'Cannot write %s.bin', base);
fwrite(fid, [real(r(:)) imag(r(:))].', 'single');  fclose(fid);
meta.num_samples = numel(r);
fid = fopen([base '.json'], 'w');  assert(fid > 0, 'Cannot write %s.json', base);
fwrite(fid, jsonencode(meta, 'PrettyPrint', true));  fclose(fid);
end

"""Helper for step6_fm_python.m: runs the Python reference on the same IQ files as MATLAB.
usage: fm_reference.py DIR FIRST_SEED N_PY   makes N_PY files with the Python generator, then estimates every file in DIR"""
import sys, os, json, glob
from multiprocessing import Pool
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'python_reference'))
import numpy as np

def make_file(a):
    import source
    d, seed, i = a
    rng = np.random.default_rng(seed); sps = 8 + 2*(i % 2)
    t = source.profile(('const', 'ramp', 'step')[i % 3], rng)
    r, _ = source.make('PCMFM', sps, 0, t, rng, shaped=i % 4 > 1, gains=i % 4)
    b = os.path.join(d, f'python_{seed}')
    r.astype('<c8').tofile(b + '.bin')
    json.dump(dict(sample_rate_hz=sps*100000, num_samples=len(r), modulation='PCM/FM', bit_rate_bps=100000), open(b + '.json', 'w'))
    np.savetxt(b + '.truth', t)

def estimate(js):
    import estimator
    m = json.load(open(js)); r = np.fromfile(js[:-5] + '.bin', '<c8')
    o = estimator.estimate(r, 'PCMFM', round(m['sample_rate_hz']/m['bit_rate_bps']), 0)   # its own fixed index, 0.7
    np.savetxt(js[:-5] + '.pyraw', o['raw'])

if __name__ == '__main__':
    d, seed, n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    os.environ['NUMBA_CACHE_DIR'] = d; os.environ['OMP_NUM_THREADS'] = '1'
    with Pool(4) as p:
        p.map(make_file, [(d, seed + i, i) for i in range(n)])
        p.map(estimate, sorted(glob.glob(os.path.join(d, '*.json'))), chunksize=1)

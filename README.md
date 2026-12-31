# Blind Eb/N0 estimator (INGENIUM'27, PS-01)

Estimates Eb/N0 for every 1,024-bit block of BPSK, QPSK and PCM/FM, without knowing the bits.
All results so far are **simulation**. The SDR driver is written but has not been run on a real radio.

[![Dashboard, simulation](docs/dashboard_web.png)](https://yugawathi123.github.io/CONSTELLI/)

**[Open the web dashboard](https://yugawathi123.github.io/CONSTELLI/)** (simulation). It replays 48 saved MATLAB runs in any browser, with no login.

To run your own settings, use the MATLAB dashboard: [open it in MATLAB Online](https://matlab.mathworks.com/open/github/v1?repo=Yugawathi123/CONSTELLI&file=dashboard/ebn0Dashboard.m)
(needs a MathWorks account, then press Run) or see [dashboard/ebn0Dashboard.m](dashboard/ebn0Dashboard.m).

Weighted RMS error in dB on 288 unseen simulated files (5,760 blocks):

| Method | BPSK | QPSK | PCM/FM | All | Worst block |
|---|---|---|---|---|---|
| M2M4, smoothed | 0.175 | 0.184 | 4.274 | 2.460 | 7.73 |
| **Ours, smoothed** | **0.061** | **0.077** | **0.062** | **0.067** | **0.39** |

Most of the M2M4 error for PCM/FM comes from shaped noise. With white noise it is 0.641 dB, against 0.063 dB for ours.
Method, curves and limits are in the [report](docs/EbN0_Report.pdf).

## Quick start

Open this folder in MATLAB and type:

    setup_paths
    ebn0Dashboard
    test_all

Needs MATLAB (tested on R2026b). The estimator uses no toolboxes. Only the live SDR mode needs
Communications Toolbox and its free ADALM-Pluto support package.

## Standard command (hidden set)

    matlab -batch "setup_paths; run_solution('path/to/files')"

Writes `results/results.csv` with `file, block, ebn0_db, uncertainty_db`, always 20 rows per recording. An older
`results.csv` is renamed with its date, not overwritten. Each recording is `NAME.json`
(the metadata) beside `NAME.npy`, `.bin`, `.iq`, `.cf32`, `.c64`, `.fc32`, `.dat` or `.raw`.
Raw files may hold float32, int16 or float64 I,Q pairs. The organisers have not published their file
layout yet, so check it against the first real file.
A file that fails gets placeholder rows and a loud warning, because a missing block costs 10 dB.

If `matlab` is not on PATH, use `& "C:\Program Files\MATLAB\R2026b\bin\matlab.exe"` in PowerShell.

## Other commands (after `setup_paths`)

| Command | What it does |
|---|---|
| `ebn0Dashboard` | Interactive simulation: choose a link, press Run, compare with the truth and M2M4 |
| `exportWebDashboard` | Reruns the 48 links shown on the web dashboard (`docs/index.html`) |
| `step8_evidence` | Final benchmark of all modulations: tables, bias and RMS curves, error-bar check |
| `step9_timing` | Processing time per file on this PC |
| `test_solution`, `test_dashboard` | Damaged files through `run_solution`; every dashboard button |
| `test_all` | Checks every part, stops on any failure |
| `nFiles=90; step5_curves` | All three modulations: score, bias and RMS curves |
| `runBenchmark('name', 1001, 240, 'what changed')` | BPSK/QPSK against the M2M4 baseline, with worst blocks. Tune on seeds from 1001, report on seeds from 900001 |
| `diagnoseWorst('run name')` | Explains the worst blocks of a `runBenchmark` run |
| `step6_fm_python` | PCM/FM: MATLAB against the Python version on identical IQ files (needs `.venv`, see below) |
| `step7_fm_index` | PCM/FM: finds the FM index from the signal, true values 0.66 to 0.74 |
| `test_score`, `test_inputs` | Checks the scoring formula, and that the estimator sees only IQ and metadata |
| `step1_generate` ... `step4_benchmark` | Original BPSK/QPSK steps |
| `makeConformance` | Phase 1: six cases, noise-free and noisy, into `conformance/` |
| `makeConformance(dir, bits, cfg)` | Same, with the bits and parameters from the organisers' pack |
| `makeDemoVideo` | Builds the captioned demo video `docs/EbN0_Demo_Video.mp4` (simulation) |
| `liveMonitor('sim','QPSK')` | Live display with a simulated radio |
| `liveMonitor('file','NAME.json')` | Replays a recording |
| `liveMonitor('sdr','QPSK')` | Live ADALM-Pluto loopback, see `hardware/README.md` |

Only `step6_fm_python` needs Python. To set it up in this folder:

    python -m venv .venv
    .venv\Scripts\python -m pip install numpy==2.5.5 scipy==1.18.1 numba==0.68.1

The generator's FM index (`opt.h`, default 0.7) and transmit filter (`opt.premod`, default none) are settings,
because the problem statement does not give them. The estimator is told neither.

## How it works

1. `findGainSteps`: finds gain steps and levels each side.
2. `estimatePSK`: matched filter, timing, carrier, then soft symbol decisions (EM).
   `estimateFM`: weighs every bit path (BCJR) and learns the FM index and pulse shape from the signal.
3. The clean signal is rebuilt and subtracted. What is left inside the main band is the noise.
4. `trustCheck`: flags noise only, wrong modulation, clipping and lost samples.
5. `smoothProfile`: fits constant, ramp and step pieces across the 20 blocks.

`estimateBlocks` runs all of this in one call. `explainChange` says why a live reading moved.

## Folders

`source/` signal generator, `solution/` estimator, `hardware/` radio link, `dashboard/` simulation dashboard and live monitor,
`tests/` steps and checks, `conformance/` Phase 1 files, `results/` output of every run,
`docs/` report (PDF), design note and experiment log, `python_reference/` earlier Python version.
Only the results behind the report are kept in Git. New runs are saved in `results/` on your own computer.

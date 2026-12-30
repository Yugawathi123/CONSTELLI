# Design note: blind Eb/N0 estimator (PS-01)

Short version of `EbN0_Report.pdf`. All results are simulation.

## Method
1. Find gain steps, also short dips inside a block, and scale each section to the same level.
2. Recover timing and carrier offset.
3. Estimate the bits as probabilities: EM for BPSK and QPSK, BCJR for PCM/FM. For PCM/FM the modulation index and pulse shape are learned too.
4. Rebuild the clean signal, subtract it, and measure the noise left inside the signal band.
5. Fit constant, ramp and step pieces to the 20 blocks. Report a 1-sigma error for each block.
6. Flag noise only, wrong modulation, clipping and lost samples, and widen the error bar.

## Results
288 unseen files (seeds 950001 to 950288), 5,760 blocks, run `step8_evidence_20261230_204337_509`.

| Weighted RMS (dB) | BPSK | QPSK | PCM/FM | All | Bias penalty | Worst block |
|---|---|---|---|---|---|---|
| M2M4, smoothed | 0.175 | 0.184 | 4.274 | 2.460 | 1.8 | 7.73 |
| Ours, per block | 0.162 | 0.222 | 0.159 | 0.183 | 0 | 0.74 |
| Ours, smoothed | 0.061 | 0.077 | 0.062 | **0.067** | 0 | 0.39 |

- Most of the M2M4 error for PCM/FM comes from shaped noise (6.094 dB). With white noise it is 0.641 dB, against 0.063 dB for ours.
- Largest group bias: 0.030 dB.
- Inside 1 sigma: 66.7% (ideal 68.3%). Inside 2 sigma: 94.9% (ideal 95.4%). BPSK alone is 61.1%, so its bars are slightly too narrow.

An earlier benchmark (seeds 930001 to 930288) scored 0.071 dB with one block 3.22 dB wrong. The cause was two gain steps 0.29 blocks apart.
It was fixed in `findGainSteps`, and the benchmark was repeated on the new seeds above.

## Assumptions
- PCM/FM index 0.7 in the main benchmark, with no transmit filter or a filter at 0.7 or 1.0 times the bit rate. Index 0.66 to 0.74 was tested separately. The estimator is told neither.
- Input is `NAME.json` beside a `.npy` or raw I/Q file. This is our guess until we see a real file.

## Limitations
- Not tested on a radio or on the organisers' files.
- Changes in the link close to the size of the noise can be placed a block early or late, or missed.
- Unreadable files get placeholder rows (11 dB, uncertainty 5 dB) and a warning.

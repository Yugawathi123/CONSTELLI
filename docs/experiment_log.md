# Experiment log

Added automatically after each run. All results are simulation.

## step4_benchmark_20261230_000958_158
- Date: 2026-12-30 00:10:28
- Change: Stage 1: moved to new layout, algorithm unchanged
- Random seed: 7
- Result: Raw 0.185 dB, smoothed 0.072 dB, BPSK 0.047 dB, QPSK 0.091 dB, worst block 1.04 dB

## step1_generate_20261230_001143_046
- Date: 2026-12-30 00:11:54
- Change: Stage 1: moved to new layout, algorithm unchanged
- Random seed: 1
- Result: Samples: 163840 (expected 163840)

## step2_estimate_20261230_001155_083
- Date: 2026-12-30 00:11:55
- Change: Stage 1: moved to new layout, algorithm unchanged
- Random seed: 1
- Result: Mean estimate 10.04 dB (true 10), timing 0.301 (true 0.300), carrier offset 0.01000 (true 0.01000)

## step3_demo_20261230_001155_811
- Date: 2026-12-30 00:12:02
- Change: Stage 1: moved to new layout, algorithm unchanged
- Random seed: 2
- Result: Weighted RMS error: 0.093 dB

## step3_demo_20261230_001646_596
- Date: 2026-12-30 00:17:01
- Change: Stage 1: moved to new layout, algorithm unchanged
- Random seed: 2
- Result: Weighted RMS error: 0.093 dB

## step5_curves_20261230_101039_283
- Date: 2026-12-30 10:11:35
- Change: All three modulations, 60 random files
- Random seed: 21
- Result: Score E = 0.077 dB (penalties 0.0). Raw 0.183, BPSK 0.070, QPSK 0.100, PCM/FM 0.061, at 6 dB and below 0.092, worst block 0.58, largest bias 0.106, inside 1 sigma 73%, false flags 0, empty groups 1

## step4_benchmark_20261230_102128_135
- Date: 2026-12-30 10:21:47
- Change: Stage 1: moved to new layout, algorithm unchanged
- Random seed: 7
- Result: Raw 0.185 dB, smoothed 0.072 dB, BPSK 0.047 dB, QPSK 0.091 dB, worst block 1.04 dB

## step5_curves_20261230_102148_326
- Date: 2026-12-30 10:23:35
- Change: All three modulations, 90 random files
- Random seed: 77
- Result: Score E = 0.067 dB (penalties 0.0). Raw 0.180, BPSK 0.064, QPSK 0.080, PCM/FM 0.055, at 6 dB and below 0.060, worst block 0.61, largest bias 0.056, inside 1 sigma 63%, false flags 0, empty groups 0

## stage2_tune_20261230_122350_086
- Date: 2026-12-30 12:24:23
- Change: Stage 2: baseline before any fix, tuning seeds
- Random seed: 1001
- Result: 240 files: EM smoothed score 0.078 dB (raw 0.190), M2M4 smoothed 0.218 dB (raw 0.305), EM worst block 0.57 dB

## diagnose_worst_20261230_122501_546
- Date: 2026-12-30 12:25:14
- Change: Worst-block diagnosis of stage2_tune_20261230_122350_086
- Random seed: 1001
- Result: Raw: ours 0.190, known bits 0.186. Smoothed: ours 0.078, known shape 0.058 dB

## stage2_report_20261230_122638_829
- Date: 2026-12-30 12:27:21
- Change: Stage 2: smoother penalties 7/3 -> 11/5, unseen reporting seeds
- Random seed: 900001
- Result: 240 files: EM smoothed score 0.065 dB (raw 0.194), M2M4 smoothed 0.170 dB (raw 0.307), EM worst block 0.46 dB

## step4_benchmark_20261230_122722_481
- Date: 2026-12-30 12:27:33
- Change: Stage 2: smoother penalties 7/3 -> 11/5 (this line first wrongly said "algorithm unchanged")
- Random seed: 7
- Result: Raw 0.185 dB, smoothed 0.060 dB, BPSK 0.042 dB, QPSK 0.075 dB, worst block 0.65 dB

## step5_curves_20261230_122637_819
- Date: 2026-12-30 12:27:35
- Change: All three modulations, 90 random files
- Random seed: 501
- Result: Score E = 0.063 dB (penalties 0.0). Raw 0.180, BPSK 0.060, QPSK 0.072, PCM/FM 0.055, at 6 dB and below 0.072, worst block 0.44, largest bias 0.085, inside 1 sigma 64%, false flags 0, empty groups 0

## step7_fm_index_20261230_131117_151
- Date: 2026-12-30 13:14:02
- Change: PCM/FM index estimation, true index 0.66-0.74
- Random seed: 3001
- Result: 60 files: index error before BCJR rms 0.0231 max 0.0414, final rms 0.00032 max 0.00138, Eb/N0 smoothed score 0.077 dB

## step6_fm_python_20261230_131435_148
- Date: 2026-12-30 13:15:59
- Change: PCM/FM: MATLAB against Python on identical IQ
- Random seed: 2001
- Result: 32 files: 98.8% of blocks agree within 0.05 dB, rms difference 0.015, largest 0.115 dB. Raw weighted RMS error: MATLAB 0.152, Python 0.151 dB

## step7_fm_index_20261230_132015_695
- Date: 2026-12-30 13:21:36
- Change: PCM/FM index estimation, true index 0.66-0.74
- Random seed: 920001
- Result: 60 files: index error before BCJR rms 0.0234 max 0.0442, final rms 0.00025 max 0.00115, Eb/N0 smoothed score 0.047 dB

## stage2_report_repeat_20261230_132136_907
- Date: 2026-12-30 13:22:00
- Change: Same files as stage2_report, to prove seeds reproduce
- Random seed: 900001
- Result: 240 files: EM smoothed score 0.065 dB (raw 0.194), M2M4 smoothed 0.170 dB (raw 0.307), EM worst block 0.46 dB

## step6_fm_python_20261230_132015_855
- Date: 2026-12-30 13:22:15
- Change: PCM/FM: MATLAB against Python on identical IQ
- Random seed: 910001
- Result: 32 files: 98.4% of blocks agree within 0.05 dB, rms difference 0.016, largest 0.146 dB. Raw weighted RMS error: MATLAB 0.148, Python 0.148 dB

## step5_curves_20261230_132200_790
- Date: 2026-12-30 13:22:30
- Change: All three modulations, 90 random files
- Random seed: 501
- Result: Score E = 0.063 dB (penalties 0.0). Raw 0.180, BPSK 0.060, QPSK 0.072, PCM/FM 0.055, at 6 dB and below 0.072, worst block 0.44, largest bias 0.085, inside 1 sigma 64%, false flags 0, empty groups 0

## step8_evidence_20261230_201947_218
- Date: 2026-12-30 20:21:41
- Change: Tuning data for the uncertainty
- Random seed: 5001
- Result: 288 files: ours score 0.066 dB (BPSK 0.052, QPSK 0.086, PCM/FM 0.054), M2M4 smoothed score 4.356 dB, worst block 1.05 dB, largest group bias 0.020 dB, inside 1 sigma 63.7%

## step8_evidence_20261230_202533_775
- Date: 2026-12-30 20:31:46
- Change: Final evidence, all modulations
- Random seed: 930001
- Result: 288 files: ours score 0.071 dB (BPSK 0.059, QPSK 0.095, PCM/FM 0.053), M2M4 smoothed score 4.282 dB, worst block 3.22 dB, largest group bias 0.024 dB, inside 1 sigma 72.8%

## step8_evidence_20261230_204337_509
- Date: 2026-12-30 20:52:12
- Change: Final evidence, unseen seeds, after the gain-dip fix and error-bar factor 1.10
- Random seed: 950001
- Result: 288 files: ours score 0.067 dB (BPSK 0.061, QPSK 0.077, PCM/FM 0.062), M2M4 smoothed score 4.260 dB, worst block 0.39 dB, largest group bias 0.030 dB, inside 1 sigma 66.7%

## step7_fm_index_20261230_205741_971
- Date: 2026-12-30 21:08:58
- Change: PCM/FM index estimation, true index 0.66-0.74
- Random seed: 920001
- Result: 60 files: index error before BCJR rms 0.0234 max 0.0442, final rms 0.00025 max 0.00115, Eb/N0 smoothed score 0.047 dB

## step6_fm_python_20261230_205742_011
- Date: 2026-12-30 21:11:28
- Change: PCM/FM: MATLAB against Python on identical IQ
- Random seed: 910001
- Result: 32 files: 98.4% of blocks agree within 0.05 dB, rms difference 0.016, largest 0.146 dB. Raw weighted RMS error: MATLAB 0.149, Python 0.148 dB

## step9_timing_20261230_211234_361
- Date: 2026-12-30 21:13:24
- Change: Processing time per file
- Random seed: 960001
- Result: Median seconds per file: BPSK 0.59, QPSK 0.58, PCM/FM 6.26 (MATLAB 2026b)

## gain_dip_check (manual entry, temporary script, no saved files)
- Date: 2026-12-30
- Change: findGainSteps also searches shorter overlapping stretches, after seed 930163 block 2 read 3.22 dB low
- Random seed: 6001-6120 (step finding), 7001-7072 (Eb/N0)
- Result: opposite gain steps 0.05 to 0.5 blocks apart found: 8 of 240 before, 235 of 240 after, 0 false steps on 120 files without gain steps. Largest per-block error in dip blocks 0.45 dB over 72 files

## web_dashboard_export (manual entry)
- Date: 2026-12-31
- Change: 48 example links for the web dashboard, written by exportWebDashboard to docs/dashboard_data.js. No estimator change
- Seed: 970001 to 970048, fixed in advance, one run each
- Result: ours 0.001 to 0.147 dB weighted RMS per link, no block flagged. M2M4 was better on some easy links

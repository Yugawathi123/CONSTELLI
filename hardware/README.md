# Hardware setup (ADALM-Pluto loopback)

**Status: written and tested against a simulated radio only. Not yet run on a real Pluto.**

    Laptop --USB-- Pluto TX --coax-- [fixed attenuator, 30 dB or more] --coax-- Pluto RX

**Never connect TX to RX without the attenuator.**

1. In MATLAB: Add-Ons > Get Hardware Support Packages > "Communications Toolbox Support Package for
   Analog Devices ADALM-Pluto Radio". Run its setup, then `findPlutoRadio` should list the radio.
2. Run `setup_paths`, then `liveMonitor('sdr','BPSK')`. This starts at 100 kbps (0.8 MSa/s).
3. Then try 300 kbps (2.4 MSa/s): `liveMonitor('sdr','BPSK',struct('bitRate',300e3))`.
4. Close the window to stop.

What the driver does: receiver AGC off and gain fixed. Noise is added in software before transmission.
The signal sits 1.5 bit rates away from the radio's DC spike.

## Calibration (do this first)
- Clipping flag appears: lower the gains, e.g. `struct('radio',struct('txGain',-20,'rxGain',10))`.
- At the steady 16 dB part, the black known-bit line should read 16 dB. If it reads low, the radio's own
  noise or distortion is too high: raise `txGain` a little.
- TX gain steps lower the signal and the added noise, but not the receiver's own noise. The demo makes
  its -6 dB step at 4 dB Eb/N0, where this effect is smallest.
- "sample-loss events" must stay 0 for at least 20 blocks. If not, close other programs, use another USB port.

## Demo cycle (180 blocks, about 1.8 s at 100 kbps, repeating)
10 dB (40 blocks), step to 4 dB (80 blocks, with TX gain -6 dB for 25 of them), ramp to 16 dB (40), 16 dB (20).
Unplug the cable to show the "NOT TRUSTED" state.

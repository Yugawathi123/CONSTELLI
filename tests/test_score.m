% Hand-worked checks of the scoring formula
s = psScore([5; 11], [4; 10], [0; 0]);                       % both errors exactly 1: no penalty
assert(abs(s.rms-1) < 1e-12 && s.penalties == 0);
s = psScore([7; 10], [4; 10], [0; 0]);                       % sqrt(2*9/3), one biased group
assert(abs(s.rms-sqrt(6)) < 1e-12 && abs(s.penalties-0.2) < 1e-12);
s = psScore([NaN; 10], [6; 10], [0; 0]);                     % 6 dB has weight 2, missing = 10 dB
assert(abs(s.rms-sqrt(200/3)) < 1e-12);
s = psScore([6; 6], [4; 4], [0; 1]);                         % modulations are separate groups
assert(abs(s.penalties-0.4) < 1e-12);
disp('test_score passed');

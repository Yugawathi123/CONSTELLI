function exportWebDashboard()
% Runs the estimator on 48 simulated links and saves the results for the web page docs/index.html.
%   setup_paths; exportWebDashboard        takes about 2 minutes
% The page only displays these numbers. Seeds are fixed in advance (970001 to 970048), one run each.
root = setup_paths();  sps = 8;  a = 0.35;  runs = {};
mods = {'BPSK','QPSK','PCM/FM'};
profiles = {'Weak link, 4 dB',4*ones(1,20); 'Strong link, 14 dB',14*ones(1,20); 'Ramp, 4 to 16 dB',linspace(4,16,20); ...
            'Steps, 12, 5, 10 dB',[12*ones(1,6) 5*ones(1,7) 10*ones(1,7)]};
for m = 1:3
    name = strrep(mods{m},'/','');
    for p = 1:4
        for shaped = [false true]
            for gain = [0 6]
                seed = 970001 + numel(runs);  rng(seed, 'twister');
                [r, truth] = makeSignal(name, sps, a, profiles{p,2}, struct('cfo',-0.015, 'timing',rand-0.5, ...
                    'gainStep_dB',gain, 'gainPos',8.4/20, 'shaped',shaped));
                o = estimateBlocks(r, name, sps, a);                  % IQ and metadata only, never the truth
                base = smoothProfile(o.info.m2m4, name);
                runs{end+1} = struct('mod',mods{m}, 'profile',profiles{p,1}, 'shaped',shaped, 'gain',gain, 'seed',seed, ...
                    'truth',round(truth(:).',3), 'est',round(o.est(:).',3), 'sig',round(o.sig(:).',3), 'raw',round(o.raw(:).',3), ...
                    'base',round(base(:).',3), 'power',round(10*log10(mean(reshape(abs(r).^2, 1024*sps, []))),2), ...
                    'rms',round(score(o.est,truth),3), 'baseRms',round(score(base,truth),3), 'flagged',sum(o.flag ~= "")); %#ok<AGROW>
                q = runs{end};  fprintf('%-7s %-20s shaped %d gain %d: ours %.3f, M2M4 %.3f, flagged %d\n', q.mod, q.profile, shaped, gain, q.rms, q.baseRms, q.flagged);
            end
        end
    end
end
f = fopen(fullfile(root,'docs','dashboard_data.js'), 'w', 'n', 'UTF-8');
fprintf(f, '// Written by dashboard/exportWebDashboard.m. Do not edit by hand.\nconst RUNS = %s;\n', jsonencode(runs));  fclose(f);
end

function s = score(x, truth)
s = psScore(x, truth, ones(20,1)).rms;
end

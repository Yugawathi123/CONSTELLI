function finishRun(run, result, data)
% Saves data (.mat) and open figures (.png), then adds one entry to the experiment log.
% result : one line of text with the measured outcome
% data   : struct with everything needed to redo the plots
fprintf('%s\n', result);
save(fullfile(run.root,'results','data',[run.id '.mat']), '-struct', 'data');
figs = flipud(findall(groot,'Type','figure'));
for i = 1:numel(figs)
    theme(figs(i), 'light');   % a dark desktop theme would hide black lines in the saved plot
    exportgraphics(figs(i), fullfile(run.root,'results','plots',sprintf('%s_fig%d.png',run.id,i)), 'Resolution',150);
end
diary off;
logFile = fullfile(run.root,'docs','experiment_log.md');
isNew = ~isfile(logFile);
fid = fopen(logFile,'a');  assert(fid > 0, 'Cannot open %s', logFile);
if isNew, fprintf(fid,'# Experiment log\n\nAdded automatically after each run. All results are simulation.\n'); end
fprintf(fid,'\n## %s\n- Date: %s\n- Change: %s\n- Random seed: %s\n- Result: %s\n', run.id, ...
    char(datetime('now','Format','yyyy-MM-dd HH:mm:ss')), run.change, num2str(run.seed), result);
fclose(fid);
end

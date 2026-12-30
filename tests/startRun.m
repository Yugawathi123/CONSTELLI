function run = startRun(name, seed, change)
% Starts a logged run. Everything printed from here on goes to results/logs/.
run = struct('name',name, 'seed',seed, 'change',change, 'root',setup_paths());
run.id = [name '_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'))];
for d = {'data','plots','logs'}
    if ~isfolder(fullfile(run.root,'results',d{1})), mkdir(fullfile(run.root,'results',d{1})); end
end
run.log = fullfile(run.root,'results','logs',[run.id '.txt']);
assert(~isfile(run.log), 'Run %s already exists', run.id);   % never overwrite old results
diary(run.log);
fprintf('Run %s, seed %s\n', run.id, num2str(seed));
end

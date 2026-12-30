% Presses every dashboard button with each modulation and profile, and leaves one screenshot in results/plots/.
root = setup_paths();  ui = ebn0Dashboard();  tidy = onCleanup(@() delete(ui.fig));
press = @(b) b.ButtonPushedFcn(b, []);  count = @(p) numel(dir(fullfile(root,'results',p)));
n = [count('plots/dashboard_*.png') count('data/dashboard_*.csv')];
for c = {'BPSK','PCM/FM','QPSK'; 'Constant','Ramp','Steps'; '3','4 16','12 5 10'}
    ui.animate.Value = strcmp(c{1},'QPSK');  ui.mod.Value = c{1};  ui.profile.Value = c{2};  ui.ebn0.Value = c{3};  press(ui.run);
    fprintf('%s %s: %s, RMS %s, bias %s, worst %s, M2M4 %s, time %s\n', c{1}, c{2}, ui.status.Text, ui.rms.Text, ui.bias.Text, ui.worst.Text, ui.base.Text, ui.time.Text);
    assert(height(ui.table.Data) == 20 && numel(findall(ui.axLink,'Type','patch')) == 4, 'replay left something behind');
    assert(sscanf(ui.rms.Text,'%f') < 0.4 && startsWith(ui.status.Text,'Done'), 'run failed');
end
press(ui.save);  press(ui.csv);
assert(isequal([count('plots/dashboard_*.png') count('data/dashboard_*.csv')], n+1), 'files not saved');
ui.ebn0.Value = '12 abc';  press(ui.run);  assert(contains(ui.status.Text,'needs'), 'bad input accepted');
ui.ebn0.Value = '12 25';   press(ui.run);  assert(contains(ui.status.Text,'between'), 'out of range accepted');
assert(strcmp(ui.run.Enable,'on'));  disp('test_dashboard passed');

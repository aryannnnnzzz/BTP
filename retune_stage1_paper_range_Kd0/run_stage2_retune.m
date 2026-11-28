function run_stage2_retune()
%RUN_STAGE2_RETUNE  Retune stage 2 on top of the Kd = 0 paper-range stage 1.
%  Run from THIS folder, after run_retune:   matlab -batch "run_stage2_retune"
%  - stage 1 is NOT retuned: stage1_result.mat here (Kd = 0, paper gain range,
%    from results_20261119_1723) is used as it is
%  - stage 2 is retuned with code\tune_stage2.m (same bounds, gates and EO
%    settings as run 4), replacing the reused run-4 stage 2
%  - then validation, paper comparison and stability map, as before
%  Writes only into this folder: stage2_result.mat, the CSVs and a new
%  results_<date>\ folder. results_20261119_1723\ is left as it is.
here = fileparts(mfilename('fullpath'));
cd(here);
addpath(fullfile(here, 'code'));
fns = {'sim_mg','mg_linearize','tune_stage2','cost_stage2','run_validation', ...
       'compare_paper','stability_frozen','loop_margin','soc_scheduler'};
for k = 1:numel(fns)
    w = which(fns{k});
    assert(startsWith(w, fullfile(here, 'code')), 'run_stage2_retune: %s resolves outside this folder (%s)', fns{k}, w);
end
S = load('stage1_result.mat', 'C1');
assert(S.C1.Kd == 0, 'run_stage2_retune: stage1_result.mat is not the Kd = 0 stage 1');

outDir = fullfile(here, ['results_' datestr(now, 'yyyymmdd_HHMM') '_stage2_retuned']);
mkdir(outDir);
diary(fullfile(outDir, 'log.txt'));
cleanup = onCleanup(@() diary('off'));
set(0, 'DefaultFigureVisible', 'off');
fprintf('Stage 1 (Kd = 0, paper range, unchanged):\n');  disp(S.C1)

steps = {'tune_stage2', 'run_validation', 'compare_paper', 'stability_frozen'};
for i = 1:numel(steps)
    fprintf('\n\n######## %s ########\n', steps{i});
    t0 = tic;
    run_step(steps{i});
    fprintf('######## %s done in %.1f min ########\n', steps{i}, toc(t0)/60);
    figs = findall(0, 'Type', 'figure');
    for k = 1:numel(figs)
        nm = get(figs(k), 'Name');
        if isempty(nm), nm = sprintf('fig%d', figs(k).Number); end
        nm = regexprep(nm, '[^\w]', '_');
        saveas(figs(k), fullfile(outDir, sprintf('%s_%s.png', steps{i}, nm)));
    end
    close all
end

copyfile('stage1_result.mat', outDir);
copyfile('stage2_result.mat', outDir);
copyfile('validation_results.csv', outDir);
copyfile('paper_comparison.csv', outDir);
set(0, 'DefaultFigureVisible', 'on');
fprintf('\nAll done. Results in %s\n', outDir);
end

function run_step(name)
run(name);
end

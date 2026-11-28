function run_smc_mpc()
%RUN_SMC_MPC  Sliding-mode stage 1 + MPC stage 2: tuning and full validation.
%  Run from THIS folder:   matlab -batch "run_smc_mpc"
%  Self-contained: uses only code\ in this folder (plus reference\ for the
%  previous FOPI + fuzzy design as a comparison row) and writes only here:
%  stage1_smc.mat, stage2_mpc.mat, the CSVs and results_<date>\.
%  Same plant, scenarios, SOC/battery model, metrics, optimizer (EO), gain
%  range and robustness gates as the final FOPI + fuzzy design.
here = fileparts(mfilename('fullpath'));
cd(here);
addpath(fullfile(here, 'code'));
fns = {'sim_mg','mg_linearize','loop_margin','tune_smc','tune_mpc','mpc_scheduler', ...
       'cost_smc','cost_mpc','run_validation_smc_mpc','compare_paper_smc_mpc','stability_frozen_smc_mpc'};
for k = 1:numel(fns)
    w = which(fns{k});
    assert(startsWith(w, fullfile(here, 'code')), 'run_smc_mpc: %s resolves outside this folder (%s)', fns{k}, w);
end

outDir = fullfile(here, ['results_' datestr(now, 'yyyymmdd_HHMM')]);
mkdir(outDir);
diary(fullfile(outDir, 'log.txt'));
cleanup = onCleanup(@() diary('off'));
set(0, 'DefaultFigureVisible', 'off');

steps = {'tune_smc', 'tune_mpc', 'run_validation_smc_mpc', 'compare_paper_smc_mpc', 'stability_frozen_smc_mpc'};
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
copyfile('stage1_smc.mat', outDir);
copyfile('stage2_mpc.mat', outDir);
copyfile('validation_results_smc_mpc.csv', outDir);
copyfile('paper_comparison_smc_mpc.csv', outDir);
set(0, 'DefaultFigureVisible', 'on');
fprintf('\nAll done. Results in %s\n', outDir);
end

function run_step(name)
run(name);
end

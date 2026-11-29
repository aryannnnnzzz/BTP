function run_smc_mpc_results()
%RUN_SMC_MPC_RESULTS  Re-run validation, paper comparison and stability map for
%  the ALREADY TUNED SMC + MPC controller (stage1_smc.mat, stage2_mpc.mat in this
%  folder) - no retuning. Compares only the base paper's controllers with SMC + MPC.
%  Run from THIS folder:   matlab -batch "run_smc_mpc_results"
here = fileparts(mfilename('fullpath'));
cd(here);
addpath(fullfile(here, 'code'));
fns = {'sim_mg','mg_linearize','loop_margin','mpc_scheduler','run_validation_smc_mpc', ...
       'compare_paper_smc_mpc','stability_frozen_smc_mpc'};
for k = 1:numel(fns)
    w = which(fns{k});
    assert(startsWith(w, fullfile(here, 'code')), 'run_smc_mpc_results: %s resolves outside this folder (%s)', fns{k}, w);
end
assert(exist(fullfile(here, 'stage1_smc.mat'), 'file') == 2 && exist(fullfile(here, 'stage2_mpc.mat'), 'file') == 2, ...
       'tuned controller files not found - run run_smc_mpc first');

outDir = fullfile(here, ['results_' datestr(now, 'yyyymmdd_HHMM') '_vs_paper']);
mkdir(outDir);
diary(fullfile(outDir, 'log.txt'));
cleanup = onCleanup(@() diary('off'));
set(0, 'DefaultFigureVisible', 'off');
S1 = load('stage1_smc.mat', 'C1');  S2 = load('stage2_mpc.mat', 'S2');
fprintf('SMC stage 1 (tuned, unchanged):\n');  disp(S1.C1)
fprintf('MPC stage 2 weights: w_soc = %.4g, w_ess = %.4g, w_kh = %.4g, w_pr = %.4g\n', S2.S2.w_soc, S2.S2.w_ess, S2.S2.w_kh, S2.S2.w_pr);

steps = {'run_validation_smc_mpc', 'compare_paper_smc_mpc', 'stability_frozen_smc_mpc'};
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

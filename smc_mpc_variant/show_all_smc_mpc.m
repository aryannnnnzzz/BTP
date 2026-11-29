function show_all_smc_mpc()
%SHOW_ALL_SMC_MPC  Run all SMC + MPC results and SHOW every figure in MATLAB.
%  In the MATLAB desktop, with this folder as the current folder, type:
%      show_all_smc_mpc
%  Uses the already-tuned controller (stage1_smc.mat, stage2_mpc.mat) - no retuning.
%  Opens all figures as normal MATLAB windows (nothing is closed) and prints all
%  tables in the Command Window. No PNG files are written.
%    - run_validation_smc_mpc   : Scenarios I, II, III, IV, S5, S6, S7 (frequency + SOC),
%                                 parameter, measurement-lag and ESS-speed tests
%    - compare_paper_smc_mpc    : base paper vs SMC + MPC, Scenarios I-IV (bar chart)
%    - stability_frozen_smc_mpc : stability table + eigenvalue plot
%  Takes about 5 minutes. Use the figure toolbar (zoom / pan / data tips) to
%  look closely at any peak.
here = fileparts(mfilename('fullpath'));
cd(here);
addpath(fullfile(here, 'code'));
set(0, 'DefaultFigureVisible', 'on');

steps = {'run_validation_smc_mpc', 'compare_paper_smc_mpc', 'stability_frozen_smc_mpc'};
for i = 1:numel(steps)
    fprintf('\n\n######## %s ########\n', steps{i});
    run_step(steps{i});
    % each script starts with "close all": hide the handles of the figures made
    % so far so that the next script cannot close them
    set(findall(0, 'Type', 'figure'), 'HandleVisibility', 'off');
end
set(findall(0, 'Type', 'figure'), 'HandleVisibility', 'on');
fprintf('\nAll done: %d figures open.\n', numel(findall(0, 'Type', 'figure')));
end

function run_step(name)
run(name);
end

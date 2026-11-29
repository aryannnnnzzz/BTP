%% COMPARE_PAPER_SMC_MPC  Like-for-like comparison with the base paper, Scenarios I-IV.
%  Rows: paper-reported EO-FOPI / OSTIT2F-FOPI, and in this model EO-FOPI,
%  OSTIT2F-FOPI and the proposed SMC + MPC controller.
clear; clc; close all;
P = mg_params();
load('stage1_smc.mat', 'C1');  load('stage2_mpc.mat', 'S2');
o = sim_options();  o.dt = 2e-4;  o.decim = 50;
Cp = ctrl_presets('eo_fopi');  Cp.Tf = 0;
Co = ctrl_presets('ostit2f');  Co.Tf = 0;

paper.I   = [0.00100 -0.00185 0.00722; 0.00077 -0.00133 0.00574];
paper.II  = [0.00069 -0.00154 0.00270; 0.00050 -0.00111 0.00213];
paper.III = [0.00043 -0.00239 0.00285; 0.00031 -0.00173 0.00225];
paper.IV  = [0.00076 -0.00162 0.00352; 0.00055 -0.00116 0.00280];

scen = {'I','II','III','IV'};
src  = {'Paper','Paper','This model','This model','This model'};
ctl  = {'EO-FOPI','OSTIT2F-FOPI','EO-FOPI','OSTIT2F-FOPI','SMC + MPC (proposed)'};
rows = {};  imp = zeros(numel(scen), 2, 3);
for s = 1:numel(scen)
    sc = mg_scenarios(scen{s});
    rp = sim_mg(P, Cp, [], sc, o);  ro = sim_mg(P, Co, [], sc, o);
    rd = sim_mg(P, C1, S2, sc, o);
    M = [paper.(scen{s}); rp.J.OS rp.J.US rp.J.IAE; ro.J.OS ro.J.US ro.J.IAE; ...
         rd.J.OS rd.J.US rd.J.IAE];
    itae = [NaN NaN rp.J.ITAE ro.J.ITAE rd.J.ITAE];
    ref = [1 1 3 3 3];
    for k = 1:5
        pct = 100*(abs(M(k,:)) - abs(M(ref(k),:)))./abs(M(ref(k),:));
        rows(end+1,:) = {scen{s}, src{k}, ctl{k}, M(k,1), M(k,2), M(k,3), itae(k), pct(1), pct(2), pct(3)}; %#ok<SAGROW>
    end
    imp(s,1,:) = 100*(abs(M(2,:)) - abs(M(1,:)))./abs(M(1,:));     % OSTIT2F vs EO (paper)
    imp(s,2,:) = 100*(abs(M(5,:)) - abs(M(3,:)))./abs(M(3,:));     % SMC + MPC vs EO (this model)
end
T = cell2table(rows, 'VariableNames', {'Scenario','Source','Controller','OS','US','IAE','ITAE', ...
    'OS_pct_vs_EO','US_pct_vs_EO','IAE_pct_vs_EO'});
fprintf('Like-for-like comparison with the base paper (dt = 0.2 ms)\n');
disp(T);  writetable(T, 'paper_comparison_smc_mpc.csv');

figure('Name', 'paper_comparison_smc_mpc');
lab = {'OS', 'US', 'IAE'};
for m = 1:3
    subplot(1,3,m);
    bar(categorical(scen), squeeze(imp(:,:,m)));  grid on
    ylabel('% change vs EO-FOPI (negative = better)');  title(lab{m});
    if m == 1
        legend({'OSTIT2F-FOPI (paper-reported)', 'SMC + MPC (proposed)'}, 'Location', 'southoutside');
    end
end

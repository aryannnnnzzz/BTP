%% TUNE_MPC  EO tuning of the MPC stage-2 weights, SMC stage 1 frozen (smc_mpc_variant)
%  Design vector x = log10([w_soc w_ess w_kh w_pr])
clear; clc; close all;
load('stage1_smc.mat', 'C1');
P   = mg_params();
opt = sim_options();
opt.dt = 5e-4;  opt.decim = 400;

ctx.P = P;  ctx.opt = opt;  ctx.C1 = C1;
ctx.S0 = mpc_defaults(P);
ctx.w_thr = 0.2;  ctx.w_soc = 1.0;  ctx.w_bms = 5.0;          % same as the fuzzy stage 2
ctx.scen = {mg_scenarios('S5_lowSOC'), mg_scenarios('S6_highSOC'), mg_scenarios('IV')};

% ---- robustness gates over everything the MPC can apply (alpha = 1, kh in kh_set) ----
ok = true;
fprintf('Stage-2 envelope check (SMC linear equivalents, alpha = 1):\n');
for which = {'eq', 'low'}
    L = smc_linear(C1, which{1});
    for kh = ctx.S0.kh_set
        for g = [0.02 0.10; 0.05 0.05]'
            [z, mr] = loop_margin(P, L, 1, kh, g(1), opt);
            pass = mr < -1e-4 && z >= g(2);  ok = ok && pass;
            if ~pass
                fprintf('  FAIL: %s, kh = %.3f, Tm = %.0f ms -> Re %.4g, zeta %.3f\n', which{1}, kh, 1e3*g(1), mr, z);
            end
        end
    end
end
if ok, fprintf('  all gates pass for every kh in the MPC candidate set\n'); end

% ---- normalisation: SMC stage 1 + fixed minimum handover, no stage 2 ----
optRef = opt;  optRef.kh_fixed = ctx.S0.kh_set(1);
for s = 1:numel(ctx.scen)
    o = sim_mg(P, C1, [], ctx.scen{s}, optRef);
    ctx.ref(s) = struct('ITAE', max(o.J.ITAE,1e-9), 'throughput_pus', max(o.J.throughput_pus,1e-9));
end

%      log10:  w_soc  w_ess  w_kh  w_pr
lb = [ -1     -3     -4    -2 ];
ub = [  4      2      1     4 ];
eo.N = 20; eo.MaxIt = 30; eo.seed = 11;
eo.useParallel = ~isempty(ver('parallel'));
tic
[xbest, Jbest, conv] = eo_optimize(@(x) cost_mpc(x, ctx), lb, ub, eo);
fprintf('\nMPC stage-2 tuning finished in %.1f min, J = %.4f\n', toc/60, Jbest);
S2 = vec2mpc(xbest, ctx.S0);
fprintf('Weights: w_soc = %.4g, w_ess = %.4g, w_kh = %.4g, w_pr = %.4g (w_lim = %g fixed)\n', S2.w_soc, S2.w_ess, S2.w_kh, S2.w_pr, S2.w_lim);
save('stage2_mpc.mat', 'S2', 'xbest', 'Jbest', 'conv', 'ctx', 'lb', 'ub');

% ---- quick look: low-SOC scenario ----
optF = opt;  optF.decim = 40;  optFr = optF;  optFr.kh_fixed = ctx.S0.kh_set(1);
sc = mg_scenarios('S5_lowSOC');
oA = sim_mg(P, C1, [], sc, optFr);
oB = sim_mg(P, C1, S2, sc, optF);
figure('Name', 'S5_mpc_outputs');
subplot(3,1,1); plot(oA.t, oA.df, '--', oB.t, oB.df); grid on; ylabel('\Deltaf (Hz)');
legend('SMC stage 1 + fixed handover', 'SMC + MPC', 'Location', 'best'); title('S5: low SOC');
subplot(3,1,2); plot(oB.t, oB.soc); grid on; ylabel('SOC (SMC + MPC)');
subplot(3,1,3); yyaxis left; plot(oB.t, oB.kh); ylabel('k_h (1/s)');
yyaxis right; plot(oB.t, oB.prec); ylabel('P_{rec} (p.u.)'); grid on; xlabel('Time (s)');

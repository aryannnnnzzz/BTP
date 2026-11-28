%% TUNE_SMC  EO tuning of the sliding-mode stage 1 (smc_mpc_variant)
%  Design vector x = [Ks c Ksw phi Kvi Dvi]
%  Same scenarios, cost, optimizer, gain range and robustness gates as the
%  FOPI stage 1 of the final design, so the two can be compared directly.
clear; clc; close all;
P   = mg_params();
M0  = mpc_defaults(P);
opt = sim_options();
opt.dt = 5e-4;  opt.decim = 200;
opt.kh_fixed = M0.kh_set(1);       % stage 2 off: minimum handover only

ctx.P = P;  ctx.opt = opt;
ctx.Tm_robust  = 0.02;  ctx.zeta_min  = 0.10;   % 20 ms lag: zeta >= 0.10
ctx.Tm_robust2 = 0.05;  ctx.zeta_min2 = 0.05;   % 50 ms lag: zeta >= 0.05
ctx.max_re     = -1e-4;
ctx.kh_check   = [min(M0.kh_set) max(M0.kh_set)];   % every handover gain MPC can pick
ctx.stiff_max  = 0.8;
ctx.kp_max = 200;  ctx.ki_max = 200;            % paper's gain range (Eq. 32)
ctx.w_rocof = 0.2;  ctx.w_u = 0.05;
ctx.scen = {mg_scenarios('I'), mg_scenarios('IV')};

% normalisation: base-paper EO-FOPI with the same handover
Cref = ctrl_presets('eo_fopi');  Cref.Tf = 0;
for s = 1:numel(ctx.scen)
    o = sim_mg(P, Cref, [], ctx.scen{s}, opt);
    ctx.ref(s) = struct('ITAE', max(o.J.ITAE,1e-9), 'ITAE_rocof', max(o.J.ITAE_rocof,1e-9), 'ISU', max(o.J.ISU,1e-9));
end

%      Ks    c     Ksw   phi    Kvi  Dvi
lb = [ 0     0.05  0     2e-4   0    0 ];
ub = [ 200   5     200   5e-3   5    5 ];
eo.N = 40; eo.MaxIt = 60; eo.seed = 7;
eo.useParallel = ~isempty(ver('parallel'));
tic
[xbest, Jbest, conv] = eo_optimize(@(x) cost_smc(x, ctx), lb, ub, eo);
fprintf('\nSMC stage-1 tuning finished in %.1f min, J = %.4f\n', toc/60, Jbest);
C1 = vec2smc(xbest);
disp(C1)
Le = smc_linear(C1, 'eq');  Ll = smc_linear(C1, 'low');
fprintf('Equivalent PI inside the boundary layer: Kp = %.2f, Ki = %.2f; outside: Kp = %.2f, Ki = %.2f\n', Le.Kp, Le.Ki, Ll.Kp, Ll.Ki);
for Tm = [0 0.02 0.05]
    [z1, m1] = loop_margin(P, Le, 1, ctx.kh_check(1), Tm, opt);
    [z2, m2] = loop_margin(P, Ll, 1, ctx.kh_check(1), Tm, opt);
    fprintf('Tm = %2.0f ms: inside BL max Re = %.4g, zeta = %.3f | outside BL max Re = %.4g, zeta = %.3f\n', 1e3*Tm, m1, z1, m2, z2);
end
fprintf('Direct df -> ESS gain G = %.1f p.u./Hz (paper EO-FOPI: %.1f)\n', C1.Kvi*Le.Kp/P.Tinv, Cref.Kvi*Cref.Kp/P.Tinv);
save('stage1_smc.mat', 'C1', 'xbest', 'Jbest', 'conv', 'ctx', 'lb', 'ub');

figure('Name', 'convergence'); semilogy(conv, 'LineWidth', 1.5); grid on
xlabel('Iteration'); ylabel('Best J'); title('SMC stage-1 EO convergence');

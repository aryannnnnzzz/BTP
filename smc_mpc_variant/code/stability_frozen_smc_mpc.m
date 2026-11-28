%% STABILITY_FROZEN_SMC_MPC  Frozen-gain stability map of SMC + MPC.
%  The MPC is slow (0.5 s updates, 2 s / 30 s smoothing), so its output kh is
%  treated as a constant; alpha is always 1. Both linear equivalents of the SMC
%  (inside / outside the boundary layer) are checked over the whole kh range.
clear; clc; close all;
P = mg_params();  opt = sim_options();
load('stage1_smc.mat', 'C1');  load('stage2_mpc.mat', 'S2');
Cpaper = ctrl_presets('eo_fopi');  Cpaper.Tf = 0;
khs = linspace(min(S2.kh_set), max(S2.kh_set), 30);
fprintf('Worst case over kh in [%.3f, %.3f] (alpha = 1): max Re(eig) and min damping ratio\n', khs(1), khs(end));
fprintf('%8s | %10s %7s | %10s %7s | %10s %7s\n', 'Tm (ms)', 'SMC in BL', 'zeta', 'SMC out BL', 'zeta', 'EO paper', 'zeta');
Le = smc_linear(C1, 'eq');  Ll = smc_linear(C1, 'low');
for Tm = [0 0.01 0.02 0.05]
    w = -inf(1,3);  z = inf(1,3);
    for kh = khs
        [z1, m1] = loop_margin(P, Le, 1, kh, Tm, opt);
        [z2, m2] = loop_margin(P, Ll, 1, kh, Tm, opt);
        [z3, m3] = loop_margin(P, Cpaper, 1, kh, Tm, opt);
        w = max(w, [m1 m2 m3]);  z = min(z, [z1 z2 z3]);
    end
    fprintf('%8.0f | %10.4g %7.3f | %10.4g %7.3f | %10.4g %7.3f\n', 1e3*Tm, w(1), z(1), w(2), z(2), w(3), z(3));
end
ev = mg_linearize(P, Le, 1, S2.kh_set(1), 0.02, opt);
figure('Name', 'eigenvalues'); plot(real(ev), imag(ev), 'x', 'MarkerSize', 8); grid on
xline(0, 'r--'); xlabel('Re'); ylabel('Im'); title('SMC + MPC (inside boundary layer), T_m = 20 ms');

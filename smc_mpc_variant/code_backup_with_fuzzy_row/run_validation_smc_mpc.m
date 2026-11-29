%% RUN_VALIDATION_SMC_MPC  Same validation suite as the final design, for SMC + MPC.
%  Controllers:
%   A  EO-FOPI, paper gains, no handover                 (base-paper benchmark)
%   O  OSTIT2F-FOPI, paper Table 5, no handover          (base-paper proposed)
%   F  FOPI + fuzzy stage 2 (previous final design)      (reference, from the reference folder)
%   C  SMC stage 1 + fixed minimum handover, no stage 2  (effect of SMC alone)
%   D  SMC stage 1 + MPC stage 2                         (this variant)
clear; clc; close all;
P  = mg_params();
load('stage1_smc.mat', 'C1');  load('stage2_mpc.mat', 'S2');
R1 = load(fullfile('reference', 'fopi_fuzzy_stage1.mat'), 'C1');  CF = R1.C1;
R2 = load(fullfile('reference', 'fopi_fuzzy_stage2.mat'), 'S2');  SF = R2.S2;

base = sim_options();  base.dt = 5e-4;  base.decim = 40;
Cp = ctrl_presets('eo_fopi');  Cp.Tf = 0;
Co = ctrl_presets('ostit2f');  Co.Tf = 0;

ctrl = struct('name', {}, 'C', {}, 'S', {}, 'kh', {});
ctrl(1).name = 'A: EO-FOPI (paper)';        ctrl(1).C = Cp; ctrl(1).S = [];  ctrl(1).kh = 0;
ctrl(2).name = 'O: OSTIT2F-FOPI (paper)';   ctrl(2).C = Co; ctrl(2).S = [];  ctrl(2).kh = 0;
ctrl(3).name = 'F: FOPI + fuzzy (previous)'; ctrl(3).C = CF; ctrl(3).S = SF; ctrl(3).kh = 0;
ctrl(4).name = 'C: SMC + fixed handover';   ctrl(4).C = C1; ctrl(4).S = [];  ctrl(4).kh = S2.kh_set(1);
ctrl(5).name = 'D: SMC + MPC (this variant)'; ctrl(5).C = C1; ctrl(5).S = S2; ctrl(5).kh = 0;

scen = {'I','II','III','IV','S5_lowSOC','S6_highSOC','S7_long'};
rows = {};
for s = 1:numel(scen)
    sc = mg_scenarios(scen{s});
    for c = 1:numel(ctrl)
        o = base;  o.kh_fixed = ctrl(c).kh;
        r = sim_mg(P, ctrl(c).C, ctrl(c).S, sc, o);
        res(s,c) = r; %#ok<SAGROW>
        rows(end+1,:) = {scen{s}, ctrl(c).name, r.J.OS, r.J.US, r.J.IAE, r.J.ITAE, ...
            r.J.maxRoCoF, r.J.socmin, r.J.socmax, r.J.socend, ...
            r.J.throughput_MWh, r.J.t_outside_20_80, r.unstable}; %#ok<SAGROW>
    end
end
T = cell2table(rows, 'VariableNames', {'Scenario','Controller','OS','US','IAE','ITAE', ...
    'maxRoCoF','SOCmin','SOCmax','SOCend','Throughput_MWh','t_out_20_80_s','Unstable'});
disp(T);  writetable(T, 'validation_results_smc_mpc.csv');

% ---------- figures (identical curves merged; SOC shown for the proposed D only) ----------
iD  = find(strncmp({ctrl.name}, 'D:', 2), 1);
co  = lines(numel(ctrl));
tol = 0.01;
for s = 1:numel(scen)
    rep = 1:numel(ctrl);
    for c = 2:numel(ctrl)
        for k = 1:c-1
            if rep(k) == k && numel(res(s,c).df) == numel(res(s,k).df) && ...
               max(abs(res(s,c).df - res(s,k).df)) <= tol*max(abs(res(s,k).df))
                rep(c) = k;  break
            end
        end
    end
    shown = find(rep == 1:numel(ctrl));
    pk    = arrayfun(@(c) max(abs(res(s,c).df)), shown);
    big   = pk >= 0.1*max(pk);
    if all(big), groups = {shown};  else, groups = {shown(big), shown(~big)}; end
    nr = numel(groups) + 1;
    figure('Name', scen{s});
    if nr == 3, set(gcf, 'Position', get(gcf, 'Position').*[1 1 1 1.35]); end
    for g = 1:numel(groups)
        subplot(nr,1,g); hold on; grid on
        h = [];  lab = {};
        lw = max(2.6 - 0.6*(0:numel(groups{g})-1), 1.0);
        for ic = 1:numel(groups{g})
            c = groups{g}(ic);
            h(end+1) = plot(res(s,c).t, res(s,c).df, 'LineWidth', lw(ic), 'Color', co(c,:)); %#ok<AGROW>
            lab{end+1} = strjoin({ctrl(rep == c).name}, '  =  '); %#ok<AGROW>
        end
        ylabel('\Deltaf (Hz)');
        if g == 1, title(['Scenario ' scen{s}], 'Interpreter', 'none');
        else, title('Same scenario, zoomed on the small deviations', 'Interpreter', 'none'); end
        legend(h, lab, 'Location', 'best', 'Interpreter', 'none');
    end
    subplot(nr,1,nr); grid on
    plot(res(s,iD).t, res(s,iD).soc, 'LineWidth', 1.1, 'Color', co(rep(iD),:));
    ylabel('SOC'); xlabel('Time (s)'); title('SOC of SMC + MPC');
end

% ---------- robustness: +/-20 % parameters (Scenario IV) ----------
fields = {'H','D','Tg','Tt','Twt','Tpv','R'};
sc4 = mg_scenarios('IV');
fprintf('\nParameter sensitivity, Scenario IV, SMC + MPC (IAE):\n');
for f = 1:numel(fields)
    v = zeros(1, 3);  fac = [0.8 1.0 1.2];
    for k = 1:3
        Pp = P;  Pp.(fields{f}) = P.(fields{f})*fac(k);
        r = sim_mg(Pp, C1, S2, sc4, base);  v(k) = r.J.IAE;
    end
    fprintf('  %-4s  -20%%: %.5f   nominal: %.5f   +20%%: %.5f\n', fields{f}, v);
end
Pp = P;  Pp.H = 0.5*P.H;  r = sim_mg(Pp, C1, S2, sc4, base);
fprintf('  H x 0.5: IAE %.5f, US %.5f\n', r.J.IAE, r.J.US);

% ---------- measurement lag (Scenario IV, dt = 0.2 ms) ----------
fine = base;  fine.dt = 2e-4;  fine.decim = 100;
lc = @(r) double(r.unstable || sqrt(mean(r.df(r.t > r.t(end) - 10).^2)) > 1e-3);
Le = smc_linear(C1, 'eq');
fprintf('\nMeasurement lag, Scenario IV (IAE, limit cycle, zeta of linear equivalent):\n');
for Tm = [0 0.01 0.02 0.05]
    o = fine;  o.Tm = Tm;
    rp = sim_mg(P, Cp, [], sc4, o);
    rf = sim_mg(P, CF, SF, sc4, o);
    rd = sim_mg(P, C1, S2, sc4, o);
    zp = loop_margin(P, Cp, 1, 0, Tm, base);
    zf = loop_margin(P, CF, 1, SF.kh_min, Tm, base);
    zd = loop_margin(P, Le, 1, S2.kh_set(1), Tm, base);
    fprintf('  Tm = %2.0f ms | EO-FOPI %8.5f (LC %d, zeta %.3f) | FOPI+fuzzy %8.5f (LC %d, zeta %.3f) | SMC+MPC %8.5f (LC %d, zeta %.3f)\n', ...
            1e3*Tm, rp.J.IAE, lc(rp), zp, rf.J.IAE, lc(rf), zf, rd.J.IAE, lc(rd), zd);
end

% ---------- ESS time constant ----------
fprintf('\nESS time constant, Scenario IV, SMC + MPC (IAE, limit cycle):\n');
for Tinv = [10 1 0.2]
    Pp = P;  Pp.Tinv = Tinv;
    G = C1.Kvi*Le.Kp/Tinv;
    o = fine;  o.dt = min(fine.dt, 0.2*2*P.H/G);  o.decim = max(1, round(0.01/o.dt));
    rd = sim_mg(Pp, C1, S2, sc4, o);
    fprintf('  Tinv = %4.1f s (dt = %.1e s) | IAE %.5f, US %.5f, LC %d\n', Tinv, o.dt, rd.J.IAE, rd.J.US, lc(rd));
end

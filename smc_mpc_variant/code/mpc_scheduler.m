function [a_dis, a_ch, kh, prec] = mpc_scheduler(soc, fabs, Pess, prec_now, S)
%MPC_SCHEDULER  Stage 2 (smc_mpc_variant): finite-control-set model predictive control.
%   Inputs : soc      - battery state of charge (0..1)
%            fabs     - low-pass filtered |df| (Hz)
%            Pess     - present ESS power (p.u., +ve = discharge)
%            prec_now - present (smoothed) recovery power (p.u.)
%   Outputs: a_dis, a_ch - stage-1 gain scaling (not used: 1)
%            kh   - handover gain for the secondary control (1/s)
%            prec - SOC-recovery power request (p.u.)
%
%   Reduced prediction model (slow time scale, frequency assumed regulated by
%   stage 1 and future load changes unknown = 0):
%     VI share of ESS power  Pv[i+1] = Pv[i]*exp(-kh*Tp)        (handover)
%     recovery power         Pr[i+1] = Pr[i]*ar + (1-ar)*u_rec    (30 s smoothing)
%     SOC                    SOC[i+1] = SOC[i] - Tp*Pe(Pv+Pr)/Epu (losses included)
%   Cost over the horizon:
%     J = sum_i [ w_soc*dz(SOC-0.5,0.1)^2 + w_lim*(limit violation)^2 + w_ess*(Pv+Pr)^2 ]
%         + w_kh*kh^2 + w_pr*u_rec^2
%   Every (kh, u_rec) pair is evaluated (move blocking: held over the horizon).
a_dis = 1;  a_ch = 1;

% recovery only when the frequency is calm (same rule as the fuzzy stage 2)
nL = min(max((fabs - S.f_small)/(S.f_big - S.f_small), 0), 1);
nS = 1 - nL;
pr_set = unique(S.pr_lev * S.prmax * nS);

ar  = exp(-S.Tp/S.tau_r);
Pv0 = Pess - prec_now;                 % VI share of the present ESS power
best = inf;  kh = S.kh_set(1);  prec = 0;
for kc = S.kh_set
    dk = exp(-kc*S.Tp);
    for u = pr_set
        Pv = Pv0;  Pr = prec_now;  s = soc;
        J  = S.w_kh*kc^2 + S.w_pr*u^2;
        for i = 1:S.Np
            Pv = Pv*dk;
            Pr = Pr*ar + (1 - ar)*u;
            Pt = Pv + Pr;
            if Pt > 0, pe = Pt/S.eta; else, pe = Pt*S.eta; end
            s  = s - S.Tp*pe/S.Epu;
            dev = max(abs(s - S.soc_ref) - S.soc_db, 0);
            lim = max(S.soc_lo - s, 0) + max(s - S.soc_hi, 0);
            J  = J + S.w_soc*dev^2 + S.w_lim*lim^2 + S.w_ess*Pt^2;
            if J >= best, break, end           % cannot win any more
        end
        if J < best
            best = J;  kh = kc;  prec = u;
        end
    end
end
end

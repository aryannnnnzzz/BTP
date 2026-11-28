function J = cost_smc(x, ctx)
%COST_SMC  Fitness of an SMC stage-1 candidate x = [Ks c Ksw phi Kvi Dvi].
%   Same structure as cost_stage1 (FOPI) so the two designs are comparable:
%   0) fairness: equivalent PI gains inside the paper's range (Kp, Ki <= 200)
%   1) numerical gate dt*G/(2H) <= stiff_max
%   2) robustness gates (zeta >= 0.10 @ 20 ms lag, >= 0.05 @ 50 ms lag, all
%      eigenvalues stable) for BOTH linear equivalents (inside / outside the
%      boundary layer) and for the handover gains stage 2 can apply
%   3) normalised ITAE + w_rocof*ITAE(RoCoF) + w_u*ISU over ctx.scen
C = vec2smc(x);
Le = smc_linear(C, 'eq');  Ll = smc_linear(C, 'low');

% 0) fairness: same gain range as the paper / the FOPI design
over = max(Le.Kp - ctx.kp_max, 0) + max(Le.Ki - ctx.ki_max, 0);
if over > 0, J = 300 + over; return, end

% 1) numerical resolution of the fixed-step simulator
G  = C.Kvi * Le.Kp / ctx.P.Tinv;
st = ctx.opt.dt * G / (2*ctx.P.H);
if st > ctx.stiff_max, J = 200 + 100*(st - ctx.stiff_max); return, end

% 2) robustness gates
viol = 0;  mrw = -inf;
gates = [ctx.Tm_robust, ctx.zeta_min; ctx.Tm_robust2, ctx.zeta_min2];
for Lc = {Le, Ll}
    for g = 1:size(gates, 1)
        for kh = ctx.kh_check
            [z, mr] = loop_margin(ctx.P, Lc{1}, 1.0, kh, gates(g,1), ctx.opt);
            mrw = max(mrw, mr);
            if ~(mr < ctx.max_re) || z < gates(g,2)
                viol = viol + max(gates(g,2) - z, 0) + 0.01;
            end
        end
    end
end
if viol > 0, J = 100 + 10*max(mrw, 0) + 100*viol; return, end

% 3) performance
J = 0;
for s = 1:numel(ctx.scen)
    out = sim_mg(ctx.P, C, [], ctx.scen{s}, ctx.opt);
    if out.unstable, J = 1e4; return, end
    r = ctx.ref(s);
    J = J + out.J.ITAE/r.ITAE + ctx.w_rocof*out.J.ITAE_rocof/r.ITAE_rocof + ctx.w_u*out.J.ISU/r.ISU;
end
J = J / numel(ctx.scen);
end

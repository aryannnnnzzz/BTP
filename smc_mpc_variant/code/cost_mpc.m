function J = cost_mpc(x, ctx)
%COST_MPC  Fitness of an MPC stage-2 candidate (log10 weights), stage 1 frozen.
%   Same scenarios and cost terms as cost_stage2 (fuzzy) for a fair comparison.
%   The robustness gates do not depend on the weights (the MPC can only pick
%   kh from a fixed set and keeps alpha = 1), so they are checked once in tune_mpc.
S = vec2mpc(x, ctx.S0);
J = 0;
for s = 1:numel(ctx.scen)
    out = sim_mg(ctx.P, ctx.C1, S, ctx.scen{s}, ctx.opt);
    if out.unstable, J = 1e4; return, end
    r = ctx.ref(s);
    Js = out.J.ITAE/r.ITAE + ctx.w_thr*out.J.throughput_pus/r.throughput_pus + ctx.w_soc*out.J.soc_viol;
    if out.J.socmin <= ctx.P.soc_hmin + 0.005 || out.J.socmax >= ctx.P.soc_hmax - 0.005
        Js = Js + ctx.w_bms;
    end
    J = J + Js;
end
J = J / numel(ctx.scen);
end

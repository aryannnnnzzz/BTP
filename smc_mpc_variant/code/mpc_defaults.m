function S = mpc_defaults(P)
%MPC_DEFAULTS  Settings of the MPC stage 2 (smc_mpc_variant).
%   Finite-control-set MPC: every Ts2 it evaluates every pair (kh, P_rec) from
%   the candidate sets below, predicts the SOC over Np*Tp seconds with a reduced
%   battery model, and applies the pair with the lowest predicted cost.
%   The weights w_* are tuned by tune_mpc.m (vec2mpc.m).
if nargin < 1, P = mg_params(); end
S.type    = 'mpc';
S.Ts2     = 0.5;      % MPC update period (s)
S.tau_a   = 2.0;      % smoothing of kh (and alpha) - same as the fuzzy stage 2
S.tau_r   = 30.0;     % smoothing of P_rec              - same as the fuzzy stage 2
S.Tp      = 2.0;      % prediction step (s)
S.Np      = 30;       % prediction horizon: 30 x 2 s = 60 s
S.kh_set  = [0.01 0.03 0.1 0.3 0.7 1.5];       % candidate handover gains (1/s)
S.kh_min  = S.kh_set(1);                       % initial value used by sim_mg
S.kh_max  = S.kh_set(end);
S.prmax   = 0.03;                              % recovery power limit (p.u.)
S.pr_lev  = [-1 -0.5 0 0.5 1];                 % candidate P_rec = pr_lev*prmax
S.f_small = 0.005;    % |df| below this: calm, full recovery allowed
S.f_big   = 0.05;     % |df| above this: emergency, no recovery
S.soc_ref = 0.5;      % SOC target
S.soc_db  = 0.1;      % dead band around the target (no cost inside 0.4-0.6)
S.soc_lo  = 0.1;      % soft SOC limits (heavy penalty outside)
S.soc_hi  = 0.9;
S.w_lim   = 100;      % weight of the soft-limit penalty (fixed)
S.Epu     = P.E_MWh*3600/P.Sbase;              % battery energy (p.u.*s)
S.eta     = P.eta;
% tuned weights (defaults; overwritten by tune_mpc.m)
S.w_soc   = 10;       % SOC deviation from the dead band
S.w_ess   = 1;        % battery power (wear)
S.w_kh    = 0.01;     % fast handover (thermal ramping / frequency disturbance)
S.w_pr    = 10;       % recovery power
% stage-1 gain scaling is not used by the MPC (kept at 1)
S.a_min = 1;  S.a_em = 1;  S.a_hi = 1;
end

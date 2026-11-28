# SMC stage 1 + MPC stage 2 – variant of the two-stage VI controller

Separate study. Nothing outside this folder was changed. Same plant, scenarios (I–IV, S5, S6, S7), battery/SOC/BMS model, metrics, optimizer (EO), gain range (paper Eq. 32) and robustness checks as the final FOPI + fuzzy design (`retune_stage1_paper_range_Kd0`).

## Run
```
matlab -batch "run_smc_mpc"
```
from this folder. Results go to `results_<date>/`. The run takes about 15 minutes.

## Stage 1 – sliding mode control (replaces the FOPI)
- Sliding surface (integral type): `s = e + c·∫e dt`, with `e = −Δf`.
- Reaching law with boundary layer (no chattering): `u1 = Ks·s + η·sat(s/φ)`, with `η = Ksw·φ`.
- Same virtual rotor + ESS block as the paper: `(Kvi·s + Dvi)/(1 + s·Tinv)`.
- Tuned: `Ks, c, Ksw, φ, Kvi, Dvi`. Equivalent PI gains must satisfy `Kp, Ki ≤ 200` and `Kvi, Dvi ≤ 5` (paper range).
- Stability is checked for both linear equivalents: inside the boundary layer (`Kp = Ks + Ksw`) and outside it (`Kp = Ks`).
- Files: `code/vec2smc.m`, `code/smc_linear.m`, `code/cost_smc.m`, `code/tune_smc.m`, and the SMC branch in `code/sim_mg.m`.

## Stage 2 – model predictive control (replaces the fuzzy scheduler)
- Finite-control-set MPC, run every 0.5 s. It tries every pair of handover gain `kh ∈ {0.01, 0.03, 0.1, 0.3, 0.7, 1.5}` and recovery power `P_rec ∈ {−0.03, −0.015, 0, 0.015, 0.03}` p.u.
- For each pair it predicts SOC over 60 s (30 steps of 2 s), using a reduced battery model: the handover decays the battery's VI share, P_rec has 30 s smoothing, and losses are included.
- Cost: `w_soc·(SOC deviation outside 0.4–0.6)² + 100·(outside 0.1–0.9)² + w_ess·P² + w_kh·kh² + w_pr·P_rec²`.
- Recovery is only allowed while the frequency is calm, the same rule as the fuzzy stage 2. Gain scaling α is not used (= 1).
- Tuned: the four weights (log scale), with the same cost and scenarios as the fuzzy stage 2.
- No toolbox needed. Files: `code/mpc_defaults.m`, `code/mpc_scheduler.m`, `code/vec2mpc.m`, `code/cost_mpc.m`, `code/tune_mpc.m`, and the MPC branch in `code/sim_mg.m`.

## Validation
`code/run_validation_smc_mpc.m`, `code/compare_paper_smc_mpc.m` and `code/stability_frozen_smc_mpc.m` compare five controllers:
- A: EO-FOPI (paper)
- O: OSTIT2F-FOPI (paper)
- F: FOPI + fuzzy, the previous final design (from `reference/`)
- C: SMC with a fixed handover
- D: SMC + MPC (this variant)

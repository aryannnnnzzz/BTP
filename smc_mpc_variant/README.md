# SMC stage 1 + MPC stage 2 – variant of the two-stage VI controller

Separate study. Nothing outside this folder was changed. Same plant, scenarios (I–IV, S5, S6, S7), battery/SOC/BMS model, metrics, optimizer (EO), gain range (paper Eq. 32) and robustness checks as the final FOPI + fuzzy design (`retune_stage1_paper_range_Kd0`).

## How to run (in this order)

Run everything **from this folder** (`smc_mpc_variant`).
- **Terminal:** `cd` into this folder, then use the commands below.
- **MATLAB desktop:** make this folder the current folder, then type only the name (e.g. `run_smc_mpc`).

You only ever run the three files at the top of this folder (`run_*.m`). Never run the files inside `code/` directly; the run files call them.

| Order | File to run | Command | What it does | Time | Output folder |
|---|---|---|---|---|---|
| **1** | `run_smc_mpc.m` | `matlab -batch "run_smc_mpc"` | **Full run.** Tunes stage 1 (SMC), then stage 2 (MPC), saves them as `stage1_smc.mat` and `stage2_mpc.mat`, then runs validation, the paper comparison and the stability map | ~15 min | `results_<date>/` |
| **2** | `run_smc_mpc_results.m` | `matlab -batch "run_smc_mpc_results"` | **Results only.** Reuses the tuned `stage1_smc.mat` + `stage2_mpc.mat` (no retuning) and makes the base paper vs SMC + MPC tables and figures | ~5 min | `results_<date>_vs_paper/` |
| **2b** | `show_all_smc_mpc.m` | type `show_all_smc_mpc` in the **MATLAB desktop** | **Same results as step 2, but shown as MATLAB figure windows** (all scenarios; nothing closed, no PNGs). Tables print in the Command Window | ~5 min | none (on screen) |
| **3** | `run_peak_zoom.m` | `matlab -batch "run_peak_zoom"` | **Optional.** Zoomed close-up images of the frequency peaks after every step (2 s and 100 ms windows), with peak values marked, for the base paper vs SMC + MPC | ~5–10 min | `results_<date>_peak_zoom/` |

**Notes:**
- **Step 1 is only needed once.** It has already been run, so `stage1_smc.mat` and `stage2_mpc.mat` exist. To just get the results again, start at step 2.
- **Steps 2 and 3 need the two `.mat` files from step 1.** If they're missing, run step 1 first.
- **Rerunning step 1 retunes the controller** and overwrites `stage1_smc.mat` and `stage2_mpc.mat`. Copies of each run's versions stay in its results folder.
- **Every run makes a new time-stamped results folder** and never deletes older ones. Figures are saved as `.png` there; they are not shown on screen.

**Results already produced:**
- `results_20261128_1832/`: step 1 (tuning + first five-controller comparison)
- `results_20261128_1909_vs_paper/`: step 2 (base paper vs SMC + MPC); **use this one**
- `results_20261129_0029_peak_zoom/`: step 3, **incomplete** (that run was stopped part-way); rerun step 3 to get the full set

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
`code/run_validation_smc_mpc.m`, `code/compare_paper_smc_mpc.m` and `code/stability_frozen_smc_mpc.m` compare the base paper with SMC + MPC:
- A: EO-FOPI (paper)
- O: OSTIT2F-FOPI (paper)
- D: SMC + MPC (proposed)

To regenerate these results from the already-tuned controller, without retuning, run `matlab -batch "run_smc_mpc_results"`. The output goes to `results_<date>_vs_paper/`.

- **Current results:** `results_20261128_1909_vs_paper/`.
- **Earlier five-controller run:** `results_20261128_1832/`. It also compared the previous FOPI + fuzzy design and SMC with a fixed handover. Its scripts are kept in `code_backup_with_fuzzy_row/`.

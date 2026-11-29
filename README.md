# Two-stage SOC-aware virtual inertia controller – project guide

This is a MATLAB project for a B.Tech study. It compares a two-stage virtual inertia (VI) controller with the OSTIT2F-FOPI controller of the base paper (Sajadinia, *Journal of Energy Storage* 84, 2024, 110791).

This file explains **which folder is what, what to run, in which order, and where the results go.**

---

## 1. Requirements

- **MATLAB:** R2024b was used; R2016b or newer should work. No Control, Fuzzy, MPC or FOMCON toolbox is needed.
- **Parallel Computing Toolbox (optional):** used automatically if installed and makes tuning about 5× faster. Without it, everything still runs, just slower.
- **For the reports only:** Google Chrome (to rebuild PDFs) and Python 3 (to rebuild the Word files). No extra Python packages are needed.

---

## 2. Which folder is what

| Folder | What it is | Status |
|---|---|---|
| **`retune_stage1_paper_range_Kd0/`** | **FINAL proposed controller:** FOPI stage 1 (paper's structure and gain range, K_D = 0) + Sugeno fuzzy SOC scheduler stage 2 | **Use this one** |
| `smc_mpc_variant/` | Alternative design: sliding-mode control stage 1 + MPC stage 2, compared with the base paper | Separate study |
| `retune_stage1_paper_range/` | Design study: FOPI stage 1 in the paper's gain range *with* a derivative term (K_D ≤ 20) | Supporting study |
| `vi_two_stage_update/` + `run_all.m` (this folder) | Original pipeline used for runs 1–4; run 4 = unrestricted gains | Development history |
| `results_20261119_1549/` | Run 4 results (unrestricted gain range) | Development history |
| `results_20261113_1440-old/`, `results_20261113_1447 old/`, `results_20261113_1456/` | Runs 1–3 (older model with a 10 ms derivative filter; superseded) | Old, do not quote |
| `vi_two_stage_update_backup_run1/2/3/` | Copies of the scripts as they were before runs 2, 3 and 4 | Backups |
| `report/` | Reports (PDF and Word), their HTML sources, figures and tools | Documents |

> **Which results to quote:** the final controller's results are in
> `retune_stage1_paper_range_Kd0/results_20261119_1735_stage2_retuned/`.
> The SMC + MPC results are in `smc_mpc_variant/results_20261128_1909_vs_paper/`.

---

## 3. How to run anything

Every study folder is **self-contained**: its `code/` subfolder has every function it needs. You only have to make the study folder MATLAB's current folder and call its run script.

**From a terminal** (PowerShell or Command Prompt):
```
cd "C:\Users\aryan\Downloads\matlab project\<study folder>"
matlab -batch "<run script name>"
```

**From the MATLAB desktop:** go to the study folder (Current Folder panel, or `cd`), then type the run script's name in the Command Window, e.g. `run_retune`.

Each run:
- **creates a new time-stamped folder** `results_<date>_<time>/` with `log.txt` (everything printed), all figures as `.png`, the result tables as `.csv`, and the tuned controller as `.mat`;
- **never deletes or overwrites an older results folder;**
- **does overwrite the working files at the top of that study folder** (`stage1_*.mat`, `stage2_*.mat`, `*.csv`). Copies of these are always inside the results folder too.

Figures are not shown on screen during a run; they are saved as `.png` in the results folder.

---

## 4. Final controller – `retune_stage1_paper_range_Kd0/`

**Run in this order.** Step 2 uses the stage 1 that step 1 saves.

| Step | Command | What it does | Time* |
|---|---|---|---|
| 1 | `matlab -batch "run_retune"` | Tunes **stage 1** (FOPI, paper gain range, K_D = 0) with the Equilibrium Optimizer. It then runs validation and the paper comparison with the run-4 stage 2 as a placeholder, and checks whether that stage 2 still passes its stability requirements. | ~12 min |
| 2 | `matlab -batch "run_stage2_retune"` | Keeps that stage 1 and **retunes stage 2** (the Sugeno fuzzy scheduler). It then runs the full validation (scenarios I–IV, S5, S6, S7, ±20 % parameters, measurement lag, ESS speed), the base-paper comparison and the frozen-gain stability map. | ~12 min |

\*With the Parallel Computing Toolbox (6 workers). Without it, expect several times longer.

**Outputs:**
- step 1 → `results_<date>/`
- step 2 → `results_<date>_stage2_retuned/` ← **the final results**

**Key files in its `code/`:**
- `sim_mg.m`: microgrid simulator
- `mg_linearize.m`: small-signal model for the stability checks
- `soc_scheduler.m`: stage 2 (Sugeno fuzzy)
- `tune_stage1.m`, `tune_stage2.m`, `cost_stage1.m`, `cost_stage2.m`: tuning
- `run_validation.m`, `compare_paper.m`, `stability_frozen.m`: results
- `ctrl_presets.m` + `it2flc_gains.m`: the paper's EO-FOPI and OSTIT2F-FOPI

---

## 5. SMC + MPC alternative – `smc_mpc_variant/`

**Use one of the two commands:**

| Command | What it does | Time* |
|---|---|---|
| `matlab -batch "run_smc_mpc"` | **Full run:** tunes the SMC stage 1, then the MPC stage-2 weights, then runs validation, the paper comparison and the stability map | ~15 min |
| `matlab -batch "run_smc_mpc_results"` | **Results only:** reuses the already-tuned controller (`stage1_smc.mat`, `stage2_mpc.mat`) and re-runs only validation, the paper comparison and the stability map (base paper vs SMC + MPC) | ~5 min |

**Outputs:**
- full run → `results_<date>/`
- results-only run → `results_<date>_vs_paper/`

The design is described in `smc_mpc_variant/README.md`.

---

## 6. Supporting study – `retune_stage1_paper_range/`

| Command | What it does | Time* |
|---|---|---|
| `matlab -batch "run_retune"` | Tunes stage 1 in the paper's gain range **with** a derivative term (K_D ≤ 20), reuses the run-4 stage 2, and validates | ~12 min |

This study shows how much of the improvement comes from the derivative term.

---

## 7. Original pipeline (runs 1–4) – this folder

**Only needed to reproduce the development history.** This pipeline is not self-contained: it needs the helper functions of the original package, which live outside this folder. From the MATLAB desktop, with this folder as the current folder:

```matlab
addpath('C:\Users\aryan\Downloads\files (3)\vi_two_stage\vi_two_stage');   % helper functions (add first)
addpath(fullfile(pwd, 'vi_two_stage_update'));                             % updated scripts (take precedence)
run_all
```

It reproduces run 4 (unrestricted gain range) and writes a new `results_<date>/` folder. It also **overwrites** `stage1_result.mat`, `stage2_result.mat`, `validation_results.csv` and `paper_comparison.csv` in this folder; copies of the run-4 versions are in `results_20261119_1549/`.

---

## 8. Reports – `report/`

| File | Content |
|---|---|
| `Two_Stage_VI_Controller_Report.pdf` | Full report (23 pages): every variable and constant, all results, merits and demerits |
| `Two_Stage_VI_Controller_Report_Short.pdf` / `.docx` | Short report (4–5 pages): controller description, working, block diagrams, results |
| `Stage2_Sugeno_Fuzzy_Scheduler_Report.docx` | Detailed explanation of stage 2 (the Sugeno fuzzy scheduler) |

**Sources:**
- `report.html` → full PDF
- `report_short.html` → short PDF
- `word_short.html`, `word_stage2.html` → Word files
- `figures/` → all images used

These reports describe the **final FOPI + fuzzy controller**. The SMC + MPC study is not in them yet.

**To rebuild after editing a source** (run from the `report/` folder):

```
"C:\Program Files\Google\Chrome\Application\chrome.exe" --headless=new --no-pdf-header-footer --print-to-pdf="Two_Stage_VI_Controller_Report.pdf" "file:///C:/Users/aryan/Downloads/matlab%20project/report/report.html"
```
For the short PDF, use `report_short.html` and `Two_Stage_VI_Controller_Report_Short.pdf` in the same command.

To rebuild both Word files from `word_short.html` and `word_stage2.html`:
```
python tools\html2docx.py .
```

The Word files can be edited directly in Word. Note that Microsoft Office on this PC is not activated, so desktop Word opens files read-only. You can edit them in Word online or Google Docs instead.

---

## 9. Quick reference: run order

```
FINAL CONTROLLER        retune_stage1_paper_range_Kd0\   1) run_retune   2) run_stage2_retune
SMC + MPC ALTERNATIVE   smc_mpc_variant\                 run_smc_mpc   (or run_smc_mpc_results)
DERIVATIVE-TERM STUDY   retune_stage1_paper_range\       run_retune
DEVELOPMENT HISTORY     (this folder)                    addpath x2, then run_all
```

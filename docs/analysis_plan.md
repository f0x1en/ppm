# Analysis plan for real tacrolimus records (pre-specified)

Written 2026-12-01, before any real per-patient data was seen. Any later change is recorded at the bottom with its date and reason. Analyses not listed here are reported as exploratory.

## Question

On real patients, does any per-patient dosing rule predict the next tacrolimus trough better than assuming the trough stays the same?

## Data

- One row per patient per day: patient code, day, total daily dose (mg), morning trough (ng/mL); format in `outreach/data_template.csv`.
- Sources: a transplant unit's de-identified export, or MIMIC-IV via `scripts/mimic_to_template.py` (eMAR doses only; `--orders` is not used for results).
- Each patient is analysed up to the first day with a missing dose or a gap in days. Days without a measured trough are not predicted.
- No exclusion by trough value or by outcome.

## Rules compared (fixed; code in `scripts/analyse_unit_data.R`)

| Rule | Prediction of the next trough |
|---|---|
| `same` (baseline) | last measured trough |
| `proportional` | last trough x new dose / last dose (CURATE.AI linear variant, Khong 2025) |
| `linear2` | line through the last 2 pairs with different doses (CURATE.AI, Tan 2023) |
| `quadratic` | quadratic fit to all pairs, needs 3 different doses (CURATE.AI quadratic) |
| `bayes` | MAP estimate with the Bai 2024 population model (posologyr), full dose history |

No rule is tuned on the data. The Bayesian prior stays the published one.

## Primary outcome

RMSE of the next-trough prediction (observed - predicted, ng/mL), on the days where all 5 rules give a prediction ("common days").

For each rule: RMSE minus the RMSE of `same`, with a 95% CI from 2000 bootstrap resamples of patients (seed 1).
- **Beats baseline**: whole CI below 0.
- **Worse than baseline**: whole CI above 0.
- Otherwise: **not distinguishable**.

## Secondary outcomes (reported, no verdict)

- Mean error (bias), mean absolute error, % of predictions within -1.5 to +2 ng/mL (Tan 2023's band).
- Days on which each rule can predict at all (`quadratic` and `linear2` need dose changes).
- Under usual care: % of troughs in, below and above the target range, and % more than 2 ng/mL outside it.

## What a result would mean

- `proportional`, `linear2` or `quadratic` not beating `same` means the CURATE.AI prediction step adds nothing measurable on these patients.
- `bayes` beating the others supports model-informed dosing over per-patient curve fitting.
- This is prediction accuracy only. It says nothing about rejection, toxicity or survival.

## Known limits (stated before seeing data)

- Retrospective: doses were chosen by clinicians, so dose changes follow troughs (confounding by indication). Prediction accuracy is still valid; "what if" dosing is not estimated.
- MIMIC-IV: mixed adult inpatients at one hospital, not a transplant registry. Day 1 = first dose of the admission. Targets vary.
- The Bayesian prior is an adult liver-transplant model; a mismatch with the population works against `bayes`.
- The MAP fit is not fully stable early on: on the demo, running in parallel moved 3 of 249 Bayesian predictions by up to 0.94 ng/mL (different optimum), with no change in the summary to 2 decimals. Results are reported from one run with the committed code.

## Changes after data were seen

- 2026-12-01, before any planned dataset: with fewer than 10 patients no verdict is given ("too few patients"); the CI is still printed. Reason: first run on 2 published case series showed a patient bootstrap with 2 patients is meaningless. Also, `proportional` gives no prediction after a 0 mg day (it divided by zero).

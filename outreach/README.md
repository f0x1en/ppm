# Data request kit: test tacrolimus dosing rules on a unit's own records

For a transplant unit that is willing to check, on its own past patients, whether simple per-patient dosing rules predict the next tacrolimus trough better than "keep the dose and expect the same level".

| File | What it is |
|---|---|
| `proposal.md` | one page for the unit |
| `data_template.csv` | the only data needed: 4 columns, one row per patient per day |
| `ethics.md` | what the unit would need from its ethics committee |
| `../scripts/analyse_unit_data.R` | the analysis; runs on the unit's own computer |
| `demo_data.csv`, `demo_report/` | the same analysis run on 30 virtual patients, to show what the unit gets back |

## Data format

| Column | Meaning |
|---|---|
| `patient_id` | any code that is not the record number (P001, P002, ...) |
| `day` | day after transplant (1, 2, 3, ...; no gaps) |
| `dose_mg` | total tacrolimus given that day, in mg (twice-daily doses added up) |
| `trough_ng_ml` | trough measured that morning before the first dose; empty if not measured |

No names, dates, record numbers or dates of birth. The first weeks after transplant are enough.

## Run it

```sh
R_LIBS_USER=~/R/library Rscript scripts/analyse_unit_data.R outreach/demo_data.csv outreach/demo_report      # target 8-10 ng/mL
Rscript scripts/analyse_unit_data.R unit_data.csv unit_report 6 8                                              # other target range
```

Needs R with `posologyr` (CRAN). About 1 second per patient-day (the Bayesian fits).

## The demo (virtual patients, not real ones)

`demo_data.csv`: 30 virtual patients from `data/tacrolimus_sim.csv` (scenario `calibrated`, dosed by the proportional rule; see `dosing/calibration.ipynb`). So "usual care" in the demo report is the proportional rule, not real care.
The virtual patients are drawn from the same population model that the `bayes` rule uses, so `bayes` is favoured by construction. Only real records can show whether it wins.

![Prediction error on virtual patients](../figures/unit_demo_prediction_error.png)

Demo result (120 days where every rule could predict):

| Rule | RMSE (ng/mL) | RMSE minus `same` (95% CI by patient) | Verdict | % within -1.5/+2 |
|---|---|---|---|---|
| same (do nothing) | 2.00 | - | baseline | 61.7 |
| proportional (CURATE.AI linear, Khong 2025) | 2.09 | 0.09 (-0.33 to 0.73) | not distinguishable | 73.3 |
| linear2 (CURATE.AI 2-point line, Tan 2023) | 7.75 | 5.75 (0.91 to 12.42) | worse | 53.3 |
| quadratic (CURATE.AI) | 3.07 | 1.07 (0.02 to 2.55) | worse | 65.0 |
| bayes (posologyr, Bai 2024 model) | 1.61 | -0.39 (-0.54 to -0.18) | beats baseline | 80.0 |

Verdict rules are fixed in advance in `docs/analysis_plan.md`.

The 2-point line from Tan 2023 is the worst predictor here, worse than doing nothing: when the two doses are close, the line's slope is mostly measurement noise. Tan 2023 reported 47% of predictions within the band on real children; the demo gives 53%.

## Same analysis on MIMIC-IV (no hospital needed)

MIMIC-IV (PhysioNet, credentialed: free after the CITI course and a data use agreement) has tacrolimus troughs and charted administrations.

```sh
.venv/bin/python scripts/mimic_to_template.py <mimic-iv>/hosp mimic.csv      # keep mimic.csv local: licence forbids sharing
R_LIBS_USER=~/R/library Rscript scripts/analyse_unit_data.R mimic.csv mimic_report 5 10
```

Doses come from eMAR (given doses). Tested on the open MIMIC-IV demo: its one tacrolimus patient predates eMAR, so the converter finds 0 admissions by default. With `--orders` it uses prescription orders instead, and those give implausible doses (overlapping orders), so `--orders` is only a pipeline test. MIMIC is not a transplant registry: day 1 is the first tacrolimus dose of the admission, not the transplant day, and target ranges vary (the demo lab comment says 5-20 early post-transplant).

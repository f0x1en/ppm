# Data request kit: test tacrolimus dosing rules on a unit's own records

For a transplant unit that is willing to check, on its own past patients, whether simple per-patient dosing rules predict the next tacrolimus trough better than "keep the dose and expect the same level".

| File | What it is |
|---|---|
| `proposal.md`, `proposal_fa.md` | one page for the unit (English, Persian) |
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

Demo result (120 days where every rule could predict):

| Rule | RMSE (ng/mL) | % within -1.5/+2 |
|---|---|---|
| same (do nothing) | 2.00 | 61.7 |
| proportional (CURATE.AI linear, Khong 2025) | 2.09 | 73.3 |
| linear2 (CURATE.AI 2-point line, Tan 2023) | 7.75 | 53.3 |
| quadratic (CURATE.AI) | 3.07 | 65.0 |
| bayes (posologyr, Bai 2024 model) | 1.61 | 80.0 |

The 2-point line from Tan 2023 is the worst predictor here, worse than doing nothing: when the two doses are close, the line's slope is mostly measurement noise. Tan 2023 reported 47% of predictions within the band on real children; the demo gives 53%.

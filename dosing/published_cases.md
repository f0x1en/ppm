# Dosing rules on real patients from published case reports

Search 2026-12-01 (Europe PMC, open-access case reports whose tables contain tacrolimus trough by day): 43 hits, 8 read. Only 2 give doses and troughs on consecutive days; the rest have gaps, no doses, or summary values only. Data with a source for every row: `data/published_cases_tacrolimus.csv`. Run:

```sh
R_LIBS_USER=~/R/library Rscript scripts/analyse_unit_data.R data/published_cases_tacrolimus.csv dosing/published_cases_report 5 7
```

Two patients cannot give a verdict (the pre-specified minimum is 10). This is an anecdote that shows the method on real data.

## Liver transplant, days 3-22 (PMC11375944, CC BY)

![liver case](../figures/published_case_liver.png)

| Rule | Predictions | RMSE (ng/mL) |
|---|---|---|
| same (last trough) | 17 | 2.04 |
| quadratic | 16 | 2.47 |
| linear2 (Tan 2023) | 17 | 3.51 |
| proportional (Khong 2025) | 16 | 4.00 |
| bayes (Bai 2024 prior) | 17 | 7.13 |

- Doing nothing ("same") predicted best. Every CURATE.AI variant did worse.
- The Bayesian rule was worst, the opposite of the virtual-patient result. It fitted a low clearance from days 4-10, then predicted 18-24 ng/mL when the dose went up to 6-7 mg; the real trough stayed near 9. The paper itself reports this patient's clearance rising (estimated CL/F 23 to 36 L/h) as haemoglobin and bilirubin recovered. A fit that weighs all past days equally cannot follow a drifting patient; rules that lean on the latest trough can. The `drift` scenario in `dosing/tacrolimus_rules_sim.ipynb` showed the same direction.
- Reading choices: "1/hold p.m. dose" read as 1 mg, "Hold 2 doses" as 0 mg.

## Kidney transplant with a nirmatrelvir/ritonavir interaction (PMC9272856)

Troughs rose from 13.6 to 92.4 ng/mL within 2 days of the interacting drug. Every rule failed (RMSE 31-50 ng/mL on 3-4 predictions): no rule based on past troughs can foresee a new interacting drug. Kept as a reminder that real records contain such days; the quadratic made no prediction.

## What this changes

Nothing is decided by 2 patients. But the one clean real series already shows that the virtual-patient ranking (Bayesian best) depends on the virtual patients sharing the Bayesian model's assumptions. Real records are needed; see `outreach/`.

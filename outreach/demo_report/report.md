# Tacrolimus dosing rules on this unit's records

Patients: 30. Days with a dose: 339. Troughs: 309. Target range used: 8-10 ng/mL.

## How often troughs were in range under usual care

- In range: 26.5% of troughs. Below: 54.4%. Above: 19.1%.
- More than 2 ng/mL outside the range: 37.9%.

## How well each rule predicts the next trough

Compared on the 120 days where every rule could make a prediction. Error = observed - predicted. 'Acceptable' = error from -1.5 to +2 ng/mL (Tan 2023).

| Rule | Days it could predict | Mean error | RMSE | Mean abs. error | % acceptable | RMSE minus `same` (95% CI by patient) | Verdict |
|---|---|---|---|---|---|---|---|
| same | 249 | -0.04 | 2.00 | 1.58 | 61.67 |  0.00 ( 0.00 to  0.00) | baseline |
| proportional | 249 |  0.54 | 2.09 | 1.46 | 73.33 |  0.09 (-0.33 to  0.73) | not distinguishable |
| linear2 | 187 | -0.26 | 7.75 | 3.02 | 53.33 |  5.75 ( 0.91 to 12.42) | worse than baseline |
| quadratic | 120 |  1.00 | 3.07 | 1.92 | 65.00 |  1.07 ( 0.02 to  2.55) | worse than baseline |
| bayes | 249 |  0.51 | 1.61 | 1.18 | 80.00 | -0.39 (-0.54 to -0.18) | beats baseline |

CI: 17 patients resampled with replacement, 2000 times. 'Beats baseline' = whole CI below 0 (pre-specified in docs/analysis_plan.md).

![prediction error](prediction_error.png)

Rules: `same` = next trough equals the last one (do-nothing baseline); `proportional` = trough scales with dose (CURATE.AI linear variant, Khong 2025);
`linear2` = line through the last 2 different doses (CURATE.AI, Tan 2023); `quadratic` = CURATE.AI quadratic, needs 3 different doses;
`bayes` = Bayesian estimate with a published population model (Bai 2024, posologyr).

A rule that cannot beat `same` adds nothing for that unit.

# Tacrolimus dosing rules on this unit's records

Patients: 2. Days with a dose: 29. Troughs: 26. Target range used: 5-7 ng/mL.

## How often troughs were in range under usual care

- In range: 19.2% of troughs. Below: 11.5%. Above: 69.2%.
- More than 2 ng/mL outside the range: 42.3%.

## How well each rule predicts the next trough

Compared on the 15 days where every rule could make a prediction. Error = observed - predicted. 'Acceptable' = error from -1.5 to +2 ng/mL (Tan 2023).

| Rule | Days it could predict | Mean error | RMSE | Mean abs. error | % acceptable | RMSE minus `same` (95% CI by patient) | Verdict |
|---|---|---|---|---|---|---|---|
| same | 21 | -0.19 | 2.14 | 1.76 | 53.33 | 0.00 (0.00 to 0.00) | baseline |
| proportional | 20 | -0.53 | 4.13 | 3.45 | 26.67 | 1.99 (1.99 to 1.99) | too few patients |
| linear2 | 20 | -0.78 | 3.73 | 2.52 | 66.67 | 1.60 (1.60 to 1.60) | too few patients |
| quadratic | 16 | -1.17 | 2.47 | 1.70 | 46.67 | 0.34 (0.34 to 0.34) | too few patients |
| bayes | 21 | -4.70 | 7.56 | 5.84 | 20.00 | 5.43 (5.43 to 5.43) | too few patients |

CI: 1 patients resampled with replacement, 2000 times. 'Beats baseline' = whole CI below 0 (pre-specified in docs/analysis_plan.md).

![prediction error](prediction_error.png)

Rules: `same` = next trough equals the last one (do-nothing baseline); `proportional` = trough scales with dose (CURATE.AI linear variant, Khong 2025);
`linear2` = line through the last 2 different doses (CURATE.AI, Tan 2023); `quadratic` = CURATE.AI quadratic, needs 3 different doses;
`bayes` = Bayesian estimate with a published population model (Bai 2024, posologyr).

A rule that cannot beat `same` adds nothing for that unit.

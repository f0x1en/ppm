# Ethics and data protection (for the unit)

This is a retrospective review of routine records. Rules differ by country and hospital; the unit's ethics committee decides. Usually needed:

1. **Ethics committee approval or a waiver** for a retrospective study of de-identified data (often an expedited review). In Iran: the hospital's or university's ethics committee registered with the National Committee for Ethics in Biomedical Research (ethics.research.ac.ir).
2. **Waiver of individual consent**, which is usually granted for de-identified retrospective data with minimal risk.
3. **De-identification inside the unit** before anything is shared: patient codes instead of record numbers, day after transplant instead of dates, no names or birth dates. The 4-column template contains nothing else.
4. **Option to keep the data inside the unit**: staff run `scripts/analyse_unit_data.R` themselves and share only `summary.csv` and `report.md`.

What the request should state: purpose (compare prediction accuracy of published dosing rules), data fields (the 4 template columns), number of patients and period, who sees the data, where it is stored, when it is deleted, and that no patient is contacted or treated differently.

Nothing in this repository ever contains identifiable patient data.

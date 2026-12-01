# Proposal: which tacrolimus dosing rule predicts your patients best?

**Question.** After transplant, the next dose is set from the last trough. Several published rules claim to do this better than clinical judgement, among them CURATE.AI (National University of Singapore). Their evidence comes from the developers' own data, which are not public. Tested on your unit's past records, which rule predicts tomorrow's trough best?

**What is compared.** For each past day, each rule predicts the next morning's trough from the patient's earlier doses and troughs and the dose actually given. The prediction is checked against the trough actually measured.

1. Same as last trough (baseline: "nothing changes")
2. Proportional: trough scales with dose (the rule used in the only randomized CURATE.AI trial, Khong 2025)
3. CURATE.AI 2-point line (as in the paediatric study, Tan 2023)
4. CURATE.AI quadratic
5. Bayesian dosing with a published population model (open tool `posologyr`)

**What you get.** A short report for your unit: how often troughs were in, below and above range; how well each rule predicted your patients; and whether any rule beats the "nothing changes" baseline. Example on virtual patients: `outreach/demo_report/report.md`.

**What is needed.** One spreadsheet: patient code, day after transplant, total daily tacrolimus dose, morning trough (`outreach/data_template.csv`). No names, dates or record numbers. 20 or more patients, first 2-4 weeks after transplant.

**Privacy.** The analysis is a script that runs on your own computer. If you prefer, the data never leave the unit and only the summary tables are shared. Everything is open: code and methods at github.com/f0x1en/ppm.

**What this can and cannot show.** It shows how well each rule predicts troughs in your patients. It does not show clinical outcomes (rejection, toxicity); that needs a prospective trial. No patient is dosed by any rule.

**Effort for the unit.** One data export plus ethics committee approval or a waiver for a retrospective de-identified review (`outreach/ethics.md`).

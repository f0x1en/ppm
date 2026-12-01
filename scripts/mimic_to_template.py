"""Convert MIMIC-IV (hosp module) tacrolimus records to the outreach/data_template.csv format.

Usage: .venv/bin/python scripts/mimic_to_template.py <mimic hosp dir> <out.csv> [--orders]

One series per hospital admission with oral tacrolimus. Day 1 = calendar day of the first dose in that admission.
- dose_mg: oral tacrolimus given that calendar day. Source `emar` = administrations charted as given (emar + emar_detail),
  Only with --orders, admissions without eMAR also get `orders` = prescriptions active that day (dose x doses per 24 h).
  Orders overlap when one replaces another: on the MIMIC-IV demo patient they give 8-9 mg/day, then 1 mg/day with an
  unchanged trough. Use `orders` only to test the pipeline, not to judge dosing rules.
- trough_ng_ml: lab itemid 50986 ("tacroFK", whole blood) drawn that day before noon; first one if several.
MIMIC-IV is under the PhysioNet credentialed licence: keep the output local, never commit it.
"""
import sys
from pathlib import Path

import pandas as pd

TACRO_LAB = 50986


def read(d, name, **kw):
    return pd.read_csv(Path(d) / f"{name}.csv.gz", low_memory=False, **kw)


def oral(route):
    return ~route.fillna("").str.upper().str.contains("IV")


def main(hosp, out, orders=False):
    adm = read(hosp, "admissions", usecols=["subject_id", "hadm_id", "admittime", "dischtime"], parse_dates=["admittime", "dischtime"])
    emar = read(hosp, "emar", usecols=["subject_id", "hadm_id", "emar_id", "charttime", "medication", "event_txt"], parse_dates=["charttime"])
    emar = emar[emar.medication.str.contains("tacrolimus", case=False, na=False) & (emar.event_txt == "Administered")]
    det = read(hosp, "emar_detail", usecols=["emar_id", "dose_given", "dose_given_unit", "route"])
    det = det[det.emar_id.isin(emar.emar_id)]
    det["dose"] = pd.to_numeric(det.dose_given, errors="coerce")
    det = det[(det.dose_given_unit.str.lower() == "mg") & oral(det.route)].groupby("emar_id").dose.sum()
    given = emar.join(det, on="emar_id", how="inner").dropna(subset=["hadm_id", "dose"])
    given = given.assign(date=given.charttime.dt.normalize(), source="emar")[["subject_id", "hadm_id", "date", "dose", "source"]]

    rx = read(hosp, "prescriptions", usecols=["subject_id", "hadm_id", "starttime", "stoptime", "drug", "dose_val_rx",
                                              "dose_unit_rx", "doses_per_24_hrs", "route"], parse_dates=["starttime", "stoptime"])
    rx = rx[rx.drug.str.contains("tacrolimus", case=False, na=False) & (rx.dose_unit_rx.str.lower() == "mg") & oral(rx.route)
            & ~rx.hadm_id.isin(given.hadm_id) & (rx.stoptime > rx.starttime)]
    rx = rx.assign(daily=pd.to_numeric(rx.dose_val_rx, errors="coerce") * rx.doses_per_24_hrs).dropna(subset=["daily"])
    rows = [(r.subject_id, r.hadm_id, day, r.daily) for r in rx.itertuples()
            for day in pd.date_range(r.starttime.normalize(), r.stoptime.normalize(), freq="D")]
    ordered = pd.DataFrame(rows, columns=["subject_id", "hadm_id", "date", "dose"]).assign(source="orders")
    ordered = ordered[ordered.dose > 0] if orders else ordered.iloc[0:0]
    doses = pd.concat([f for f in (given, ordered) if len(f)] or [given]).groupby(["subject_id", "hadm_id", "date", "source"], as_index=False).dose.sum()

    lab = read(hosp, "labevents", usecols=["subject_id", "itemid", "charttime", "valuenum"], parse_dates=["charttime"])
    lab = lab[(lab.itemid == TACRO_LAB) & (lab.charttime.dt.hour < 12)].dropna(subset=["valuenum"]).sort_values("charttime")
    lab = lab.merge(adm, on="subject_id")                       # labs often lack hadm_id: match by admission window
    lab = lab[(lab.charttime >= lab.admittime) & (lab.charttime <= lab.dischtime)]
    lab = lab.assign(date=lab.charttime.dt.normalize()).groupby(["subject_id", "hadm_id", "date"], as_index=False).valuenum.first()

    res = []
    for (s, h), g in doses.groupby(["subject_id", "hadm_id"]):
        days = pd.date_range(g.date.min(), g.date.max(), freq="D")
        t = pd.DataFrame({"date": days}).merge(g[["date", "dose", "source"]], on="date", how="left")
        t = t.merge(lab[(lab.subject_id == s) & (lab.hadm_id == h)][["date", "valuenum"]], on="date", how="left")
        res.append(pd.DataFrame({"patient_id": f"{s}_{int(h)}", "day": range(1, len(t) + 1), "dose_mg": t.dose,
                                 "trough_ng_ml": t.valuenum, "dose_source": g.source.iloc[0]}))
    out_df = pd.concat(res) if res else pd.DataFrame(columns=["patient_id", "day", "dose_mg", "trough_ng_ml", "dose_source"])
    out_df.to_csv(out, index=False)
    n = out_df.groupby("patient_id").agg(days=("day", "size"), troughs=("trough_ng_ml", "count"), src=("dose_source", "first"))
    print(f"{len(n)} admissions, {int(n.days.sum())} days, {int(n.troughs.sum())} morning troughs; by dose source: {n.src.value_counts().to_dict()}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], "--orders" in sys.argv[3:])

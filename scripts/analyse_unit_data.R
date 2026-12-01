# Test per-patient tacrolimus dosing rules on a unit's own records (retrospective, de-identified).
# For every day, each rule predicts the next morning's trough from the patient's earlier data and the dose actually given.
# The prediction is compared with the trough actually measured. Nothing is "projected": no rule is assumed to be right.
# Input: CSV in the format of outreach/data_template.csv (one row per patient per day):
#   patient_id, day, dose_mg (total tacrolimus given that day, split in 2 doses 12 h apart),
#   trough_ng_ml (measured that morning, before that day's first dose; empty if not measured)
# Usage: R_LIBS_USER=~/R/library Rscript scripts/analyse_unit_data.R <data.csv> <out_dir> [target_low target_high]
# Output in <out_dir>: predictions.csv (one row per rule and day), summary.csv, report.md, prediction_error.png.
# Rules (predict next trough O[n+1] after dose D[n+1]; pair n = dose of day n, trough the next morning):
#   same       : O[n]                                  (do-nothing baseline: the trough will not change)
#   proportional: O[n] * D[n+1] / D[n]                 (CURATE.AI linear variant as in the Khong 2025 trial)
#   linear2    : straight line through the last 2 pairs with different doses (CURATE.AI as in Tan 2023)
#   quadratic  : quadratic fit to all pairs so far, needs 3 different doses (CURATE.AI quadratic)
#   bayes      : Bayesian MAP with a published population model (Bai 2024 prior, posologyr), full dose history
# Error = observed - predicted (sign as in Tan 2023). Acceptable band -1.5 to +2 ng/mL as in Tan 2023.
suppressMessages(library(posologyr)); rxode2::setRxThreads(1L)
args <- commandArgs(TRUE); IN <- args[1]; OUT <- args[2]
LO <- if (length(args) >= 4) as.numeric(args[3]) else 8; HI <- if (length(args) >= 4) as.numeric(args[4]) else 10
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
TAU <- 12; CL <- 37.6; V <- 1710; KA <- 0.352            # Bai et al., Front Pharmacol 2024, Table 3 (as scripts/sim_tacrolimus.R)
prior <- function() {
  ini({
    THETA_Cl <- 37.6; THETA_Vc <- 1710; THETA_Ka <- 0.352
    ETA_Cl + ETA_Vc ~ c(0.443556, 0.226, 1.5876)
    ETA_Ka ~ 5.5696
    add.sd <- 0.355; prop.sd <- 0.356
  })
  model({
    Cl <- THETA_Cl * exp(ETA_Cl); Vc <- THETA_Vc * exp(ETA_Vc); Ka <- THETA_Ka * exp(ETA_Ka)
    K20 <- Cl / Vc; Cc <- centr / Vc
    d/dt(depot) = -Ka * depot
    d/dt(centr) = Ka * depot - K20 * centr
    Cc ~ add(add.sd) + prop(prop.sd)
  })
}
PM <- posologyr:::get_prior_model(prior)
trough <- function(doses, cl, v, ka, day) {               # same analytic trough as scripts/sim_tacrolimus.R
  k <- cl / v; ta <- (seq_len(2 * length(doses)) - 1) * TAU; amt <- rep(doses / 2, each = 2) * 1000
  t <- day * 24; dt <- t - ta; m <- dt > 0
  sum(amt[m] * ka / (v * (ka - k)) * (exp(-k * dt[m]) - exp(-ka * dt[m])))
}
pred_same <- function(D, O, d) O[length(O)]
pred_prop <- function(D, O, d) if (D[length(D)] > 0) O[length(O)] * d / D[length(D)] else NA
pred_lin2 <- function(D, O, d) {
  n <- length(D); j <- which(D[seq_len(n - 1)] != D[n])
  if (!length(j)) return(NA); j <- max(j)
  O[n] + (O[n] - O[j]) / (D[n] - D[j]) * (d - D[n])
}
pred_quad <- function(D, O, d) {
  if (length(unique(D)) < 3) return(NA)
  unname(predict(lm(O ~ D + I(D^2)), data.frame(D = d)))
}
pred_bayes <- function(D, O, d, ok) {                     # ok: which of the n troughs were measured
  n <- length(D)
  dat <- data.frame(ID = 1, TIME = c((seq_len(2 * n) - 1) * TAU, (seq_len(n) * 24 - 1e-6)[ok]),
                    DV = c(rep(NA, 2 * n), O[ok]), AMT = c(rep(D / 2, each = 2) * 1000, rep(0, sum(ok))),
                    EVID = c(rep(1, 2 * n), rep(0, sum(ok))))
  est <- tryCatch(poso_estim_map(dat[order(dat$TIME), ], PM, return_model = FALSE), error = function(e) NULL)
  if (is.null(est)) return(NA)
  e <- est$eta; trough(c(D, d), CL * exp(e[["ETA_Cl"]]), V * exp(e[["ETA_Vc"]]), KA * exp(e[["ETA_Ka"]]), n + 1)
}
RULES <- c("same", "proportional", "linear2", "quadratic", "bayes")

x <- read.csv(IN); x <- x[order(x$patient_id, x$day), ]
one_patient <- function(p) {
  res <- list()
  s <- x[x$patient_id == p, ]
  if (any(diff(s$day) != 1) || anyNA(s$dose_mg)) { message("patient ", p, ": days or doses missing, analysed up to the first gap") }
  s <- s[seq_len(min(c(which(is.na(s$dose_mg)), which(diff(s$day) != 1) + 1, nrow(s) + 1)) - 1), ]
  if (nrow(s) < 3) return(NULL)
  D <- s$dose_mg; O <- c(s$trough_ng_ml[-1], NA)          # O[n]: trough the morning after dose D[n]
  for (n in 2:(length(D) - 1)) {
    if (is.na(O[n + 1])) next
    h <- seq_len(n); ok <- !is.na(O[h])
    if (sum(ok) < 1 || is.na(O[n])) next                  # every rule needs at least the latest trough
    Dh <- D[h][ok]; Oh <- O[h][ok]
    pr <- c(same = pred_same(Dh, Oh, D[n + 1]), proportional = pred_prop(Dh, Oh, D[n + 1]),
            linear2 = pred_lin2(Dh, Oh, D[n + 1]), quadratic = pred_quad(Dh, Oh, D[n + 1]),
            bayes = pred_bayes(D[h], O[h], D[n + 1], ok))
    res[[length(res) + 1]] <- data.frame(patient_id = p, day = s$day[n + 1], dose_mg = D[n + 1],
                                         observed = O[n + 1], rule = names(pr), predicted = unname(pr))
  }
  do.call(rbind, res)
}
CORES <- as.integer(Sys.getenv("NCORES", max(1, parallel::detectCores() - 1)))
P <- do.call(rbind, parallel::mclapply(unique(x$patient_id), one_patient, mc.cores = CORES)); P$error <- P$observed - P$predicted
write.csv(P, file.path(OUT, "predictions.csv"), row.names = FALSE)

key <- paste(P$patient_id, P$day); common <- names(which(table(key[!is.na(P$predicted)]) == length(RULES)))
summ <- function(e) c(n = length(e), mean_error = mean(e), rmse = sqrt(mean(e^2)), mae = mean(abs(e)),
                      pct_acceptable = 100 * mean(e >= -1.5 & e <= 2))
S <- do.call(rbind, lapply(RULES, function(r) {
  a <- P$error[P$rule == r & !is.na(P$predicted)]; c0 <- P$error[P$rule == r & key %in% common]
  data.frame(rule = r, days_available = length(a), t(round(summ(c0), 2)))
}))
names(S)[3] <- "n_common_days"
# RMSE difference to the `same` baseline, 95% CI by resampling patients (common days only)
C <- P[key %in% common, ]; ids <- unique(C$patient_id); set.seed(1)
rmse_diff <- function(w) {                                  # w: patient ids, possibly repeated
  d <- C[unlist(lapply(w, function(i) which(C$patient_id == i))), ]
  b <- sqrt(mean(d$error[d$rule == "same"]^2)); sapply(RULES, function(r) sqrt(mean(d$error[d$rule == r]^2)) - b)
}
B <- replicate(2000, rmse_diff(sample(ids, replace = TRUE)))
S$rmse_minus_same <- round(rmse_diff(ids), 2)
S$ci_low <- round(apply(B, 1, quantile, 0.025), 2); S$ci_high <- round(apply(B, 1, quantile, 0.975), 2)
S$verdict <- ifelse(S$rule == "same", "baseline", ifelse(length(ids) < 10, "too few patients", ifelse(S$ci_high < 0, "beats baseline", ifelse(S$ci_low > 0, "worse than baseline", "not distinguishable"))))
write.csv(S, file.path(OUT, "summary.csv"), row.names = FALSE)

tr <- x$trough_ng_ml[!is.na(x$trough_ng_ml)]
png(file.path(OUT, "prediction_error.png"), 900, 520, res = 120)
par(mar = c(4, 11, 2, 1))
E <- lapply(rev(RULES), function(r) P$error[P$rule == r & key %in% common])
off <- sapply(E, function(e) sum(abs(e) > 10))
boxplot(lapply(E, pmax, -10) |> lapply(pmin, 10), horizontal = TRUE, las = 1, ylim = c(-10, 10), yaxs = "i", names = sprintf("%s%s", rev(RULES), ifelse(off > 0, sprintf(" (%d off scale)", off), "")),
        xlab = "observed - predicted next trough (ng/mL)", col = "grey90", outline = TRUE)
abline(v = c(-1.5, 2), lty = 2, col = "grey40"); abline(v = 0, col = "grey40")
title(sprintf("Prediction error, same %d days per rule (dashed: acceptable band)", length(common)), font.main = 1, cex.main = 0.9)
invisible(dev.off())

f <- function(v) format(v, nsmall = 2)
md <- c("# Tacrolimus dosing rules on this unit's records", "",
  sprintf("Patients: %d. Days with a dose: %d. Troughs: %d. Target range used: %g-%g ng/mL.",
          length(unique(x$patient_id)), sum(!is.na(x$dose_mg)), length(tr), LO, HI), "",
  "## How often troughs were in range under usual care", "",
  sprintf("- In range: %.1f%% of troughs. Below: %.1f%%. Above: %.1f%%.", 100 * mean(tr >= LO & tr <= HI), 100 * mean(tr < LO), 100 * mean(tr > HI)),
  sprintf("- More than 2 ng/mL outside the range: %.1f%%.", 100 * mean(tr < LO - 2 | tr > HI + 2)), "",
  "## How well each rule predicts the next trough", "",
  sprintf("Compared on the %d days where every rule could make a prediction. Error = observed - predicted. 'Acceptable' = error from -1.5 to +2 ng/mL (Tan 2023).", length(common)), "",
  "| Rule | Days it could predict | Mean error | RMSE | Mean abs. error | % acceptable | RMSE minus `same` (95% CI by patient) | Verdict |", "|---|---|---|---|---|---|---|---|",
  sprintf("| %s | %d | %s | %s | %s | %s | %s (%s to %s) | %s |", S$rule, S$days_available, f(S$mean_error), f(S$rmse), f(S$mae), f(S$pct_acceptable),
          f(S$rmse_minus_same), f(S$ci_low), f(S$ci_high), S$verdict), "",
  sprintf("CI: %d patients resampled with replacement, 2000 times. 'Beats baseline' = whole CI below 0 (pre-specified in docs/analysis_plan.md).", length(ids)), "",
  "![prediction error](prediction_error.png)", "",
  "Rules: `same` = next trough equals the last one (do-nothing baseline); `proportional` = trough scales with dose (CURATE.AI linear variant, Khong 2025);",
  "`linear2` = line through the last 2 different doses (CURATE.AI, Tan 2023); `quadratic` = CURATE.AI quadratic, needs 3 different doses;",
  "`bayes` = Bayesian estimate with a published population model (Bai 2024, posologyr).", "",
  "A rule that cannot beat `same` adds nothing for that unit.")
writeLines(md, file.path(OUT, "report.md"))
print(S, row.names = FALSE)

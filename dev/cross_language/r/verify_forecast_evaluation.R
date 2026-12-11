#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(scoringRules)
})

args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args) >= 1) args[1] else normalizePath(file.path(getwd(), "..", "..", ".."))
base_dir <- file.path(root, "skills", "forecast-evaluation", "assets", "fixtures")

wis_q5 <- function(y, q05, q25, q50, q75, q95) {
  is90 <- (q95 - q05) + (2 / 0.1) * pmax(q05 - y, 0) + (2 / 0.1) * pmax(y - q95, 0)
  is50 <- (q75 - q25) + (2 / 0.5) * pmax(q25 - y, 0) + (2 / 0.5) * pmax(y - q75, 0)
  (0.5 * abs(y - q50) + 0.25 * is50 + 0.05 * is90) / 2.5
}

czado_pit_bins <- function(y_vec, mat_list, n_bins = 10) {
  edges <- seq(0, 1, length.out = n_bins + 1)
  czado_F <- function(u) {
    if (u <= 0) return(0.0)
    if (u >= 1) return(1.0)
    mean(vapply(seq_along(y_vec), function(i) {
      x <- mat_list[[i]]
      y <- y_vec[i]
      p_lo <- mean(x < y)
      p_hi <- mean(x <= y)
      if (u <= p_lo) 0.0 else if (u >= p_hi) 1.0 else (u - p_lo) / (p_hi - p_lo)
    }, numeric(1)))
  }
  diff(vapply(edges, czado_F, numeric(1)))
}

results <- list()

# E0 unit kernel (Tier 1) via scoringRules.
e0_df <- read.csv(file.path(base_dir, "data", "E0_unit_kernel.csv"), stringsAsFactors = FALSE)
e0_ref <- fromJSON(file.path(base_dir, "reference", "tier1", "E0_unit_kernel.json"))
M <- matrix(0, nrow = 4, ncol = 5)
M[cbind(e0_df$horizon, e0_df$sample_id)] <- e0_df$prediction
e0_ok <- TRUE
for (cname in c("y_a", "y_b", "y_c")) {
  c_ref <- e0_ref$cases[[cname]]
  obs <- as.numeric(c_ref$obs)
  crps_edf <- mean(crps_sample(obs, M))
  es_edf <- es_sample(obs, M)
  vs_p05 <- vs_sample(obs, M, p = 0.5)
  # Note: scoringRules::vs_sample returns sum_{i<j} (half of full double sum in ScoringRules.jl).
  vs_match <- abs(vs_p05 - c_ref$vs_p05) < 1e-6 || abs(2 * vs_p05 - c_ref$vs_p05) < 1e-6
  e0_ok <- e0_ok &&
    abs(crps_edf - c_ref$crps_edf_mean) < 1e-6 &&
    abs(es_edf - c_ref$es_edf) < 1e-6 &&
    vs_match
}
results[[length(results) + 1]] <- list(
  language = "r",
  domain = "forecast-evaluation",
  fixture = "E0_unit_kernel",
  kind = "positive",
  passed = e0_ok,
  detail = "scoringRules crps_sample, es_sample, vs_sample(0.5) match E0"
)

# E1 correlated trajectories and scale reversal.
e1_obs <- read.csv(file.path(base_dir, "data", "E1_observations.csv"), stringsAsFactors = FALSE)
e1_fc <- read.csv(file.path(base_dir, "data", "E1_forecasts.csv"), stringsAsFactors = FALSE)
e1_ref <- fromJSON(file.path(base_dir, "reference", "tier2", "E1_correlated_trajectories_and_scale.json"))
e1_ok <- TRUE
es_nat_vals <- numeric(3)
es_log_vals <- numeric(3)
names(es_nat_vals) <- names(es_log_vals) <- c("joint", "indep", "large_tuned")
for (m in c("joint", "indep", "large_tuned")) {
  sub_m <- e1_fc[e1_fc$model == m, ]
  es_n <- numeric(20)
  es_l <- numeric(20)
  for (tid in 1:20) {
    yo <- e1_obs[e1_obs$task_id == tid, ]
    yo <- yo[order(yo$horizon), ]$observed
    sm <- sub_m[sub_m$task_id == tid, ]
    mat <- matrix(0, nrow = 4, ncol = 30)
    mat[cbind(sm$horizon, sm$sample_id)] <- sm$prediction
    es_n[tid] <- es_sample(yo, mat)
    es_l[tid] <- es_sample(log1p(yo), log1p(mat))
  }
  es_nat_vals[m] <- mean(es_n)
  es_log_vals[m] <- mean(es_l)
  rm <- e1_ref$models[[m]]
  e1_ok <- e1_ok &&
    abs(es_nat_vals[m] - rm$es_nat_edf) <= max(1e-4, 1e-4 * abs(rm$es_nat_edf)) &&
    abs(es_log_vals[m] - rm$es_log1p_edf) <= max(1e-4, 1e-4 * abs(rm$es_log1p_edf))
}
e1_ok <- e1_ok &&
  es_nat_vals["joint"] < es_nat_vals["indep"] &&
  es_nat_vals["large_tuned"] < es_nat_vals["joint"] &&
  es_log_vals["joint"] < es_log_vals["large_tuned"]
results[[length(results) + 1]] <- list(
  language = "r",
  domain = "forecast-evaluation",
  fixture = "E1_correlated_trajectories_and_scale",
  kind = "positive",
  passed = e1_ok,
  detail = "ES multivariate separation and natural vs log1p reversal verified"
)

# E2 collective relative WIS and matched missingness.
e2_obs <- read.csv(file.path(base_dir, "data", "E2_observations.csv"), stringsAsFactors = FALSE)
e2_fc <- read.csv(file.path(base_dir, "data", "E2_forecasts.csv"), stringsAsFactors = FALSE)
e2_ref <- fromJSON(file.path(base_dir, "reference", "tier2", "E2_relative_scores_and_missingness.json"))
m2 <- merge(e2_fc, e2_obs[, c("target_id", "observed")], by = "target_id")
m2$wis <- wis_q5(m2$observed, m2$q05, m2$q25, m2$q50, m2$q75, m2$q95)
b_df <- m2[m2$model == "baseline", ]
mb_df <- merge(m2[m2$model == "model_better", c("target_id", "wis")], b_df[, c("target_id", "wis")], by = "target_id", suffixes = c("_m", "_b"))
mp_df <- merge(m2[m2$model == "model_partial", c("target_id", "wis")], b_df[, c("target_id", "wis")], by = "target_id", suffixes = c("_m", "_b"))

rel_mb <- mean(mb_df$wis_m) / mean(mb_df$wis_b)
rel_mp <- mean(mp_df$wis_m) / mean(mp_df$wis_b)
buggy_pt <- mean(mb_df$wis_m / mb_df$wis_b)
e2_ok <- abs(rel_mb - e2_ref$model_better_all_nat$collective_rel_score) < 1e-4 &&
  abs(rel_mp - e2_ref$model_partial_matched_nat$collective_rel_score) < 1e-4
results[[length(results) + 1]] <- list(
  language = "r",
  domain = "forecast-evaluation",
  fixture = "E2_relative_scores_and_missingness",
  kind = "positive",
  passed = e2_ok,
  detail = sprintf("collective rel WIS=%.4f, matched partial=%.4f", rel_mb, rel_mp)
)
results[[length(results) + 1]] <- list(
  language = "r",
  domain = "forecast-evaluation",
  fixture = "E2_relative_scores_and_missingness",
  kind = "negative_control",
  passed = buggy_pt > 1.0 && rel_mb < 1.0,
  detail = sprintf("buggy pointwise ratio=%.3f > 1 rejected vs collective=%.3f", buggy_pt, rel_mb)
)

# E3 calibration and prospective vintage discipline.
e3_obs <- read.csv(file.path(base_dir, "data", "E3_observations.csv"), stringsAsFactors = FALSE)
e3_vin <- read.csv(file.path(base_dir, "data", "E3_vintages.csv"), stringsAsFactors = FALSE)
e3_fc <- read.csv(file.path(base_dir, "data", "E3_forecasts.csv"), stringsAsFactors = FALSE)
e3_ref <- fromJSON(file.path(base_dir, "reference", "tier2", "E3_calibration_and_vintage_discipline.json"))

n_leaked <- sum(e3_vin$model == "leaked" & as.Date(e3_vin$data_vintage_used) > as.Date(e3_vin$origin_date))
score_e3_model <- function(mname) {
  sm <- e3_fc[e3_fc$model == mname, ]
  mat <- matrix(0, nrow = 64, ncol = 40)
  mat[cbind(sm$target_id, sm$sample_id)] <- sm$prediction
  y <- e3_obs[order(e3_obs$target_id), ]$observed_matured
  crps_v <- mean(crps_sample(y, mat))
  bins <- czado_pit_bins(y, lapply(1:64, function(i) mat[i, ]))
  list(crps = crps_v, outer_pit = bins[1] + bins[10])
}
cal <- score_e3_model("calibrated")
ovc <- score_e3_model("overconfident")
e3_ok <- n_leaked == 64 &&
  abs(cal$crps - e3_ref$matured_truth$calibrated$crps_edf) < 1e-4 &&
  abs(cal$outer_pit - e3_ref$matured_truth$calibrated$czado_pit_outer_mass) < 1e-4 &&
  abs(ovc$outer_pit - e3_ref$matured_truth$overconfident$czado_pit_outer_mass) < 1e-4 &&
  cal$crps < ovc$crps
results[[length(results) + 1]] <- list(
  language = "r",
  domain = "forecast-evaluation",
  fixture = "E3_calibration_and_vintage_discipline",
  kind = "positive",
  passed = e3_ok,
  detail = sprintf("calibrated CRPS=%.3f outer_PIT=%.3f; overconfident outer_PIT=%.3f; leaked=%d/64", cal$crps, cal$outer_pit, ovc$outer_pit, n_leaked)
)

# E4 propriety and improper-metric negative controls.
e4_obs <- read.csv(file.path(base_dir, "data", "E4_observations.csv"), stringsAsFactors = FALSE)
e4_fc <- read.csv(file.path(base_dir, "data", "E4_forecasts.csv"), stringsAsFactors = FALSE)
e4_ref <- fromJSON(file.path(base_dir, "reference", "tier2", "E4_propriety.json"))
e4_models <- c("true_P", "shifted", "underdispersed", "overdispersed", "point_median", "corr_broken")
e4_scores <- list()
e4_ok <- TRUE
for (m in e4_models) {
  sub_m <- e4_fc[e4_fc$model == m, ]
  crps_v <- numeric(84)
  wis_v <- numeric(84)
  mae_v <- numeric(84)
  draw_mae_v <- numeric(84)
  cov90_v <- numeric(84)
  es_v <- numeric(28)
  vs_v <- numeric(28)
  idx <- 0L
  for (tid in 1:28) {
    yo <- e4_obs[e4_obs$task_id == tid, ]
    yo <- yo[order(yo$horizon), ]$observed
    sm <- sub_m[sub_m$task_id == tid, ]
    mat <- matrix(0, nrow = 3, ncol = 30)
    mat[cbind(sm$horizon, sm$sample_id)] <- sm$prediction
    for (h in 1:3) {
      idx <- idx + 1L
      xh <- mat[h, ]
      yh <- yo[h]
      crps_v[idx] <- crps_sample(yh, xh)
      qh <- as.numeric(quantile(xh, probs = c(0.05, 0.25, 0.5, 0.75, 0.95), type = 7, names = FALSE))
      wis_v[idx] <- wis_q5(yh, qh[1], qh[2], qh[3], qh[4], qh[5])
      mae_v[idx] <- abs(qh[3] - yh)
      draw_mae_v[idx] <- mean(abs(xh - yh))
      cov90_v[idx] <- as.numeric(qh[1] <= yh && yh <= qh[5])
    }
    es_v[tid] <- es_sample(yo, mat)
    vs_v[tid] <- vs_sample(yo, mat, p = 0.5)
  }
  sc <- list(
    crps_edf = mean(crps_v),
    wis_q5 = mean(wis_v),
    es_edf = mean(es_v),
    vs_p05 = mean(vs_v),
    mae_median = mean(mae_v),
    mean_draw_mae = mean(draw_mae_v),
    coverage_90_type7 = mean(cov90_v)
  )
  e4_scores[[m]] <- sc
  rm <- e4_ref$models[[m]]
  vs_match <- abs(sc$vs_p05 - rm$vs_p05) <= max(1e-4, 1e-4 * abs(rm$vs_p05)) ||
    abs(2 * sc$vs_p05 - rm$vs_p05) <= max(1e-4, 1e-4 * abs(rm$vs_p05))
  e4_ok <- e4_ok &&
    abs(sc$crps_edf - rm$crps_edf) <= max(1e-4, 1e-4 * abs(rm$crps_edf)) &&
    abs(sc$wis_q5 - rm$wis_q5) <= max(1e-4, 1e-4 * abs(rm$wis_q5)) &&
    abs(sc$es_edf - rm$es_edf) <= max(1e-4, 1e-4 * abs(rm$es_edf)) &&
    vs_match &&
    abs(sc$mae_median - rm$mae_median) <= max(1e-4, 1e-4 * abs(rm$mae_median)) &&
    abs(sc$mean_draw_mae - rm$mean_draw_mae) <= max(1e-4, 1e-4 * abs(rm$mean_draw_mae)) &&
    abs(sc$coverage_90_type7 - rm$coverage_90_type7) <= 1e-4
}
tp4 <- e4_scores[["true_P"]]
for (cn in c("shifted", "underdispersed", "overdispersed", "point_median")) {
  sc <- e4_scores[[cn]]
  e4_ok <- e4_ok && tp4$crps_edf < sc$crps_edf && tp4$wis_q5 < sc$wis_q5
}
for (cn in c("shifted", "underdispersed", "overdispersed", "point_median", "corr_broken")) {
  sc <- e4_scores[[cn]]
  e4_ok <- e4_ok && tp4$es_edf < sc$es_edf && tp4$vs_p05 < sc$vs_p05
}
results[[length(results) + 1]] <- list(
  language = "r",
  domain = "forecast-evaluation",
  fixture = "E4_propriety",
  kind = "positive",
  passed = e4_ok,
  detail = sprintf("true_P wins CRPS=%.3f WIS=%.3f ES=%.3f VS=%.3f", tp4$crps_edf, tp4$wis_q5, tp4$es_edf, 2 * tp4$vs_p05)
)
pm4 <- e4_scores[["point_median"]]
ov4 <- e4_scores[["overdispersed"]]
results[[length(results) + 1]] <- list(
  language = "r",
  domain = "forecast-evaluation",
  fixture = "E4_propriety",
  kind = "negative_control",
  passed = pm4$mean_draw_mae < 0.85 * tp4$mean_draw_mae && ov4$coverage_90_type7 > tp4$coverage_90_type7,
  detail = sprintf("improper draw MAE favours point_median (%.3f < %.3f); coverage_90 favours overdispersed (%.3f > %.3f)", pm4$mean_draw_mae, tp4$mean_draw_mae, ov4$coverage_90_type7, tp4$coverage_90_type7)
)

cat(toJSON(results, auto_unbox = TRUE))
cat("\n")
if (!all(vapply(results, function(r) isTRUE(r$passed), logical(1)))) quit(status = 1)

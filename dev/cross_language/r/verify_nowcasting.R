#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args) >= 1) args[1] else normalizePath(file.path(getwd(), "..", "..", ".."))
base_dir <- file.path(root, "skills", "nowcasting", "assets", "fixtures")
manifest <- fromJSON(file.path(base_dir, "data", "manifest.json"), simplifyVector = FALSE)
t1 <- fromJSON(file.path(base_dir, "reference", "tier1", "tier1_checks.json"))

chain_ladder_pmf <- function(mat) {
  T_len <- nrow(mat)
  D1 <- ncol(mat)
  D <- D1 - 1
  ratios <- rep(1.0, D)
  for (d in seq_len(D)) {
    num <- 0.0
    den <- 0.0
    for (t in seq_len(T_len)) {
      val <- mat[t, d + 1]
      prev_vec <- mat[t, seq_len(d)]
      if (!is.na(val) && !any(is.na(prev_vec))) {
        num <- num + val
        den <- den + sum(prev_vec)
      }
    }
    ratios[d] <- if (den > 0) 1.0 + num / den else 1.0
  }
  F_cdf <- rep(1.0, D1)
  for (d in 0:(D - 1)) {
    F_cdf[d + 1] <- prod(1.0 / ratios[(d + 1):D])
  }
  pmf <- c(F_cdf[1], diff(F_cdf))
  list(pmf = pmf, F = F_cdf)
}

results <- list()

# Tier 1a: 5x4 conditioned chain-ladder identity + negative control.
toy <- t1$tier1a_completeness$conditioned_chain_ladder_toy
toy_mat <- matrix(as.numeric(toy$rows_t1_to_t5), nrow = 5, ncol = 4)
cl_toy <- chain_ladder_pmf(toy_mat)
ok_t1a_cl <- max(abs(cl_toy$pmf - as.numeric(toy$exact_conditioned_pmf))) < 1e-6

# Negative control: buggy raw column sums.
raw_sums <- colSums(toy_mat, na.rm = TRUE)
raw_pmf <- raw_sums / sum(raw_sums)
raw_err <- max(abs(raw_pmf - as.numeric(toy$exact_conditioned_pmf)))
results[[length(results) + 1]] <- list(
  language = "r",
  domain = "nowcasting",
  fixture = "N1_stationary_overdispersed",
  kind = "negative_control",
  passed = raw_err > 0.1,
  detail = sprintf("raw column-sum PMF rejected (max_err=%.3f)", raw_err)
)

# Tier 1b: observed triangle likelihood on N1 using exact DIC Gamma(shape, scale) on [0, D].
dic_gamma_pmf <- function(shape, scale, D) {
  pc_cdf <- function(q) {
    if (q <= 0) return(0.0)
    integrate(function(u) pgamma(q - u, shape = shape, scale = scale), 0, 1, rel.tol = 1e-9)$value
  }
  cdfs <- vapply(0:(D + 1), pc_cdf, numeric(1))
  cdfs <- cdfs / cdfs[length(cdfs)]
  diff(cdfs)
}

t1b <- t1$tier1b_observed_triangle_likelihood
n1_df <- read.csv(file.path(base_dir, "data", "N1_stationary_overdispersed.csv"), stringsAsFactors = FALSE)
eval_t1b <- function(pt) {
  w <- dic_gamma_pmf(pt$shape, pt$scale, 14)
  mu <- pmax(pt$lambda_const * w[n1_df$delay + 1], 1e-12)
  c(
    pois = sum(dpois(n1_df$count, lambda = mu, log = TRUE)),
    nb2 = sum(dnbinom(n1_df$count, size = pt$phi_cell, mu = mu, log = TRUE))
  )
}
pts_df <- t1b$points
p_a <- eval_t1b(pts_df[pts_df$name == "theta_a", ])
p_b <- eval_t1b(pts_df[pts_df$name == "theta_b", ])
p_c <- eval_t1b(pts_df[pts_df$name == "theta_c", ])
ok_t1b <- abs((p_a["pois"] - p_b["pois"]) - t1b$poisson_delta_ll_a_minus_b) / abs(t1b$poisson_delta_ll_a_minus_b) < 1e-4 &&
  abs((p_a["pois"] - p_c["pois"]) - t1b$poisson_delta_ll_a_minus_c) / abs(t1b$poisson_delta_ll_a_minus_c) < 1e-4 &&
  abs((p_a["nb2"] - p_b["nb2"]) - t1b$nb2_cellwise_delta_ll_a_minus_b) / abs(t1b$nb2_cellwise_delta_ll_a_minus_b) < 1e-4 &&
  abs((p_a["nb2"] - p_c["nb2"]) - t1b$nb2_cellwise_delta_ll_a_minus_c) / abs(t1b$nb2_cellwise_delta_ll_a_minus_c) < 1e-4

has_bn <- requireNamespace("baselinenowcast", quietly = TRUE)

for (fx in manifest$fixtures) {
  fid <- fx$id
  D <- as.integer(fx$max_delay_D)
  df <- read.csv(file.path(base_dir, "data", fx$file), stringsAsFactors = FALSE)
  t2 <- fromJSON(file.path(base_dir, "reference", "tier2", paste0(fid, ".json")))
  crit <- t2$tier2_pass_criteria

  dates <- sort(unique(df$reference_date))
  T_len <- length(dates)
  tri <- matrix(NA_real_, nrow = T_len, ncol = D + 1)
  r_idx <- match(df$reference_date, dates)
  tri[cbind(r_idx, df$delay + 1)] <- df$count

  active_dates <- as.character(t2$active_dates)
  true_active <- as.numeric(t2$held_out_completed_counts_active)
  obs_active <- as.numeric(t2$observed_to_date_active)
  comp_true <- as.numeric(t2$completeness_active)
  act_idx <- match(active_dates, dates)
  max_obs_d <- pmin(D, T_len - act_idx)
  bn_note <- ""

  if (fid == "N2_report_day_of_week") {
    # Rows sharing reference weekday share identical report weekdays at each delay d.
    dows <- as.integer(format(as.Date(dates), "%u"))
    comp_est <- numeric(length(act_idx))
    for (k in seq_along(act_idx)) {
      w <- dows[act_idx[k]]
      sub_tri <- tri[dows == w, , drop = FALSE]
      cl_w <- chain_ladder_pmf(sub_tri)
      comp_est[k] <- cl_w$F[max_obs_d[k] + 1]
    }
    # Negative control: naive unstratified chain-ladder fails N2.
    cl_naive <- chain_ladder_pmf(tri)
    pred_naive <- pmax(obs_active, obs_active / cl_naive$F[max_obs_d + 1])
    naive_bias <- mean((pred_naive - true_active) / true_active)
    results[[length(results) + 1]] <- list(
      language = "r",
      domain = "nowcasting",
      fixture = fid,
      kind = "negative_control",
      passed = abs(naive_bias) > crit$max_abs_rel_bias,
      detail = sprintf("unstratified weekday-blind CL rejected (rel_bias=%.3f)", naive_bias)
    )
  } else {
    fit_tri <- if (fid == "N3_time_varying_delay") tri[max(1, T_len - 27):T_len, , drop = FALSE] else tri
    cl <- chain_ladder_pmf(fit_tri)
    comp_est <- cl$F[max_obs_d + 1]

    # Cross-check baselinenowcast::estimate_delay on N1 if installed.
    if (fid == "N1_stationary_overdispersed" && has_bn) {
      bn_df <- df
      bn_df$reference_date <- as.Date(bn_df$reference_date)
      bn_df$report_date <- as.Date(bn_df$report_date)
      bn_rt <- suppressMessages(baselinenowcast::as_reporting_triangle(bn_df))
      bn_pmf <- as.numeric(suppressMessages(baselinenowcast::estimate_delay(bn_rt)))
      bn_err <- max(abs(bn_pmf - cl$pmf))
      bn_note <- sprintf("; baselinenowcast PMF diff=%.2e", bn_err)
    }
  }

  pred_med <- pmax(obs_active, obs_active / comp_est)
  rel_bias <- mean((pred_med - true_active) / true_active)
  mono_ok <- all(pred_med >= obs_active)

  passed <- mono_ok && abs(rel_bias) <= crit$max_abs_rel_bias
  if (fid == "N1_stationary_overdispersed") {
    passed <- passed && ok_t1a_cl && ok_t1b && max(abs(comp_est - comp_true)) <= crit$max_abs_completeness_err
  }

  results[[length(results) + 1]] <- list(
    language = "r",
    domain = "nowcasting",
    fixture = fid,
    kind = "positive",
    passed = passed,
    detail = sprintf("mono=%s rel_bias=%.3f%s", mono_ok, rel_bias, bn_note)
  )
}

cat(toJSON(results, auto_unbox = TRUE))
cat("\n")
if (!all(vapply(results, function(r) isTRUE(r$passed), logical(1)))) quit(status = 1)

#!/usr/bin/env Rscript
if (.Platform$OS.type == "unix") {
  Sys.setenv(PATH = paste("/usr/local/bin:/usr/bin:/bin", Sys.getenv("PATH"), sep = ":"))
}
suppressPackageStartupMessages({
  library(jsonlite)
  library(cmdstanr)
})

args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args) >= 1) args[1] else normalizePath(file.path(getwd(), "..", "..", ".."))
stan_dir <- file.path(root, "dev", "cross_language", "stan")
build_dir <- file.path(tempdir(), "epiaware_cross_lang_stan")
dir.create(build_dir, showWarnings = FALSE, recursive = TRUE)

delay_mod <- cmdstan_model(file.path(stan_dir, "delay_latent.stan"), dir = build_dir, quiet = TRUE)
rt_mod <- cmdstan_model(file.path(stan_dir, "rt_renewal.stan"), dir = build_dir, quiet = TRUE)

results <- list()

# 1. Delay-distribution latent-variable MCMC on C1, C2, C4.
dd_base <- file.path(root, "skills", "delay-distribution", "assets", "fixtures")
dd_manifest <- fromJSON(file.path(dd_base, "data", "manifest.json"), simplifyVector = FALSE)
for (fx in dd_manifest$fixtures) {
  fid <- fx$id
  if (!(fid %in% c("C1_dic_daily_short", "C2_dic_mixed_windows", "C4_outbreak_trunc_partial"))) next
  df <- read.csv(file.path(dd_base, fx$file), stringsAsFactors = FALSE)
  t2 <- fromJSON(file.path(dd_base, fx$tier2_reference))
  is_trunc <- if (fx$ascertainment == "secondary") 1L else 0L
  cutoff_v <- if (is_trunc == 1L) as.numeric(df$obs_cutoff) else rep(1e6, nrow(df))
  su_eff <- if (is_trunc == 1L) pmin(as.numeric(df$s_upper), cutoff_v) else as.numeric(df$s_upper)
  stan_data <- list(
    N = nrow(df),
    p_lower = as.numeric(df$p_lower),
    p_upper = as.numeric(df$p_upper),
    s_lower = as.numeric(df$s_lower),
    s_upper_eff = su_eff,
    is_truncated = is_trunc,
    obs_cutoff = cutoff_v,
    growth_r = 0.0
  )
  fit <- delay_mod$sample(
    data = stan_data,
    chains = 2,
    parallel_chains = 2,
    iter_warmup = 300,
    iter_sampling = 300,
    seed = 2026,
    refresh = 0,
    show_messages = FALSE,
    show_exceptions = FALSE
  )
  draws <- fit$draws(variables = c("mean_delay", "sd_delay"), format = "df")
  ref_mle <- t2$reference_mle_by_family$LogNormal
  med_mean <- median(draws$mean_delay)
  med_sd <- median(draws$sd_delay)
  z_mean <- abs(med_mean - ref_mle$mean) / ref_mle$se$mean
  z_sd <- abs(med_sd - ref_mle$sd) / ref_mle$se$sd
  # Bayesian Tier 2 criterion: posterior median within 1.0 SE (allowing mild Monte Carlo slack 1.25 SE for short smoke chains).
  passed <- z_mean <= 1.25 && z_sd <= 1.25
  results[[length(results) + 1]] <- list(
    language = "stan",
    domain = "delay-distribution",
    fixture = fid,
    kind = "positive",
    passed = passed,
    detail = sprintf("latent HMC mean=%.3f (z=%.2f) sd=%.3f (z=%.2f)", med_mean, z_mean, med_sd, z_sd)
  )
}

# 2. Rt-estimation generative renewal MCMC + unnormalised _lupmf Tier 1 delta_ll on R1, R2.
rt_base <- file.path(root, "skills", "rt-estimation", "assets", "fixtures")
rt_manifest <- fromJSON(file.path(rt_base, "data", "manifest.json"), simplifyVector = FALSE)
for (fx in rt_manifest$fixtures) {
  fid <- fx$id
  if (!(fid %in% c("R1_step_change_delayed", "R2_realtime_truncated"))) next
  df <- read.csv(file.path(rt_base, fx$csv), stringsAsFactors = FALSE)
  t1 <- fromJSON(file.path(rt_base, "reference", "tier1", paste0(fid, ".json")))
  t2 <- fromJSON(file.path(rt_base, "reference", "tier2", paste0(fid, ".json")))
  is_trunc <- if (isTRUE(fx$right_truncated)) 1L else 0L
  tcdf <- if (is_trunc == 1L) as.numeric(fx$truncation_cdf_lag0) else c(1.0)
  stan_data <- list(
    T = nrow(df),
    y = as.integer(df$observed_cases),
    H = length(t1$seed_history_oldest_first),
    seed_history_t1 = as.numeric(t1$seed_history_oldest_first),
    L_gi = length(fx$gi_pmf_lag1),
    gi_lag1 = as.numeric(fx$gi_pmf_lag1),
    L_w = length(fx$obs_delay_pmf_lag0),
    obs_lag0 = as.numeric(fx$obs_delay_pmf_lag0),
    is_truncated = is_trunc,
    L_tr = length(tcdf),
    trunc_cdf_lag0 = tcdf,
    R_t1_a = as.numeric(t1$trajectories$a$R),
    phi_t1_a = as.numeric(t1$trajectories$a$phi),
    R_t1_b = as.numeric(t1$trajectories$b$R),
    phi_t1_b = as.numeric(t1$trajectories$b$phi),
    R_t1_c = as.numeric(t1$trajectories$c$R),
    phi_t1_c = as.numeric(t1$trajectories$c$phi)
  )
  fit <- rt_mod$sample(
    data = stan_data,
    chains = 2,
    parallel_chains = 2,
    iter_warmup = 300,
    iter_sampling = 300,
    adapt_delta = 0.9,
    seed = 2026,
    refresh = 0,
    show_messages = FALSE,
    show_exceptions = FALSE
  )
  dq <- fit$draws(variables = c("delta_ll_a_minus_b", "delta_ll_a_minus_c"), format = "df")
  ab_stan <- dq$delta_ll_a_minus_b[1]
  ac_stan <- dq$delta_ll_a_minus_c[1]
  ref_ab <- t1$delta_loglik$a_minus_b
  ref_ac <- t1$delta_loglik$a_minus_c
  ok_t1 <- abs(ab_stan - ref_ab) <= max(1e-3, 1e-4 * abs(ref_ab)) &&
    abs(ac_stan - ref_ac) <= max(1e-3, 1e-4 * abs(ref_ac))

  R_draws <- fit$draws(variables = "R", format = "matrix")
  R_med <- apply(R_draws, 2, median)
  hc <- if (!is.null(t2$calibration$hard_criteria_generative)) t2$calibration$hard_criteria_generative else t2$calibration$hard_criteria
  if (fid == "R1_step_change_delayed") {
    pre_m <- mean(R_med[hc$pre_step_days[1]:hc$pre_step_days[2]])
    post_m <- mean(R_med[hc$post_step_days[1]:hc$post_step_days[2]])
    sub <- R_med[20:50]
    cross_day <- 19 + which(sub < 1.0)[1]
    ok_t2 <- pre_m >= hc$pre_step_mean_rt_band[1] && pre_m <= hc$pre_step_mean_rt_band[2] &&
      post_m >= hc$post_step_mean_rt_band[1] && post_m <= hc$post_step_mean_rt_band[2] &&
      !is.na(cross_day) && cross_day >= hc$crossing_time_band[1] && cross_day <= hc$crossing_time_band[2]
    detail <- sprintf("_lupmf Tier1=%s; HMC pre=%.2f post=%.2f cross=%.0f", ok_t1, pre_m, post_m, cross_day)
  } else {
    int_m <- mean(R_med[hc$interior_days[1]:hc$interior_days[2]])
    edge_m <- mean(R_med[hc$right_edge_days[1]:hc$right_edge_days[2]])
    ok_t2 <- int_m >= hc$interior_mean_rt_band[1] && int_m <= hc$interior_mean_rt_band[2] &&
      edge_m >= hc$right_edge_mean_rt_band[1] && edge_m <= hc$right_edge_mean_rt_band[2]
    detail <- sprintf("_lupmf Tier1=%s; HMC int=%.2f edge=%.2f", ok_t1, int_m, edge_m)
  }
  results[[length(results) + 1]] <- list(
    language = "stan",
    domain = "rt-estimation",
    fixture = fid,
    kind = "positive",
    passed = ok_t1 && ok_t2,
    detail = detail
  )
}

cat(toJSON(results, auto_unbox = TRUE))
cat("\n")
if (!all(vapply(results, function(r) isTRUE(r$passed), logical(1)))) quit(status = 1)

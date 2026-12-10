#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(splines)
})

args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args) >= 1) args[1] else normalizePath(file.path(getwd(), "..", "..", ".."))
base_dir <- file.path(root, "skills", "rt-estimation", "assets", "fixtures")
manifest <- fromJSON(file.path(base_dir, "data", "manifest.json"), simplifyVector = FALSE)

rt_forward <- function(R_vec, seed_hist, gi_lag1, obs_lag0, trunc_cdf = NULL, dow = NULL, dow_mult = NULL) {
  T_len <- length(R_vec)
  H <- length(seed_hist)
  L_gi <- length(gi_lag1)
  L_w <- length(obs_lag0)
  I_all <- numeric(H + T_len)
  I_all[seq_len(H)] <- seed_hist
  for (t in seq_len(T_len)) {
    idx <- H + t
    I_all[idx] <- R_vec[t] * sum(gi_lag1 * I_all[(idx - 1):(idx - L_gi)])
  }
  mu <- numeric(T_len)
  for (t in seq_len(T_len)) {
    idx <- H + t
    s <- sum(obs_lag0 * I_all[idx:(idx - L_w + 1)])
    if (!is.null(trunc_cdf)) {
      lag <- T_len - t
      comp <- if (lag >= length(trunc_cdf)) 1.0 else trunc_cdf[lag + 1]
      s <- s * comp
    }
    if (!is.null(dow) && !is.null(dow_mult)) {
      s <- s * dow_mult[dow[t]]
    }
    mu[t] <- max(s, 1e-12)
  }
  list(I_t = I_all[(H + 1):(H + T_len)], mu = mu)
}

fit_spline_renewal <- function(y, gi, obs, trunc_cdf = NULL, df_spline = 10, lambda = 2.0, H = 28) {
  T_len <- length(y)
  B <- bs(seq_len(T_len), df = df_spline, intercept = TRUE)
  init_I <- max(mean(y[seq_len(min(5, T_len))]), 5.0)
  n_b <- ncol(B)
  # Parameters: log_I0, r_init, beta (n_b), log_phi
  neg_log_post <- function(par) {
    log_I0 <- par[1]
    r_init <- par[2]
    beta <- par[3:(2 + n_b)]
    phi <- exp(par[3 + n_b])
    seed_hist <- exp(log_I0 + r_init * ((-H):-1))
    log_R <- as.numeric(B %*% beta)
    R_vec <- exp(pmin(pmax(log_R, -3), 3))
    fwd <- rt_forward(R_vec, seed_hist, gi, obs, trunc_cdf = trunc_cdf)
    ll <- sum(dnbinom(y, size = phi, mu = fwd$mu, log = TRUE))
    pen <- 0.5 * lambda * sum(diff(beta)^2) + 0.5 * (r_init / 0.2)^2 + 0.5 * ((par[3 + n_b] - log(20)) / 2)^2
    -(ll - pen)
  }
  init_par <- c(log(init_I), 0.0, rep(0.0, n_b), log(20.0))
  opt <- optim(init_par, neg_log_post, method = "BFGS", control = list(maxit = 400))
  par <- opt$par
  beta <- par[3:(2 + n_b)]
  R_hat <- exp(as.numeric(B %*% beta))
  list(R_hat = R_hat, phi = exp(par[3 + n_b]), convergence = opt$convergence)
}

results <- list()
for (fx in manifest$fixtures) {
  fid <- fx$id
  df <- read.csv(file.path(base_dir, fx$csv), stringsAsFactors = FALSE)
  y <- as.integer(df$observed_cases)
  dow <- as.integer(df$dow)
  gi <- as.numeric(fx$gi_pmf_lag1)
  obs <- as.numeric(fx$obs_delay_pmf_lag0)
  tcdf <- if (!is.null(fx$truncation_cdf_lag0)) as.numeric(fx$truncation_cdf_lag0) else NULL

  t1 <- fromJSON(file.path(base_dir, "reference", "tier1", paste0(fid, ".json")))
  t2 <- fromJSON(file.path(base_dir, "reference", "tier2", paste0(fid, ".json")))
  seed_hist <- as.numeric(t1$seed_history_oldest_first)
  dow_mult <- if (is.null(t1$test_dow_mult)) NULL else as.numeric(t1$test_dow_mult)
  sample_days <- as.integer(t1$sample_days)

  lls <- numeric(3)
  names(lls) <- c("a", "b", "c")
  I_ok <- TRUE
  for (k in c("a", "b", "c")) {
    tr <- t1$trajectories[[k]]
    fwd <- rt_forward(as.numeric(tr$R), seed_hist, gi, obs, trunc_cdf = tcdf, dow = dow, dow_mult = dow_mult)
    lls[k] <- sum(dnbinom(y, size = as.numeric(tr$phi), mu = fwd$mu, log = TRUE))
    I_ok <- I_ok && all(abs(fwd$I_t[sample_days] - as.numeric(tr$I_t_sample)) / pmax(abs(as.numeric(tr$I_t_sample)), 1e-12) < 1e-5)
  }
  ref_ab <- t1$delta_loglik$a_minus_b
  ref_ac <- t1$delta_loglik$a_minus_c
  ok_ab <- abs((lls["a"] - lls["b"]) - ref_ab) <= max(1e-3, 1e-4 * abs(ref_ab))
  ok_ac <- abs((lls["a"] - lls["c"]) - ref_ac) <= max(1e-3, 1e-4 * abs(ref_ac))
  passed <- I_ok && ok_ab && ok_ac
  detail <- sprintf("Tier1 I_t=%s delta_ll err=(%.2e, %.2e)", I_ok, abs((lls["a"] - lls["b"]) - ref_ab), abs((lls["a"] - lls["c"]) - ref_ac))

  if (fid == "R1_step_change_delayed") {
    # Tier 2 spline renewal smoother check on R1.
    fit <- fit_spline_renewal(y, gi, obs, df_spline = 12, lambda = 1.5, H = length(seed_hist))
    hc <- if (!is.null(t2$calibration$hard_criteria_generative)) t2$calibration$hard_criteria_generative else t2$calibration$hard_criteria
    pre_mean <- mean(fit$R_hat[hc$pre_step_days[1]:hc$pre_step_days[2]])
    post_mean <- mean(fit$R_hat[hc$post_step_days[1]:hc$post_step_days[2]])
    # First day crossing below 1.0 in days 20..50
    sub <- fit$R_hat[20:50]
    cross_idx <- which(sub < 1.0)[1]
    cross_day <- if (is.na(cross_idx)) NA_real_ else 19 + cross_idx
    ok_t2 <- pre_mean >= hc$pre_step_mean_rt_band[1] && pre_mean <= hc$pre_step_mean_rt_band[2] &&
      post_mean >= hc$post_step_mean_rt_band[1] && post_mean <= hc$post_step_mean_rt_band[2] &&
      !is.na(cross_day) && cross_day >= hc$crossing_time_band[1] && cross_day <= hc$crossing_time_band[2]
    passed <- passed && ok_t2
    detail <- paste0(detail, sprintf("; Tier2 spline pre=%.2f post=%.2f cross=%.0f", pre_mean, post_mean, cross_day))

    # Negative control: lag-0 shifted GI fails Tier 1.
    gi_bad <- c(0.0, gi[-length(gi)])
    fwd_a <- rt_forward(as.numeric(t1$trajectories$a$R), seed_hist, gi_bad, obs)
    fwd_b <- rt_forward(as.numeric(t1$trajectories$b$R), seed_hist, gi_bad, obs)
    dl_bad <- sum(dnbinom(y, size = as.numeric(t1$trajectories$a$phi), mu = fwd_a$mu, log = TRUE)) -
      sum(dnbinom(y, size = as.numeric(t1$trajectories$b$phi), mu = fwd_b$mu, log = TRUE))
    rel_err <- abs(dl_bad - ref_ab) / abs(ref_ab)
    results[[length(results) + 1]] <- list(
      language = "r",
      domain = "rt-estimation",
      fixture = fid,
      kind = "negative_control",
      passed = rel_err > 0.05,
      detail = sprintf("lag-0 GI shift rejected (rel_err=%.3f)", rel_err)
    )
  } else if (fid == "R2_realtime_truncated") {
    # Tier 2 spline renewal with right-truncation completeness vs naive ignored truncation.
    fit_ok <- fit_spline_renewal(y, gi, obs, trunc_cdf = tcdf, df_spline = 8, lambda = 4.0, H = length(seed_hist))
    hc <- if (!is.null(t2$calibration$hard_criteria_generative)) t2$calibration$hard_criteria_generative else t2$calibration$hard_criteria
    int_m <- mean(fit_ok$R_hat[hc$interior_days[1]:hc$interior_days[2]])
    edge_m <- mean(fit_ok$R_hat[hc$right_edge_days[1]:hc$right_edge_days[2]])
    ok_t2 <- int_m >= hc$interior_mean_rt_band[1] && int_m <= hc$interior_mean_rt_band[2] &&
      edge_m >= hc$right_edge_mean_rt_band[1] && edge_m <= hc$right_edge_mean_rt_band[2]
    passed <- passed && ok_t2
    detail <- paste0(detail, sprintf("; Tier2 trunc int=%.2f edge=%.2f", int_m, edge_m))

    fit_bad <- fit_spline_renewal(y, gi, obs, trunc_cdf = NULL, df_spline = 8, lambda = 4.0, H = length(seed_hist))
    edge_bad <- mean(fit_bad$R_hat[hc$right_edge_days[1]:hc$right_edge_days[2]])
    results[[length(results) + 1]] <- list(
      language = "r",
      domain = "rt-estimation",
      fixture = fid,
      kind = "negative_control",
      passed = edge_bad < hc$right_edge_min_rt,
      detail = sprintf("ignored right truncation rejected (edge_Rt=%.2f < %.2f)", edge_bad, hc$right_edge_min_rt)
    )
  }

  results[[length(results) + 1]] <- list(
    language = "r",
    domain = "rt-estimation",
    fixture = fid,
    kind = "positive",
    passed = passed,
    detail = detail
  )
}

cat(toJSON(results, auto_unbox = TRUE))
cat("\n")
if (!all(vapply(results, function(r) isTRUE(r$passed), logical(1)))) quit(status = 1)

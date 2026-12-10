#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args) >= 1) args[1] else normalizePath(file.path(getwd(), "..", "..", ".."))
base_dir <- file.path(root, "skills", "delay-distribution", "assets", "fixtures")
manifest <- fromJSON(file.path(base_dir, "data", "manifest.json"), simplifyVector = FALSE)

cdf_latent <- function(x, spec) {
  fam <- spec$family
  p <- spec$params
  if (fam == "LogNormal") {
    return(plnorm(x, meanlog = p$meanlog, sdlog = p$sdlog))
  } else if (fam == "Gamma") {
    return(pgamma(x, shape = p$shape, scale = p$scale))
  } else if (fam == "Normal") {
    return(pnorm(x, mean = p$mean, sd = p$sd))
  }
  stop(paste("Unsupported family:", fam))
}

# Exact primary-censored CDF via Gauss-Legendre / adaptive quadrature on [0, wp].
# Supports uniform primary (r = NULL) and exponentially tilted primary (r != NULL).
pc_cdf_scalar <- function(q, wp, spec, r = NULL) {
  if (spec$family != "Normal" && q <= 0) return(0.0)
  f <- function(u) {
    val <- cdf_latent(q - u, spec)
    if (is.null(r) || abs(r) < 1e-12) {
      val / wp
    } else {
      val * (r * exp(r * u) / (exp(r * wp) - 1.0))
    }
  }
  integrate(f, lower = 0, upper = wp, rel.tol = 1e-9, abs.tol = 1e-12)$value
}

delay_loglik <- function(df, spec, ascertainment, growth_r = NULL, use_tilt = FALSE) {
  # Group identical (wp, sl-pl, su_eff-pl, rc, cutoff-pl) rows for fast evaluation.
  wp <- df$p_upper - df$p_lower
  rc <- as.integer(df$is_right_censored)
  sl_rel <- df$s_lower - df$p_lower
  su_raw <- df$s_upper - df$p_lower
  cutoff_rel <- df$obs_cutoff - df$p_lower
  su_rel <- if (ascertainment == "secondary") pmin(su_raw, cutoff_rel) else su_raw

  r_eff <- if (use_tilt && !is.null(growth_r)) growth_r else NULL
  # Vectorised caching over unique (q, wp) pairs.
  ct_vec <- if (ascertainment == "complete") rep(NA_real_, nrow(df)) else round(cutoff_rel, 10)
  keys_df <- data.frame(
    wp = round(wp, 10),
    sl = ifelse(rc == 1, NA_real_, round(sl_rel, 10)),
    su = ifelse(rc == 1, NA_real_, round(su_rel, 10)),
    ct = ct_vec,
    rc = rc
  )
  # Unique evaluation points (q, wp)
  q_all <- c(keys_df$sl[!is.na(keys_df$sl)], keys_df$su[!is.na(keys_df$su)], keys_df$ct[!is.na(keys_df$ct)])
  w_all <- c(keys_df$wp[!is.na(keys_df$sl)], keys_df$wp[!is.na(keys_df$su)], keys_df$wp[!is.na(keys_df$ct)])
  uniq_key <- paste(q_all, w_all, sep = "|")
  u_idx <- !duplicated(uniq_key)
  u_q <- q_all[u_idx]
  u_w <- w_all[u_idx]
  u_vals <- vapply(seq_along(u_q), function(i) pc_cdf_scalar(u_q[i], u_w[i], spec, r = r_eff), numeric(1))
  names(u_vals) <- uniq_key[u_idx]

  lookup <- function(qv, wv) unname(u_vals[paste(qv, wv, sep = "|")])

  ll <- 0.0
  if (ascertainment == "primary") {
    is_rc <- rc == 1
    if (any(is_rc)) {
      p_surv <- pmax(1.0 - lookup(keys_df$ct[is_rc], keys_df$wp[is_rc]), 1e-300)
      ll <- ll + sum(log(p_surv))
    }
    if (any(!is_rc)) {
      p_obs <- pmax(lookup(keys_df$su[!is_rc], keys_df$wp[!is_rc]) - lookup(keys_df$sl[!is_rc], keys_df$wp[!is_rc]), 1e-300)
      ll <- ll + sum(log(p_obs))
    }
  } else if (ascertainment == "secondary") {
    num <- pmax(lookup(keys_df$su, keys_df$wp) - lookup(keys_df$sl, keys_df$wp), 1e-300)
    den <- pmax(lookup(keys_df$ct, keys_df$wp), 1e-300)
    ll <- sum(log(num) - log(den))
  } else {
    prob <- pmax(lookup(keys_df$su, keys_df$wp) - lookup(keys_df$sl, keys_df$wp), 1e-300)
    ll <- sum(log(prob))
  }
  ll
}

has_primarycensored <- requireNamespace("primarycensored", quietly = TRUE)

results <- list()
for (fx in manifest$fixtures) {
  fid <- fx$id
  asc <- fx$ascertainment
  growth_r <- if (!is.null(fx$growth_rate_r)) as.numeric(fx$growth_rate_r) else NULL
  df <- read.csv(file.path(base_dir, fx$file), stringsAsFactors = FALSE)
  t1 <- fromJSON(file.path(base_dir, fx$tier1_reference))
  t2 <- fromJSON(file.path(base_dir, fx$tier2_reference))

  use_tilt <- fid == "F1e_dic_tilted_primary"
  lla <- delay_loglik(df, t1$eval_points$theta_a, asc, growth_r, use_tilt)
  llb <- delay_loglik(df, t1$eval_points$theta_b, asc, growth_r, use_tilt)
  llc <- delay_loglik(df, t1$eval_points$theta_c, asc, growth_r, use_tilt)

  ref_ab <- t1$dataset_loglik$delta_ll_a_minus_b
  ref_ac <- t1$dataset_loglik$delta_ll_a_minus_c
  ok_ab <- abs((lla - llb) - ref_ab) <= max(1e-3, 1e-4 * abs(ref_ab))
  ok_ac <- abs((lla - llc) - ref_ac) <= max(1e-3, 1e-4 * abs(ref_ac))
  passed <- ok_ab && ok_ac
  detail <- sprintf("Tier1 delta_ll err=(%.2e, %.2e)", abs((lla - llb) - ref_ab), abs((lla - llc) - ref_ac))

  # Cross-check primarycensored::dprimarycensored on C1 if installed, and always run base-R Tier 2 + negative control.
  if (fid == "C1_dic_daily_short") {
    if (has_primarycensored) {
      pc_pmf <- primarycensored::dprimarycensored(
        0:8,
        pdist = plnorm,
        meanlog = t1$eval_points$theta_a$params$meanlog,
        sdlog = t1$eval_points$theta_a$params$sdlog,
        pwindow = 1,
        swindow = 1,
        D = Inf
      )
      ok_pc <- max(abs(pc_pmf - t1$canonical_checks_at_theta_a$pmf)) < 1e-6
      passed <- passed && ok_pc
      detail <- paste0(detail, sprintf("; primarycensored PMF max_err=%.2e", max(abs(pc_pmf - t1$canonical_checks_at_theta_a$pmf))))
    }

    # Tier 2 MLE via stats::optim.
    fit <- optim(c(0.0, log(0.8)), function(par) {
      -delay_loglik(df, list(family = "LogNormal", params = list(meanlog = par[1], sdlog = exp(par[2]))), "complete")
    }, method = "BFGS")
    ml <- fit$par[1]
    sl <- exp(fit$par[2])
    mean_hat <- exp(ml + 0.5 * sl^2)
    sd_hat <- sqrt((exp(sl^2) - 1) * exp(2 * ml + sl^2))
    ref_mle <- t2$reference_mle_by_family$LogNormal
    ok_mle <- abs(mean_hat - ref_mle$mean) / ref_mle$mean < 1e-3 &&
      abs(sd_hat - ref_mle$sd) / ref_mle$sd < 1e-3
    passed <- passed && ok_mle
    detail <- paste0(detail, sprintf("; Tier2 MLE mean=%.4f", mean_hat))

    # Negative control: midpoint + 0.5 fails Tier 2.
    mids <- pmax((df$s_lower - df$p_lower) + 0.5, 1e-6)
    ml_bad <- mean(log(mids))
    sd_bad <- sqrt(mean((log(mids) - ml_bad)^2))
    mean_bad <- exp(ml_bad + 0.5 * sd_bad^2)
    z_bad <- abs(mean_bad - ref_mle$mean) / ref_mle$se$mean
    results[[length(results) + 1]] <- list(
      language = "r",
      domain = "delay-distribution",
      fixture = fid,
      kind = "negative_control",
      passed = z_bad > 3.0,
      detail = sprintf("midpoint+0.5 rejected (z=%.1f > 3)", z_bad)
    )
  } else if (fid == "C4_outbreak_trunc_partial") {
    # Tier 2 MLE with forward right truncation (uniform primary approximation).
    fit <- optim(c(1.0, log(0.5)), function(par) {
      -delay_loglik(df, list(family = "LogNormal", params = list(meanlog = par[1], sdlog = exp(par[2]))), "secondary", use_tilt = FALSE)
    }, method = "L-BFGS-B", lower = c(-5, log(0.05)), upper = c(5, log(3.0)))
    ml <- fit$par[1]
    sl <- exp(fit$par[2])
    mean_hat <- exp(ml + 0.5 * sl^2)
    ref_mle <- t2$reference_mle_by_family$LogNormal
    z_ok <- abs(mean_hat - ref_mle$mean) / ref_mle$se$mean <= 1.0
    passed <- passed && z_ok
    detail <- paste0(detail, sprintf("; Tier2 trunc MLE mean=%.3f", mean_hat))

    # Negative control: unadjusted truncation underestimates mean.
    fit_bad <- optim(c(1.0, log(0.5)), function(par) {
      -delay_loglik(df, list(family = "LogNormal", params = list(meanlog = par[1], sdlog = exp(par[2]))), "complete")
    }, method = "BFGS")
    mean_bad <- exp(fit_bad$par[1] + 0.5 * exp(fit_bad$par[2])^2)
    z_bad <- (mean_bad - ref_mle$mean) / ref_mle$se$mean
    results[[length(results) + 1]] <- list(
      language = "r",
      domain = "delay-distribution",
      fixture = fid,
      kind = "negative_control",
      passed = z_bad < -3.0,
      detail = sprintf("unadjusted truncation rejected (z=%.1f < -3)", z_bad)
    )
  }

  results[[length(results) + 1]] <- list(
    language = "r",
    domain = "delay-distribution",
    fixture = fid,
    kind = "positive",
    passed = passed,
    detail = detail
  )
}

cat(toJSON(results, auto_unbox = TRUE))
cat("\n")
if (!all(vapply(results, function(r) isTRUE(r$passed), logical(1)))) quit(status = 1)

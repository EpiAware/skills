// Independent latent-variable double-interval-censored LogNormal delay model
// supporting complete (C1, C2) and secondary-ascertained right-truncated (C4) fixtures.
data {
  int<lower=1> N;
  vector[N] p_lower;
  vector[N] p_upper;
  vector[N] s_lower;
  vector[N] s_upper_eff; // clipped to min(s_upper, obs_cutoff) when truncated
  int<lower=0, upper=1> is_truncated;
  vector[N] obs_cutoff;
  real growth_r;
}
transformed data {
  // For overlapping windows (C2), positive delay requires p_time < s_upper_eff.
  vector[N] p_hi_eff;
  for (i in 1:N) {
    p_hi_eff[i] = fmin(p_upper[i], s_upper_eff[i] - 1e-6);
  }
}
parameters {
  real meanlog;
  real<lower=0.05, upper=3.0> sdlog;
  vector<lower=0, upper=1>[N] u_raw;
}
transformed parameters {
  vector[N] p_time = p_lower + u_raw .* (p_hi_eff - p_lower);
}
model {
  target += normal_lupdf(meanlog | 0.5, 1.5);
  target += normal_lupdf(sdlog | 0.6, 0.5);

  for (i in 1:N) {
    real lo = s_lower[i] - p_time[i];
    real hi = s_upper_eff[i] - p_time[i];
    real log_p_hi = lognormal_lcdf(hi | meanlog, sdlog);
    real log_p_interval;
    if (lo <= 0) {
      log_p_interval = log_p_hi;
    } else {
      real log_p_lo = lognormal_lcdf(lo | meanlog, sdlog);
      log_p_interval = log_diff_exp(log_p_hi, log_p_lo);
    }
    if (is_truncated == 1) {
      // Conditional-on-latent-p_time truncation (accurate for daily w_P = 1 on C4;
      // wide w_P near cutoff T requires marginal primary-censored CDF F_PC(T - P_L)).
      real log_denom = lognormal_lcdf(obs_cutoff[i] - p_time[i] | meanlog, sdlog);
      target += log_p_interval - log_denom;
    } else {
      target += log_p_interval;
    }
    if (abs(growth_r) > 1e-12) {
      target += growth_r * (p_time[i] - p_lower[i]);
    }
  }
}
generated quantities {
  real mean_delay = exp(meanlog + 0.5 * square(sdlog));
  real sd_delay = sqrt((exp(square(sdlog)) - 1.0) * exp(2.0 * meanlog + square(sdlog)));
  real q50_delay = exp(meanlog);
  real q95_delay = exp(meanlog + 1.6448536269514722 * sdlog);
}

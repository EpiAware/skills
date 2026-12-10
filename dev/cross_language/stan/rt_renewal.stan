// Independent generative renewal-equation NB2 Rt model using unnormalised
// neg_binomial_2_lupmf for Tier 1 delta_loglik invariance and Tier 2 HMC recovery.
functions {
  real nb2_unnorm_lpmf(array[] int y, vector mu, real phi) {
    return neg_binomial_2_lupmf(y | mu, phi);
  }

  vector compute_expected_cases(
    vector R,
    vector seed_history,
    vector gi_lag1,
    vector obs_lag0,
    int is_truncated,
    vector trunc_cdf_lag0
  ) {
    int T = num_elements(R);
    int H = num_elements(seed_history);
    int L_gi = num_elements(gi_lag1);
    int L_w = num_elements(obs_lag0);
    int L_tr = num_elements(trunc_cdf_lag0);
    vector[H + T] I_all;
    vector[T] mu;

    I_all[1:H] = seed_history;
    for (t in 1:T) {
      int idx = H + t;
      real press = 0.0;
      for (l in 1:L_gi) {
        press += gi_lag1[l] * I_all[idx - l];
      }
      I_all[idx] = R[t] * press;
    }
    for (t in 1:T) {
      int idx = H + t;
      real s = 0.0;
      for (l in 0:(L_w - 1)) {
        s += obs_lag0[l + 1] * I_all[idx - l];
      }
      if (is_truncated == 1) {
        int lag = T - t;
        real comp = (lag >= L_tr) ? 1.0 : trunc_cdf_lag0[lag + 1];
        s *= comp;
      }
      mu[t] = fmax(s, 1e-12);
    }
    return mu;
  }
}
data {
  int<lower=1> T;
  array[T] int<lower=0> y;
  int<lower=1> H;
  vector<lower=0>[H] seed_history_t1;
  int<lower=1> L_gi;
  vector<lower=0>[L_gi] gi_lag1;
  int<lower=1> L_w;
  vector<lower=0>[L_w] obs_lag0;
  int<lower=0, upper=1> is_truncated;
  int<lower=1> L_tr;
  vector<lower=0>[L_tr] trunc_cdf_lag0;
  // Tier 1 unnormalised _lupmf evaluation trajectories (a, b, c).
  vector<lower=0>[T] R_t1_a;
  real<lower=0> phi_t1_a;
  vector<lower=0>[T] R_t1_b;
  real<lower=0> phi_t1_b;
  vector<lower=0>[T] R_t1_c;
  real<lower=0> phi_t1_c;
}
parameters {
  real log_I0;
  real r_init;
  real log_R1;
  real<lower=0.01, upper=0.5> sigma_rw;
  vector[T - 1] z_rw;
  real<lower=1.0, upper=200.0> phi;
}
transformed parameters {
  vector[T] log_R;
  vector<lower=0>[T] R;
  vector<lower=0>[H] seed_hist;
  vector<lower=0>[T] mu;

  log_R[1] = log_R1;
  for (t in 2:T) {
    log_R[t] = log_R[t - 1] + sigma_rw * z_rw[t - 1];
  }
  R = exp(log_R);
  for (h in 1:H) {
    seed_hist[h] = exp(log_I0 + r_init * (h - H - 1));
  }
  mu = compute_expected_cases(R, seed_hist, gi_lag1, obs_lag0, is_truncated, trunc_cdf_lag0);
}
model {
  target += normal_lupdf(log_I0 | log(fmax(y[1], 5.0)), 1.5);
  target += normal_lupdf(r_init | 0.0, 0.15);
  target += normal_lupdf(log_R1 | 0.0, 0.5);
  target += normal_lupdf(sigma_rw | 0.08, 0.06);
  target += std_normal_lupdf(z_rw);
  target += lognormal_lupdf(phi | log(25.0), 0.7);
  target += neg_binomial_2_lupmf(y | mu, phi);
}
generated quantities {
  real delta_ll_a_minus_b;
  real delta_ll_a_minus_c;
  {
    vector[T] mu_a = compute_expected_cases(R_t1_a, seed_history_t1, gi_lag1, obs_lag0, is_truncated, trunc_cdf_lag0);
    vector[T] mu_b = compute_expected_cases(R_t1_b, seed_history_t1, gi_lag1, obs_lag0, is_truncated, trunc_cdf_lag0);
    vector[T] mu_c = compute_expected_cases(R_t1_c, seed_history_t1, gi_lag1, obs_lag0, is_truncated, trunc_cdf_lag0);
    real ll_a = nb2_unnorm_lpmf(y | mu_a, phi_t1_a);
    real ll_b = nb2_unnorm_lpmf(y | mu_b, phi_t1_b);
    real ll_c = nb2_unnorm_lpmf(y | mu_c, phi_t1_c);
    delta_ll_a_minus_b = ll_a - ll_b;
    delta_ll_a_minus_c = ll_a - ll_c;
  }
}

# Severity Estimation Pitfalls and Reference Formulae

Consult this guide during Stages 1 and 2 to avoid common real-time CFR, HFR, and IFR failure modes.

## 1. Real-Time Growth Bias in Naive `D(T)/C(T)`

During exponential growth, many recently reported cases have not yet had time to die, so dividing cumulative deaths by cumulative cases severely underestimates severity ([Garske et al. 2009](https://doi.org/10.1136/bmj.b2840)).
For aggregate daily cases `C_t` and a 0-indexed onset-to-death PMF `f_d` (`d = 0..D`, summing to `1`), compute expected resolved cases via forward convolution ([Nishiura et al. 2009](https://doi.org/10.1371/journal.pone.0006852)):

$$u_t = \sum_{d=0}^{\min(t-1, D)} f_d \, C_{t-d}, \qquad \mathbb{E}[D_t] = p \, u_t.$$

## 2. Competing-Risks Bias in Resolved-Outcome `D(T)/(D(T) + R(T))`

Restricting to resolved linelist cases biases CFR upward whenever onset-to-death is shorter than onset-to-recovery, and downward whenever death takes longer than recovery ([Ghani et al. 2005](https://doi.org/10.1093/aje/kwi230)).
For a primary-ascertained cohort censored at `c_i = T - P_i`, the parametric mixture-cure likelihood retains all right-censored individuals:

$$\ell = \sum_{i \in \text{death}} \left(\log p + \log f_D(t_i)\right) + \sum_{i \in \text{rec}} \left(\log(1 - p) + \log f_R(t_i)\right) + \sum_{i \in \text{cens}} \log\!\left(p \, S_D(c_i) + (1 - p) \, S_R(c_i)\right).$$

Non-parametric competing-risks Aalen–Johansen cumulative incidence avoids parametric tail assumptions but can lose identifiability early in an outbreak before outcome tails are observed ([Jewell et al. 2007](https://doi.org/10.1002/sim.2700)).

## 3. Ascertainment Pyramid and Relative CFR Invariance

If surveillance detects a constant fraction `alpha` of infections across subgroups, absolute CFR scales by `1 / alpha` while relative CFR `p_g / p_ref` cancels `alpha` identically ([Reich et al. 2012](https://doi.org/10.1111/j.1541-0420.2011.01709.x)).
When ascertainment varies by age or severity, explicit demography and serosurvey adjustment is needed to bridge CFR to IFR ([Verity et al. 2020](https://doi.org/10.1016/S1473-3099(20)30243-7)).

## 4. Instantaneous versus Overall Severity

When variants, vaccines, or clinical care shift mortality risk over time, cumulative overall CFR lags behind real-time changes.
Model cohort-indexed instantaneous CFR `p(t)` over onset time rather than assuming stationary severity ([Overton et al. 2022](https://doi.org/10.1371/journal.pcbi.1010554)).

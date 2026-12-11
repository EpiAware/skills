# Transmission-Pair Methodology Reference

This reference collects the exact likelihoods and bias relationships cited across Stages 1 to 4.

## 1. Signed Daily Doubly Interval-Censored Serial Interval Likelihood (`P1`)

Consider primary onset $t_1 \sim \text{Uniform}(0, 1)$ and continuous serial interval $S \sim \text{Normal}(\mu, \sigma)$.
The exact probability that secondary onset $t_2 = t_1 + S$ falls in daily bin $[k, k + 1)$ for integer $k \in \mathbb{Z}$ is:

$$P(k \le t_2 < k + 1) = G(k + 1) - 2G(k) + G(k - 1)$$

where $G(x) = (x - \mu)\Phi\!\left(\frac{x - \mu}{\sigma}\right) + \sigma^2 \phi_{\mu,\sigma}(x)$ and $\phi_{\mu,\sigma}(x)$ is the $\text{Normal}(\mu, \sigma)$ density.
Presymptomatic spread yields $P(S < 0) = \Phi(-\mu / \sigma) > 0$.
Dropping or reversing negative pairs destroys the lower tail and biases $\mu$ upward and $\sigma$ downward ([Charniga et al. 2024](https://doi.org/10.1371/journal.pcbi.1012520) Table 3; [Martínez et al. 2020](https://doi.org/10.1056/NEJMoa2009040); [andv-linelist-analysis](https://epiforecasts.io/andv-linelist-analysis/dev)).

## 2. Ambiguous Multi-Infector Mixture Likelihood (`P2`)

For infectee $i$ with candidate infector set $\mathcal{C}_i$ and prior weights $w_{ik}$ ($\sum_{k \in \mathcal{C}_i} w_{ik} = 1$), marginalise over the unknown true infector inside the log ([Vink, Bootsma & Wallinga 2014](https://doi.org/10.1093/aje/kwu209); [Kenah 2011](https://doi.org/10.1093/biostatistics/kxq068)):

$$\ell(\theta) = \sum_{i=1}^{N} \log \left( \sum_{k \in \mathcal{C}_i} w_{ik} \, P_{\text{ic}}(s_{L,i}, s_{U,i} \mid p_{L,ik}, p_{U,ik}; \theta) \right)$$

Here $P_{\text{ic}}$ denotes the doubly interval-censored pair probability for candidate infector $k$.
Picking the nearest preceding candidate systematically biases the mean downward, whereas picking the earliest candidate biases the mean upward.
For household or tree data with coprimary and tertiary routes, include route weights explicitly or compare against high-confidence single-infector pairs.

## 3. Joint Generation Interval from `SI` and Incubation (`P3`)

Because symptom onset follows infection by the incubation period, $S = G + I_2 - I_1$ ([Lehtinen, Ashcroft & Bonhoeffer 2021](https://doi.org/10.1098/rsif.2020.0756); [Hart et al. 2022](https://doi.org/10.7554/eLife.70767)).
Under independent $G$, $I_1$, and $I_2$ with shared incubation distribution $I$, $\mathbb{E}[S] = \mathbb{E}[G]$ while $\operatorname{Var}(S) = \operatorname{Var}(G) + 2\operatorname{Var}(I) - 2\operatorname{Cov}(G, I_1)$ simplifies to $\operatorname{Var}(G) + 2\operatorname{Var}(I) > \operatorname{Var}(G)$ only when $\operatorname{Cov}(G, I_1) = 0$.
Ignoring positive correlation between an infector's incubation period and generation interval underestimates $\operatorname{Var}(G)$ when delays arise from a shared infection process.
For an optional joint event-time approach linking latent period, incubation period, generation interval, and serial interval under one censoring and truncation observation model, see [Jamieson et al. (2026)](https://doi.org/10.64898/2026.09.21.26363521) alongside [Park, Champredon & Dushoff (2020)](https://doi.org/10.1098/rsif.2019.0719) and [Park et al. (2024)](https://doi.org/10.1101/2024.01.12.24301247).
Mechanistic or viral-load models remain strictly optional rather than mandatory.
Substituting `SI` variance directly into renewal-equation `R_t` models attenuates $|R_t - 1|$ toward 1 whenever `SI` overstates `GI` variance.
When $G \sim \text{Gamma}(\alpha_G, \theta_G)$ and $I_1, I_2 \sim \text{Gamma}(\alpha_I, \theta_I)$, the exact daily doubly interval-censored integer probability of $S$ has closed-form characteristic function $\varphi_G(\omega)\,(1 + \theta_I^2 \omega^2)^{-\alpha_I}\,\operatorname{sinc}^2(\omega / 2\pi)$.

## 4. Intrinsic vs Realised `GI` and Dynamical Bias

During exponential growth at rate $r$, backward realised generation intervals are exponentially tilted toward shorter lags, $b(\tau) \propto g(\tau)\,e^{-r\tau}$ ([Champredon & Dushoff 2015](https://doi.org/10.1098/rspb.2015.2026); [Britton & Scalia Tomba 2019](https://doi.org/10.1098/rsif.2018.0670)).
Forward intervals match intrinsic $g(\tau)$ once right truncation at cutoff $T$ is modelled ([Park, Champredon & Dushoff 2020](https://doi.org/10.1098/rsif.2019.0719)).
Always condition on the pair observation horizon before cutoff $T$ and declare whether the reported estimand is intrinsic or realised.

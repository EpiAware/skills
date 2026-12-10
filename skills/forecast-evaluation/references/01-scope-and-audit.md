# Stage 1 Scope and Data Audit

Establish the evaluation scope, target alignment, and observation vintages before producing plots or computing scores.

## Target Estimand and Forecast Representation

Record the exact forecast quantity (incident counts, hospitalisations, or deaths), spatial and temporal resolution, and forecast representation (sample trajectories, quantile grid, or discrete PMF).
Confirm whether each model emits joint sample trajectories across horizons and locations or marginal quantiles only, because multivariate scores (`es` and `vs`) require matched joint trajectories.

## Origin and Target Alignment

Verify that every forecast row carries an explicit `origin` (issue or forecast date), `horizon`, `location`, and `target_date` matching `origin + horizon`.
Audit missingness across models and flag any model that skips hard origins, surge periods, or specific locations so later comparisons restrict to matched targets.

## Observation Vintage Audit

Separate `y_as_of_origin` (observations available when the forecast was issued, or at initial publication) from `y_matured` (settled observations after reporting revisions).
Document reporting lag and revision behaviour so Stage 2 plots and Stage 4 sensitivity checks cover both vintages.

## Pre-Specified Phase Stratification

Any phase or regime stratification (for example exponential growth, plateau, or decline) must be pre-specified using only information observable at the forecast `origin`.
Do not stratify or subset evaluation targets by realised outcome magnitude, because restricting to extreme outcomes induces the forecaster's dilemma (Lerch et al. 2017).
Explicitly ban model-dependent interim targets, such as treating one candidate model's latent state or nowcast as truth to score competing models.

## Stage 1 Exit Gate

Append a `## Stage 1: Scope and Data Audit` entry to `evaluation-analysis-log.md` recording:

- Target estimand, forecast representation, and quantile or draw grid
- Target alignment and missingness audit across models
- Available observation vintages (`y_as_of_origin` and `y_matured`)
- Pre-specified origin-available phase definition (if stratified)

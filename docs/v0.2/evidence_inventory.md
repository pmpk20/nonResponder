# Evidence inventory for literature priors

Updated 2026-12-11. The CSV contains 168 published-evidence rows.
`high` denotes extraction from source tables, `medium` secondary notes,
and `low` direction only. Alternative specifications, outcomes and subgroups
reuse samples and must not be pooled with their primary rows.

## Usable estimates per predictor (independent samples, primary specification)

Published literature only.

| Predictor | Effect + SE | Effect, no SE | Direction only | Independent sources |
|---|---|---|---|---|
| age | 4 (+1 in bands) | 0 | 0 | F&H ANES, F&H GSS, Hill & Willis (unit unclear), Rosche (LISS); Kostadintcheva age bands |
| female | 5 | 0 | 0 | ANES, GSS, H&W, Rosche, Kostadintcheva |
| nonwhite | 4 | 0 | 0 | ANES, GSS, H&W (Black and Hispanic terms), Kostadintcheva (White); Rosche migrant is a different construct |
| education_1to5 | 2 (+2 in years, +1 binary degree) | 0 | 0 | ANES, GSS; H&W and Rosche years; Kostadintcheva degree |
| employed | 3 | 0 | 0 | ANES, GSS, Kostadintcheva |
| own_home | 4 | 0 | 0 | ANES, GSS, Kostadintcheva, Rosche |
| lives_alone, n_children, income_level, language_or_foreign_born | 2 each | 0 | 0 | ANES, GSS only (Rosche household size and Kostadintcheva couple are different constructs) |
| item nonresponse (nr: income_missing) | 2 (binary) | 1 sample x 3 waves (count) | 1 | ANES, GSS, R&G; Loosveldt (dir.) |
| log_duration (speed index) | 1 (per minute) | 1 sample x 3 waves | 0 | Kostadintcheva (own time per minute, negative); R&G (positive); H&W observed length negative |
| mobile | 1 (OR + CI) | 1 sample x 3 waves | 0 | Roberts, R&G |
| days_since_start (response latency) | 1 | 0 | 0 | ANES; Kostadintcheva gap since last invitation is a different construct |
| final_comment_any | 1 | 0 | 0 | ANES |
| survey_evaluation (new, optional) | 2 | 0 | 0 | Rosche enjoyment person-mean (1-7); Kostadintcheva did not enjoy previous survey (binary) |
| realised_burden | 1 (RCT) + 1 (IV, per task request) + 1 (per minute of survey length) | 1 (rates) | 3 | Lynn; Mitchell & Jaeckle; Kostadintcheva; Hoogendoorn & Sikkel; others dir. |
| consent_household, further_involvement | 0 | 0 | 1 each | Uhrig (dir.) |
| nondiff_flat_share, duplicate_flag | 0 | 0 | 1 each | Hillygus et al. (abstract) |
| away_log, fast_for_burden, realised_share_loops | 0 | 0 | 0 | none |
| panel_activity_history (not in nr) | 0 | 1 sample x 3 waves | 2 | R&G; Kern; Goritz & Wolff |

Single-study terms with no nr predictor (topic interest, motivation, negative
comment, interviewer ratings, personality, interview mode, voting) are in the
CSV. Collins & Kern (2025) pooled five German panels for prediction only (no
coefficients): one method-precedent row, k unchanged.

**Could support pooling (>= 3 comparable estimates):** female (5), own_home
(4), nonwhite (4), age (4 with Hill & Willis) and employed (3) now reach k >= 3
with mostly comparable units. Between-study spread is large, so tau is weakly
identified, but a two-study table is no longer the binding constraint for
these five. Education still mixes scales. Paradata, commitment and burden
predictors stay at k <= 2 on any common unit.

## Shipped prior

Only published studies enter `nr_weights`. With k >= 3 estimates, pooling
uses DerSimonian-Laird random effects; otherwise it uses inverse-variance.
`Prior_SD` includes the between-study spread. Each row records its inputs,
k, tau and scale assumptions in `Conversion`. The optional survey evaluation
coefficient retains a deliberately wide prior. These are transportability
assumptions, not validated predictions.

## Harmonisation problems

1. **Effect scales.** Logit coefficients (F&H), AMEs on P(response) with
   no SEs (R&G), probit marginal effects (H&W), odds ratios with CIs
   (Roberts), raw rates (Lynn, Hoogendoorn). Converting AMEs to log-odds needs
   p(1-p); some outcomes are response, others nonresponse.
2. **Missing SEs.** R&G report stars only. The CSV gives SE bounds implied by
   the stars, which are too wide for prior SDs. F&H print an age SE of 0.00.
3. **Units and SDs.** Only R&G report predictor SDs (Table 1). F&H give
   group means only. Education and income scales, children under 6, and speed
   index vs log duration do not map one to one; keep priors per natural unit.
4. **Outcome definitions.** Only Lynn (W1 to W2, 12 months), Hill & Willis
   (W2 to W3, 24 months) and Roberts (W1 to W2) are next-wave. F&H model W1
   to W5 (ANES, about 4 months, skipping allowed) and W1 to W3 (GSS, 48
   months, absorbing). R&G model W1 to W3/W5/W7 with all members re-invited.
   None separates non-contact from refusal in web panels.
5. **Adjustment sets.** Estimates change with the covariates. In R&G the
   speed-index AME falls from about -0.15 to about 0 once panel participation
   history is added, and smartphone shrinks from -0.08 to -0.04 with the
   other paradata. Priors from rich models do not suit sparse nr models.
6. **Panel types.** One opt-in web panel (R&G), two probability online, three
   probability interviewer panels. Between-panel heterogeneity likely exceeds
   any within-study SE.
7. **Dependence.** R&G's three transitions share one sample, and the ANES
   and GSS rows share one specification.

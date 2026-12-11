# Literature weights for the prior score (score B). Effects are log-odds of
# next-wave nonresponse per natural unit of the source paper. Run from the
# package root: Rscript data-raw/nr_weights.R
ivpool <- function(b, se) c(sum(b / se^2) / sum(1 / se^2), sqrt(1 / sum(1 / se^2)))

FH <- "Frankel, L. L. and Hillygus, D. S. (2014). Looking beyond demographics: panel attrition in the ANES and GSS. Political Analysis 22(3), 336-353."
FH_DOI <- "10.1093/pan/mpt020"
FH_POP <- "US: ANES 2008-2009 online probability panel and GSS 2006-2010 face-to-face panel"
FH_OUT <- "Attrition: no interview at a later panel wave"
RG <- "Rossmann, J. and Gummer, T. (2016). Using paradata to predict and correct for panel attrition. Social Science Computer Review 34(3), 312-332."
RG_DOI <- "10.1177/0894439315587258"
RB <- "Roberts et al. (2022). Journal of Official Statistics, Table 3."
RB_DOI <- "10.2478/jos-2022-0043"
UH <- "Uhrig, S. C. N. (2008). The nature and causes of attrition in the British Household Panel Survey. ISER Working Paper 2008-05."
UH_URL <- "https://www.iser.essex.ac.uk/research/publications/working-papers/iser/2008-05"

row <- function(Predictor, Family, Evidence, Effect = 0, Standard_Error = NA_real_,
                Effect_Unit = "per category", Direction = sign(Effect),
                Reference_Weight_Per_SD = 0, Conversion = "", Source_Population = "",
                Source_Outcome = "", Citation = "", DOI_Or_URL = "") {
  tibble::tibble(Predictor = Predictor, Family = Family, Evidence = Evidence,
                 Direction = as.integer(Direction),
                 Effect = if (Evidence == "direction") NA_real_ else Effect,
                 Effect_Unit = Effect_Unit, Standard_Error = Standard_Error,
                 Reference_Weight_Per_SD = Reference_Weight_Per_SD,
                 Conversion = Conversion, Source_Population = Source_Population,
                 Source_Outcome = Source_Outcome, Citation = Citation, DOI_Or_URL = DOI_Or_URL)
}
RO <- "Rosche, B., Bons, H., Hox, J. and de Leeuw, E. (2025). Survey attitude as indicator for survey climate and as predictor of nonresponse and attrition in a probability-based online panel. Survey Research Methods 19(2), 279-293."
RO_DOI <- "10.18148/srm/2025.v19i2.8273"
KO <- "Kostadintcheva, K., Kuha, J. and Sturgis, P. (2025). Survey experience and nonresponse in an online probability panel: a survival analysis. arXiv preprint 2505.03971."
KO_DOI <- "https://arxiv.org/abs/2505.03971"

# Further estimates pooled with Frankel and Hillygus, on the log-odds scale of
# nonresponse, per the nr unit. Rosche et al. (2025), Table 5, model M1
# (p. 287): exp(B) of a discrete-time dropout model per year, LISS 2008-13
# (link function not stated: taken as log odds; a log hazard ratio is close
# when the per-wave hazard is small, intercept 0.082). SE by the delta method.
# Kostadintcheva et al. (2025), Table A3 main-effects model (p. 31): logit of
# first nonresponse at the next invitation, UK online probability panel.
ro <- function(e, se) c(log(e), se / e)
EXTRA <- list(
  age = list(b = ro(0.999, 0.001)[1], se = ro(0.999, 0.001)[2], cite = RO,
             label = "Rosche et al. (2025) LISS exp(B) 0.999 (0.001) per year of age at first wave"),
  education_1to5 = list(b = ro(0.983, 0.005)[1] * 3.38 / 1.242,
                        se = ro(0.983, 0.005)[2] * 3.38 / 1.242, cite = RO,
                        label = paste("Rosche et al. (2025) LISS exp(B) 0.983 (0.005) per year of education,",
                                      "converted by matching SDs (years SD 3.38, Table 1, p. 281; 1-5 scale",
                                      "SD 1.242, Census 2021 reference): an assumption")),
  nonwhite = list(b = 0.076, se = 0.053, cite = KO,
                  label = "Kostadintcheva et al. (2025) UK online probability panel: White -0.076 (0.053), sign flipped"),
  employed = list(b = -0.002, se = 0.039, cite = KO,
                  label = "Kostadintcheva et al. (2025) UK online probability panel: in work -0.002 (0.039)"),
  own_home = list(b = c(-0.221, ro(1.004, 0.047)[1]), se = c(0.036, ro(1.004, 0.047)[2]),
                  cite = paste(KO, RO),
                  label = paste("Kostadintcheva et al. (2025) UK online probability panel: own home -0.221 (0.036);",
                                "Rosche et al. (2025) LISS exp(B) 1.004 (0.047) for a self-owned dwelling"))
)
EXTRA$female <- list(b = c(ro(0.965, 0.028)[1], -0.001), se = c(ro(0.965, 0.028)[2], 0.033), cite = paste(RO, KO),
                     label = paste("Rosche et al. (2025) LISS exp(B) 0.965 (0.028);",
                                   "Kostadintcheva et al. (2025) UK online probability panel: male 0.001 (0.033), sign flipped"))

# Pooling. With three or more studies: DerSimonian-Laird random effects, so the
# weight of each study is 1 / (SE^2 + tau^2). This answers "how much weight
# should one large study get": when studies disagree (tau large) no single
# precise study dominates; when they agree it reduces to inverse-variance.
# Fewer than three studies: inverse-variance (tau not estimable, set to 0).
# Prior_SD = sqrt(SE^2 + tau^2): the spread expected for a new panel.
repool <- function(b, se) {
  w <- 1 / se^2
  fe <- sum(w * b) / sum(w)
  if (length(b) < 3) return(c(fe, sqrt(1 / sum(w)), 0))
  q <- sum(w * (b - fe)^2)
  tau2 <- max(0, (q - (length(b) - 1)) / (sum(w) - sum(w^2) / sum(w)))
  ws <- 1 / (se^2 + tau2)
  c(sum(ws * b) / sum(ws), sqrt(1 / sum(ws)), sqrt(tau2))
}
TAU <- c()

fh <- function(Predictor, b, se, unit, ref, conv = "") {
  x <- EXTRA[[Predictor]]
  p <- repool(c(b, x$b), c(se, x$se))
  TAU[Predictor] <<- p[3]
  extra_text <- paste0(
    if (!is.null(x)) paste0(" Pooled with: ", x$label, ".") else "",
    sprintf(" Method: %s; k = %d; tau = %.4f. Frankel and Hillygus alone: %.4f (%.4f).",
            if (length(c(b, x$b)) >= 3) "DerSimonian-Laird random effects" else "inverse-variance",
            length(c(b, x$b)), p[3], ivpool(b, se)[1], ivpool(b, se)[2]))
  row(Predictor, "D", "effect", p[1], p[2], unit, Reference_Weight_Per_SD = ref,
      Conversion = paste0("ANES and GSS full-model logit coefficients ",
                          "(Tables 3-4): ANES ", b[1], " (", se[1], "), GSS ", b[2], " (", se[2], ").",
                          extra_text, if (nzchar(conv)) paste0(" ", conv) else ""),
      Source_Population = paste0(FH_POP, if (!is.null(x)) "; plus the sources in Conversion" else ""),
      Source_Outcome = FH_OUT,
      Citation = trimws(paste(FH, if (!is.null(x)) x$cite else "")),
      DOI_Or_URL = FH_DOI)
}
null_row <- function(Predictor, Family, unit, citation, doi, conv) {
  row(Predictor, Family, "null", 0, Effect_Unit = unit, Conversion = conv,
      Citation = citation, DOI_Or_URL = doi)
}
rg_beta <- -mean(c(-0.135, -0.172, -0.151)) * 0.23 / (0.8 * 0.2)

base <- rbind(
  fh("age", c(-0.01, -0.01), c(0.004, 0.006), "per year", -0.164,
     "SEs printed as 0.00 and 0.01; taken as 0.004 and 0.006."),
  fh("female", c(0.16, 0.17), c(0.13, 0.15), "per category", 0.081),
  fh("education_1to5", c(-0.16, -0.21), c(0.07, 0.07), "per point on a 1-5 scale", -0.157,
     "Scale: 1 no school-leaving qualification, 2 school-leaving, 3 some post-school, 4 degree, 5 postgraduate. UK mapping (None 1, GCSE 2, A-level or vocational 3, degree 4) is approximate."),
  fh("nonwhite", c(0.52, 0.09), c(0.16, 0.18), "per category", 0.140, "US evidence."),
  fh("employed", c(-0.36, -0.08), c(0.14, 0.17), "per category", -0.118),
  fh("own_home", c(-0.02, -0.15), c(0.16, 0.17), "per category", -0.040),
  fh("lives_alone", c(0.09, 0.44), c(0.22, 0.18), "per category", 0.117),
  fh("n_children", c(0.17, -0.00), c(0.10, 0.13), "per child", 0.106,
     "Source counts children under 6; applied to children of any age."),
  fh("income_missing", c(0.66, 0.48), c(0.28, 0.34), "per category", 0.143,
     "Source term: refused a wave-1 question."),
  # Response speed has conflicting published signs; allow updating from outcomes.
  null_row("log_duration", "P", "per SD", RG, RG_DOI,
           paste("Prior mean 0 (direction learned from data). Published value kept for reference:",
                 sprintf("%.4f per SD of log duration.", rg_beta),
                 "Table 3 separate-model AMEs of the response speed index on P(response):",
                 "-0.135, -0.172, -0.151 (waves 3, 5, 7); index SD 0.23; mean AME per SD",
                 "divided by p(1 - p) at p = 0.8. Sign contested: Hill and Willis (2001) find the",
                 "opposite; speed also tracks cognitive ability by age (Kalasho et al. 2026).")),
  # Mobile retains the published effect.
  row("mobile", "P", "effect", -log(0.630), (log(1.01) - log(0.394)) / (2 * 1.96), "per category",
      Reference_Weight_Per_SD = 0.187,
      Conversion = "PC vs mobile browser, wave-2 dropout OR 0.630 [0.394, 1.01]; sign flipped for mobile; SE from the CI.",
      Source_Population = "Web panel (see source)", Source_Outcome = "Dropout at wave 2",
      Citation = RB, DOI_Or_URL = RB_DOI),
  null_row("fast_for_burden", "P", "per category", paste(RG, "Hill and Willis (2001): conflicting signs."),
           RG_DOI, "Conflicting evidence: weight 0."),
  null_row("nondiff_flat_share", "P", "per unit share",
           "Hillygus, Jackson and Young (2014), abstract only.", "10.1002/9781118763520.ch10",
           "Sign uncertain once pace is controlled: weight 0."),
  null_row("away_log", "P", "per log second", "No study located.", "", "No evidence: weight 0."),
  null_row("duplicate_flag", "P", "per category", "No study located.", "", "No evidence: weight 0."),
  null_row("days_since_start", "P", "per day", "No study located.", "", "No evidence: weight 0."),
  row("consent_household", "C", "direction", Direction = -1,
      Conversion = "Engagement predicts staying; unit weight U per SD with the published sign (a convention, not an estimate).",
      Source_Population = "UK: British Household Panel Survey", Source_Outcome = "Attrition",
      Citation = UH, DOI_Or_URL = UH_URL),
  row("further_involvement", "C", "direction", Direction = -1,
      Conversion = "Engagement predicts staying; unit weight U per SD with the published sign (a convention, not an estimate).",
      Source_Population = "UK: British Household Panel Survey", Source_Outcome = "Attrition",
      Citation = UH, DOI_Or_URL = UH_URL),
  row("final_comment_any", "C", "effect", -0.19, 0.18, "per category", Reference_Weight_Per_SD = -0.094,
      Conversion = "Table 3: no answer to the closing comment question +0.19 (0.18), ANES only; sign flipped for giving a comment.",
      Source_Population = FH_POP, Source_Outcome = FH_OUT, Citation = FH, DOI_Or_URL = FH_DOI),
  # Optional: an end-of-survey rating, higher = more positive (enjoyed more,
  # less burdensome). Two estimates per SD of the rating, inverse-variance pooled.
  row("survey_evaluation", "C", "effect",
      ivpool(c(log(0.740) * 0.72, -0.315 * sqrt(0.32 * 0.68)),
             c(0.020 / 0.740 * 0.72, 0.038 * sqrt(0.32 * 0.68)))[1],
      ivpool(c(log(0.740) * 0.72, -0.315 * sqrt(0.32 * 0.68)),
             c(0.020 / 0.740 * 0.72, 0.038 * sqrt(0.32 * 0.68)))[2], "per SD",
      Conversion = paste("Rosche et al. (2025) Table 5 M2 (p. 287): enjoyment person-mean exp(B) 0.740 (0.020)",
                         "per point on 1-7, times its SD 0.72 (Table 1, p. 281); a mean over waves 2008-13, so",
                         "it overstates what one wave can show. Kostadintcheva et al. (2025) Table 2 (p. 14):",
                         "did not enjoy all of the previous survey +0.315 (0.038), sign flipped, times the SD of",
                         "a binary with 32% not enjoying (p. 9). Two panels, two constructs: Prior_SD is set",
                         "wide (the size of the effect). Perceived burden (Rosche: exp(B) 1.160 per point,",
                         "SD 0.62) maps here reversed."),
      Source_Population = "Netherlands: LISS probability online panel; UK: online probability panel (Verian Public Voice)",
      Source_Outcome = "Dropout per year (LISS); first nonresponse at the next invitation (UK)",
      Citation = paste(RO, KO), DOI_Or_URL = paste(RO_DOI, KO_DOI)),
  null_row("realised_burden", "B", "per point",
           paste("Lynn, P. (2014). Longer interviews may not affect subsequent survey participation propensity. Public Opinion Quarterly 78(2), 500-509.",
                 "Mitchell, A. and Jaeckle, A. (2026). How panel members react to multiple requests for additional data over time. Understanding Society Working Paper 2026-01."),
           "10.1093/poq/nfu015",
           paste("Randomised length had no effect on next-wave response: weight 0. Mitchell and Jaeckle",
                 "(2026, Table 3, p. 28; IV) find each extra task request lowers next annual interview",
                 "participation by 0.5 percentage points (SE 0.3): a different unit (task requests, not",
                 "GfS+ points), so kept in the evidence inventory only.")),
  null_row("realised_share_loops", "B", "per unit share",
           "Lynn, P. (2014). Public Opinion Quarterly 78(2), 500-509.", "10.1093/poq/nfu015",
           "No evidence: weight 0.")
)
# Reference_Weight_Per_SD: Effect x a public reference SD (docs/v0.2/reference_sds.csv).
# Census 2021 England and Wales unless noted: age (TS007, 16+), female (TS008),
# education 1-5 (TS067 with the LFS postgraduate share), nonwhite (TS021),
# employed (TS066), own_home (RM176), lives_alone (TS003/TS067), n_children
# (dependent children per household); mobile (device of online Census 2021
# returns); income_missing and final_comment_any (Frankel and Hillygus 2014,
# the effects' own source). "per SD" effects need no SD.
REF_SD <- c(age = 19.41, female = 0.4999, education_1to5 = 1.242, nonwhite = 0.3866,
            employed = 0.4948, own_home = 0.4772, lives_alone = 0.3610, n_children = 0.934,
            income_missing = 0.218, mobile = 0.4959, final_comment_any = 0.263)
eff <- base$Evidence == "effect"
stopifnot(all(base$Predictor[eff & base$Effect_Unit != "per SD"] %in% names(REF_SD)))
base$Reference_Weight_Per_SD <- ifelse(!eff, 0,
  round(ifelse(base$Effect_Unit == "per SD", base$Effect, base$Effect * REF_SD[base$Predictor]), 3))
base$Prior_Mean <- ifelse(base$Evidence == "effect", base$Effect,
                          ifelse(base$Evidence == "null", 0, NA_real_))
base$Prior_SD <- ifelse(base$Evidence == "effect",
                        ifelse(is.na(base$Standard_Error), abs(base$Effect), base$Standard_Error), 0.5)
# Pooled rows: add the between-study spread.
pooled <- base$Predictor %in% names(TAU)
base$Prior_SD[pooled] <- sqrt(base$Standard_Error[pooled]^2 + TAU[base$Predictor[pooled]]^2)
# Wide prior for the two-study survey_evaluation row (see its Conversion).
base$Prior_SD[base$Predictor == "survey_evaluation"] <- abs(base$Effect[base$Predictor == "survey_evaluation"])
base$Prior_Unit <- ifelse(base$Evidence == "effect", base$Effect_Unit, "per SD")
nr_weights <- rbind(cbind(base[, 1], Outcome = "no_complete", base[, -1]),
                    cbind(base[, 1], Outcome = "no_record", base[, -1]))
nr_weights <- tibble::as_tibble(nr_weights)
stopifnot(!anyDuplicated(nr_weights[, c("Predictor", "Outcome")]))
usethis::use_data(nr_weights, overwrite = TRUE)

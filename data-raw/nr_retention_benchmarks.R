# Published retention estimates, compiled 2026-10-06; provisional coverage.
# One row per published estimate.
# Run from the package root: Rscript data-raw/nr_retention_benchmarks.R
b <- function(Survey, Country, Panel_Type, Mode, Wave_From, Wave_To, Gap_Months,
              Base, Retention, Computed, Citation, DOI_Or_URL, Note = "") {
  tibble::tibble(Survey, Country, Panel_Type, Mode,
                 Wave_From = as.integer(Wave_From), Wave_To = as.integer(Wave_To),
                 Gap_Months, Outcome_Definition = "no_complete", Base,
                 Nonresponse_Rate = round(1 - Retention, 4), Computed,
                 Citation, DOI_Or_URL, Note)
}
nr_retention_benchmarks <- rbind(
  b("COVID-19 Psychological Research Consortium (C19PRC)", "UK", "opt_in_multi", "Web",
    1, 2, 1, "Wave 1 respondents (N = 2,025)", 0.694, FALSE,
    "McBride et al. (2020), International Journal of Population Data Science",
    "https://doi.org/10.23889/ijpds.v5i4.1704",
    "Qualtrics drawing on over 20 online sample providers"),
  b("COVID-19 Psychological Research Consortium (C19PRC)", "UK", "opt_in_multi", "Web",
    1, 3, 4, "Wave 1 respondents (N = 2,025)", 0.576, FALSE,
    "McBride et al. (2020), International Journal of Population Data Science",
    "https://doi.org/10.23889/ijpds.v5i4.1704", "All previous respondents re-invited"),
  b("COVID Future Panel Survey", "US", "opt_in_multi", "Web",
    1, 2, 4.7, "All wave 1 respondents (9,265)", 0.311, TRUE,
    "Chauhan et al. (2022), arXiv:2208.12618", "https://arxiv.org/abs/2208.12618",
    "Mixed sources (about 60% Qualtrics panel); recontacted by researcher email, not the panel"),
  b("British Election Study Internet Panel", "UK", "opt_in_single", "Web",
    1, 2, 3, "Wave 1 respondents (30,590)", 0.878, TRUE,
    "British Election Study 2014-2026 combined waves 1-30 codebook",
    "https://www.britishelectionstudy.com/wp-content/uploads/2025/09/Bes_wave30Documentationv30.0.pdf",
    "YouGov panel; codebook prints 88.9% using a different base"),
  b("GLES 2013 campaign panel", "DE", "opt_in_single", "Web",
    1, 3, 1, "Wave 1 respondents (5,256)", 0.843, FALSE,
    "Rossmann and Gummer (2016), Social Science Computer Review",
    "https://doi.org/10.1177/0894439315587258", "Waves 2 to 3 weeks apart"),
  b("NatCen Panel", "UK", "probability_online", "Web then phone",
    1, 2, 11, "July 2020 completers", 0.855, TRUE,
    "UK Data Service SN 8911 technical information",
    "https://doc.ukdataservice.ac.uk/doc/8911/mrdoc/pdf/8911_technical_information.pdf"),
  b("German Internet Panel (2012 cohort)", "DE", "probability_online", "Web",
    1, 2, 2, "All registered members", 0.731, FALSE,
    "Blom et al. (2015), Field Methods", "https://doi.org/10.1177/1525822X15574494",
    "Base is registered members, not wave 1 respondents"),
  b("Understanding Society Innovation Panel", "UK", "probability_interviewer", "CAPI",
    1, 2, 12, "Wave 1 respondents excluding known deaths", 0.703, TRUE,
    "Lynn (2014), Public Opinion Quarterly", "https://doi.org/10.1093/poq/nfu015"),
  b("English Longitudinal Study of Ageing", "UK", "probability_interviewer", "CAPI",
    1, 2, 24, "Core members eligible at wave 2", 0.82, FALSE,
    "ELSA Waves 1-5 user guide (IFS), section 4.4", "https://www.elsa-project.ac.uk/"),
  b("Millennium Cohort Study", "UK", "probability_interviewer", "CAPI",
    1, 2, 24, "MCS1 productive families (18,552)", 0.803, TRUE,
    "MCS Technical Report on Response, 3rd edition (CLS)", "https://cls.ucl.ac.uk/",
    "Family-level response"),
  b("German Mobility Panel (MOP), 2015 cohort", "DE", "probability_other", "Travel diary",
    1, 2, 12, "Previous-year participants (persons)", 0.81, FALSE,
    "KIT, Bericht MOP 2019/2020, Tabelle 3-3",
    "https://mobilitaetspanel.ifv.kit.edu/downloads/Bericht_MOP_19_20.pdf")
)
stopifnot(all(nr_retention_benchmarks$Nonresponse_Rate > 0 &
                nr_retention_benchmarks$Nonresponse_Rate < 1))
usethis::use_data(nr_retention_benchmarks, overwrite = TRUE)

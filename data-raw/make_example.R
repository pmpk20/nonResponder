# Simulated Qualtrics wave-1 export for nonResponder tests and examples.
# No real respondents. Seed fixed for reproducibility.
# Run from the package root: Rscript data-raw/make_example.R
set.seed(20261006)
n <- 300
status <- c(rep("preview", 10), rep("test", 2), rep("screen_out", 8),
            rep("no_consent", 6), rep("breakoff", 60), rep("complete", n - 86))
status <- sample(status)
id <- sprintf("P%04d", seq_len(n))
comp <- which(status == "complete")
id[comp[2]] <- id[comp[1]]; id[comp[4]] <- id[comp[3]]; id[comp[6]] <- id[comp[5]]  # 3 participants with 2 completes
bo <- which(status == "breakoff")
id[bo[1]] <- id[comp[10]]; id[bo[2]] <- id[comp[11]]                                # break-off then complete: not duplicates
start <- as.POSIXct("2026-05-01 09:00:00", tz = "UTC") + sort(stats::runif(n, 0, 20 * 86400))
dur <- round(stats::rlnorm(n, log(1500), 0.5))
prog <- ifelse(status == "breakoff", sample(5:95, n, TRUE), 100)
fin <- ifelse(status == "breakoff", "0", "1")
chan <- ifelse(status == "preview", "preview", ifelse(status == "test", "test", "anonymous"))
ans <- function() sample(c("1", "2", "3", "4", "5"), n, TRUE)
d <- data.frame(
  StartDate = format(start, "%Y-%m-%d %H:%M:%S"),
  EndDate = format(start + dur, "%Y-%m-%d %H:%M:%S"),
  Status = "0", Progress = as.character(prog),
  `Duration (in seconds)` = as.character(dur), Finished = fin,
  RecordedDate = format(start + dur + 60, "%Y-%m-%d %H:%M:%S"),
  ResponseId = sprintf("R_%015d", seq_len(n)),
  DistributionChannel = chan, UserLanguage = "EN", ID = id,
  Consent = ifelse(status == "no_consent", "2", "1"),
  Age = as.character(sample(18:85, n, TRUE)),
  Education = sample(c("1", "2", "3", "4", "5"), n, TRUE),
  Device = sample(c("mobile", "desktop", "tablet"), n, TRUE, prob = c(.55, .4, .05)),
  Screened = ifelse(status == "screen_out", "1", "0"),
  Q1 = ans(), Q2 = ans(), Q3 = ans(), Q4 = ans(), Q5 = ans(), Q6 = ans(),
  check.names = FALSE, stringsAsFactors = FALSE)
for (j in paste0("Q", 1:6)) {                 # break-offs stop answering part-way
  k <- as.integer(sub("Q", "", j))
  d[[j]][status == "breakoff" & prog < k * 15] <- ""
}
text <- c("Start Date", "End Date", "Response Type", "Progress", "Duration (in seconds)",
          "Finished", "Recorded Date", "Response ID", "Distribution Channel",
          "User Language", "ID", "Do you agree to take part?\nPlease read the information sheet.",
          "How old are you?", "Highest qualification", "Device", "Screened",
          paste("Question", 1:6))
import <- sprintf('{"ImportId":"%s"}', c("startDate", "endDate", "status", "progress",
  "duration", "finished", "recordedDate", "_recordId", "distributionChannel",
  "userLanguage", "ID", "QID1", "QID2", "QID3", "Device", "Screened",
  sprintf("QID%d", 4:9)))
write_qx <- function(path, d, text, import, legacy) {
  hdr <- rbind(names(d), text, if (!legacy) import)
  out <- rbind(hdr, as.matrix(d))
  utils::write.table(out, path, sep = ",", row.names = FALSE, col.names = FALSE,
                     qmethod = "double", fileEncoding = "UTF-8")
}
dir.create("inst/extdata", recursive = TRUE, showWarnings = FALSE)
write_qx("inst/extdata/nr_example_qualtrics.csv", d, text, import, legacy = FALSE)
write_qx("inst/extdata/nr_example_qualtrics_legacy.csv", d, text, import, legacy = TRUE)

# =============================================================================
# 2. Simulated panel export of a UK travel survey with a KNOWN break-off hazard
#    and known next-wave nonresponse, for the scoring and known-answer tests.
# =============================================================================
set.seed(20261007)
n2 <- 3000
truth <- c(alpha_1 = stats::qlogis(0.06), alpha_2 = stats::qlogis(0.05),
           alpha_3 = stats::qlogis(0.04), alpha_4 = stats::qlogis(0.04),
           alpha_5 = stats::qlogis(0.03), mobile = 0.5, panel_B = 0.4, panel_C = -0.4,
           age = -0.02, low_education = 0.5)
panel  <- sample(c("A", "B", "C"), n2, TRUE, prob = c(0.5, 0.3, 0.2))
device <- sample(c("desktop", "mobile", "tablet"), n2, TRUE, prob = c(0.45, 0.5, 0.05))
age    <- sample(18:85, n2, TRUE)
gender <- sample(c("Female", "Male", "Prefer not to say"), n2, TRUE, prob = c(0.5, 0.47, 0.03))
edu_lv <- c("No qualifications", "GCSE", "A-level", "Degree", "Postgraduate")
edu    <- sample(c(edu_lv, "Prefer not to say"), n2, TRUE, prob = c(0.08, 0.2, 0.25, 0.3, 0.15, 0.02))
low_edu <- as.numeric(edu %in% edu_lv[1:2])
consent_time <- round(stats::rlnorm(n2, log(20), 0.6), 1)
start2 <- as.POSIXct("2026-05-04 00:00:00", tz = "UTC") + sort(stats::runif(n2, 0, 14 * 86400))
## true hazard: entry terms in every block; age and education (asked in block 2) from block 3
exit <- rep(NA_integer_, n2)
for (k in 1:5) {
  lp <- truth[[paste0("alpha_", k)]] + truth[["mobile"]] * (device == "mobile") +
    truth[["panel_B"]] * (panel == "B") + truth[["panel_C"]] * (panel == "C")
  if (k > 2) lp <- lp + truth[["age"]] * (age - 45) + truth[["low_education"]] * low_edu
  leave <- is.na(exit) & stats::runif(n2) < stats::plogis(lp)
  exit[leave] <- k
}
done <- is.na(exit)
reach <- ifelse(done, 6L, exit)                 # first block NOT fully answered
ans5 <- function() sample(c("1", "2", "3", "4", "5"), n2, TRUE)
blank_after <- function(v, k, first_of_block = FALSE) {
  ## keep v where block k was answered: fully if k < reach, first column only if k == reach
  keep <- k < reach | (first_of_block & k == reach)
  ifelse(keep, v, "")
}
dur2 <- ifelse(done, round(stats::rlnorm(n2, log(900), 0.4)), round(stats::rlnorm(n2, log(300), 0.6)))
d2 <- data.frame(
  StartDate = format(start2, "%Y-%m-%d %H:%M:%S"),
  EndDate = format(start2 + dur2, "%Y-%m-%d %H:%M:%S"),
  Status = "0", Progress = as.character(ifelse(done, 100, 20 * exit - 10)),
  `Duration (in seconds)` = as.character(dur2), Finished = ifelse(done, "1", "0"),
  RecordedDate = format(start2 + dur2 + 60, "%Y-%m-%d %H:%M:%S"),
  ResponseId = sprintf("R_P%013d", seq_len(n2)), DistributionChannel = "anonymous",
  UserLanguage = "EN", ID = sprintf("S%05d", seq_len(n2)), Consent = "1",
  Panel = panel, Device = device, ConsentTime = as.character(consent_time),
  B1_Q1 = blank_after(ans5(), 1, TRUE), B1_Q2 = blank_after(ans5(), 1),
  Age = blank_after(as.character(age), 2, TRUE), Gender = blank_after(gender, 2),
  Education = blank_after(edu, 2),
  B3_Q1 = blank_after(ans5(), 3, TRUE), B3_Q2 = blank_after(ans5(), 3),
  B4_Q1 = blank_after(ans5(), 4, TRUE), B4_Q2 = blank_after(ans5(), 4),
  B5_Q1 = blank_after(ans5(), 5, TRUE),
  Further = blank_after(sample(c("Yes", "No"), n2, TRUE, prob = c(0.3, 0.7)), 5),
  Comment = blank_after(sample(c("", "", "", "Good survey", "Too long"), n2, TRUE), 5),
  check.names = FALSE, stringsAsFactors = FALSE)
prev <- d2[sample(which(done), 15), ]
prev$ResponseId <- sprintf("R_V%013d", 1:15); prev$ID <- ""; prev$DistributionChannel <- "preview"
d2 <- rbind(prev, d2)
text2 <- c("Start Date", "End Date", "Response Type", "Progress", "Duration (in seconds)",
           "Finished", "Recorded Date", "Response ID", "Distribution Channel", "User Language",
           "ID", "Do you agree to take part?", "Panel", "Device", "Consent page time",
           "Block 1 question 1", "Block 1 question 2", "How old are you?", "Gender",
           "Highest qualification", "Block 3 question 1", "Block 3 question 2",
           "Block 4 question 1", "Block 4 question 2", "Block 5 question 1",
           "Would you like to take part in further studies?", "Any final comments?")
import2 <- sprintf('{"ImportId":"%s"}', c("startDate", "endDate", "status", "progress", "duration",
  "finished", "recordedDate", "_recordId", "distributionChannel", "userLanguage", "ID",
  "QID1", "Panel", "Device", "ConsentTime", sprintf("QID%d", 2:13)))
write_qx("inst/extdata/nr_example_panel.csv", d2, text2, import2, legacy = FALSE)

## next-wave nonresponse among completers: literature-sized weights plus a panel effect
fem <- ifelse(gender == "Female", 1, ifelse(gender == "Male", 0, 0.5))
e15 <- match(edu, edu_lv); e15[is.na(e15)] <- 3
nxt <- c(next_intercept = stats::qlogis(0.4), next_age = -0.01, next_female = 0.164,
         next_education_1to5 = -0.185, next_mobile = 0.462, next_panel_B = 0.8)
lp2 <- nxt[["next_intercept"]] + nxt[["next_age"]] * (age - 45) + nxt[["next_female"]] * (fem - 0.5) +
  nxt[["next_education_1to5"]] * (e15 - 3) + nxt[["next_mobile"]] * (device == "mobile") +
  nxt[["next_panel_B"]] * (panel == "B")
y2 <- as.integer(stats::runif(n2) < stats::plogis(lp2))
utils::write.csv(data.frame(ID = sprintf("S%05d", seq_len(n2))[done], Did_Not_Respond = y2[done]),
                 "inst/extdata/nr_example_panel_outcomes.csv", row.names = FALSE)
utils::write.csv(data.frame(Parameter = c(names(truth), names(nxt)), Value = c(truth, nxt)),
                 "inst/extdata/nr_example_panel_truth.csv", row.names = FALSE)

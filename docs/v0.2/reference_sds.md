# Public reference SDs for `Reference_Weight_Per_SD`

Purpose: compute `Reference_Weight_Per_SD = Effect x SD_ref` from public data, so no statistic from a private survey sample is shipped. Values and sources are in `reference_sds.csv`.

## Recommended source per predictor

| Predictor | SD_ref | Source |
|---|---|---|
| age | 19.41 (mean 48.6, 16+) | Census 2021 E&W, TS007 single year of age |
| female | 0.500 (p 0.510) | Census 2021 TS008 |
| education_1to5 | 1.242 (5-point) / 1.109 (Level 4+ = 4) | Census 2021 TS067, postgraduate share from LFS via Social Mobility Commission |
| nonwhite | 0.387 (p 0.183) | Census 2021 TS021 |
| employed | 0.495 (p 0.572, 16+) | Census 2021 TS066 |
| own_home | 0.477 (p 0.649, persons 16+) | Census 2021 RM176 (tenure, persons 16+) |
| lives_alone | 0.361 (p 0.154 of 16+) | Census 2021 TS003 / TS067 |
| n_children | 0.934 (mean 0.51 per household) | ONS Households containing dependent children: Census 2021, Table 1a |
| income_missing | 0.218 | Frankel & Hillygus 2014, ANES item nonresponse |
| log_duration | not needed | Effect is already per SD |
| mobile | 0.496 (p 0.564) | Census 2021 online returns by device (ONS figures reported by Research Live) |
| final_comment_any | 0.263 (p 0.925) | Frankel & Hillygus 2014, ANES Table 2 |

## Coverage and single-source verdict

Census 2021 for England and Wales covers 8 of the 12 predictors, all from the official Nomis API or ONS tables: age, female, education, nonwhite, employed, own_home, lives_alone and n_children. Census 2021 can serve as the single reference for the demographic family (family D). The other predictors cannot come from any population source:

- **log_duration**: the published conversion is per SD, so no external SD is needed. The shipped prior mean and reference weight are zero because published signs conflict; the conversion remains in the weight table for reference.
- **mobile**: the only recent UK population-scale figure is the census device split. It is household-level and comes from a news report of ONS figures, not an ONS table.
- **income_missing**: the shipped reference SD is 0.218 from the source paper's item-nonresponse term. It is an approximation to income refusal, not a population estimate. Rates depend on mode and wording.
- **final_comment_any**: no population analogue exists. The only usable figure is the source paper's own ANES descriptive: 7-8% gave no closing comment. That figure is design-specific.

## Source papers as an alternative

Frankel & Hillygus (2014, Table 1) give US group means for most demographics but no SDs, so they serve only as a cross-check and as the source for `final_comment_any`. Rossmann & Gummer (2016) needs no SD. Roberts et al. (2022) could not be retrieved (publisher blocked).

## Caveats

1. **Population vs panel.** Census values describe the E&W population. An online opt-in panel will differ, typically with fewer people aged 75+, more graduates and fewer people without qualifications. This is acceptable because the column only drives a message and a fallback weight; scoring uses the user's own SDs.
2. **Units.** Some values are for all ages (female, nonwhite) or for households (n_children, mobile, the lives_alone numerator). The resulting SD differences are small for the binary items.
3. **Education.** The Census does not separate postgraduates. The 5-point SD assumes postgraduates are 14.2% of people aged 25-64 and none outside that range, which is a lower bound. With the UK mapping, use 1.24 (or 1.11 if level 5 is not used).
4. **Timing.** Census 2021 fieldwork fell during COVID restrictions, and employment includes furloughed workers.

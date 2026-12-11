# Contributing to nonResponder

Please report bugs and propose changes through [GitHub
issues](https://github.com/pmpk20/nonResponder/issues). Read the [Code
of Conduct](https://pmpk20.github.io/CODE_OF_CONDUCT.md) before
participating.

Include a small synthetic reproducible example, your package version,
[`sessionInfo()`](https://rdrr.io/r/utils/sessionInfo.html), the
expected result and the actual result. Never upload real respondent
data, exports, identifiers, contact details or confidential surveys.
Generate artificial values that reproduce the problem instead.

Use UTF-8 and British spelling. Document changes to assumptions and cite
published sources for evidence-table changes. Add focused tests for
changed behaviour, update documentation and NEWS, and run
`devtools::test()` and `R CMD check` before opening a pull request. Keep
probabilities described as assumed risks until validated against
observed attrition.

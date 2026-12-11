# Startup text uses installed metadata so the version stays current.
.onAttach <- function(libname, pkgname) {
  packageStartupMessage(startup_message(pkgname))
}

startup_message <- function(pkgname = "nonResponder") {
  desc <- utils::packageDescription(pkgname)
  cite <- gsub("[_<>]", "", format(utils::citation(pkgname), style = "text"))
  paste(c(
    paste("nonResponder", desc$Version),
    "W1 o o o o -> W2 o . o o -> W3 o . ? .",
    "o present   . absent   ? at risk",
    strwrap(desc$Title, width = 72),
    "Docs: https://pmpk20.github.io/nonResponder/",
    strwrap(paste("Please cite:", cite[1]), width = 72),
    'Use citation("nonResponder") for BibTeX.'
  ), collapse = "\n")
}

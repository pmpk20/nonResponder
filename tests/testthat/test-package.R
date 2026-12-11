test_that("package loads and reports its version", {
  expect_identical(as.character(utils::packageVersion("nonResponder")), "0.1.1")
})

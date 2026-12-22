test_that("the feature declared in DESCRIPTION is the one the code speaks", {
  # jupyter::jupyter_sitrep() and jupyter.pkgdown::extension_card() read
  # these fields: they must name the comm target and protocol of the code.
  desc <- utils::packageDescription("jupyter.progress")
  expect_identical(desc[["Config/jupyter/feature"]], "Cell progress")
  expect_identical(desc[["Config/jupyter/capability"]], cell_target)
  protocols <- trimws(strsplit(desc[["Config/jupyter/protocols"]], ",")[[1]])
  expect_true(as.character(cell_protocol_version) %in% protocols)
  expect_match(desc[["Config/jupyter/extension"]], "^jupyterlab-r-")
})

test_that("the setup function declared in DESCRIPTION is exported", {
  # jupyter::setup("progress") calls it.
  desc <- utils::packageDescription("jupyter.progress")
  expect_true(
    desc[["Config/jupyter/setup"]] %in% getNamespaceExports("jupyter.progress")
  )
})

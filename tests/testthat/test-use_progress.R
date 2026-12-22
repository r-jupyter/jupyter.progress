local_use_progress <- function(.env = parent.frame()) {
  # testthat's condition handlers are active: progressr would refuse.
  local_mocked_bindings(register_global_handler = function() NULL, .env = .env)
  withr::local_options(
    progressr.handlers = NULL,
    cli.progress_handlers = NULL,
    .local_envir = .env
  )
}

handler_names <- function() {
  vapply(progressr::handlers(), function(h) class(h)[[1]], character(1))
}

test_that("use_progress() shows progress on the cell, cli's too", {
  local_use_progress()
  expect_invisible(use_progress())
  expect_equal(handler_names(), "jupyter_progression_handler")
  expect_equal(getOption("cli.progress_handlers"), "progressr")
})

test_that("use_progress() uses the displays asked for, and only them", {
  skip_if_not_installed("jupyter.notifications")
  skip_if_not_installed("jupyter.statusbar")
  local_use_progress()
  use_progress(c("notifications", "statusbar"))
  expect_equal(
    handler_names(),
    c(
      "jupyter_notification_progression_handler",
      "jupyter_statusbar_progression_handler"
    )
  )
  use_progress("cell")
  expect_equal(handler_names(), "jupyter_progression_handler")
})

test_that("use_progress() changes nothing when it fails", {
  local_use_progress()
  expect_error(use_progress("toast"), "must be one of")
  expect_error(use_progress(1))
  expect_null(getOption("progressr.handlers"))

  local_mocked_bindings(register_global_handler = function() stop("no"))
  expect_error(use_progress(), "no")
  expect_null(getOption("progressr.handlers"))
  expect_null(getOption("cli.progress_handlers"))
})

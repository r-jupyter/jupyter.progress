plugin <- "@r-jupyter/jupyterlab-progress:plugin"

# A frontend that has the extensions, and shares the setting.
announce_display <- function(
  kernel,
  display,
  extensions = c("r-jupyter.notifications", "r-jupyter.statusbar"),
  connection = NULL
) {
  capabilities <- lapply(
    stats::setNames(extensions, extensions),
    function(x) list(protocols = 1L)
  )
  capabilities[["r-jupyter.settings"]] <- list(
    protocols = 1L,
    settings = stats::setNames(list(list(display = display)), plugin)
  )
  kernel$frontend_announce(capabilities, connection = connection)
}

# jupyter follows the mock kernel, as if it were loaded in it.
local_jupyter <- function(.env = parent.frame()) {
  skip_if_not_installed("jupyter")
  kernel <- hera::local_mock_kernel(.local_envir = .env)
  jupyter <- asNamespace("jupyter")
  jupyter$settings_start()
  withr::defer(jupyter$settings_stop(), envir = .env)
  kernel
}

shown <- function() {
  sub(
    "jupyter_(.*)_progression_handler",
    "\\1",
    vapply(session_handlers(), function(h) class(h)[[1]], character(1))
  )
}

test_that("progress shows where the setting says, and follows it", {
  skip_if_not_installed("jupyter.notifications")
  skip_if_not_installed("jupyter.statusbar")
  local_use_progress()
  kernel <- local_jupyter()
  page <- announce_display(kernel, "statusbar")

  expect_identical(use_progress(), "statusbar")
  expect_identical(getOption("jupyter.progress.display"), "statusbar")
  expect_identical(shown(), "statusbar")
  announce_display(kernel, "notifications", connection = page)
  expect_identical(shown(), "notification")
})

test_that("what the session chooses comes first", {
  skip_if_not_installed("jupyter.statusbar")
  local_use_progress()
  kernel <- local_jupyter()
  page <- announce_display(kernel, "statusbar")

  use_progress("cell")
  announce_display(kernel, "notifications", connection = page)
  expect_identical(shown(), "cell")

  options(jupyter.progress.display = NULL)
  announce_display(kernel, "statusbar", connection = page)
  use_progress()
  expect_identical(shown(), "statusbar")
  options(jupyter.progress.display = c("cell", "statusbar", "cell"))
  expect_identical(shown(), c("cell", "statusbar"))
})

test_that("progress shows on the cell when the display isn't available", {
  local_use_progress()
  kernel <- hera::local_mock_kernel()
  use_progress()
  expect_identical(shown(), "cell")

  options(jupyter.progress.display = c("moon", "cell"))
  expect_identical(shown(), "cell")
  for (display in list("moon", 1, character())) {
    options(jupyter.progress.display = display)
    expect_identical(shown(), "cell")
  }
  expect_match(kernel$logs()[[1]]$message, "moon")

  # The package is there, and not the extension.
  skip_if_not_installed("jupyter.statusbar")
  options(jupyter.progress.display = "statusbar")
  expect_identical(shown(), "statusbar")
  kernel$frontend_announce(list("r-jupyter.progress" = list(protocols = 1L)))
  expect_identical(shown(), "cell")
  options(jupyter.progress.display = c("statusbar", "cell"))
  expect_identical(shown(), "cell")

  # The extension is there, and not the package.
  local_mocked_bindings(
    is_installed = function(pkg, ...) FALSE,
    .package = "rlang"
  )
  kernel$frontend_announce(list("r-jupyter.statusbar" = list(protocols = 1L)))
  options(jupyter.progress.display = "statusbar")
  expect_identical(shown(), "cell")
})

test_that("the option applies to the next progress", {
  skip_if_not_installed("jupyter.statusbar")
  local_use_progress()
  local_progress()
  withr::local_options(progressr.enable_after = 0)
  kernel <- hera::local_mock_kernel()
  use_progress()
  comms <- function(target) length(kernel$comms(target))

  count_steps(3, handler = progressr::handlers())
  expect_equal(comms("r-jupyter.progress"), 1)

  options(
    jupyter.progress.display = list(
      "cell",
      handler_jupyter_statusbar(enable_after = 0, interval = 0)
    )
  )
  count_steps(3, handler = progressr::handlers())
  expect_equal(comms("r-jupyter.progress"), 2)
  expect_equal(comms("r-jupyter.statusbar"), 1)
  # Both say that it ended.
  last <- function(target) {
    comm <- utils::tail(kernel$comms(target), 1)[[1]]
    utils::tail(kernel$sent(comm), 1)[[1]]$type
  }
  expect_equal(last("r-jupyter.progress"), "close")
  expect_equal(last("r-jupyter.statusbar"), "close")
})

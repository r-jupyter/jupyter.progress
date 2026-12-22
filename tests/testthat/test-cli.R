test_that("cli's progress bars show, routed through progressr", {
  kernel <- hera::local_mock_kernel()
  local_progress()
  withr::local_options(
    cli.progress_handlers = "progressr",
    cli.progress_show_after = 0
  )

  # Done before the total: a bar that completes hits a bug of progressr
  # 1.2.0 when cli finishes it (see the README of jupyter.progress).
  progressr::with_progress(
    {
      f <- function() {
        cli::cli_progress_bar("Counting", total = 4)
        for (i in 1:2) {
          cli::cli_progress_update(force = TRUE)
        }
        cli::cli_progress_done()
      }
      f()
    },
    handlers = handler_jupyter_cell(interval = 0)
  )

  comms <- progress_messages(kernel)
  expect_length(comms, 1)
  sent <- comms[[1]]
  expect_equal(sent[[1]]$total, 4L)
  values <- unlist(lapply(sent, function(m) m$value))
  expect_equal(max(values), 2L)
  n <- length(sent)
  expect_equal(
    sent[[n - 1]],
    list(type = "send", method = "end", status = "done")
  )
  expect_equal(sent[[n]]$type, "close")
})

test_that("cli bars without a total are indeterminate", {
  kernel <- hera::local_mock_kernel()
  local_progress()
  withr::local_options(
    cli.progress_handlers = "progressr",
    cli.progress_show_after = 0
  )

  progressr::with_progress(
    {
      f <- function() {
        cli::cli_progress_bar("Waiting")
        for (i in 1:3) {
          cli::cli_progress_update(force = TRUE)
        }
        cli::cli_progress_done()
      }
      f()
    },
    handlers = handler_jupyter_cell(interval = 0)
  )

  sent <- progress_messages(kernel)[[1]]
  expect_false("total" %in% names(sent[[1]]))
})

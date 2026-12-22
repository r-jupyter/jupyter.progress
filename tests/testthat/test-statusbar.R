skip_if_not_installed("jupyter.statusbar")

items <- function(kernel) {
  lapply(kernel$comms("r-jupyter.statusbar"), function(comm) {
    lapply(kernel$sent(comm), function(message) {
      c(list(kind = message$type), message$data)
    })
  })
}

in_statusbar <- function(...) {
  handler_jupyter_statusbar(..., enable_after = 0, interval = 0)
}

test_that("a progress is an item of the status bar, removed when it ends", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  expect_silent(count_steps(4, in_statusbar("Fitting", align = "right")))

  expect_length(kernel$outputs(), 0)
  sent <- items(kernel)
  expect_length(sent, 1)
  sent <- sent[[1]]
  expect_equal(sent[[1]]$text, "Fitting: 0%")
  expect_equal(sent[[1]]$align, "right")
  expect_equal(sent[[1]]$progress, 0)
  expect_equal(sent[[2]]$text, "Fitting: 25%")
  expect_equal(sent[[2]]$progress, 0.25)
  n <- length(sent)
  expect_equal(sent[[n - 1]]$method, "remove")
  expect_equal(sent[[n]]$kind, "close")
})

test_that("an error removes the item", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  expect_error(
    progressr::with_progress(
      {
        p <- progressr::progressor(steps = 3)
        p()
        stop("boom")
      },
      handlers = in_statusbar()
    ),
    "boom"
  )

  sent <- items(kernel)
  expect_length(sent, 1)
  expect_equal(sent[[1]][[length(sent[[1]])]]$kind, "close")
})

test_that("a progress without a total has an indeterminate bar", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  progressr::with_progress(
    {
      p <- progressr::progressor(steps = 0)
      p(amount = 0, message = "Working")
    },
    handlers = in_statusbar("Waiting")
  )

  sent <- items(kernel)[[1]]
  expect_equal(sent[[1]]$text, "Waiting")
  expect_true("progress" %in% names(sent[[1]]))
  expect_null(sent[[1]]$progress)
})

test_that("without a status bar, the handler writes nothing", {
  local_progress()

  expect_silent(count_steps(3, in_statusbar()))
})

test_that("the three handlers show the same progress", {
  skip_if_not_installed("jupyter.notifications")
  kernel <- hera::local_mock_kernel()
  local_progress()

  count_steps(
    3,
    list(
      handler_jupyter_cell(interval = 0),
      handler_jupyter_notification(enable_after = 0, interval = 0),
      in_statusbar()
    )
  )

  for (target in c("progress", "notifications", "statusbar")) {
    expect_length(kernel$comms(paste0("r-jupyter.", target)), 1)
  }
})

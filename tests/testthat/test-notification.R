skip_if_not_installed("jupyter.notifications")

notifications <- function(kernel) {
  lapply(kernel$comms("r-jupyter.notifications"), function(comm) {
    lapply(kernel$sent(comm), function(message) {
      c(list(kind = message$type), message$data)
    })
  })
}

notifier <- function(...) {
  handler_jupyter_notification(..., enable_after = 0, interval = 0)
}

test_that("a progress is a notification, which says how it ended", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  expect_silent(count_steps(4, notifier("Fitting")))

  expect_length(kernel$outputs(), 0)
  sent <- notifications(kernel)
  expect_length(sent, 1)
  sent <- sent[[1]]
  kinds <- vapply(sent, function(m) m$kind, character(1))
  expect_equal(kinds, c("open", rep("send", 5), "close"))
  expect_equal(sent[[1]]$type, "in-progress")
  expect_equal(sent[[1]]$message, "Fitting")
  expect_equal(sent[[1]]$progress, 0)
  expect_equal(sent[[2]]$message, "Fitting: Step 1")
  expect_equal(sent[[2]]$progress, 0.25)
  expect_equal(sent[[6]]$type, "success")
  expect_match(sent[[6]]$message, "^Fitting: done in ")
})

test_that("an error makes the notification an error", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  expect_error(
    progressr::with_progress(
      {
        p <- progressr::progressor(steps = 3)
        p()
        stop("boom")
      },
      handlers = notifier()
    ),
    "boom"
  )

  sent <- notifications(kernel)[[1]]
  n <- length(sent)
  expect_equal(sent[[n - 1]]$type, "error")
  expect_match(sent[[n - 1]]$message, "stopped after")
  expect_equal(sent[[n]]$kind, "close")
})

test_that("a progress without a total has no percentage", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  progressr::with_progress(
    {
      p <- progressr::progressor(steps = 0)
      p(amount = 0, message = "Working")
    },
    handlers = notifier()
  )

  sent <- notifications(kernel)[[1]]
  expect_false(any(vapply(sent, function(m) "progress" %in% names(m), NA)))
})

test_that("updates that show the same are not sent", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  progressr::with_progress(
    {
      p <- progressr::progressor(steps = 1000)
      for (i in 1:1000) {
        p()
      }
    },
    handlers = notifier()
  )

  # 100 percents, the start and the end.
  expect_lte(length(notifications(kernel)[[1]]), 103)
})

test_that("short progresses don't notify", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  count_steps(3, handler_jupyter_notification())

  expect_length(kernel$comms("r-jupyter.notifications"), 0)
})

test_that("the time counts from the start of the progress", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  progressr::with_progress(
    {
      p <- progressr::progressor(steps = 3)
      for (i in 1:3) {
        Sys.sleep(0.3)
        p()
      }
    },
    handlers = handler_jupyter_notification(enable_after = 0.5, interval = 0)
  )

  sent <- notifications(kernel)[[1]]
  end <- sent[[length(sent) - 1]]$message
  expect_gte(as.numeric(sub(".*done in ([0-9.]+) secs", "\\1", end)), 0.9)
})

test_that("the cell and a notification show the same progress", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  count_steps(3, list(handler_jupyter_cell(interval = 0), notifier()))

  expect_length(progress_messages(kernel), 1)
  expect_length(notifications(kernel), 1)
})

test_that("without notifications, the handler writes nothing", {
  local_progress()

  expect_silent(count_steps(3, notifier()))
})

test_that("a frontend that closes the notification doesn't stop the code", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  result <- progressr::with_progress(
    {
      p <- progressr::progressor(steps = 3)
      p()
      kernel$frontend_close(kernel$comms("r-jupyter.notifications")[[1]])
      p()
      p()
      "done"
    },
    handlers = notifier()
  )

  expect_equal(result, "done")
})

test_that("`title` is a string", {
  expect_error(handler_jupyter_notification(1), "single string")
})

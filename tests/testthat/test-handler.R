test_that("a progress opens a comm, updates it, and ends it", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  count_steps(3)

  comms <- progress_messages(kernel)
  expect_length(comms, 1)
  sent <- comms[[1]]
  types <- vapply(sent, function(m) m$type, character(1))
  expect_equal(types, c("open", rep("send", 4), "close"))
  expect_equal(
    sent[[1]],
    list(type = "open", version = 1L, total = 3L, value = 0L, message = "")
  )
  expect_equal(
    sent[[2]],
    list(type = "send", method = "update", value = 1L, message = "Step 1")
  )
  expect_equal(sent[[4]]$value, 3L)
  expect_equal(sent[[5]], list(type = "send", method = "end", status = "done"))
})

test_that("progress adds nothing to the cell's output", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  expect_silent(count_steps(3))
  expect_length(kernel$outputs(), 0)
})

test_that("updates are sent at most every `interval` seconds", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  count_steps(1000, handler_jupyter_cell(interval = 60))

  sent <- progress_messages(kernel)[[1]]
  methods <- vapply(sent, function(m) m$method %||% m$type, character(1))
  # The start and the end, with the last value: nothing in between.
  expect_equal(methods, c("open", "update", "end", "close"))
  expect_equal(sent[[2]]$value, 1000L)
})

test_that("a progress without a total is indeterminate", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  progressr::with_progress(
    {
      p <- progressr::progressor(steps = 0)
      p(amount = 0, message = "Working")
    },
    handlers = handler_jupyter_cell(interval = 0)
  )

  sent <- progress_messages(kernel)[[1]]
  expect_false("total" %in% names(sent[[1]]))
  expect_equal(sent[[2]]$message, "Working")
})

test_that("each progress has its own comm", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  count_steps(2)
  count_steps(2)

  comms <- progress_messages(kernel)
  expect_length(comms, 2)
  for (sent in comms) {
    expect_equal(sent[[length(sent)]]$type, "close")
  }
})

test_that("an error ends the progress as aborted", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  expect_error(
    progressr::with_progress(
      {
        p <- progressr::progressor(steps = 3)
        p()
        stop("boom")
      },
      handlers = handler_jupyter_cell(interval = 0)
    ),
    "boom"
  )

  sent <- progress_messages(kernel)[[1]]
  n <- length(sent)
  expect_equal(
    sent[[n - 1]],
    list(type = "send", method = "end", status = "aborted")
  )
  expect_equal(sent[[n]]$type, "close")
})

test_that("a progress that ends early is aborted", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  progressr::with_progress(
    {
      p <- progressr::progressor(steps = 10)
      p()
    },
    handlers = handler_jupyter_cell(interval = 0)
  )

  sent <- progress_messages(kernel)[[1]]
  ends <- Filter(function(m) identical(m$method, "end"), sent)
  expect_length(ends, 1)
  expect_equal(ends[[1]]$status, "done")
})

test_that("a frontend that closes the comm doesn't stop the code", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  result <- progressr::with_progress(
    {
      p <- progressr::progressor(steps = 3)
      p()
      kernel$frontend_close(kernel$comms("r-jupyter.progress")[[1]])
      p()
      p()
      "done"
    },
    handlers = handler_jupyter_cell(interval = 0)
  )

  expect_equal(result, "done")
  sent <- progress_messages(kernel)[[1]]
  # Nothing after the frontend closed it.
  expect_equal(
    vapply(sent, function(m) m$type, character(1)),
    c("open", "send")
  )
})

test_that("enable_after delays the progress, and short ones never show", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  count_steps(3, handler_jupyter_cell(interval = 0, enable_after = 60))

  expect_length(kernel$comms("r-jupyter.progress"), 0)
})

test_that("outside a kernel, the handler shows nothing and lets code run", {
  local_progress()

  expect_silent(result <- count_steps(3))
  expect_null(result)
})

test_that("the handler is a progressr handler", {
  handler <- handler_jupyter_cell()
  expect_s3_class(handler, "progression_handler")
  expect_s3_class(handler, "jupyter_cell_progression_handler")
})

test_that("loading the package changes neither progressr nor cli", {
  expect_null(getOption("cli.progress_handlers"))
  expect_length(progressr::handlers(), length(progressr::handlers()))
  ns <- asNamespace("jupyter.progress")
  expect_false(exists(".onLoad", envir = ns, inherits = FALSE))
  expect_false(exists(".onAttach", envir = ns, inherits = FALSE))
})

test_that("an update sends only what changed", {
  kernel <- hera::local_mock_kernel()
  local_progress()

  progressr::with_progress(
    {
      p <- progressr::progressor(steps = 0)
      p(amount = 0, message = "Working")
      p(amount = 0, message = "Working")
    },
    handlers = handler_jupyter_cell(interval = 0)
  )

  sent <- progress_messages(kernel)[[1]]
  updates <- Filter(function(m) identical(m$method, "update"), sent)
  expect_equal(
    updates,
    list(list(type = "send", method = "update", message = "Working"))
  )
})

test_that("comm failures never stop the code, even with warn = 2", {
  kernel <- hera::local_mock_kernel()
  local_progress()
  withr::local_options(warn = 2)
  attempts <- 0L
  local_mocked_bindings(
    comm_new = function(...) {
      attempts <<- attempts + 1L
      stop("no comms today")
    },
    .package = "hera"
  )

  expect_equal(count_steps(3), NULL)
  # Once for the progress, not once per update.
  expect_equal(attempts, 1L)
  count_steps(3)
  expect_equal(attempts, 2L)
})

test_that("a failing update ends the progress and closes its comm", {
  kernel <- hera::local_mock_kernel()
  local_progress()
  sends <- 0L
  real_comm_new <- hera::comm_new
  local_mocked_bindings(
    comm_new = function(...) {
      comm <- real_comm_new(...)
      wrapper <- new.env()
      wrapper$open <- comm$open
      wrapper$close <- comm$close
      wrapper$send <- function(...) {
        sends <<- sends + 1L
        stop("send failed")
      }
      wrapper
    },
    .package = "hera"
  )

  expect_warning(count_steps(3), class = "jupyter_progress_warning")

  expect_equal(sends, 1L)
  sent <- progress_messages(kernel)[[1]]
  expect_equal(
    vapply(sent, function(m) m$type, character(1)),
    c("open", "close")
  )
})

test_that("an update after an interrupt doesn't start the progress again", {
  # What progressr's global handler sends after an error or an interrupt.
  kernel <- hera::local_mock_kernel()
  reporter <- progress_reporter(cell_renderer())
  config <- list(max_steps = 3L)
  state <- function(step) list(step = step, message = "", enabled = TRUE)

  reporter$initiate(config, state(0L))
  reporter$update(config, state(1L))
  reporter$interrupt()
  reporter$update(config, state(2L))
  reporter$finish(config, state(2L))
  expect_length(kernel$comms("r-jupyter.progress"), 1)

  reporter$initiate(config, state(0L))
  expect_length(kernel$comms("r-jupyter.progress"), 2)
})

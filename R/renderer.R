# A renderer is what the handlers hand progress to: a list of functions,
# `start(values)`, which returns a progress or NULL when it can't show it,
# `update(progress, values)` and `end(progress, status)`. `values` is a list
# of `total` (NULL when indeterminate), `value`, `message` and `started`, the
# time the progress began; `status` is "done" or "aborted". R/cell.R has the
# cell's, R/notification.R the notifications', R/statusbar.R the status bar's.

# Runs what shows progress, and tells whether it went through. Showing progress
# must never break the code that reports it: a comm a frontend closed, as a
# frontend without the extension does, ends the progress quietly; another
# error, the same way with a warning, which can't become an error either, as
# with `options(warn = 2)`.
renderer_try <- function(expr) {
  tryCatch(
    {
      expr
      TRUE
    },
    xeusr_comm_closed = function(cnd) FALSE,
    error = function(cnd) {
      try(
        cli::cli_warn(
          "Can't show progress in Jupyter.",
          parent = cnd,
          class = "jupyter_progress_warning"
        ),
        silent = TRUE
      )
      FALSE
    }
  )
}

# The progress between 0 and 1, NULL when indeterminate, in whole percents, as
# frontends show it: more would only be more messages.
whole_percent <- function(values) {
  if (!is.null(values$total)) {
    floor(100 * min(values$value / values$total, 1)) / 100
  }
}

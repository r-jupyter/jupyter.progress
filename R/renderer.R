# A renderer is what the handlers hand progress to: a list of functions,
# `start(values)`, which returns a progress or NULL when it can't show it,
# `update(progress, values)` and `end(progress, status)`. `values` is a list
# of `total` (NULL when indeterminate), `value`, `message` and `started`, the
# time the progress began; `status` is "done" or "aborted". R/cell.R has the cell's, R/notification.R the
# notifications'; the status bar's could follow (r-jupyter/roadmap).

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

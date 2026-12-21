# Progress on the cell that runs the code: the protocol of jupyterlab-r-progress,
# in its PROTOCOL.md. One comm for each progress, opened while the cell runs:
# the kernel sends it with the cell's execute request as parent, which is how
# the frontend knows the cell. R never says which cell, and never waits.
#
# A renderer is what handler_jupyter() hands progress to: a list of
# functions, `start(values)`, which returns a progress or NULL when it can't
# show it, `update(progress, values)` and `end(progress, status)`. `values`
# is a list of `total` (NULL when indeterminate), `value` and `message`;
# `status` is "done" or "aborted". This is the cell's renderer; the status
# bar's or notifications' could follow (r-jupyter/roadmap).

# The comm target and the version of the protocol.
cell_target <- "r-jupyter.progress"
cell_protocol_version <- 1L

cell_renderer <- function() {
  list(start = cell_start, update = cell_update, end = cell_end)
}

cell_start <- function(values) {
  if (!hera::xeusr_has_capability("comm")) {
    return(NULL)
  }
  progress <- new.env(parent = emptyenv())
  progress$values <- values
  # Interrupts would leave an open comm without its progress.
  suspendInterrupts({
    comm <- NULL
    ok <- cell_try({
      comm <- hera::comm_new(cell_target, description = "progress")
      comm$open(
        data = c(list(version = cell_protocol_version), cell_data(values))
      )
    })
    progress$comm <- if (ok) comm
  })
  if (is.null(progress$comm)) NULL else progress
}

cell_update <- function(progress, values) {
  changed <- cell_changes(progress$values, values)
  if (is.null(progress$comm) || length(changed) == 0L) {
    return(invisible())
  }
  progress$values <- values
  cell_send(progress, c(list(method = "update"), changed))
}

cell_end <- function(progress, status = c("done", "aborted")) {
  status <- match.arg(status)
  comm <- progress$comm
  if (is.null(comm)) {
    return(invisible())
  }
  # Both: a frontend ends the progress on either, PROTOCOL.md. The comm is
  # closed even if the message fails.
  suspendInterrupts({
    cell_send(progress, list(method = "end", status = status))
    cell_try(comm$close())
    progress$comm <- NULL
  })
  invisible()
}

cell_send <- function(progress, data) {
  comm <- progress$comm
  if (!cell_try(comm$send(data = data))) {
    # The progress is over for the frontend: close the comm, in case it is
    # still open, so that the frontend ends it too.
    progress$comm <- NULL
    cell_try(comm$close())
  }
  invisible()
}

# Runs a comm operation, and tells whether it went through. Showing progress
# must never break the code that reports it: a comm a frontend closed, as a
# frontend without the extension does, ends the progress quietly; another
# error, the same way with a warning, which can't become an error either, as
# with `options(warn = 2)`.
cell_try <- function(expr) {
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

# The fields of the protocol: `total` is absent when indeterminate.
cell_data <- function(values) {
  data <- list(value = values$value, message = values$message)
  if (!is.null(values$total)) {
    data <- c(list(total = values$total), data)
  }
  data
}

# The fields that changed, as an update sends them: an indeterminate total
# is `null` there.
cell_changes <- function(old, new) {
  changed <- list()
  if (!same_number(old$total, new$total)) {
    changed["total"] <- list(new$total)
  }
  if (!same_number(old$value, new$value)) {
    changed$value <- new$value
  }
  if (!identical(old$message, new$message)) {
    changed$message <- new$message
  }
  changed
}

# Numbers compare by value: progressr gives integers and doubles alike.
same_number <- function(x, y) {
  identical(is.null(x), is.null(y)) &&
    (is.null(x) || isTRUE(as.numeric(x) == as.numeric(y)))
}

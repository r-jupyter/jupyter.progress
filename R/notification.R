# Progress as a notification, with jupyter.notifications, which is suggested:
# a renderer, as the one of R/cell.R. The protocol, the frontend's extension
# and what they can do are jupyter.notifications'; this only uses its
# exported functions.

notification_renderer <- function(title = "Running R code") {
  list(
    start = function(values) notification_start(values, title),
    update = notification_update,
    end = notification_end
  )
}

notification_start <- function(values, title) {
  progress <- new.env(parent = emptyenv())
  progress$title <- title
  # Before now, when `enable_after` held the notification back.
  progress$started <- values$started
  progress$shown <- notification_values(values, title)
  # Interrupts would leave a notification in progress forever.
  suspendInterrupts({
    # Where nothing shows notifications, jupyter.notifications makes them
    # messages, which would write to the cell's output: no progress then.
    ok <- renderer_try(
      progress$handle <- tryCatch(
        jupyter.notifications::notify_progress(
          progress$shown$message,
          progress = progress$shown$progress
        ),
        jupyter_notification = function(cnd) NULL
      )
    )
  })
  if (ok && !is.null(progress$handle)) progress
}

notification_update <- function(progress, values) {
  new <- notification_values(values, progress$title)
  old <- progress$shown
  if (is.null(progress$handle) || identical(old, new)) {
    return(invisible())
  }
  progress$shown <- new
  ok <- renderer_try(progress$handle$update(
    message = if (!identical(old$message, new$message)) new$message,
    progress = if (!identical(old$progress, new$progress)) new$progress
  ))
  if (!ok) {
    progress$handle <- NULL
  }
  invisible()
}

# The notification outlives the progress: it says how it ended.
notification_end <- function(progress, status = c("done", "aborted")) {
  status <- match.arg(status)
  handle <- progress$handle
  if (is.null(handle)) {
    return(invisible())
  }
  elapsed <- format(round(Sys.time() - progress$started, 1))
  outcome <- switch(status, done = "done in", aborted = "stopped after")
  suspendInterrupts({
    renderer_try(handle$update(
      message = sprintf("%s: %s %s", progress$title, outcome, elapsed),
      type = switch(status, done = "success", aborted = "error")
    ))
    renderer_try(handle$release())
    progress$handle <- NULL
  })
  invisible()
}

# What the notification shows: the title, with the latest message, and the
# progress in whole percents, as frontends show it: more would only be more
# messages.
notification_values <- function(values, title) {
  list(
    message = if (nzchar(values$message)) {
      sprintf("%s: %s", title, values$message)
    } else {
      title
    },
    progress = if (!is.null(values$total)) {
      floor(100 * min(values$value / values$total, 1)) / 100
    }
  )
}

#' Turn progress on for the session
#'
#' @description
#' `use_progress()` shows the progress that R code reports where you choose:
#' on the cell that runs it, in a notification, in the status bar, or in
#' several of them. Call it once, in the first cell of a notebook. It is what
#' `jupyter::setup("progress")` calls, and
#' `jupyter::setup(progress = "notifications")` with a `display`.
#'
#' It does what the documentation of the handlers does by hand:
#'
#' * uses the handlers of `display`, with their default arguments, in place of
#'   progressr's current ones;
#' * lets progressr show the progress of any code, without
#'   [progressr::with_progress()];
#' * sends the progress bars of cli, such as those of purrr, to progressr.
#'
#' To choose the title of a notification, or how long a progress lasts before
#' it shows, call [progressr::handlers()] afterwards, with the handlers and
#' their arguments.
#'
#' @details
#' progressr can't be turned on for the session while condition handlers are
#' active: `use_progress()` fails within [suppressMessages()] or [try()], for
#' example.
#'
#' @param display Where progress shows, one or more of:
#'   * `"cell"`: a bar on the cell, with [handler_jupyter()];
#'   * `"notifications"`: a notification, with
#'     [handler_jupyter_notification()];
#'   * `"statusbar"`: an item of the status bar, with
#'     [handler_jupyter_statusbar()].
#'
#' @returns `display`, invisibly.
#'
#' @examplesIf interactive()
#' use_progress()
#' use_progress(c("cell", "notifications"))
#' @export
use_progress <- function(display = "cell") {
  display <- rlang::arg_match(
    display,
    c("cell", "notifications", "statusbar"),
    multiple = TRUE
  )
  # First, so that nothing changes when a suggested package is missing.
  handlers <- lapply(unique(display), function(display) {
    switch(
      display,
      cell = handler_jupyter(),
      notifications = handler_jupyter_notification(),
      statusbar = handler_jupyter_statusbar()
    )
  })
  # Fails while condition handlers are active: before the rest changes.
  register_global_handler()
  progressr::handlers(handlers)
  options(cli.progress_handlers = "progressr")
  invisible(display)
}

register_global_handler <- function() {
  progressr::handlers(global = TRUE)
}

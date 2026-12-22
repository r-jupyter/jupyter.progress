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
#' [cell_progress()] chooses where progress shows for one cell.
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
#'   * `"cell"`: a bar on the cell, with [handler_jupyter_cell()];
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
  display <- rlang::arg_match(display, displays, multiple = TRUE)
  # First, so that nothing changes when a suggested package is missing.
  handlers <- display_handlers(display)
  # Fails while condition handlers are active: before the rest changes.
  register_global_handler()
  progressr::handlers(handlers)
  options(cli.progress_handlers = "progressr")
  invisible(display)
}

#' Choose where progress shows, for the current cell
#'
#' `cell_progress()` shows progress somewhere else until the current notebook
#' cell ends, even if it fails: the next cell shows progress as the session
#' does. Progress must be on for the session, with [use_progress()] or
#' `jupyter::setup("progress")`.
#'
#' It sets progressr's handlers with [hera::cell_options()]. To choose the
#' arguments of the handlers for a cell, do the same:
#'
#' ```r
#' hera::cell_options(progressr.handlers = list(
#'   jupyter.progress::handler_jupyter_notification("Fitting models")
#' ))
#' ```
#'
#' For one expression rather than a cell, see [progressr::with_progress()] and
#' its `handlers` argument.
#'
#' @param display Where progress shows, one or more of `"cell"`,
#'   `"notifications"` and `"statusbar"`, as for [use_progress()], or `"none"`
#'   to show none.
#'
#' @returns `display`, invisibly.
#'
#' @examplesIf hera::is_xeusr()
#' use_progress()
#' cell_progress("notifications")
#' @export
cell_progress <- function(display) {
  if (!identical(display, "none")) {
    display <- rlang::arg_match(display, displays, multiple = TRUE)
  }
  handlers <- if (identical(display, "none")) {
    list()
  } else {
    display_handlers(display)
  }
  if (!has_global_handler()) {
    cli::cli_abort(c(
      "Progress isn't on for this session.",
      i = "Turn it on first, with {.code jupyter::setup(\"progress\")} or {.fn jupyter.progress::use_progress}."
    ))
  }
  hera::cell_options(progressr.handlers = handlers)
  invisible(display)
}

displays <- c("cell", "notifications", "statusbar")

# The handler of each display, with its default arguments.
display_handlers <- function(display) {
  lapply(unique(display), function(display) {
    switch(
      display,
      cell = handler_jupyter_cell(),
      notifications = handler_jupyter_notification(),
      statusbar = handler_jupyter_statusbar()
    )
  })
}

has_global_handler <- function() {
  isTRUE(progressr::handlers(global = NA))
}

register_global_handler <- function() {
  progressr::handlers(global = TRUE)
}

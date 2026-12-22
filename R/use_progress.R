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
#' * uses a handler that shows progress where the `jupyter.progress.display`
#'   option says, in place of progressr's current ones;
#' * lets progressr show the progress of any code, without
#'   [progressr::with_progress()];
#' * sends the progress bars of cli, such as those of purrr, to progressr.
#'
#' [cell_progress()] chooses where progress shows for one cell.
#'
#' To choose the title of a notification, or how long a progress lasts before
#' it shows, give the handler, with its arguments, in place of a name.
#'
#' @section Where progress shows:
#' The `jupyter.progress.display` option says where, with the values of
#' `display`. It is read when a progress starts, so a change applies to the next
#' one. In order:
#'
#' 1. What the session chose, with `use_progress(display)` or
#'    `options(jupyter.progress.display = )`. It is for this session only.
#' 2. The setting of JupyterLab, in its Settings Editor, under Progress. The
#'    option follows it, with [jupyter::settings_bind()], when the jupyter
#'    package is installed: change it, and the notebooks that are running show
#'    their next progress there.
#' 3. The cell.
#'
#' `use_progress()` without a `display` is for the last two, and
#' `options(jupyter.progress.display = NULL)` before it goes back to them.
#'
#' Where the option says may not be available, as when a package or its extension
#' isn't installed. Progress then shows on the cell.
#'
#' @section Handlers of other packages:
#' A package can show progress its own way. It names the function that makes its
#' handler in its `DESCRIPTION`:
#'
#' ```
#' Config/jupyter.progress/handler: handler_html
#' ```
#'
#' The function is exported, and works without arguments. The name of the package
#' is then a `display`, as `"cell"` is: `use_progress("htmlprogress")`, or
#' `jupyter::setup(progress = "htmlprogress")`. The article [Writing your own
#' handler](https://r-jupyter.github.io/jupyter.progress/articles/handler.html)
#' writes such a package.
#'
#' @details
#' progressr can't be turned on for the session while condition handlers are
#' active: `use_progress()` fails within [suppressMessages()] or [try()], for
#' example.
#'
#' @param display Where progress shows in this session. By default, where the
#'   user chose, see below. Or one or more of:
#'   * `"cell"`: a bar on the cell, with [handler_jupyter_cell()];
#'   * `"notifications"`: a notification, with
#'     [handler_jupyter_notification()];
#'   * `"statusbar"`: an item of the status bar, with
#'     [handler_jupyter_statusbar()];
#'   * the name of an installed package that has a handler, see below;
#'   * a progressr handler, such as
#'     `handler_jupyter_notification("Fitting models")`.
#'
#' @returns Where progress shows, invisibly.
#'
#' @examplesIf interactive()
#' use_progress()
#' use_progress(c("cell", "notifications"))
#' use_progress(c("cell", handler_jupyter_notification("Fitting models")))
#' @export
use_progress <- function(display = NULL) {
  # First, so that nothing changes when a package or its handler is missing.
  if (!is.null(display)) {
    display_handlers(display)
  }
  # Fails while condition handlers are active: before the rest changes.
  register_global_handler()
  if (!is.null(display)) {
    options(jupyter.progress.display = display)
  }
  follow_setting()
  progressr::handlers(list(session_handler))
  options(cli.progress_handlers = "progressr")
  invisible(session_display())
}

#' Choose where progress shows, for the current cell
#'
#' `cell_progress()` shows progress somewhere else until the current notebook
#' cell ends, even if it fails: the next cell shows progress as the session
#' does. Progress must be on for the session, with [use_progress()] or
#' `jupyter::setup("progress")`.
#'
#' It sets progressr's handlers with [hera::cell_options()].
#'
#' For one expression rather than a cell, see [progressr::with_progress()] and
#' its `handlers` argument.
#'
#' @param display Where progress shows, as for [use_progress()]: one or more of
#'   `"cell"`, `"notifications"`, `"statusbar"`, names of packages that have a
#'   handler, and progressr handlers. Or `"none"` to show none.
#'
#' @returns `display`, invisibly.
#'
#' @examplesIf hera::is_xeusr()
#' use_progress()
#' cell_progress("notifications")
#' cell_progress(handler_jupyter_notification("Fitting models"))
#' @export
cell_progress <- function(display) {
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

# The handlers of `display`: names, progressr handlers, or a list of both, which
# c() makes of them.
display_handlers <- function(display, call = rlang::caller_env()) {
  if (is_handler(display)) {
    display <- list(display)
  }
  valid <- vapply(display, function(x) is_handler(x) || rlang::is_string(x), NA)
  if (length(display) == 0L || !all(valid)) {
    cli::cli_abort(
      "{.arg display} must be made of strings and progressr handlers.",
      call = call
    )
  }
  names <- vapply(
    display,
    function(x) if (is_handler(x)) NA_character_ else x,
    ""
  )
  display <- display[is.na(names) | !duplicated(names)]
  lapply(display, function(x) {
    if (is_handler(x)) x else named_handler(x, call = call)
  })
}

is_handler <- function(x) {
  inherits(x, "progression_handler")
}

# The handler of a display, with its default arguments.
named_handler <- function(display, call = rlang::caller_env()) {
  switch(
    display,
    cell = handler_jupyter_cell(),
    notifications = handler_jupyter_notification(),
    statusbar = handler_jupyter_statusbar(),
    package_handler(display, call = call)
  )
}

# The handler of another package, which names the function that makes it in its
# DESCRIPTION, as packages name their setup function for jupyter.
package_handler <- function(package, call = rlang::caller_env()) {
  if (!rlang::is_installed(package)) {
    cli::cli_abort(
      c(
        "Can't show progress with {.val {package}}.",
        i = "It must be {.or {.val {displays}}}, or an installed package that has a handler."
      ),
      call = call
    )
  }
  name <- handler_field(package)
  if (is.na(name)) {
    cli::cli_abort(
      c(
        "{.pkg {package}} doesn't have a handler to show progress.",
        i = "A package names it in its {.file DESCRIPTION}: {.code Config/jupyter.progress/handler: <function>}."
      ),
      call = call
    )
  }
  if (!name %in% getNamespaceExports(package)) {
    cli::cli_abort(
      "{.pkg {package}} names {.fn {name}} as its handler, but doesn't export it.",
      call = call
    )
  }
  handler <- getExportedValue(package, name)()
  if (!is_handler(handler)) {
    cli::cli_abort(
      "{.fn {package}::{name}} must return a progressr handler.",
      call = call
    )
  }
  handler
}

handler_field <- function(package) {
  field <- "Config/jupyter.progress/handler"
  trimws(utils::packageDescription(package, fields = field))
}

has_global_handler <- function() {
  isTRUE(progressr::handlers(global = NA))
}

register_global_handler <- function() {
  progressr::handlers(global = TRUE)
}

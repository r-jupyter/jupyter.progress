#' Show progress on the Jupyter cell that runs the code
#'
#' @description
#' `handler_jupyter_cell()` is a [progressr](https://progressr.futureverse.org)
#' handler that shows progress as a thin bar along the bottom edge of the
#' input of the cell that runs the code, in a Jupyter frontend with the
#' [jupyterlab-r-progress](https://github.com/r-jupyter/jupyterlab-r-progress)
#' extension. The bar is not an output: nothing is added to the notebook, and
#' it goes when the code ends, however it ends.
#'
#' Code that reports progress doesn't need to know about Jupyter. Use the
#' handler for the session:
#'
#' ```r
#' progressr::handlers(global = TRUE)
#' progressr::handlers(jupyter.progress::handler_jupyter_cell())
#' ```
#'
#' Progress bars of [cli](https://cli.r-lib.org), such as those of purrr's
#' `.progress` argument, show too once cli sends them to progressr:
#'
#' ```r
#' options(cli.progress_handlers = "progressr")
#' ```
#'
#' Loading the package changes neither progressr's handlers nor cli's
#' options: these are your choices.
#'
#' @details
#' The handler sends progress over comms, as described in the
#' [protocol](https://github.com/r-jupyter/jupyterlab-r-progress/blob/main/PROTOCOL.md),
#' which any kernel can speak. Each progress is a comm opened while the cell
#' runs, and the frontend knows the cell from the message it answers. R
#' never waits for the frontend. A frontend without the extension doesn't
#' show progress, and R can't tell: the handler doesn't ask frontends what
#' they support. Outside a kernel with comms, as in a terminal, the handler
#' shows nothing.
#'
#' progressr decides when the handler shows something: `enable`,
#' `enable_after`, `times`, `interval` and `intrusiveness` work as for its
#' other handlers (see [progressr::make_progression_handler()]). Updates are
#' sent at most every `interval` seconds, every 0.1 by default, unless
#' the `progressr.interval` option says otherwise: each update is a message
#' to the frontend.
#'
#' A progress without a known number of steps, such as a cli bar without a
#' total, shows as an indeterminate bar. Within one progress, the bar shows
#' what progressr reports: its steps, and its latest message, in a tooltip.
#'
#' @param intrusiveness How intrusive the handler is, relative to others,
#'   as with progressr's handlers. Larger values make fewer updates.
#' @param interval The shortest time between two updates, in seconds.
#' @param ... Other arguments of [progressr::make_progression_handler()],
#'   such as `enable` or `enable_after`, except `target`: the handler is a
#'   `"gui"` one.
#'
#' @returns A progressr handler, to pass to [progressr::handlers()] or
#'   [progressr::with_progress()].
#'
#' @examples
#' progressr::with_progress(
#'   {
#'     p <- progressr::progressor(steps = 5)
#'     for (i in 1:5) {
#'       Sys.sleep(0.1)
#'       p(sprintf("Step %d", i))
#'     }
#'   },
#'   handlers = handler_jupyter_cell()
#' )
#'
#' @export
handler_jupyter_cell <- function(
  intrusiveness = getOption("progressr.intrusiveness.gui", 1),
  interval = getOption("progressr.interval", 0.1),
  ...
) {
  reporter <- progress_reporter(cell_renderer())
  progressr::make_progression_handler(
    "jupyter_cell",
    reporter,
    intrusiveness = intrusiveness,
    interval = interval,
    target = "gui",
    ...
  )
}

#' Show progress as a Jupyter notification
#'
#' @description
#' `handler_jupyter_notification()` is a
#' [progressr](https://progressr.futureverse.org) handler that shows progress
#' as a notification of the frontend, with the
#' [jupyter.notifications](https://r-jupyter.github.io/jupyter.notifications/)
#' package and its JupyterLab extension. It is for long computations: the
#' notification stays in sight when the cell scrolls away or another notebook
#' is current, and tells how the computation ended.
#'
#' It works next to [handler_jupyter_cell()], which shows progress on the cell:
#'
#' ```r
#' progressr::handlers(global = TRUE)
#' progressr::handlers(
#'   jupyter.progress::handler_jupyter_cell(),
#'   jupyter.progress::handler_jupyter_notification()
#' )
#' ```
#'
#' @details
#' The notification shows once the progress has lasted `enable_after`
#' seconds, at its next step: short computations don't notify. When the
#' progress ends, the notification says so, with the time it took. When an
#' error or an interrupt stops it, the notification becomes an error. An
#' error that the code catches, as with [try()], is not one that progressr
#' reports: the progress then ends as if it were done.
#'
#' Where notifications can't show, as in a terminal, or with a frontend that
#' says it doesn't show them, the handler shows nothing.
#'
#' @param title What the notification calls the computation, a string.
#' @param enable_after How long a progress lasts before it shows, in seconds.
#' @param interval The shortest time between two updates, in seconds.
#' @param ... Other arguments of [progressr::make_progression_handler()],
#'   except `target`.
#' @inheritParams handler_jupyter_cell
#'
#' @returns A progressr handler, to pass to [progressr::handlers()] or
#'   [progressr::with_progress()].
#'
#' @examplesIf requireNamespace("jupyter.notifications", quietly = TRUE)
#' progressr::with_progress(
#'   {
#'     p <- progressr::progressor(steps = 5)
#'     for (i in 1:5) {
#'       Sys.sleep(0.1)
#'       p(sprintf("Model %d", i))
#'     }
#'   },
#'   handlers = handler_jupyter_notification("Fitting", enable_after = 0)
#' )
#'
#' @export
handler_jupyter_notification <- function(
  title = "Running R code",
  enable_after = 5,
  interval = 0.5,
  intrusiveness = getOption("progressr.intrusiveness.gui", 1),
  ...
) {
  rlang::check_installed(
    "jupyter.notifications",
    reason = "to show progress as a notification."
  )
  if (!rlang::is_string(title)) {
    cli::cli_abort("{.arg title} must be a single string.")
  }
  reporter <- progress_reporter(notification_renderer(title))
  progressr::make_progression_handler(
    "jupyter_notification",
    reporter,
    enable_after = enable_after,
    intrusiveness = intrusiveness,
    interval = interval,
    target = "gui",
    ...
  )
}

#' Show progress in the Jupyter status bar
#'
#' @description
#' `handler_jupyter_statusbar()` is a
#' [progressr](https://progressr.futureverse.org) handler that shows progress
#' as an item of the frontend's status bar, a small bar and a percentage, with
#' the [jupyter.statusbar](https://r-jupyter.github.io/jupyter.statusbar/)
#' package and its JupyterLab extension. The item stays in sight when the cell
#' scrolls away, and goes when the progress ends, however it ends.
#'
#' It works next to the other handlers:
#'
#' ```r
#' progressr::handlers(global = TRUE)
#' progressr::handlers(
#'   jupyter.progress::handler_jupyter_cell(),
#'   jupyter.progress::handler_jupyter_statusbar()
#' )
#' ```
#'
#' @details
#' The item belongs to the kernel: it shows while a notebook or console on
#' that kernel is the current one. For progress that shows from anywhere, and
#' says how it ended, see [handler_jupyter_notification()].
#'
#' Where there is no status bar, as in a terminal, the handler shows nothing.
#'
#' @param title What the item calls the computation, a string.
#' @param align Where the item goes in the status bar: `"left"` or `"right"`.
#' @inheritParams handler_jupyter_notification
#'
#' @returns A progressr handler, to pass to [progressr::handlers()] or
#'   [progressr::with_progress()].
#'
#' @examplesIf requireNamespace("jupyter.statusbar", quietly = TRUE)
#' progressr::with_progress(
#'   {
#'     p <- progressr::progressor(steps = 5)
#'     for (i in 1:5) {
#'       Sys.sleep(0.1)
#'       p()
#'     }
#'   },
#'   handlers = handler_jupyter_statusbar("Fitting", enable_after = 0)
#' )
#'
#' @export
handler_jupyter_statusbar <- function(
  title = "Running R code",
  align = c("left", "right"),
  enable_after = 1,
  interval = 0.2,
  intrusiveness = getOption("progressr.intrusiveness.gui", 1),
  ...
) {
  rlang::check_installed(
    "jupyter.statusbar",
    reason = "to show progress in the status bar."
  )
  if (!rlang::is_string(title)) {
    cli::cli_abort("{.arg title} must be a single string.")
  }
  align <- rlang::arg_match(align)
  reporter <- progress_reporter(statusbar_renderer(title, align))
  progressr::make_progression_handler(
    "jupyter_statusbar",
    reporter,
    enable_after = enable_after,
    intrusiveness = intrusiveness,
    interval = interval,
    target = "gui",
    ...
  )
}

# A progressr reporter, which hands the progress progressr reports to a
# renderer (see R/renderer.R). progressr calls it with the state of one progress
# at a time. Its `enabled` state is false until `enable_after` has passed:
# the progress starts showing then.
progress_reporter <- function(renderer) {
  progress <- NULL
  failed <- FALSE
  started <- NULL

  values <- function(config, state) {
    total <- config$max_steps
    list(
      total = if (length(total) == 1L && total > 0) total,
      value = state$step %||% 0L,
      message = paste(state$message, collapse = "\n"),
      started = started
    )
  }

  show <- function(config, state) {
    if (!isTRUE(state$enabled) || failed || is.null(started)) {
      return(invisible())
    }
    if (is.null(progress)) {
      progress <<- renderer$start(values(config, state))
      # A renderer that can't show this progress isn't asked again until
      # the next one.
      failed <<- is.null(progress)
    } else {
      renderer$update(progress, values(config, state))
    }
  }

  # Nothing starts again until the next initiate: progressr's global handler
  # sends another update after an error or an interrupt.
  end <- function(status) {
    failed <<- FALSE
    started <<- NULL
    if (!is.null(progress)) {
      renderer$end(progress, status)
      progress <<- NULL
    }
  }

  list(
    reset = function(...) end("aborted"),
    initiate = function(config, state, ...) {
      end("aborted")
      # progressr's first timestamp becomes the one of the first step.
      started <<- Sys.time()
      show(config, state)
    },
    update = function(config, state, ...) show(config, state),
    finish = function(config, state, ...) {
      if (!is.null(progress)) {
        renderer$update(progress, values(config, state))
      }
      end("done")
    },
    interrupt = function(...) end("aborted")
  )
}

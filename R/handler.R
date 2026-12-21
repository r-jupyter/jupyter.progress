#' Show progress on the Jupyter cell that runs the code
#'
#' @description
#' `handler_jupyter()` is a [progressr](https://progressr.futureverse.org)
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
#' progressr::handlers(jupyter.progress::handler_jupyter())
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
#'   handlers = handler_jupyter()
#' )
#'
#' @export
handler_jupyter <- function(
  intrusiveness = getOption("progressr.intrusiveness.gui", 1),
  interval = getOption("progressr.interval", 0.1),
  ...
) {
  reporter <- progress_reporter(cell_renderer())
  progressr::make_progression_handler(
    "jupyter",
    reporter,
    intrusiveness = intrusiveness,
    interval = interval,
    target = "gui",
    ...
  )
}

# A progressr reporter, which hands the progress progressr reports to a
# renderer (see R/cell.R). progressr calls it with the state of one progress
# at a time. Its `enabled` state is false until `enable_after` has passed:
# the progress starts showing then.
progress_reporter <- function(renderer) {
  progress <- NULL
  failed <- FALSE

  values <- function(config, state) {
    total <- config$max_steps
    list(
      total = if (length(total) == 1L && total > 0) total,
      value = state$step %||% 0L,
      message = paste(state$message, collapse = "\n")
    )
  }

  show <- function(config, state) {
    if (!isTRUE(state$enabled) || failed) {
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

  end <- function(status) {
    failed <<- FALSE
    if (!is.null(progress)) {
      renderer$end(progress, status)
      progress <<- NULL
    }
  }

  list(
    reset = function(...) end("aborted"),
    initiate = function(config, state, ...) {
      end("aborted")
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

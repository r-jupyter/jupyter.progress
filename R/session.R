# Where progress shows in the session: the `jupyter.progress.display` option,
# which follows the setting of JupyterLab until the session chooses. The option
# is read when a progress starts, so that a change of either applies to the next
# one, without registering handlers again.

session_display <- function() {
  getOption("jupyter.progress.display") %||% "cell"
}

# Lets the setting of jupyterlab-r-progress drive the option, through jupyter,
# which is suggested. An option that is already set stays as it is.
follow_setting <- function() {
  if (rlang::is_installed("jupyter")) {
    jupyter::settings_bind(
      "@r-jupyter/jupyterlab-progress:plugin",
      "display",
      option = "jupyter.progress.display"
    )
  }
}

# The handler of the session. progressr calls a handler that is a plain function
# when a progress starts, to make the one that shows it. It wants an argument.
session_handler <- function(...) {
  handlers <- session_handlers()
  if (length(handlers) == 1L) handlers[[1]] else combine_handlers(handlers)
}

# The handlers of the displays that are available, or the cell's. The option is
# the user's, or the setting's, and the code that runs has nothing to do with it:
# a display that can't be used is only a line in the kernel's log.
session_handlers <- function() {
  display <- session_display()
  if (is_handler(display)) {
    display <- list(display)
  }
  handlers <- list()
  for (x in as.list(display[!duplicated(display)])) {
    handler <- tryCatch(
      {
        check_available(x)
        display_handlers(x)
      },
      error = function(cnd) {
        hera::xeusr_log(
          "Can't show progress as `jupyter.progress.display` says: {conditionMessage(cnd)}",
          level = "warning"
        )
        NULL
      }
    )
    handlers <- c(handlers, handler)
  }
  if (length(handlers)) handlers else list(handler_jupyter_cell())
}

# Fails for a display whose package isn't installed, rather than offer to install
# it in the middle of a computation, and for one that no frontend shows, when
# frontends said what they do.
check_available <- function(display) {
  package <- switch(
    if (rlang::is_string(display)) display else "",
    notifications = "jupyter.notifications",
    statusbar = "jupyter.statusbar"
  )
  if (is.null(package)) {
    return(invisible())
  }
  if (!rlang::is_installed(package)) {
    cli::cli_abort("{.pkg {package}} isn't installed.")
  }
  capability <- paste0("r-", package)
  if (
    length(hera::frontend_capabilities()) && !hera::frontend_has(capability)
  ) {
    cli::cli_abort("The frontend doesn't have {.val {capability}}.")
  }
}

# One handler for several, as progressr takes one from a function. Like
# progressr's own, it is done as soon as one of them is.
combine_handlers <- function(handlers) {
  # progressr finds these in the environment of a handler: whether it writes to
  # the terminal, and then holds back the output of the code.
  target <- unique(unlist(lapply(handlers, function(handler) {
    environment(handler)$target
  })))
  reporter <- list()
  structure(
    function(p) {
      finished <- vapply(handlers, function(handler) isTRUE(handler(p)), NA)
      invisible(any(finished))
    },
    class = c(
      "jupyter_session_progression_handler",
      "progression_handler",
      "calling_handler",
      "function"
    )
  )
}

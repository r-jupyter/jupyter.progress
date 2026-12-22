# What a frontend receives, comm by comm: the messages of each progress.
progress_messages <- function(kernel) {
  lapply(kernel$comms("r-jupyter.progress"), function(comm) {
    lapply(kernel$sent(comm), function(message) {
      c(list(type = message$type), message$data)
    })
  })
}

# progressr shows progress only in interactive sessions by default.
local_progress <- function(.local_envir = parent.frame()) {
  withr::local_options(
    progressr.enable = TRUE,
    progressr.clear = TRUE,
    .local_envir = .local_envir
  )
}

count_steps <- function(n, handler = handler_jupyter_cell(interval = 0)) {
  progressr::with_progress(
    {
      p <- progressr::progressor(steps = n)
      for (i in seq_len(n)) {
        p(sprintf("Step %d", i))
      }
    },
    handlers = handler
  )
}

# Follows the setting without progressr's global handler, which testthat's
# condition handlers prevent.
local_use_progress <- function(.env = parent.frame()) {
  local_mocked_bindings(register_global_handler = function() NULL, .env = .env)
  withr::local_options(
    progressr.handlers = NULL,
    cli.progress_handlers = NULL,
    jupyter.progress.display = NULL,
    .local_envir = .env
  )
}

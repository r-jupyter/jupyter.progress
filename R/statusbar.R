# Progress as an item of the status bar, with jupyter.statusbar, which is
# suggested: a renderer, see R/renderer.R. This only uses its exported
# functions.

statusbar_renderer <- function(title = "Running R code", align = "left") {
  list(
    start = function(values) statusbar_start(values, title, align),
    update = statusbar_update,
    end = statusbar_end
  )
}

statusbar_start <- function(values, title, align) {
  progress <- new.env(parent = emptyenv())
  progress$title <- title
  progress$shown <- statusbar_values(values, title)
  # Interrupts would leave the item in the status bar.
  suspendInterrupts({
    ok <- renderer_try(
      progress$item <- jupyter.statusbar::status_item(
        progress$shown$text,
        align = align,
        progress = progress$shown$progress
      )
    )
  })
  if (ok) progress
}

statusbar_update <- function(progress, values) {
  new <- statusbar_values(values, progress$title)
  if (is.null(progress$item) || identical(progress$shown, new)) {
    return(invisible())
  }
  progress$shown <- new
  if (!renderer_try(progress$item$update(new$text, progress = new$progress))) {
    statusbar_end(progress)
  }
  invisible()
}

# The status bar shows a state: there is none once the progress ends, however
# it does.
statusbar_end <- function(progress, status) {
  if (!is.null(progress$item)) {
    suspendInterrupts({
      renderer_try(progress$item$remove())
      progress$item <- NULL
    })
  }
  invisible()
}

# What the item shows: the title and the percentage. Not the message: the
# status bar has little room, and the other items would move with it.
statusbar_values <- function(values, title) {
  percent <- whole_percent(values)
  if (is.null(percent)) {
    list(text = title, progress = NA)
  } else {
    list(
      text = sprintf("%s: %.0f%%", title, 100 * percent),
      progress = percent
    )
  }
}

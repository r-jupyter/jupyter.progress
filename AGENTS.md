# AGENTS.md

Instructions for coding agents and contributors.

## What this is

The R package `jupyter.progress`: a [progressr](https://progressr.futureverse.org)
handler that shows the progress of R code on the Jupyter cell that runs it,
through the [xeus-r](https://github.com/jupyter-xeus/xeus-r) kernel. The
JupyterLab extension
[jupyterlab-r-progress](https://github.com/r-jupyter/jupyterlab-r-progress)
draws the bar.

- `R/handler.R`: `handler_jupyter()`, and the progressr reporter, which hands
  progress to a renderer.
- `R/use_progress.R`: `use_progress()`, which turns progress on, for
  `jupyter::setup("progress")` (`Config/jupyter/setup` in DESCRIPTION), and
  `cell_progress()`, for one cell.
- `R/renderer.R`: what a renderer is.
- `R/cell.R`: the cell's renderer: one comm for each progress.
- `R/notification.R`: the notifications' renderer, through
  jupyter.notifications, which is suggested.
- `R/statusbar.R`: the status bar's renderer, through jupyter.statusbar,
  which is suggested.

## Build and check

```r
devtools::document()
devtools::test()
devtools::check()
```

Format with [Air](https://posit-dev.github.io/air/) (`air format .`); CI
checks it.

## Invariants

- The package integrates progressr with Jupyter: it is not another progress
  framework. No progress API of its own beyond the handler.
- Loading the package changes no option and no handler, of progressr or cli:
  only `use_progress()` and `cell_progress()` do.
- The protocol is documented with the extension, in its
  [PROTOCOL.md](https://github.com/r-jupyter/jupyterlab-r-progress/blob/main/PROTOCOL.md),
  because it doesn't depend on R. This package implements it
  (`cell_protocol_version`). A change that an older side would misunderstand
  gets a new version, and PROTOCOL.md changes first.
- Reporting progress never breaks or slows the code that reports it: comm
  errors end the progress quietly, and updates are throttled by progressr.
- Progress never writes to the cell's output, and R never waits for the
  frontend.
- The package uses the kernel only through
  [hera](https://github.com/r-jupyter/hera)'s exported functions. Tests use
  `hera::local_mock_kernel()`.
- Renderers (`R/cell.R`, `R/notification.R`, `R/statusbar.R`) don't know
  progressr; the reporter doesn't know comms.
- `R (>= 4.5.0)` in DESCRIPTION and the oldest R in
  `.github/workflows/R-CMD-check.yaml` change together.

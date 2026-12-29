# jupyter.progress (development version)

# jupyter.progress 0.1.0

First release: the progress of R code in Jupyter, rather than as text in the
cell's output, for xeus-r 1.0.0 and hera 1.0.0. It needs R 4.6.0 or later.
Progress reported with [progressr](https://progressr.futureverse.org), or with
cli and so purrr, shows without changing the code that reports it, and leaves
nothing in the notebook.

* `use_progress()` turns progress on for the session, where you choose: on the
  cell, in notifications, in the status bar, or several of them. It is what
  `jupyter::setup("progress")` calls.

* `cell_progress()` chooses where progress shows for the current cell, or
  `"none"`.

* `handler_jupyter_cell()`, a progressr handler, shows progress as a thin bar on
  the cell that runs the code, with the
  [jupyterlab-r-progress](https://github.com/r-jupyter/jupyterlab-r-progress)
  extension.

* `handler_jupyter_notification()` shows the progress of long computations as a
  notification, which says how they ended, with the suggested
  jupyter.notifications package.

* `handler_jupyter_statusbar()` shows progress as a small bar in the status bar,
  with the suggested jupyter.statusbar package.

* `use_progress()` and `cell_progress()` also take progressr handlers, and the
  name of a package that has one, which it names in its `DESCRIPTION` with
  `Config/jupyter.progress/handler`.

* Where progress shows is also a setting of JupyterLab, in its Settings Editor,
  which `use_progress()` follows with the suggested jupyter package. The
  `jupyter.progress.display` option, or a `display`, chooses for the session.
  Progress shows on the cell when what is chosen isn't available.

* The protocol between the kernel and the frontend, version 1, doesn't depend on
  R. It is documented with the extension, in
  [PROTOCOL.md](https://github.com/r-jupyter/jupyterlab-r-progress/blob/main/PROTOCOL.md).

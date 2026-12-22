# jupyter.progress 0.0.0.9000

* jupyter.progress needs R 4.6.0 or later, as hera and xeus-r do.

* `use_progress()`, `cell_progress()` and `jupyter::setup(progress = )` also take
  the name of a package that has a handler, which it names in its `DESCRIPTION`
  with `Config/jupyter.progress/handler`, and progressr handlers.

* `cell_progress()` chooses where progress shows for the current cell.

* `use_progress()` turns progress on for the session, where you choose. It is
  what `jupyter::setup("progress")` calls.

* `handler_jupyter_statusbar()`, a progressr handler that shows progress as a
  small bar in the status bar, with the suggested jupyter.statusbar package.

* `handler_jupyter_notification()`, a progressr handler that shows the
  progress of long computations as a notification, which says how they ended,
  with the suggested jupyter.notifications package.

* An error or an interrupt no longer makes the progress start again for an
  instant, with progressr's global handler.

* `handler_jupyter_cell()`, a progressr handler that shows progress as a thin bar
  on the Jupyter cell that runs the code, with the jupyterlab-r-progress
  extension. cli's bars show too, once routed through progressr.
* The package declares its feature in its `DESCRIPTION`, with the
  `Config/jupyter/*` fields, for `jupyter::jupyter_sitrep()`.

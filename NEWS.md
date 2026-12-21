# jupyter.progress 0.0.0.9000

* `handler_jupyter()`, a progressr handler that shows progress as a thin bar
  on the Jupyter cell that runs the code, with the jupyterlab-r-progress
  extension. cli's bars show too, once routed through progressr.
* The package declares its feature in its `DESCRIPTION`, with the
  `Config/jupyter/*` fields, for `jupyter::jupyter_sitrep()`.

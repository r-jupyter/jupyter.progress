# jupyter.progress <img src="man/figures/logo.png" align="right" height="139" alt="" />

<!-- badges: start -->
[![R-CMD-check](https://github.com/r-jupyter/jupyter.progress/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/r-jupyter/jupyter.progress/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

The progress of R code, as a thin bar on the Jupyter cell that runs it,
rather than as text in the cell's output.

jupyter.progress is a [progressr](https://progressr.futureverse.org)
handler for the [xeus-r](https://github.com/jupyter-xeus/xeus-r) kernel.
The bar is drawn by the JupyterLab extension
[jupyterlab-r-progress](https://github.com/r-jupyter/jupyterlab-r-progress),
along the bottom edge of the running cell's input, like a browser's loading
indicator: no output, nothing saved in the notebook, and gone when the code
ends.

## Installation

jupyter.progress is on conda-forge, as `r-jupyter.progress`, and so is the
JupyterLab extension that draws the bar, `jupyterlab-r-progress`. With
[Pixi](https://pixi.sh), in a project that uses conda-forge:

```bash
pixi add xeus-r jupyterlab r-jupyter.progress jupyterlab-r-progress
```

or with conda:

```bash
conda install -c conda-forge xeus-r jupyterlab r-jupyter.progress jupyterlab-r-progress
```

For the development version, from R:

```r
pak::pak("r-jupyter/jupyter.progress")
```

It needs xeus-r 1.0.0 and hera 1.0.0, or later.

In [JupyterLite](https://jupyterlite.readthedocs.io), both come from
conda-forge too: add `r-jupyter.progress` to the environment of the kernel, and
install `jupyterlab-r-progress` where you build the site.
[r-jupyter/notebooks](https://github.com/r-jupyter/notebooks/blob/main/1.0.0/pixi.toml)
is an example.

## Usage

Turn it on for the session, in the first cell of a notebook:

```r
jupyter::setup("progress")
```

or, without the [jupyter](https://github.com/r-jupyter/jupyter) package,
`jupyter.progress::use_progress()`. Both take where progress shows, one or
more of `"cell"`, `"notifications"` and `"statusbar"`:

```r
jupyter::setup(progress = c("cell", "notifications"))
```

That is for this notebook. To choose for all of them, use JupyterLab's Settings
Editor, under Progress: `jupyter::setup("progress")` follows the setting, also
when you change it while the notebook is running. The
`jupyter.progress.display` option has it, and setting the option chooses for the
session:

```r
options(jupyter.progress.display = "statusbar")
```

For one cell, `cell_progress()` shows it elsewhere, or not at all with
`"none"`:

```r
jupyter.progress::cell_progress("notifications")
```

Both also take handlers, to choose their arguments, and the names of other
packages that [show progress their own
way](https://paon.science/jupyter.progress/articles/handler.html):

```r
jupyter::setup(
  progress = jupyter.progress::handler_jupyter_notification("Fitting models")
)
```

Or do it by hand. Choose the handlers for the session, and let cli send its bars
to progressr:

```r
progressr::handlers(global = TRUE)
progressr::handlers(jupyter.progress::handler_jupyter_cell())
options(cli.progress_handlers = "progressr")
```

Code that reports progress then shows it on its cell, without knowing about
Jupyter:

```r
purrr::walk(
  1:100,
  \(i) Sys.sleep(0.1),
  .progress = TRUE
)
```

Loading the package changes neither progressr's handlers nor cli's options:
these are your choices, for example in your `.Rprofile`.

progressr decides when to show progress, and how often: the handler takes
its usual arguments, such as `enable_after` and `interval`. cli waits two
seconds before showing a bar (`cli.progress_show_after`).

### Long computations

`handler_jupyter_notification()` shows progress as a notification, with the
[jupyter.notifications](https://paon.science/jupyter.notifications/)
package and its extension. It stays in sight when the cell doesn't, and says
how the computation ended. Use it next to the cell's bar: it shows only when
the progress lasts more than `enable_after` seconds, 5 by default.

```r
progressr::handlers(
  jupyter.progress::handler_jupyter_cell(),
  jupyter.progress::handler_jupyter_notification("Fitting models")
)
```

### In the status bar

`handler_jupyter_statusbar()` shows progress as a small bar and a percentage
in the status bar, with the
[jupyter.statusbar](https://paon.science/jupyter.statusbar/) package
and its extension. The item shows while the notebook is the current one, and
goes when the progress ends. The three handlers work together, in any
combination.

## How it works

Each progress is a comm opened while the cell runs, and sent with the cell's
execute request as parent: the frontend knows the cell from it, and ends the
bar when the request ends, even if R never says so. The protocol is
documented with the extension, in its
[PROTOCOL.md](https://github.com/r-jupyter/jupyterlab-r-progress/blob/main/PROTOCOL.md):
it knows no language, and other kernels can speak it.

## Known limitations

- A cli bar that reaches its total can make progressr 1.2.0 fail with
  `'length(milestones) > 0L' is not TRUE` when cli finishes it, depending on
  the timing of the last update. It doesn't depend on this handler:
  progressr's own `handler_callback()` does the same.
- cli's bar names, such as purrr's `.progress = "Downloading"`, don't reach
  progressr's handlers: the bar shows the steps, without the name.

# Development and testing

Run the same checks as [GitHub Actions](../.github/workflows/test.yml) with a
module-enabled Emacs, Ghostel and its native module, Compat, Evil, Git, Vim,
`less`, and `hc` on your system. Pass package directories using `-L`:

```sh
test/check.sh -L /path/to/ghostel -L /path/to/compat -L /path/to/evil
```

The script checks byte-compiler warnings and Checkdoc diagnostics, then runs
all ERT files against the compiled code. It uses temporary XDG directories and
isolated Core sessions. The live dual-viewer test requires a Core that advertises
`size_control`. Check the ERT summary for skipped tests.

Run the graphical checks with absolute dependency paths in a desktop session.
The script starts a fresh Emacs, measures proportional text, column starts and
helper marks, and resizes the frame. It then creates two terminals in an
isolated Core session, switches from List to Agents, folds and expands a
section, renames an agent and opens its terminal with Return. Set `EMACS`
to select a particular graphical executable.

```sh
test/check-agents.sh -L /path/to/ghostel -L /path/to/compat -L /path/to/evil
```

CI runs on pushes, pull requests, manual dispatch and Mondays at 04:23 UTC.
Alongside the minimum and pinned configurations, it tests the latest Ghostel
release, the published Ghostel MELPA package and the latest Herdr Core
release one at a time. The run summary lists the resolved versions.

A failed scheduled or manual run on the default branch opens a tracking
issue. Further failures are posted to the same issue while it remains open.
Check the failed step for download or runner errors before diagnosing a
compatibility regression.

## Design and history

- [Architecture](architecture.md)
- [Function layers](function-layers.md)
- [Implementation history](implementation-history.md)
- [VT backend evaluation](p0.1-vt-evaluation.md)

### Agents screen captures

From the repository root, choose a **new directory per run** and use
absolute dependency paths. The terminal check needs tmux and emacsclient.

```sh
test/visual.sh tty /tmp/agents-before -L /path/to/ghostel -L /path/to/compat -L /path/to/evil
```

This starts a private tmux server and a clean Emacs with six sample
terminals. The sample includes a pinned parent, its child, and a selected
question with a message. The script captures the 120-column overview,
moves up three rows and presses Tab to hide the child, then jumps to the child,
returns via the parent to the question, refreshes and resizes to 64 columns. It checks
selection and child visibility through a private Emacs socket and records
the actual pane in `wide.txt`, `folded.txt` and `narrow.txt`. Inspect
`last.txt` and `messages.log` on failure. The fixture never connects to
Core. Use `test/check-agents.sh` separately to test live terminal events.

For the same three states in a graphical macOS frame, use Peekaboo 4
with screen recording permission. The script targets only the test
Emacs PID. It drives Emacs key sequences and waits for selection, folding
and resize to settle before each capture.

```sh
test/visual.sh gui /tmp/agents-gui-before -L /path/to/ghostel -L /path/to/compat -L /path/to/evil
```

The PNGs use Modus Operandi, Menlo and SF Pro Display. Use the same
display, fonts and Emacs version for repeat runs. Set `EMACS` and
`EMACSCLIENT` to choose a matching pair of executables. Check
`emacs.log`, `capture.log` and `messages.log` for diagnostics.

### Comparing a UI change

Capture each mode again from the changed checkout into new `-after`
directories using the same fixture. Keep each before run until you
review the change. To preview a configuration without touching the
installed package, pass `-l /absolute/path/to/variant.el` after the
dependency paths. For example, this variant removes the group gaps.

```elisp
(add-hook 'herdrel-agents-mode-hook
          (lambda () (setq-local herdrel-agents-section-spacing nil)))
```

Run the controls once before trusting comparisons. They seed an extra
line, one changed pixel per image and missing files. Image comparisons
and controls need ImageMagick 7.

```sh
test/check-visual-comparison.sh
test/compare-visual.sh tty /tmp/agents-before /tmp/agents-after /tmp/agents-diff
test/compare-visual.sh gui /tmp/agents-gui-before /tmp/agents-gui-after /tmp/agents-gui-diff
```

Each comparison returns 0 for an exact match, 1 for changes or 2 for
invalid inputs. Terminal reports contain unified diffs. Graphical reports
include ImageMagick difference metrics and images, plus before/after pairs for
changed frames. Review the pairs even for expected changes. Check whether
the parent and child are distinguishable, the question belongs to its row
and the rightmost fields remain legible at both widths. An exact match
only means the rendering stayed the same.

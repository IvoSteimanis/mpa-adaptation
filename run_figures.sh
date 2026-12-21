#!/usr/bin/env bash
# Generate the R figures.
#
# These cannot be produced from run.do in batch mode: Stata answers "request
# ignored because of batch mode" to every `shell` call and leaves _rc at 0, so
# run.do silently reported success for figures it never made (found 2026-09-09,
# after the figures on disk turned out to date from a manual run weeks earlier).
#
# Run this after run.do, from the replication package root:
#     ./run_figures.sh
#
# Then verify:
#     python code/check_figures_distinct.py

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export REPLICATION_ROOT="$ROOT"

FIGURES=(
    fig_field_trajectories
    fig_main_results
    fig_endgame_and_regimes
    fig_revision_heatmap
)

if ! command -v Rscript >/dev/null 2>&1; then
    echo "ERROR: Rscript is not on PATH." >&2
    exit 1
fi

failed=0
for f in "${FIGURES[@]}"; do
    printf 'R figure: %-34s ' "$f"
    if Rscript "$ROOT/code/$f.R" >"$ROOT/code/logs/$f.Rout" 2>&1; then
        echo "OK"
    else
        echo "FAILED (see code/logs/$f.Rout)"
        failed=$((failed + 1))
    fi
done

if [ "$failed" -gt 0 ]; then
    echo ""
    echo "$failed R figure(s) failed." >&2
    exit 1
fi

echo ""
echo "All ${#FIGURES[@]} R figures written. Now run:"
echo "    python code/check_figures_distinct.py"

"""
design_tables_from_source.py

Writes the LaTeX table bodies for SI Table S1 (per-round payoffs; expected fine
per violation) and SI Table S2 (resource-state transition probabilities,
Phases 1-2 and Phase 3). All four are deterministic arithmetic on the game
parameters as implemented in the oTree app (fishery_game_P1 and
fishery_game_P2), which are reproduced as constants below:

- Payoffs per round (PHP): spawning area 40 (low state) / 90 (high state),
  regular area 30 / 60; intensive gear multiplies the payoff by 1.1.
- Monitoring: none; low (detection 0.2, cost 2 PHP per person); high
  (detection 0.6, cost 8 PHP per person). Fines: none, 10 PHP, 40 PHP.
- Transition probabilities: baseline 10% in Phases 1-2 and 30% in Phase 3,
  plus additive increments by the number of group members choosing each
  area-gear combination.

Outputs (results/si/tables/tex/):
  design_payoffs_per_round.tex, design_expected_fine.tex,
  design_transitions_p12.tex, design_transitions_p3.tex

Dependencies: Python standard library only.
Run from replication_package/: python code/design_tables_from_source.py
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUTDIR = os.path.join(ROOT, "results", "si", "tables", "tex")


def write(path, lines):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print(f"wrote {path}")


# =============================================================================
# Table S1 Panel A -- per-round individual payoffs (PHP), by area, gear and
# ecological state (oTree fishery_game_P1: constants and set_payoffs()).
# =============================================================================
A_LOW, B_LOW, A_HIGH, B_HIGH = 40, 30, 90, 60
EFFORT_MULTIPLIER = 1.1

payoffs = {
    "Low": {
        "Spawning, normal": A_LOW,
        "Spawning, intensive": round(A_LOW * EFFORT_MULTIPLIER),
        "Regular, normal": B_LOW,
        "Regular, intensive": round(B_LOW * EFFORT_MULTIPLIER),
    },
    "High": {
        "Spawning, normal": A_HIGH,
        "Spawning, intensive": round(A_HIGH * EFFORT_MULTIPLIER),
        "Regular, normal": B_HIGH,
        "Regular, intensive": round(B_HIGH * EFFORT_MULTIPLIER),
    },
}
cols = ["Spawning, normal", "Spawning, intensive", "Regular, normal", "Regular, intensive"]

lines = []
header = "                    &" + "&".join(
    "\\multicolumn{1}{c}{%s}" % c.replace("%", "\\%") for c in cols
) + "\\\\"
lines.append(header)
lines.append("\\midrule")
for state in ["Low", "High"]:
    row = state + "&" + "&".join(str(payoffs[state][c]) for c in cols) + "\\\\"
    lines.append(row)
write(os.path.join(OUTDIR, "design_payoffs_per_round.tex"), lines)


# =============================================================================
# Table S1 Panel C -- expected fine per violation, by enforcement institution.
# Source: fishery_game_P2/__init__.py set_monitoring() (detection rates,
# lines ~796-880), monitoring_fee() (per-person cost, lines 939-947),
# set_payoffs_after_monitoring() (fine amounts, lines 923-936).
# =============================================================================
DETECTION = {"None": 0.0, "Low": 0.2, "High": 0.6}   # monitoring_rule 1/2/3
MONITOR_COST = {"None": 0, "Low": 2, "High": 8}       # PHP per person
FINE_AMOUNT = {"None": 0, "Low": 10, "High": 40}      # fines_rule 1/2/3

institutions = [
    ("Voluntary (no monitoring)", "None", "None"),
    ("Low monitoring + Low fine", "Low", "Low"),
    ("High monitoring + Low fine", "High", "Low"),
    ("Low monitoring + High fine", "Low", "High"),
    ("High monitoring + High fine", "High", "High"),
]

lines = []
lines.append(
    "                    &\\multicolumn{1}{c}{Detection rate}"
    "&\\multicolumn{1}{c}{Monitor cost/person}"
    "&\\multicolumn{1}{c}{Fine}"
    "&\\multicolumn{1}{c}{E[fine $|$ violation]}\\\\"
)
lines.append("\\midrule")
for label, mon, fine in institutions:
    det = DETECTION[mon]
    cost = MONITOR_COST[mon]
    amt = FINE_AMOUNT[fine]
    exp_fine = det * amt
    det_str = "--" if det == 0 else "%d:%d" % (round(det * 5), 5)
    row = "%s&%s&%d PHP&%d PHP&%d PHP\\\\" % (label, det_str, cost, amt, round(exp_fine))
    lines.append(row)
write(os.path.join(OUTDIR, "design_expected_fine.tex"), lines)
assert DETECTION["High"] * FINE_AMOUNT["High"] == 24, "max E[fine] must equal 24 PHP (validated against the reviewed SI text)"


# =============================================================================
# Table S2 Panels A/B -- resource-state transition-probability components.
# Additive increments on top of the baseline (10% Phase 1&2, 30% Phase 3),
# by the number of group members (1-5) choosing each area/effort combination.
# Values are transcribed from, and checked cell by cell against, the
# single-category branches in fishery_game_P1/__init__.py
# (e.g. fisher_entered==0, fisher_high_effort==k
# for k=1..5 gives +5/+10/+15/+30/+50 pct.pts. on top of baseline -- exactly
# the "Regular area, intensive" column below).
# =============================================================================
TRANSITIONS = {
    "p12": {
        "baseline": 10,
        "regular_intensive": [5, 10, 15, 30, 50],
        "spawning_normal": [30, 50, 80, 100, 100],
        "spawning_intensive": [10, 20, 30, None, None],
    },
    "p3": {
        "baseline": 30,
        "regular_intensive": [15, 25, 35, 50, 65],
        "spawning_normal": [50, 80, 100, 100, 100],
        "spawning_intensive": [10, 30, None, None, None],
    },
}


def write_transitions(key, outname):
    d = TRANSITIONS[key]
    lines = []
    lines.append(
        "                    &\\multicolumn{1}{c}{Regular, intensive}"
        "&\\multicolumn{1}{c}{Spawning, normal}"
        "&\\multicolumn{1}{c}{Spawning, intensive}\\\\"
    )
    lines.append("\\midrule")
    lines.append(
        "Baseline (no defectors)&\\multicolumn{3}{c}{%d\\%%}\\\\" % d["baseline"]
    )
    lines.append("\\midrule")
    for i in range(5):
        def cell(vals):
            v = vals[i]
            return "--" if v is None else "%d\\%%" % v
        row = "%d player(s)&%s&%s&%s\\\\" % (
            i + 1,
            cell(d["regular_intensive"]),
            cell(d["spawning_normal"]),
            cell(d["spawning_intensive"]),
        )
        lines.append(row)
    write(os.path.join(OUTDIR, outname), lines)


write_transitions("p12", "design_transitions_p12.tex")
write_transitions("p3", "design_transitions_p3.tex")

print("design_tables_from_source.py: done.")

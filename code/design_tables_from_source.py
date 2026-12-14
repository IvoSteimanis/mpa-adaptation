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
- Transition probabilities: baseline 10% in Phases 1-2 and 30% in Phase 3;
  Table S2 reports the implemented totals by the number of group members
  choosing each area-gear combination.
All outputs are complete tabular environments, copied unchanged into the SI.

Outputs (results/si/tables/tex/):
  design_payoffs_per_round.tex, design_expected_fine.tex,
  design_transitions_p12.tex, design_transitions_p3.tex,
  design_lone_deviator_p2.tex, design_lone_deviator_p3.tex (best response of a
  single deviator by round, enforcement institution and stock state)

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

lines = ["\\begin{tabular}{lcccc}", "\\toprule"]
header = "&" + "&".join(
    "\\multicolumn{1}{c}{%s}" % c.replace("%", "\\%") for c in cols
) + "\\\\"
lines.append(header)
lines.append("\\midrule")
for state in ["Low", "High"]:
    row = state + "&" + "&".join(str(payoffs[state][c]) for c in cols) + "\\\\"
    lines.append(row)
lines += ["\\bottomrule", "\\end{tabular}"]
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

lines = ["\\begin{tabular}{lcccc}", "\\toprule"]
lines.append(
    "&\\multicolumn{1}{c}{Detection rate}"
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
lines += ["\\bottomrule", "\\end{tabular}"]
write(os.path.join(OUTDIR, "design_expected_fine.tex"), lines)
assert DETECTION["High"] * FINE_AMOUNT["High"] == 24, "max E[fine] must equal 24 PHP (validated against the reviewed SI text)"


# =============================================================================
# Table S2 Panels A/B -- probability (%) that the stock moves from the high to
# the low state in a round, as implemented: total probability when k group
# members (1-5) choose the column's action and the others fish the regular
# area with normal gear. Transcribed from the single-category branches of
# random_area_change() in fishery_game_P1/P2/P3 __init__.py (P1 and P2 are
# identical) and checked cell by cell against the oTree function.
# =============================================================================
TRANSITIONS = {
    "p12": {
        "baseline": 10,
        "regular_intensive": [15, 20, 25, 40, 60],
        "spawning_normal": [40, 60, 90, 100, 100],
        "spawning_intensive": [40, 80, 100, 100, 100],
    },
    "p3": {
        "baseline": 30,
        "regular_intensive": [45, 55, 65, 80, 95],
        "spawning_normal": [50, 80, 100, 100, 100],
        "spawning_intensive": [60, 100, 100, 100, 100],
    },
}


def write_transitions(key, outname):
    d = TRANSITIONS[key]
    lines = ["\\begin{tabular}{lccc}", "\\toprule"]
    lines.append(
        "Players choosing the action&\\multicolumn{1}{c}{Regular, intensive}"
        "&\\multicolumn{1}{c}{Spawning, normal}"
        "&\\multicolumn{1}{c}{Spawning, intensive}\\\\"
    )
    lines.append("\\midrule")
    lines.append(
        "0 (all restrain)&\\multicolumn{3}{c}{%d\\%%}\\\\" % d["baseline"]
    )
    for i in range(5):
        row = "%d&%s\\\\" % (i + 1, "&".join(
            "%d\\%%" % d[c][i] for c in ("regular_intensive", "spawning_normal", "spawning_intensive")))
        lines.append(row)
    lines += ["\\bottomrule", "\\end{tabular}"]
    write(os.path.join(OUTDIR, outname), lines)


write_transitions("p12", "design_transitions_p12.tex")
write_transitions("p3", "design_transitions_p3.tex")


# =============================================================================
# Lone-deviator best response by round (SI "Backward induction analysis").
# One player chooses an action each round to maximise his expected earnings
# over the rest of the phase; the other four always fish the regular area
# with normal gear. Peer punishment is ignored. The stock resets at the start
# of each phase, so earnings after the phase do not enter.
#
# Game rules as implemented in oTree (fishery_game_P2, fishery_game_P3):
# - High -> low transition with one deviator: first row of Table S2
#   (TRANSITIONS above).
# - Low -> high: two consecutive rounds in which nobody fishes the spawning
#   area or uses intensive gear; the stock is high from the following round.
# - Fines, set_monitoring() and set_payoffs_after_monitoring(): each rule the
#   player breaks (area, gear) is checked separately with the detection rate,
#   and one fine is levied if either check detects. Both rules are assumed in
#   force, as in the blueprint. Detection draws are rounded to two decimals
#   in oTree, which raises the rates by 0.005; this is ignored here.
# - Payoffs are floored at zero after the fine and again after the
#   per-person monitoring cost (monitoring_fee(), applied last).
# =============================================================================
ACTS = ["RN", "RI", "SN", "SI"]  # Regular/Spawning area x Normal/Intensive gear
ROUND_PAY = {
    False: {"RN": B_LOW, "RI": round(B_LOW * EFFORT_MULTIPLIER),
            "SN": A_LOW, "SI": round(A_LOW * EFFORT_MULTIPLIER)},
    True: {"RN": B_HIGH, "RI": round(B_HIGH * EFFORT_MULTIPLIER),
           "SN": A_HIGH, "SI": round(A_HIGH * EFFORT_MULTIPLIER)},
}
LONE_COLLAPSE = {  # one deviator = first row of Table S2
    ph: {"RN": TRANSITIONS[key]["baseline"] / 100,
         "RI": TRANSITIONS[key]["regular_intensive"][0] / 100,
         "SN": TRANSITIONS[key]["spawning_normal"][0] / 100,
         "SI": TRANSITIONS[key]["spawning_intensive"][0] / 100}
    for ph, key in (("p2", "p12"), ("p3", "p3"))
}
VIOLATIONS = {"RN": 0, "RI": 1, "SN": 1, "SI": 2}
ROUNDS_PER_PHASE = 6
BLUEPRINT = ("Low", "Low")  # set_operat_rules(): monitoring_rule 2, fines_rule 2


def expected_round_payoff(x, act, mon, fine):
    d, amt, cost = DETECTION[mon], FINE_AMOUNT[fine], MONITOR_COST[mon]
    p_fined = 1 - (1 - d) ** VIOLATIONS[act] if amt > 0 else 0.0
    return ((1 - p_fined) * max(x - cost, 0)
            + p_fined * max(max(x - amt, 0) - cost, 0))


def lone_deviator(phase, mon, fine):
    q = LONE_COLLAPSE[phase]
    memo = {}

    def V(t, high, clean_prev):
        if t == ROUNDS_PER_PHASE:
            return 0.0, None
        key = (t, high, clean_prev)
        if key not in memo:
            vals = {}
            for a in ACTS:
                v = expected_round_payoff(ROUND_PAY[high][a], a, mon, fine)
                if high:
                    v += q[a] * V(t + 1, False, False)[0] + (1 - q[a]) * V(t + 1, True, False)[0]
                elif a == "RN":
                    v += V(t + 1, True, False)[0] if clean_prev else V(t + 1, False, True)[0]
                else:
                    v += V(t + 1, False, False)[0]
                vals[a] = v
            # ties go to restraint (earliest in ACTS)
            best = max(ACTS, key=lambda a: (round(vals[a], 9), -ACTS.index(a)))
            memo[key] = (vals[best], best)
        return memo[key]
    return V


def write_lone_deviator(phase, first_round, outname):
    # complete tabular, so the SI copy is byte-identical to this output
    lines = ["\\begin{tabular}{l" + "c" * ROUNDS_PER_PHASE + "}", "\\toprule"]
    rounds = range(first_round, first_round + ROUNDS_PER_PHASE)
    lines.append("Round               &" + "&".join(
        "\\multicolumn{1}{c}{%d}" % r for r in rounds) + "\\\\")
    for high, title in [(True, "High stock"), (False, "Low stock")]:
        lines.append("\\midrule")
        lines.append("\\multicolumn{%d}{l}{\\textit{%s}}\\\\" % (ROUNDS_PER_PHASE + 1, title))
        for label, mon, fine in institutions:
            V = lone_deviator(phase, mon, fine)
            acts = [V(t, high, False)[1] for t in range(ROUNDS_PER_PHASE)]
            if not high:  # a clean previous round must not change the low-stock pattern
                alt = [V(t, high, True)[1] for t in range(ROUNDS_PER_PHASE)]
                if alt != acts:
                    print(f"  note {phase} {label}: after a clean round the low-stock pattern is {alt}")
            name = label + (" (Fixed)" if (mon, fine) == BLUEPRINT else "")
            lines.append(name + "&" + "&".join(
                "\\multicolumn{1}{c}{%s}" % a for a in acts) + "\\\\")
    lines += ["\\bottomrule", "\\end{tabular}"]
    write(os.path.join(OUTDIR, outname), lines)


assert ROUND_PAY[True]["SI"] == 99 and ROUND_PAY[False]["SI"] == 44
write_lone_deviator("p2", 7, "design_lone_deviator_p2.tex")
write_lone_deviator("p3", 13, "design_lone_deviator_p3.tex")

print("design_tables_from_source.py: done.")

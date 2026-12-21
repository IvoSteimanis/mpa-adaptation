# fig_endgame_and_regimes.R
#
# Fig. 4: endgame dynamics and the role of leadership.
#
#   Panel A  Round-by-round destructive extraction in Phase 3, by arm.
#            All four arms visible; the endgame window (rounds 17-18) is shaded.
#   Panel B  Same, by the constitutional rule Flexible and Open groups chose:
#            majority vote vs leader decides. This is the only within-arm
#            institutional margin that separates groups under the shock.
#
# Together with Figure 3, the argument runs: broader authority produced rules
# at least as strict as the blueprint (Fig 3A), did not improve behaviour and
# made it worse (Fig 3B), and raised perceived autonomy and cohesion (Fig 3C).
# This figure shows WHERE the breakdown happens (the endgame, not throughout
# Phase 3) and WHAT moderates it (the decision procedure).
#
# COLOURS
#   Panel A: Figure 1's TikZ arm colours (run.do globals c_T1_text..c_T4_text),
#            NAMED so ggplot maps them to arms by name, not by order.
#   Panel B: a purple/gold pair, deliberately from outside the arm palette so
#            majority-vote and leader-decides cannot be misread as treatment arms.
#
# Input:  results/figdata/figdata_round_treatment.csv
#         results/figdata/figdata_round_leader.csv
# Output: results/main/figures/fig_endgame_and_regimes.png

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(ggplot2)
  library(patchwork)
})

# Shared figure theme, shipped with the package.
source(file.path(Sys.getenv("REPLICATION_ROOT", "."), "code", "theme_ivo.R"))

ROOT <- Sys.getenv("REPLICATION_ROOT", ".")
FD   <- file.path(ROOT, "results", "figdata")
OUT  <- file.path(ROOT, "results", "main", "figures")
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

ARMS <- c("Fixed", "Constrained", "Flexible", "Open")
clean_arm <- function(x) factor(gsub("\\{it:|\\}", "", x), levels = ARMS)

ENDGAME_FROM <- 17   # rounds 17-18 are the endgame window used throughout

# ── Arm palette: Figure 1's TikZ colours, NAMED ─────────────────────────────
# From run.do globals c_T1_text..c_T4_text. These are the colours used on the
# design figure's gradient bar, the rule-menu boxes, and the phase timeline.
# Named so ggplot maps by arm name, not by level order in the data.
ARM_COLS <- c(
  Fixed       = rgb(170,  40,  40, maxColorValue = 255),  # dark red
  Constrained = rgb(200, 110,  30, maxColorValue = 255),  # dark orange
  Flexible    = rgb( 30, 130, 100, maxColorValue = 255),  # forest green
  Open        = rgb(  0,  65,  25, maxColorValue = 255)   # very dark green
)

# ── Panel B palette: must NOT overlap with any arm colour ────────────────────
# Purple and gold: visually distinct from the red/orange/green arm ramp, and
# distinguishable under the three most common colour-vision deficiencies.
PROC_COLS <- c(
  "Majority vote"  = "#7B4F9E",   # muted purple
  "Leader decides" = "#C49A2A"    # dark gold
)

# ── Panel A: round-by-round destructive extraction in Phase 3 ────────────────

rt <- read_csv(file.path(FD, "figdata_round_treatment.csv"), show_col_types = FALSE) %>%
  filter(grepl("3", as.character(period))) %>%
  mutate(arm = clean_arm(treatment))

stopifnot(nrow(rt) == 24, all(!is.na(rt$arm)))   # 4 arms x 6 rounds

pA <- ggplot(rt, aes(round_number, destructive_choice100, colour = arm)) +
  annotate("rect", xmin = ENDGAME_FROM - 0.5, xmax = 18.5, ymin = -Inf, ymax = Inf,
           fill = "grey85", alpha = 0.45) +
  geom_line(linewidth = 0.55) +
  geom_point(size = 1.3) +
  scale_colour_manual(values = ARM_COLS, name = NULL) +
  scale_x_continuous(breaks = 13:18) +
  labs(x = "Round (Phase 3)", y = "Destructive extraction (%)") +
  theme_ivo() +
  theme(legend.position = "top",
        legend.margin = margin(0, 0, -4, 0))

# ── Panel B: by decision rule, Flexible and Open groups ──────────────────

rl <- read_csv(file.path(FD, "figdata_round_leader.csv"), show_col_types = FALSE) %>%
  mutate(procedure = factor(trimws(as.character(leader_decides)),
                            levels = c("Majority vote", "Leader decides")))
stopifnot(!any(is.na(rl$procedure)), nlevels(droplevels(rl$procedure)) == 2)
stopifnot(nrow(rl) == 12)

pB <- ggplot(rl, aes(round_number, destructive_choice100, colour = procedure)) +
  annotate("rect", xmin = ENDGAME_FROM - 0.5, xmax = 18.5, ymin = -Inf, ymax = Inf,
           fill = "grey85", alpha = 0.45) +
  geom_line(linewidth = 0.55) +
  geom_point(size = 1.3) +
  scale_colour_manual(values = PROC_COLS, name = NULL) +
  scale_x_continuous(breaks = 13:18) +
  labs(x = "Round (Phase 3)", y = "Destructive extraction (%)") +
  theme_ivo() +
  theme(legend.position = "top",
        legend.margin = margin(0, 0, -4, 0))

# ── Assemble ────────────────────────────────────────────────────────────────

fig <- pA | pB
fig <- fig +
  patchwork::plot_annotation(tag_levels = "A") &
  theme(plot.tag = element_text(size = 10, face = "bold"))

ggsave_ivo(file.path(OUT, "fig_endgame_and_regimes.png"), fig,
           width = "double", height = 3.5)

# ── Verification ────────────────────────────────────────────────────────────

cat("fig_endgame_and_regimes.png written\n\n")
cat("Panel A, destructive extraction by arm and round:\n")
rt %>% select(arm, round_number, destructive_choice100) %>%
  tidyr::pivot_wider(names_from = round_number, values_from = destructive_choice100,
                     names_prefix = "r") %>%
  mutate(across(starts_with("r"), ~ round(.x, 1))) %>%
  as.data.frame() %>% print(row.names = FALSE)

cat("\nPanel B, by constitutional rule (Flexible + Open pooled):\n")
rl %>% select(procedure, round_number, destructive_choice100) %>%
  tidyr::pivot_wider(names_from = round_number, values_from = destructive_choice100,
                     names_prefix = "r") %>%
  mutate(across(starts_with("r"), ~ round(.x, 1))) %>%
  as.data.frame() %>% print(row.names = FALSE)

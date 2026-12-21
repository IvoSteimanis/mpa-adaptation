# fig_revision_heatmap.R
#
# SI Fig. S9. Exploratory, not preregistered.
#
# Group x round grid of rule revision in Phases 2 and 3. One row per group,
# one panel per treatment with rule-making authority. Rows are sorted by the
# number of votes to change, most votes on top.
#
# Rounds 8-12 and 14-18 (within phases), one colour per outcome:
#   light grey   the question was asked and nobody voted for a change
#   amber        at least one member voted, the threshold was not reached
#   green        a revision was opened and the rule set changed
#   light green  a revision was opened and the group kept the same rules
#   The number in a cell is the number of members who voted for a change
#   ("L" = only the leader was asked and said yes).
# Round 13 (framed; rules set again after the shock announcement), compared
# with round 12: white = same rule set, dark green = stricter, purple =
# weaker, grey = constitutional rules only.
# The table below gives n (%) per treatment; the unit (group-rounds or
# groups) is named in each block heading.
# In Open, the rules of rounds 7 and 13 were agreed in a spoken discussion and
# entered by the assistant; this belongs in the caption.
#
# Input:  results/figdata/figdata_revision_heatmap.csv
#         (written by code/09_rule_revision.do)
# Output: results/si/figures/fig_revision_heatmap.png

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
OUTD <- file.path(ROOT, "results", "si", "figures")
stopifnot(file.exists(file.path(FD, "figdata_revision_heatmap.csv")))

ARMS <- c("2" = "Constrained", "3" = "Flexible", "4" = "Open")
OUT  <- c("Nobody voted to change",
          "Vote(s) to change, threshold not reached",
          "Revision opened, rules changed",
          "Revision opened, same rules kept",
          "Start of Phase 3: same rules as before",
          "Start of Phase 3: stricter rules",
          "Start of Phase 3: weaker rules",
          "Start of Phase 3: constitutional rules only")
COLS <- setNames(c("#E6E6E6", "#F2B134", "#009E73", "#A6DBC9",
                   "white", "#00664A", "#7B3294", "#8C8C8C"), OUT)
r0 <- function(x) sign(x) * floor(abs(x) + 0.5)   # round half away from zero

d <- read_csv(file.path(FD, "figdata_revision_heatmap.csv"),
              show_col_types = FALSE) |>
  filter(round_number != 7) |>
  mutate(arm = factor(ARMS[as.character(treatment)], levels = ARMS),
         r13 = round_number == 13,
         outcome = case_when(
           r13 & netchg > 0 ~ OUT[6],
           r13 & netchg < 0 ~ OUT[7],
           r13 & changed == 1 ~ OUT[8],
           r13 ~ OUT[5],
           rc == 1 & changed == 1 ~ OUT[3],
           rc == 1 ~ OUT[4],
           nv > 0 ~ OUT[2],
           TRUE ~ OUT[1]),
         outcome = factor(outcome, levels = OUT),
         lab = case_when(
           r13 ~ "",
           nv > 0 & asked == 1 ~ "L",
           nv > 0 ~ as.character(nv),
           TRUE ~ ""),
         dark = outcome %in% OUT[c(3, 6, 7, 8)])

# Integrity checks against the Stata funnel
w <- filter(d, !r13)
stopifnot(nrow(d) == 63 * 11, nrow(w) == 630,
          sum(w$rc) == 12, sum(w$nv) == 73,
          sum(w$outcome == OUT[2]) == 21,     # failed attempts
          sum(w$outcome == OUT[3]) == 11,     # revisions that changed the rules
          sum(w$outcome == OUT[4]) == 1,
          sum(w$outcome == OUT[1]) == 597,
          sum(d$outcome == OUT[6]) == 6,
          sum(d$outcome == OUT[7]) == 10,
          sum(d$outcome == OUT[8]) == 2)

# Row order: groups that ever voted on top (most votes first), then the rest.
ord <- d |>
  group_by(arm, group_id) |>
  summarise(votes = sum(nv), revs = sum(rc),
            c13 = sum(changed[r13]), .groups = "drop") |>
  arrange(arm, votes, revs, c13) |>
  group_by(arm) |>
  mutate(row = row_number()) |>
  ungroup()
d <- left_join(d, select(ord, group_id, row), by = "group_id")

# Separator between groups that never voted and the rest, with counts
sep <- ord |>
  group_by(arm) |>
  summarise(n_never = sum(votes == 0), n = n(), .groups = "drop") |>
  mutate(y = n_never + 0.5,
         txt_never = sprintf("Nobody ever voted:\n%d of %d groups", n_never, n),
         txt_ever  = sprintf("At least one vote:\n%d of %d groups",
                             n - n_never, n))
stopifnot(identical(sep$n_never, c(13L, 17L, 17L)))   # Stata: tab never treatment

# Share of groups whose rule set changed at round 13
s13 <- d |>
  filter(r13) |>
  group_by(arm) |>
  summarise(k = sum(changed), n = n(), .groups = "drop") |>
  mutate(txt = sprintf("changed:\n%d of %d (%.0f%%)", k, n, r0(100 * k / n)))
stopifnot(all(s13$k == c(6, 12, 0)))

# Panel titles carry the count of groups in which nobody ever voted
strip <- setNames(sprintf("%s (nobody ever voted: %d of %d groups)",
                          sep$arm, sep$n_never, sep$n), sep$arm)

# Direct annotation instead of a legend: one line per outcome above each
# panel, with a colour key and the count in that treatment.
SHORT <- c("nobody voted to change", "vote failed (fewer than 3 of 5)",
           "vote passed, rules changed", "vote passed, same rules kept",
           "same rules as before", "stricter rules", "weaker rules",
           "constitutional rules only")
cnt <- d |>
  count(arm, outcome, .drop = FALSE) |>
  mutate(k = as.integer(outcome),
         block = ifelse(k <= 4, 1L, 2L),
         txt = sprintf("%s: %d", SHORT[k], n))
# Stata: group-rounds with a vote minus revisions opened = 17, 1, 3
stopifnot(all(cnt$n[cnt$k == 2] == c(17, 1, 3)),
          all(cnt$n[cnt$k == 3] == c(4, 3, 4)),
          all(tapply(cnt$n[cnt$block == 1], cnt$arm[cnt$block == 1], sum) == 210),
          all(tapply(cnt$n[cnt$block == 2], cnt$arm[cnt$block == 2], sum) == 21))
# Table below the grid: one row per outcome with its colour key, one column
# per treatment.
# Cells are "n (%)". The unit is named in each block heading: group-rounds
# (N = 210 per treatment) within phases, groups (N = 21) otherwise.
fmt <- function(n, N) {
  p <- 100 * n / N
  ifelse(n > 0 & p < 0.5, sprintf("%d (<1%%)", n),
         sprintf("%d (%.0f%%)", n, r0(p)))
}
XC <- 2.5 + 0.9 * 1:3
tab <- cnt |>
  mutate(y = -(k + ifelse(block == 1, 1, 5)), x = XC[as.integer(arm)],
         lab = fmt(n, ifelse(block == 1, 210, 21)))
keys <- distinct(tab, k, y, outcome) |>
  mutate(lab = paste0(toupper(substr(SHORT[k], 1, 1)), substring(SHORT[k], 2)))
never <- data.frame(x = XC, y = -15.5, lab = fmt(sep$n_never, sep$n))

# Group discussion held at the end of the previous round, i.e. just before
# this round's vote on changing the rules (one request of five was enough).
# Stata: 21 of the 630 votes were preceded by a discussion, 6 of them opened.
dsc <- filter(d, !r13, disc_prev == 1)
stopifnot(nrow(dsc) == 21, sum(dsc$rc) == 6)
dsc_n <- d |>
  filter(!r13) |>
  group_by(arm) |>
  summarise(n = sum(disc_prev == 1), k = sum(disc_prev == 1 & rc == 1),
            .groups = "drop")
stopifnot(all(dsc_n$n == c(9, 6, 6)), sum(dsc_n$k) == 6)
dsc_tab <- data.frame(x = XC, y = -7.5,
                      lab = fmt(dsc_n$n, 210))
# The discussion question and the vote were independent of each other, so the
# table reports the discussions in a block of their own.

heads <- data.frame(
  y = c(-1, -6.5, -9, -14.5),
  lab = c("Vote to change the rules (N = 210 group-rounds)",
          "Separate question before each vote (N = 210 group-rounds)",
          "Round 13: rules set again (N = 21 groups)",
          "Rounds 8-12 and 14-18 (N = 21 groups)"))
cols <- data.frame(x = XC, y = -1, lab = unname(ARMS))

p_grid <- ggplot(d, aes(round_number, row)) +
  geom_tile(aes(fill = outcome), height = 0.84, width = 0.88,
            colour = "grey78", linewidth = 0.08) +
  geom_text(aes(label = lab, colour = dark), size = 1.55, show.legend = FALSE) +
  # Discussion before the vote: heavy black outline around the cell
  geom_tile(data = dsc, aes(x = round_number, y = row), fill = NA,
            colour = "black", linewidth = 0.5, height = 0.84, width = 0.88,
            inherit.aes = FALSE) +
  # Round 13 framed: the one round in which every group set its rules again
  annotate("rect", xmin = 12.5, xmax = 13.5, ymin = 0.5, ymax = 21.5,
           fill = NA, colour = "grey15", linewidth = 0.35) +
  geom_text(data = data.frame(x = c(10, 13, 16), y = 22.3,
                              lab = c("Phase 2", "Rules set again", "Phase 3"),
                              ff = c("plain", "bold", "plain")),
            aes(x = x, y = y, label = lab, fontface = ff),
            size = 1.7, colour = "grey10", inherit.aes = FALSE) +
  facet_wrap(~arm, nrow = 1) +
  scale_fill_manual(values = COLS, drop = FALSE, guide = "none") +
  scale_colour_manual(values = c(`TRUE` = "white", `FALSE` = "grey10")) +
  scale_x_continuous(breaks = 8:18, expand = c(0, 0), limits = c(7.4, 18.6)) +
  scale_y_continuous(expand = c(0, 0), limits = c(0.4, 23)) +
  labs(x = "Round", y = "Groups (one row per group)") +
  theme_ivo() +
  theme(legend.position = "none",
        axis.text.x = element_text(size = 5.5),
        axis.title.x = element_text(size = 7),
        axis.title.y = element_text(size = 7),
        axis.text.y = element_blank(), axis.ticks.y = element_blank(),
        axis.line.y = element_blank(),
        panel.grid = element_blank(),
        panel.spacing.x = unit(0.12, "in"),
        strip.text = element_text(size = 6, face = "bold", hjust = 0))

p_tab <- ggplot() +
  geom_tile(data = keys, aes(x = 0.08, y = y, fill = outcome),
            width = 0.11, height = 0.72, colour = "grey55", linewidth = 0.12) +
  geom_text(data = keys, aes(x = 0.2, y = y, label = lab),
            hjust = 0, size = 2.1, colour = "grey10") +
  geom_text(data = tab, aes(x = x, y = y, label = lab),
            size = 2.1, colour = "grey10") +
  geom_text(data = never, aes(x = x, y = y, label = lab),
            size = 2.1, colour = "grey10") +
  annotate("text", x = 0.2, y = -15.5, hjust = 0, size = 2.1, colour = "grey10",
           label = "No member ever voted to change") +
  geom_text(data = dsc_tab, aes(x = x, y = y, label = lab),
            size = 2.1, colour = "grey10") +
  annotate("tile", x = 0.08, y = -7.5, width = 0.11, height = 0.72, fill = NA,
           colour = "black", linewidth = 0.5) +
  annotate("text", x = 0.2, y = -7.5, hjust = 0, size = 2.1,
           colour = "grey10",
           label = "Group discussion held (black outline)") +

  geom_text(data = heads, aes(x = 0, y = y, label = lab),
            hjust = 0, size = 2.1, fontface = "bold", colour = "grey10") +
  geom_text(data = cols, aes(x = x, y = y, label = lab),
            size = 2.1, fontface = "bold", colour = "grey10") +
  annotate("segment", x = 0, xend = 5.5, y = c(-0.3, -1.55, -16.2),
           yend = c(-0.3, -1.55, -16.2), colour = "grey30", linewidth = 0.25) +
  scale_fill_manual(values = COLS, drop = FALSE, guide = "none") +
  scale_x_continuous(limits = c(0, 5.5), expand = c(0, 0)) +
  scale_y_continuous(limits = c(-16.4, -0.2), expand = c(0, 0)) +
  theme_void() +
  theme(plot.margin = margin(4, 40, 2, 40))

p <- p_grid / p_tab + plot_layout(heights = c(2.5, 2.1))

ggsave_ivo(file.path(OUTD, "fig_revision_heatmap.png"), p,
           width = "double", height = 5.8)
cat("wrote fig_revision_heatmap.png\n")

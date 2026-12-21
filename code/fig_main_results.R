# fig_main_results.R
#
# Fig. 3: the main experimental result, in one figure.
#
#   Panel A  Phase-3 destructive extraction by treatment arm. Raincloud (half
#            violin + per-group points + mean with 95% CI), with the registered
#            difference-in-differences estimate versus Fixed printed under each
#            arm, and the two pairwise contrasts with Constrained drawn as
#            brackets.
#   Panel B  Same encoding, but split by the enforcement institution groups
#            CHOSE: whether they adopted monitoring. Descriptive, not causal.
#
# WHY PANEL A CARRIES PAIRWISE BRACKETS. Plotting only each-arm-versus-Fixed
# invites the difference-of-significance fallacy (Gelman & Stern 2006), so the Constrained-vs-Flexible and
# Constrained-vs-Open contrasts are drawn explicitly rather than left for the
# reader to infer from overlapping intervals.
#
# WHY PANEL B SPLITS ON MONITORING: the fine is only levied when monitoring is
# on, and only monitoring reveals who violated. See the note in
# 03_merge_reshape.do.
#
# WHY PANEL B EXCLUDES FIXED. Fixed has monitoring and fines imposed by design,
# so all 21 of its groups are "monitoring adopted" on grounds of assignment
# rather than choice. Including them would conflate imposed with chosen.
#
# Panel B is DESCRIPTIVE. Randomisation identifies the effect of the ARM, not of
# the institution a group selected. Groups chose monitoring, so the comparison
# is subject to selection and is labelled as such on the figure itself.
#
# Input:  results/figdata/figdata_group_phase3.csv   (one row per group)
#         results/si/tables/rev_cis.csv              (registered DiD, primary spec)
#         results/si/tables/rev_pairwise_contrasts.csv
# Output: results/main/figures/fig_main_results.png
#
# Nothing is computed here that is not in the inputs, except the group means and
# their t-based CIs, which are derived from the per-group rows so that a single
# source feeds both the points and the summary markers.

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(ggplot2)
  library(patchwork)
})

# Shared figure theme, shipped with the package.
source(file.path(Sys.getenv("REPLICATION_ROOT", "."), "code", "theme_ivo.R"))

set.seed(20260909)

ROOT <- Sys.getenv("REPLICATION_ROOT", ".")
FD   <- file.path(ROOT, "results", "figdata")
SI   <- file.path(ROOT, "results", "si", "tables")
OUT  <- file.path(ROOT, "results", "main", "figures")
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

ARMS <- c("Fixed", "Constrained", "Flexible", "Open")

# Figure 1's TikZ arm colours (run.do globals c_T1_text..c_T4_text), NAMED.
# These are the same values used in experimental_design_v9.tex for the gradient
# bar, the rule-menu boxes, the phase timeline, and now in every R figure.
# Named so ggplot maps by arm name, not by level order — the unnamed
# pal_group(4) shifted every colour in panel C because Fixed was absent there.
ARM_COLS <- c(
  Fixed       = rgb(170,  40,  40, maxColorValue = 255),  # dark red
  Constrained = rgb(200, 110,  30, maxColorValue = 255),  # dark orange
  Flexible    = rgb( 30, 130, 100, maxColorValue = 255),  # forest green
  Open        = rgb(  0,  65,  25, maxColorValue = 255)   # very dark green
)

# Stata value labels carry SMCL markup ({it:Fixed}); strip it here rather than
# in the .dta, which other scripts still rely on.
clean_arm <- function(x) factor(gsub("\\{it:|\\}", "", x), levels = ARMS)

# R rounds half to even, Stata rounds half away from zero, so a label and a
# table built from the same number can disagree on a value ending in .5.
r1 <- function(x) sign(x) * floor(abs(x) * 10 + 0.5) / 10

# ── Half-violin geom (Allen et al. 2019), as in fig5_cdp_raincloud.R ─────────

GeomFlatViolin <- ggproto("GeomFlatViolin", GeomViolin,
  draw_group = function(self, data, ..., draw_quantiles = NULL) {
    data <- transform(data, xminv = x, xmaxv = x + violinwidth * (xmax - x))
    newdata <- data[order(data$y), ]
    newdata <- transform(newdata, x = xmaxv)
    newdata <- rbind(
      transform(newdata[1, , drop = FALSE], x = data$x[1]),
      newdata,
      transform(newdata[nrow(newdata), , drop = FALSE], x = data$x[1])
    )
    GeomPolygon$draw_panel(newdata, ...)
  }
)

geom_flat_violin <- function(mapping = NULL, data = NULL, stat = "ydensity",
                             position = "dodge", trim = TRUE, scale = "area",
                             show.legend = NA, inherit.aes = TRUE, ...) {
  layer(data = data, mapping = mapping, stat = stat, geom = GeomFlatViolin,
        position = position, show.legend = show.legend,
        inherit.aes = inherit.aes, params = list(trim = trim, scale = scale, ...))
}

# Shared raincloud builder so both panels use identical encoding.
raincloud <- function(df, xvar, fills, vcap = Inf) {
  # The violin is drawn over the PLOTTED range only; every other layer, and so
  # the mean and its interval, uses all the data.
  #
  # Why: one Open group sits at 63.3% against a next-highest of 13.3%. Its
  # density tail is a near-zero-width sliver running from about 27% up to 63%,
  # and the panel edge cuts that into a stray vertical line that reads as an
  # axis artefact. Restricting the density to the visible window removes it.
  #
  # The group itself is NOT removed. It stays in the points, the mean and the
  # CI, and is labelled where it would sit. That matters here: a leave-one-out
  # check (06b, rev_influence.csv) shows omitting it moves the registered Open
  # coefficient from +4.76 to +3.53, still significant at 5%, so the result does
  # not rest on it and there is no reason to hide it.
  vdf <- df[is.finite(df$value) & df$value <= vcap, , drop = FALSE]
  ggplot(df, aes(x = .data[[xvar]], y = value, fill = .data[[xvar]])) +
    geom_flat_violin(data = vdf,
                     alpha = 0.30, colour = "grey55", linewidth = 0.15,
                     position = position_nudge(x = 0.16),
                     scale = "width", trim = TRUE, width = 0.5, adjust = 1.4) +
    geom_jitter(aes(colour = .data[[xvar]]), size = 0.7, shape = 16, alpha = 0.40,
                position = position_jitter(width = 0.07, height = 0),
                show.legend = FALSE) +
    stat_summary(fun.data = function(x) {
      m <- mean(x, na.rm = TRUE)
      s <- sd(x, na.rm = TRUE) / sqrt(sum(!is.na(x)))
      tcrit <- qt(0.975, sum(!is.na(x)) - 1)
      data.frame(y = m, ymin = m - tcrit * s, ymax = m + tcrit * s)
    }, geom = "errorbar", width = 0.07, linewidth = 0.45, colour = "grey20") +
    stat_summary(fun = mean, geom = "point", shape = 23, size = 2.1,
                 fill = "white", colour = "grey20", stroke = 0.6) +
    scale_fill_manual(values = fills, guide = "none") +
    scale_colour_manual(values = fills, guide = "none") +
    theme_ivo()
}

# ── Data ────────────────────────────────────────────────────────────────────

grp <- read_csv(file.path(FD, "figdata_group_phase3.csv"), show_col_types = FALSE) %>%
  mutate(arm = clean_arm(treatment))

stopifnot(nrow(grp) == 84, all(!is.na(grp$arm)))
stopifnot(all(c("enf_monitoring", "chose_institution") %in% names(grp)))

# Fixed must be fully imposed-monitoring; if that ever stops holding, the
# rationale for excluding it from panel B no longer applies.
stopifnot(all(grp$enf_monitoring[grp$arm == "Fixed"] == 1))

# The phase is stated in the caption, not on the axis: every value in this
# figure is a Phase-3 group mean, so repeating it on both panels is noise.
OUTCOME_LAB <- "Destructive extraction (% of decisions)"

# ── Panel A: by treatment arm ───────────────────────────────────────────────

dA <- grp %>% transmute(arm, value = destructive_choice100)

cis <- read_csv(file.path(SI, "rev_cis.csv"), show_col_types = FALSE)

did <- cis %>%
  filter(spec == "four-arm, non-compliance") %>%
  mutate(arm = dplyr::recode(sub("\\..*", "", term),
                             `2` = "Constrained", `3` = "Flexible", `4` = "Open")) %>%
  mutate(arm = factor(arm, levels = ARMS)) %>%
  select(arm, b, ll, ul)

stopifnot(nrow(did) == 3)

# DiD label under each arm: point estimate + significance stars (larger font).
# Full CIs go in the caption, not on the figure.
star <- function(p) ifelse(p < 0.01, "***", ifelse(p < 0.05, "**", ifelse(p < 0.10, "*", "")))

did_with_p <- cis %>%
  filter(spec == "four-arm, non-compliance") %>%
  mutate(arm = dplyr::recode(sub("\\..*", "", term),
                             `2` = "Constrained", `3` = "Flexible", `4` = "Open")) %>%
  mutate(arm = factor(arm, levels = ARMS))

did_lab <- bind_rows(
  data.frame(arm = factor("Fixed", levels = ARMS), lab = "ref."),
  did_with_p %>% mutate(lab = sprintf("%+.1f%s", r1(b), star(pval))) %>%
    select(arm, lab)
) %>% mutate(arm = factor(as.character(arm), levels = ARMS))

# The two contrasts with Constrained. Read from the pairwise file, never retyped.
pw <- read_csv(file.path(SI, "rev_pairwise_contrasts.csv"), show_col_types = FALSE) %>%
  filter(outcome == "destructive_choice100")

pick <- function(a, b) {
  row <- pw %>% filter(arm_a == a, arm_b == b)
  stopifnot(nrow(row) == 1)
  row
}

# One group sits far above the rest (a single Open group), so an untruncated
# axis is set by that one point and leaves ~60% of the panel empty. The view is
# capped just above the second-highest group and the off-scale group is labelled
# where it would sit. coord_cartesian only clips the VIEW: stat_summary still
# computes the mean and its CI from every group, including the off-scale one.
cap_from <- function(v) {
  ordered <- sort(v, decreasing = TRUE)
  ceiling((if (length(ordered) > 1) ordered[2] else ordered[1]) / 5) * 5
}
offscale_note <- function(df, xvar, cap) {
  df %>%
    filter(value > cap) %>%
    group_by(.data[[xvar]]) %>%
    summarise(n = dplyr::n(),
              lab = paste0("^ ", dplyr::n(), " group",
                           ifelse(dplyr::n() > 1, "s", ""), " at ",
                           paste(sprintf("%.0f", sort(value, decreasing = TRUE)),
                                 collapse = ", "), "%"),
              .groups = "drop")
}

ymax_A  <- cap_from(dA$value)
ybulk_A <- ymax_A

# All three contrasts among the arms that were not the reference. The two
# with Constrained (Constrained vs Flexible, Constrained vs Open) plus Flexible
# vs Open, which shows the two broadest-authority arms are indistinguishable
# from each other. Stacked so no two brackets share a level: the short spans sit
# lowest and the wide span clears both.
brack <- bind_rows(
  pick("Constrained", "Flexible") %>% mutate(xmin = 2, xmax = 3, y = ybulk_A * 1.05),
  pick("Flexible",    "Open")     %>% mutate(xmin = 3, xmax = 4, y = ybulk_A * 1.18),
  pick("Constrained", "Open")     %>% mutate(xmin = 2, xmax = 4, y = ybulk_A * 1.31)
) %>%
  mutate(lab = ifelse(p < 0.05, sprintf("P = %.2f", p), "n.s."))

# Draw the brackets by hand rather than via ggsignif, so the annotation is the
# estimate and its interval rather than a significance star.
bracket_seg <- brack %>%
  mutate(tick = ybulk_A * 0.04) %>%
  rowwise() %>%
  do(data.frame(x = c(.$xmin, .$xmin, .$xmax, .$xmax),
                y = c(.$y - .$tick, .$y, .$y, .$y - .$tick),
                grp = paste0(.$arm_a, .$arm_b))) %>%
  ungroup()

pGame <- raincloud(dA, "arm", ARM_COLS, vcap = ymax_A) +
  geom_path(data = bracket_seg, aes(x = x, y = y, group = grp),
            inherit.aes = FALSE, linewidth = 0.3, colour = "grey35") +
  geom_text(data = brack, aes(x = (xmin + xmax) / 2, y = y, label = lab),
            inherit.aes = FALSE, vjust = -0.55, size = 3.0, colour = "grey25") +
  geom_text(data = did_lab, aes(x = arm, y = -ymax_A * 0.085, label = lab),
            inherit.aes = FALSE, size = 3.0, colour = "grey25") +
  geom_text(data = offscale_note(dA, "arm", ymax_A),
            aes(x = arm, y = ymax_A * 0.97, label = lab),
            inherit.aes = FALSE, size = 2.2, colour = "grey35", hjust = 0.5) +
  coord_cartesian(ylim = c(-ymax_A * 0.135, ymax_A * 1.42), clip = "on") +
  # No subtitle. What the numbers under each arm are, and what the brackets
  # are, belongs in the figure caption, where it can be set at caption size
  # rather than squeezed into 6.5pt grey type inside the panel.
  labs(x = NULL, y = OUTCOME_LAB)


# ── Panel A: the rule bundles groups actually built ─────────────────────────
#
# Purely DESCRIPTIVE composition. No outcome appears in this panel, so there is
# no selection problem to caveat: it reports what each arm chose, nothing more.
#
# This replaces an alluvial flow diagram that was hard to follow, and shows
# the combinations of rules that groups used. It's important information that should be shared,
# and not only at the end of the supplemental material."
#
# Measured at round 13, the first round after the climate shock is announced,
# so it is the bundle each group entered Phase 3 with.
#
# The headline of this panel is that Open is not a weak-rules arm. It matches
# the Fixed blueprint in 71% of groups against Constrained's 52% and Flexible's
# 29%, and carries a fine in 95%. Whatever explains its Phase-3 performance, it
# is not that it wrote laxer rules.

# INTENSITY, not adoption. The Fixed blueprint is monitoring Low (p = 0.2) plus
# a 10 PHP fine, so a binary "adopted" column cannot show a group going ABOVE
# the blueprint, and a binary "matches the blueprint" is meaningless once levels
# exist. Open is the arm this matters for: it holds the largest share of High
# monitoring and of the 40 PHP fine, and 62% of its groups are strictly stricter
# than the blueprint, against 10% for Constrained and 5% for Flexible.
#
# The "none" categories are omitted: they are 100 minus the two shown, and
# printing them would add two columns that carry no extra information.

# The block name goes INSIDE each column label rather than as free text above
# the axis: the level labels sit on the top axis, so a separate header drawn at
# a panel y-coordinate lands below them, not above.
# The full level distribution for both enforcement dimensions, so each arm can
# be placed against the blueprint rather than only against "adopted or not".
# The Fixed row IS the blueprint (monitoring Low, fine 10 PHP), so the middle
# column of each block is the reference: anything to its left is weaker than
# what Fixed imposes, anything to its right is stricter.
# Column keys are internal and unique; the printed labels repeat ("None"
# appears under both Monitoring and Fine), and factor levels cannot repeat.
# Every block is a PARTITION: the three columns are mutually exclusive and sum
# to 100% within each arm. Restrictions used to be two independent yes/no
# indicators (Area, Method), which did not sum to anything, so one block read
# differently from the other three. "Neither / One only / Both" fixes that.
# TWO-ROW TABLE. Constitutional rules first (chosen first, determine the process
# for operational selection), then operational rules below.
# Row 1: Decision-making, Term length, Strictness vs blueprint (7 cols)
# Row 2: Restrictions, Monitoring, Fine (9 cols)
# Each row is a separate ggplot; patchwork stacks them.

# Row 1: Constitutional rules only (no strictness — that compares against
# operational rules only).
ROW1_KEYS <- c("dec_majority", "dec_leader",
               "term_6", "term_3")
# [brackets] mark the blueprint selection — the option Fixed imposes.
ROW1_LABELS <- c(dec_majority = "[Majority]", dec_leader = "Leader",
                 term_6 = "[6 rounds]", term_3 = "3 rounds")
ROW1_GROUPS <- data.frame(
  label = c("Decision-making", "Term length"),
  xmin  = c(1, 3),
  xmax  = c(2, 4)
)
ROW1_GROUPS$xmid <- (ROW1_GROUPS$xmin + ROW1_GROUPS$xmax) / 2
ROW1_TITLE <- "Constitutional rules"

# Row 2: Operational rules + strictness vs blueprint (which is computed from
# operational dimensions only: restrictions, monitoring, fine).
ROW2_KEYS <- c("restr_none", "restr_one", "restr_both",
               "mon_none", "mon_low", "mon_high",
               "fine_none", "fine_10", "fine_40",
               "bp_less", "bp_same", "bp_more")
# [brackets] mark the blueprint selection — the option Fixed imposes.
ROW2_LABELS <- c(restr_none = "Neither", restr_one = "One", restr_both = "[Both]",
                 mon_none = "None", mon_low = "[Low]", mon_high = "High",
                 fine_none = "None", fine_10 = "[10 PHP]", fine_40 = "40 PHP",
                 bp_less = "Less", bp_same = "Same", bp_more = "More")
ROW2_GROUPS <- data.frame(
  label = c("Restrictions", "Monitoring", "Fine",
            "vs blueprint"),
  xmin  = c(1, 4, 7, 10),
  xmax  = c(3, 6, 9, 12)
)
ROW2_GROUPS$xmid <- (ROW2_GROUPS$xmin + ROW2_GROUPS$xmax) / 2
ROW2_TITLE <- "Operational rules"

# Combined keys for the data computation (both rows draw from the same source)
RULE_KEYS <- c(ROW1_KEYS, ROW2_KEYS)

# Full level distribution for both enforcement dimensions, so each arm can be
# placed against the blueprint rather than only against "adopted or not". The
# Fixed row IS the blueprint (both restrictions, monitoring Low, fine 10 PHP),
# so the middle column of each enforcement block is the reference: left of it is
# weaker than what Fixed imposes, right of it is stricter.
#
# The final block is the dimension-by-dimension comparison computed in
# 08_figure_data.do. A group below the blueprint anywhere counts as Less strict,
# because a fine without monitoring is never levied and so is not strictness.
rules <- grp %>%
  transmute(arm,
            restr_none = as.integer(enf_area + enf_effort == 0),
            restr_one  = as.integer(enf_area + enf_effort == 1),
            restr_both = as.integer(enf_area + enf_effort == 2),
            mon_none  = as.integer(enf_mon_lvl  == 1),
            mon_low   = as.integer(enf_mon_lvl  == 2),
            mon_high  = as.integer(enf_mon_lvl  == 3),
            fine_none = as.integer(enf_fine_lvl == 1),
            fine_10   = as.integer(enf_fine_lvl == 2),
            fine_40   = as.integer(enf_fine_lvl == 3),
            dec_majority = const_majority,
            dec_leader   = const_leader,
            term_6       = const_term6,
            term_3       = const_term3,
            bp_less   = as.integer(enf_vs_blueprint == 1),
            bp_same   = as.integer(enf_vs_blueprint == 2),
            bp_more   = as.integer(enf_vs_blueprint == 3)) %>%
  tidyr::pivot_longer(-arm, names_to = "dim", values_to = "adopted") %>%
  mutate(dim = factor(dim, levels = RULE_KEYS)) %>%
  group_by(arm, dim) %>%
  summarise(pct = 100 * mean(adopted), n = dplyr::n(), .groups = "drop")

stopifnot(nrow(rules) == 64, all(rules$n == 21))  # 4 arms x (4 const + 12 oper) = 64

# Fixed IS the blueprint, so it must sit at Low monitoring and the 10 PHP fine
# in every group and be classified "Same" in every group. If that stops holding,
# the strictness comparison has lost its reference point.
stopifnot(
  rules$pct[rules$arm == "Fixed" & rules$dim == "mon_low"] == 100,
  rules$pct[rules$arm == "Fixed" & rules$dim == "fine_10"] == 100,
  rules$pct[rules$arm == "Fixed" & rules$dim == "bp_same"] == 100,
  rules$pct[rules$arm == "Fixed" & rules$dim == "restr_both"] == 100,
  rules$pct[rules$arm == "Fixed" & rules$dim == "dec_majority"] == 100,
  rules$pct[rules$arm == "Fixed" & rules$dim == "term_6"] == 100
)

# Split the rules data into two row-tables.
tab_all <- rules %>%
  mutate(arm_y = factor(arm, levels = rev(ARMS)),
         cell  = sprintf("%.0f%%", pct))

arm_axis_labels <- setNames(
  ifelse(rev(ARMS) == "Fixed", "Fixed (imposed)", rev(ARMS)), rev(ARMS))

# Helper: build one table-row sub-plot with a row title on the left margin.
make_table_row <- function(tab_sub, keys, labels, groups, seps,
                           row_title = NULL, show_y = TRUE, top_margin = 2) {
  td <- tab_sub %>% filter(dim %in% keys) %>%
    mutate(dim = factor(as.character(dim), levels = keys))
  p <- ggplot(td, aes(x = dim, y = arm_y)) +
    geom_tile(aes(fill = as.integer(arm_y) %% 2 == 0),
              width = 1, height = 1, colour = NA, show.legend = FALSE) +
    scale_fill_manual(values = c(`TRUE` = "grey96", `FALSE` = "white")) +
    geom_vline(xintercept = seps, linewidth = 0.25, colour = "grey75") +
    # Blueprint highlight: colour only the CELLS where Fixed has 100% (the
    # blueprint selection). Other Fixed cells (0%) get no highlight. Other arms
    # get no highlight regardless of their value — the highlight marks the
    # blueprint, not who matched it.
    geom_tile(data = td %>% filter(arm_y == "Fixed", pct == 100),
              aes(x = dim, y = arm_y), fill = "#E8E0D0", width = 1, height = 1,
              colour = NA, show.legend = FALSE) +
    geom_text(data = td %>% filter(arm_y == "Fixed", pct == 100),
              aes(x = dim, y = arm_y, label = cell), size = 2.6,
              colour = "grey15", fontface = "bold") +
    geom_text(data = td %>% filter(!(arm_y == "Fixed" & pct == 100)),
              aes(label = cell), size = 2.6, colour = "grey15") +
    # Column sub-labels
    geom_text(data = data.frame(x = seq_along(keys),
                                lab = unname(labels[keys])),
              aes(x = x, y = 4.78, label = lab), inherit.aes = FALSE,
              size = 2.5, fontface = "bold", colour = "grey15") +
    # Group headers with spanning rule
    geom_segment(data = groups,
                 aes(x = xmin - 0.45, xend = xmax + 0.45, y = 5.18, yend = 5.18),
                 inherit.aes = FALSE, linewidth = 0.3, colour = "grey45") +
    geom_text(data = groups, aes(x = xmid, y = 5.52, label = label),
              inherit.aes = FALSE, size = 2.5, fontface = "bold",
              colour = "grey15") +
    scale_x_discrete(expand = expansion(add = 0.5)) +
    scale_y_discrete(labels = if (show_y) arm_axis_labels else NULL,
                     expand = expansion(add = c(0.5, 1.35))) +
    labs(x = NULL, y = NULL) +
    coord_cartesian(clip = "off") +
    theme_ivo() +
    theme(axis.text.y = if (show_y) element_text(size = 7.5,
                            colour = unname(ARM_COLS[rev(ARMS)]), hjust = 1)
                        else element_blank(),
          axis.ticks = element_blank(),
          axis.line  = element_blank(),
          axis.text.x = element_blank(),
          plot.margin = margin(top_margin, 6, 0, 4))
  # Row title above the group headers
  if (!is.null(row_title)) {
    p <- p + annotate("text", x = (1 + length(keys)) / 2, y = 5.95,
                      label = row_title, size = 3.0, fontface = "bold.italic",
                      colour = "grey30")
  }
  p
}

# Row 1: Constitutional rules (chosen first)
pRow1 <- make_table_row(tab_all, ROW1_KEYS, ROW1_LABELS, ROW1_GROUPS,
                        seps = c(2.5), row_title = ROW1_TITLE, show_y = TRUE)
# Row 2: Operational rules + strictness (which is judged against operational only)
# top_margin = 14 gives visible separation from the constitutional table above
pRow2 <- make_table_row(tab_all, ROW2_KEYS, ROW2_LABELS, ROW2_GROUPS,
                        seps = c(3.5, 6.5, 9.5), row_title = ROW2_TITLE,
                        show_y = TRUE, top_margin = 14)

pRules <- pRow1 / pRow2 + patchwork::plot_layout(heights = c(1, 1))

# ── Panel C: treatment effects on perceptions ───────────────────────────────
#
# CAUSAL, like panel B. The regressor is the randomly assigned arm, so each
# point is an average treatment effect versus Fixed. Read from
# figdata_perceptions.csv, written by 05_suppl_analysis.do; nothing is retyped.
#
# Two of the three exported outcomes are shown. Perceived autonomy and social
# cohesion are the benefits the bottom-up co-management literature claims, which
# is why they are the ones plotted; governance quality is reported in the SI so
# the selection is visible rather than silent.
#
# These outcomes are measured after treatment. That is fine for outcomes, but
# they must never be used as mediators for the behavioural result in panel B.

PERCEP_SHOWN <- c("Perceived autonomy", "Social cohesion")

percep <- read_csv(file.path(FD, "figdata_perceptions.csv"), show_col_types = FALSE) %>%
  filter(outcome %in% PERCEP_SHOWN) %>%
  mutate(arm = factor(arm, levels = ARMS),
         outcome = factor(outcome, levels = PERCEP_SHOWN))

stopifnot(nrow(percep) == 6)

# Fixed is the omitted category; draw it at zero so the slot does not read as a
# missing estimate.
percep_ref <- expand.grid(arm = factor("Fixed", levels = ARMS),
                          outcome = factor(PERCEP_SHOWN, levels = PERCEP_SHOWN))
percep_ref$b <- 0

pPercep <- ggplot(percep, aes(x = arm, y = b, colour = arm)) +
  geom_hline(yintercept = 0, linewidth = 0.3, colour = "grey60") +
  geom_point(data = percep_ref, aes(x = arm, y = b), shape = 21, size = 1.9,
             fill = "white", colour = "grey45", stroke = 0.5, inherit.aes = FALSE) +
  geom_text(data = percep_ref, aes(x = arm, y = b, label = "ref."), vjust = 1.9,
            size = 2.1, colour = "grey45", inherit.aes = FALSE) +
  geom_errorbar(aes(ymin = ll, ymax = ul), width = 0.10, linewidth = 0.45) +
  geom_point(size = 1.9) +
  facet_wrap(~outcome) +
  scale_colour_manual(values = ARM_COLS, guide = "none") +
  scale_x_discrete(drop = FALSE) +
  labs(x = NULL, y = "Effect vs Fixed\n(scale points)") +
  theme_ivo()

# ── Assemble ────────────────────────────────────────────────────────────────
# Order follows the argument: what groups built, what it did to behaviour, what
# it did to how they felt about the process.

# Panel A is a compact table now, so it needs far less height than the two
# plotted panels.
# Tag the table rows as one panel "A" by suppressing tags on the nested plots
# and adding them manually. pRow1 gets the "A" tag, pRow2 gets none (it's the
# continuation of the same table). pGame gets "B", pPercep gets "C".
pRow1_tagged <- pRow1 + labs(tag = "A")
pRow2_noag   <- pRow2 + theme(plot.tag = element_blank())
# Extra vertical space between the two table rows so "Operational rules" header
# has room. heights ratio gives row 2 more space for its 12 columns + header.
pRules <- pRow1_tagged / pRow2_noag + patchwork::plot_layout(heights = c(0.85, 1.15))

pGame_tagged  <- pGame  + labs(tag = "B")
pPercep_tagged <- pPercep + labs(tag = "C")

fig <- patchwork::wrap_plots(pRules, pGame_tagged, pPercep_tagged, ncol = 1,
                             heights = c(0.95, 1.10, 0.65)) &
  theme(plot.tag = element_text(size = 10, face = "bold"))

ggsave_ivo(file.path(OUT, "fig_main_results.png"), fig, width = "double", height = 8.5)

# ── Verification: every annotated number traced to its source ───────────────

cat("\nfig_main_results.png written\n")
cat("\nPanel A, rule adoption at round 13 (% of 21 groups per arm):\n")
print(rules %>% select(-n) %>%
        mutate(pct = round(pct)) %>%
        tidyr::pivot_wider(names_from = dim, values_from = pct) %>%
        as.data.frame())
cat("\nPanel B, DiD vs Fixed (rev_cis.csv, four-arm registered spec):\n")
print(did %>% mutate(across(c(b, ll, ul), ~ round(.x, 3))) %>% as.data.frame())
cat("\nPanel B, pairwise contrasts drawn (rev_pairwise_contrasts.csv):\n")
print(brack %>% select(arm_a, arm_b, diff, lo, hi, p) %>%
        mutate(across(c(diff, lo, hi, p), ~ round(.x, 4))) %>% as.data.frame())
cat("\nPanel C, perception ATEs vs Fixed (figdata_perceptions.csv):\n")
print(percep %>% select(outcome, arm, b, ll, ul, pval) %>%
        mutate(across(c(b, ll, ul, pval), ~ round(.x, 4))) %>% as.data.frame())

# Any value sitting exactly on a rounding boundary is where R and Stata would
# print different numbers; surface them so they can be checked against tables.
half <- c(did$b, did$ll, did$ul, brack$diff, brack$lo, brack$hi)
flagged <- half[abs(abs(half * 10) %% 1 - 0.5) < 1e-9]
if (length(flagged) > 0) {
  cat("\nNOTE: values on a rounding boundary:", paste(flagged, collapse = ", "), "\n")
}

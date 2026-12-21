# fig_field_trajectories.R
#
# Fig. 2: governance deficits over the
# post-establishment horizon, MPA villages.
#
# Four panels, one per governance measure, plotting Stata's local-polynomial fit
# (bandwidth 4) with its 95% band over village-year observations. The
# village-panel regression is in SI Table S4.
#
# TWO LABELLING CORRECTIONS relative to the published figure:
#
#   1. `rule_compliance` is labelled "Rule Compliance" in panel_clean.dta, runs
#      0-100 and averages 82. 04_main_analysis.do plotted it as "Rule
#      non-compliance", which inverts it: the panel implied 82% of fishers break
#      the rules, while the text correctly says "roughly one in five ... does not
#      comply". Panel C is labelled Rule compliance here. (05_suppl_analysis.do
#      carries the same inversion into the SI table, plus a wrong "(0-51)" range.)
#
#   2. The measures arrive on two scales: lack_rules and rule_compliance are
#      0-100, monitoring_failure and rule_involvement are 0-1. The 0-1 pair is
#      multiplied by 100 so every panel reads as a percentage. Rescaled,
#      monitoring_failure spans 25.7-39.1%, matching the text's "20% to 40%".
#
# The smoother is NOT recomputed in R. Stata's lpoly fit and standard errors are
# exported by 08_figure_data.do and drawn as-is, so the curve cannot silently
# change estimator.
#
# Input:  results/figdata/figdata_panel_lpoly.csv
#         results/figdata/figdata_panel_points.csv
# Output: results/main/figures/fig_field_trajectories.png

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(ggplot2)
})

# Shared figure theme, shipped with the package.
source(file.path(Sys.getenv("REPLICATION_ROOT", "."), "code", "theme_ivo.R"))

ROOT <- Sys.getenv("REPLICATION_ROOT", ".")
FD   <- file.path(ROOT, "results", "figdata")
OUT  <- file.path(ROOT, "results", "main", "figures")
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

# measure -> (panel label, multiplier onto a 0-100 percentage axis)
MEAS <- tibble::tribble(
  ~outcome,              ~label,                            ~mult,
  "lack_rules",          "A  Lack of rules a problem",       1,
  "monitoring_failure",  "B  Lack of monitoring a problem",100,
  "rule_compliance",     "C  Rule compliance",               1,
  "rule_involvement",    "D  Involvement in rule-making",  100
)

lp <- read_csv(file.path(FD, "figdata_panel_lpoly.csv"), show_col_types = FALSE) %>%
  inner_join(MEAS, by = "outcome") %>%
  mutate(across(c(fit, lo, hi), ~ .x * mult),
         label = factor(label, levels = MEAS$label))

pts <- read_csv(file.path(FD, "figdata_panel_points.csv"), show_col_types = FALSE) %>%
  tidyr::pivot_longer(all_of(MEAS$outcome), names_to = "outcome", values_to = "value") %>%
  inner_join(MEAS, by = "outcome") %>%
  mutate(value = value * mult,
         label = factor(label, levels = MEAS$label)) %>%
  filter(!is.na(value))

stopifnot(nrow(lp) == 360, nlevels(lp$label) == 4)

# every rescaled series must sit on a percentage axis; this is the check the
# published figure lacked
rng <- range(c(lp$fit, pts$value), na.rm = TRUE)
stopifnot(rng[1] >= -1, rng[2] <= 101)

fig <- ggplot(lp, aes(x = years_since_mpa)) +
  geom_point(data = pts, aes(y = value), size = 0.6, alpha = 0.35,
             colour = "grey65") +
  # Line colour: a steel blue that is neutral (not an arm colour) and reads well
  # against the grey points. Not OKABE_ITO[["blue"]] because that is now
  # pal_group()'s Fixed colour and would imply an arm encoding where there is none.
  geom_ribbon(aes(ymin = lo, ymax = hi), fill = "#4A7C9B", alpha = 0.15) +
  geom_line(aes(y = fit), colour = "#4A7C9B", linewidth = 0.6) +
  # Fixed y, not free. Every panel is already on a 0-100 percentage axis, so a
  # free scale buys nothing and costs comparability: it zoomed panel C to about
  # 68-100, which rendered a flat compliance rate near 85% as though it had
  # structure, while panels A and B ran 0-100. The contrast the panel exists to
  # show -- rule and monitoring problems rising while compliance stays high --
  # is only legible on a common axis.
  facet_wrap(~label, nrow = 2, scales = "fixed") +
  scale_x_continuous(breaks = scales::breaks_width(5)) +
  scale_y_continuous(limits = c(0, 100), breaks = seq(0, 100, 25)) +
  # NOTE: the "+" that chains theme_ivo() used to sit inside this comment, so
  # theme_ivo() parsed as a separate statement and was evaluated and discarded.
  # The figure silently rendered in ggplot's default grey theme while the script
  # appeared to apply the house theme. Keep the comment on its own line.
  # Panels A, B and D are shares of fishers; C is a compliance rate.
  labs(x = "Years since MPA establishment",
       y = "Per cent") +
  theme_ivo()

ggsave_ivo(file.path(OUT, "fig_field_trajectories.png"),
           fig, width = "double", height = 4.2)

cat(sprintf("fig_field_trajectories.png written; %d village-year points, 4 panels\n",
            as.integer(round(nrow(pts) / 4))))
cat("rescaled ranges (%):\n")
lp %>% group_by(label) %>%
  summarise(min = min(fit), max = max(fit), .groups = "drop") %>%
  as.data.frame() %>% print(row.names = FALSE, digits = 3)

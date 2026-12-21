# Replication Package

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.21065050.svg)](https://doi.org/10.5281/zenodo.21065050)

**Paper:** *The limits of local rule-making authority under climate stress*
**Authors:** Maryia Tsarova†, Ivo Steimanis†, Maximilian Nicolaus Burger, Björn Vollan  
† Maryia Tsarova and Ivo Steimanis contributed equally.
**Affiliation:** Marburg University, School of Business and Economics
**Corresponding author:** Björn Vollan, [bjoern.vollan@wiwi.uni-marburg.de](mailto:bjoern.vollan@wiwi.uni-marburg.de)
**Replication-package contact:** Ivo Steimanis, [i.steimanis@gmail.com](mailto:i.steimanis@gmail.com)

This package reproduces every table and figure in the main text and the Supplementary Information (SI) from the de-identified data in `data/clean/` and `processed/`. The Stata pipeline runs with one command. Three main-text figures (R), the study-site map (Python) and four design tables (Python) are rendered by separate commands listed below.

The raw survey workbooks and the photographs of *Open* (T4) rule sheets contain direct identifiers and are **not deposited**; they are available from the authors under the IRB protocol. The scripts that build the analysis datasets from those inputs (`00_deidentify.do`, `01_clean_survey.do`) are included for transparency. See Section 6.

---

## 1. Quick start

From the `replication_package/` directory:

```
# 1. Stata 16.1+: cleaning, estimation, SI tables and Stata figures, figure data
. do run.do

# 2. R 4.3+: main-text Figures 2-4 and SI Fig. S9 (reads results/figdata/ written by run.do)
./run_figures.sh            # Linux/macOS/Git Bash
.\run_figures.ps1           # Windows PowerShell

# 3. Python 3.9+: design tables (SI Tables S1-S2) and study-site map (SI Fig. S1)
python code/design_tables_from_source.py
python code/make_study_site_map.py

# 4. Optional: check that no two figures share an image
python code/check_figures_distinct.py
```

`run.do` sets the working directory to its own location, installs missing user-written packages from SSC (a vendored fallback is in `code/libraries/stata/`), creates the `results/` folders and writes a timestamped log to `code/logs/`. Stata's batch mode does not allow `shell`, so steps 2 and 3 are run separately.

**Entry-point guard.** `01_clean_survey.do` needs the restricted raw survey workbooks. When they are absent, `run.do` skips `01` and uses the deposited `processed/survey_clean.dta` and `processed/panel_clean.dta`. Do not delete `processed/`. To rebuild all outputs, delete `results/` and rerun steps 1-3.

---

## 2. Software and computational requirements

| Component | Version | Notes |
|---|---|---|
| **Stata** | 16.1+ (tested on Stata 16 MP) | `version 16.1` is set in `run.do`. |
| Stata packages | SSC | `estout`, `reghdfe`, `ftools`, `coefplot`, `grstyle`, `grc1leg`, `grc1leg2`, `balancetable`, `cibar`, `catplot`, `outreg`, `frmttable`. Installed by `run.do` if missing (internet needed on first run). |
| **R** | 4.3+ | Main-text Figures 2-4 and SI Fig. S9. Packages: `dplyr`, `tidyr`, `readr`, `tibble`, `ggplot2`, `patchwork`, `scales`. |
| **Python** | 3.9+ | `design_tables_from_source.py` (standard library only); `make_study_site_map.py` (`cartopy`, `matplotlib`). |
| Disk | ~500 MB | |

**Runtime:** about 5 minutes for `run.do` on a 2024-class laptop (script `01` skipped); R and Python steps take under a minute each.

---

## 3. Package structure

```
replication_package/
├── run.do                          Master script (Stata).
├── run_figures.sh / .ps1           Render the R figures.
├── code/
│   ├── 00_deidentify.do            De-identification of the pre-built inputs (authors only).
│   ├── 01_clean_survey.do          Survey and panel cleaning from restricted raw workbooks.
│   ├── 02_clean_game.do            Cleans data/clean/fishery_game_raw.dta.
│   ├── 03_merge_reshape.do         Merges survey and game; long and wide panels.
│   ├── 04_main_analysis.do         Longitudinal panel: SI Fig. S4.
│   ├── 05_suppl_analysis.do        SI descriptive tables and figures.
│   ├── 06_revision_analysis.do     Primary specification and SI estimation tables.
│   ├── 06b_manuscript_cis.do       95% CIs for every coefficient quoted in the text.
│   ├── 06c_estimator_comparison.do SI Table S10.
│   ├── 08_figure_data.do           CSV exports for the R figures (results/figdata/).
│   ├── 09_rule_revision.do         Votes to change the rules, discussions, round-13 rule sets
│   │                               (exploratory); figure data for SI Fig. S9.
│   ├── fig_field_trajectories.R    Main Fig. 2.
│   ├── fig_main_results.R          Main Fig. 3.
│   ├── fig_endgame_and_regimes.R   Main Fig. 4.
│   ├── fig_revision_heatmap.R      SI Fig. S9.
│   ├── theme_ivo.R                 Figure theme and export helper sourced by the R scripts.
│   ├── design_tables_from_source.py  SI Tables S1-S2 from the oTree parameters.
│   ├── make_study_site_map.py      SI Fig. S1.
│   ├── check_figures_distinct.py   Guards against duplicated figure exports.
│   └── libraries/stata/            Vendored user-written Stata packages.
├── data/
│   ├── raw/Game/                   De-identified oTree session exports (one CSV per village)
│   │                               and comprehension-quiz scores (Quiz/).
│   └── clean/                      PHI_Panel_12_16_22.dta (village panel), fishery_game_raw.dta
│                                   (merged game export, read by 02), quiz.dta.
├── processed/                      Analysis datasets (survey_clean, panel_clean, fishery_game_long,
│                                   fishery_game_wide, game_wide).
├── documentation/                  Codebooks and survey/quiz instruments.
├── otree/                          oTree 5.9.3 code that ran the experiment (game screens and
│                                   instructions in Hiligaynon).
└── results/
    ├── main/figures/               Main-text figures.
    ├── si/figures/                 SI figures.
    ├── si/tables/tex/              SI table bodies (LaTeX fragments).
    ├── si/tables/                  rev_scalars.csv, rev_cis.csv and other scalar exports.
    ├── rule_revision/              Aggregate counts behind SI Fig. S9 and the rule-revision
    │                               numbers in the text (written by 09_rule_revision.do).
    └── figdata/                    CSVs read by the R figures.
```

---

## 4. Exhibit → script → output

### 4.1 Main text

| Exhibit | Script | Output (`results/main/figures/`) |
|---|---|---|
| Fig. 1 Experimental design | schematic drawn by the authors; no generating script | `fig_experimental_design.png` |
| Fig. 2 Field trajectories | `08_figure_data.do` → `fig_field_trajectories.R` | `fig_field_trajectories.png` |
| Fig. 3 Main results | `08_figure_data.do` → `fig_main_results.R` | `fig_main_results.png` |
| Fig. 4 Endgame and enforcement | `08_figure_data.do` → `fig_endgame_and_regimes.R` | `fig_endgame_and_regimes.png` |

Every coefficient and confidence interval quoted in the text is in `results/si/tables/rev_cis.csv` (`06b`) and `results/si/tables/rev_scalars.csv` (`06`).

### 4.2 Supplementary Information: tables

Table bodies are in `results/si/tables/tex/`; captions and notes are in the SI document.

| SI table | Script | Output |
|---|---|---|
| S1 Payoffs, expected fines (Panels A-B) and single-player best responses (Panels C-D) | `design_tables_from_source.py` | `design_payoffs_per_round.tex`, `design_expected_fine.tex`, `design_lone_deviator_p2.tex`, `design_lone_deviator_p3.tex` |
| S2 State transition probabilities (as implemented in oTree) | `design_tables_from_source.py` | `design_transitions_p12.tex`, `design_transitions_p3.tex` |
| S3 Balance and perceptions | `05_suppl_analysis.do` | `balance_table.tex`, `perception_summary.tex` |
| S4 Survey enforcement predictors | `05_suppl_analysis.do` | `survey_enforcement_predictors.tex` |
| S5 Phase-1 equivalence | `06_revision_analysis.do` | `rev_phase1_equivalence.tex` |
| S6 Main difference-in-differences (Panels A-D) | `06_revision_analysis.do` | `rev_pretrends_fe.tex`, `rev_baseline_governance_fe.tex`, `rev_did_village_fe.tex`, `rev_phase2_levels.tex` |
| S7 ANCOVA | `06_revision_analysis.do` | `rev_ancova.tex` |
| S8 Pairwise contrasts | `06_revision_analysis.do` | `rev_pairwise_contrasts.tex` |
| S9 Robustness | `06_revision_analysis.do` | `rev_robust_batonansur_fe.tex`, `rev_robust_comprehension_fe.tex`, `rev_assistant_group_fe.tex` |
| S10 Alternative estimators | `06c_estimator_comparison.do` | `rev_estimator_comparison.tex` |
| S11 Preregistered specification | `06_revision_analysis.do`; deviations table written by hand | `rev_preregistered_spec.tex`, `rev_registered_winsorization.tex`, `prereg_deviations.tex` |
| S12 Dropping final rounds | `06_revision_analysis.do` | `rev_endgame_droprounds.tex`, `rev_droprounds_ecological.tex` |
| S13 Leader-decides channel | `06_revision_analysis.do` | `rev_endgame_channels.tex` |
| S14 Perceived autonomy | `05_suppl_analysis.do`; item list written by hand from the scale definitions in `05_suppl_analysis.do` | `cdp_treatment_effects.tex`, `cdp_question_list.tex` |
| S15 Discussion frequency | `06_revision_analysis.do` | `discussion_rates.tex` |

### 4.3 Supplementary Information: figures

| SI figure | Script | Output (`results/si/figures/`) |
|---|---|---|
| S1 Study sites | `make_study_site_map.py` | `fig_study_sites_map.png` |
| S2 Game earnings by phase | `05_suppl_analysis.do` | `fig_game_earnings_by_phase.png` |
| S3 Problems in fisheries | `05_suppl_analysis.do` | `fig_problems_fisheries.png` |
| S4 Predicted enforcement (village panel) | `04_main_analysis.do` | `fig_governance_enforcement_predicted.png` |
| S5 Outcomes by round | `05_suppl_analysis.do` | `fig_outcomes_over_rounds.png` |
| S6 Area and gear choices by round | `05_suppl_analysis.do` | `fig_area_methods_over_rounds.png` |
| S7 Composition of destructive extraction | `05_suppl_analysis.do` | `fig_choice4_byphase.png` |
| S8 Rule changes and discussions | `05_suppl_analysis.do` | `fig_rule_adaptation_by_panel.png` |
| S9 Rule revision by group | `09_rule_revision.do` → `fig_revision_heatmap.R` | `fig_revision_heatmap.png` |
| S10 Peer punishment | `05_suppl_analysis.do` | `fig_punishment_descriptive.png` |

---

## 5. Data sources

### Primary data (collected by the authors)

1. **Framed field experiment, Capiz Province, Philippines, 2022.** 420 small-scale fishers in 84 groups across 21 villages, four treatment arms (*Fixed*, *Constrained*, *Flexible*, *Open*), with an announced climate shock in Phase 3.
   - Game data: the oTree session exports in `data/raw/Game/` (one CSV per village session) are de-identified; participant labels, MTurk worker and assignment IDs, and session labels are removed. The merged export `data/clean/fishery_game_raw.dta` is the input to `02`.
   - Comprehension-quiz scores: `data/raw/Game/Quiz/Quiz_results_all.xlsx` and `data/clean/quiz.dta` (no identifiers).
   - Photographs of *Open* (T4) rule sheets are restricted (handwriting could identify participants).

2. **Post-experiment and household survey, 2022.** KoboCollect. The raw workbooks carry direct identifiers and are restricted. The de-identified analysis dataset is `processed/survey_clean.dta`.

3. **Longitudinal village panel, 2012, 2016 and 2022.** 19 marine protected area villages in Capiz Province. `data/clean/PHI_Panel_12_16_22.dta`. Used for main Fig. 2 and SI Fig. S4 and Table S4.

### Instruments

- `documentation/Kobo_Post-Exp-Survey_7.xls`: XLSForm of the post-experiment survey.
- `documentation/Quiz (English and Haligaynon).docx`: comprehension-quiz items in English and Hiligaynon.
- `otree/`: the oTree 5.9.3 project that ran the experiment, with all game screens and instructions as shown to participants (in Hiligaynon). The database URL, admin password and secret key were removed from `settings.py`; to run it locally, set `OTREE_ADMIN_PASSWORD` and `OTREE_SECRET_KEY` and use `otree devserver`.

No external download is required.

---

## 6. Data Availability Statement

The de-identified individual-, group-, and village-level data needed to reproduce every result in the paper and Supplementary Information are included in this package under `data/clean/` and `processed/`. No external data sources are required.

**What was removed.** Direct identifiers were dropped from all deposited datasets: respondent name, phone number, household-head name, the names and position titles of organizations the respondent belongs to, and (in the longitudinal panel) social-network member names, partner/reference names, the interviewer name, and the panel name field. Field assistants are anonymized to S01–S11. All open-ended free-text survey fields (free-text comments and "...please specify" write-ins) are also dropped from the deposited survey and panel datasets, because respondents occasionally entered names or phone numbers there; only geographic fields (province/municipality/village) and the anonymized enumerator code are kept among the string variables. In the deposited raw oTree session CSVs, the participant labels, MTurk worker/assignment IDs, and session labels are removed. The de-identification is performed in `00_deidentify.do` (pre-built panel input) and in `01_clean_survey.do` (survey data, dropped at the point of saving); both scripts are included so the removal is auditable. GPS coordinates are retained only at the village-centroid level at one-decimal resolution (~10 km); exact household locations are not deposited.

**What is restricted (not deposited).** The raw survey workbooks (consent form, post-experiment survey, household survey) and the photographs of *Open* (T4) rule sheets contain direct identifiers or handwriting that could identify participants; these are held by the authors and are available on reasonable request under the IRB protocol. The survey-cleaning code that consumes the raw workbooks is included for transparency but is not required to reproduce the published results, which run from the deposited de-identified data.

The replication package source is hosted at https://github.com/IvoSteimanis/mpa-adaptation and archived on Zenodo (concept DOI https://doi.org/10.5281/zenodo.21065050, which always resolves to the latest version).

---

## 7. Ethics / IRB

The study was reviewed and approved by the Philippine Social Science Council Ethics Review Board (PSSC-SSERB), reference number CC-22-54 (full review). All participants gave written and recorded oral informed consent in Hiligaynon prior to participation. Participation was voluntary and compensated at fair-market rates calibrated to local fisher day-wages.

---

## 8. License

This replication package is released under the **Creative Commons Attribution 4.0 International License (CC BY 4.0)**.

You are free to share and adapt the materials with attribution. See [https://creativecommons.org/licenses/by/4.0/](https://creativecommons.org/licenses/by/4.0/).

The vendored third-party Stata packages in `code/libraries/stata/` are distributed under their original authors' licenses (see each package's `.pkg` / `.hlp` files).

---

## 9. Citation

If you use this package in your own research, please cite the paper:

> Tsarova, M., Steimanis, I., Burger, M. N., & Vollan, B. (2026). *The limits of local rule-making authority under climate stress.* Working paper. https://doi.org/10.5281/zenodo.21065050

---

## 10. Contact

Questions, bug reports, or replication issues: please contact Ivo Steimanis at [i.steimanis@gmail.com](mailto:i.steimanis@gmail.com).

For substantive questions about the paper, contact corresponding author Björn Vollan at [bjoern.vollan@wiwi.uni-marburg.de](mailto:bjoern.vollan@wiwi.uni-marburg.de).

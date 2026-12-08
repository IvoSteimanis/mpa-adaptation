*=============================================================================
* 08_figure_data.do
*-----------------------------------------------------------------------------
* Tidy CSV exports for the R figure layer.
*
* Pipeline convention: Stata cleans and estimates, R
* visualises, Python draws the study-site map. This script is the seam. It
* computes nothing new -- every quantity here already exists in 04/05/06 -- it
* only writes what R needs in long format.
*
* Nothing in this file may change an estimate. If a number here disagrees with
* results/si/tables/rev_scalars.csv or rev_cis.csv, this file is wrong.
*
* Outputs -> results/figdata/ (one csv per block below)
*   figdata_group_phase3.csv     group-level Phase-3 means, one row per group
*   figdata_round_treatment.csv  round x arm means, all phases
*   figdata_round_leader.csv     round means by constitution, Flexible+Open, P3
*   figdata_panel_points.csv     village-year observations, MPA villages
*   figdata_panel_lpoly.csv      Stata's lpoly fit + CI, so R plots what Stata computed
*   figdata_field_margins.csv    marginal predictions from the N=47 regression
*
* Depends on: processed/fishery_game_long.dta, processed/panel_clean.dta
* Called from run.do after 07_discussions.do.
*=============================================================================

version 16.1

if "$working_ANALYSIS" == "" {
    di as error "global working_ANALYSIS not set; run this from run.do."
    exit 198
}
if "$controls" == "" global controls age gender married only_elementary hh_size ymonth

cap mkdir "$working_ANALYSIS/results/figdata"
local FD "$working_ANALYSIS/results/figdata"


*=============================================================================
* A. EXPERIMENT: group-level Phase-3 outcomes  (headline figure, panel A)
*-----------------------------------------------------------------------------
* One row per group. R draws the per-group points; the arm mean and its 95% CI
* are computed in R from these rows, so there is a single source for both.
*=============================================================================

* The enforcement bundle each group ENTERED Phase 3 with, taken at round 13,
* the first round after the shock announcement. Rules can be revised within a
* phase, so a single round has to be named; round 13 is the group's response to
* the shock, which is the object of interest. Group-level variables are constant
* across the five players in a group-round, so firstnm is exact, not an average.
*
* enf_monitoring is the split used in the main figure. See 03_merge_reshape.do
* for why monitoring adoption is the operative enforcement margin.
use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"
keep if !missing(treatment) & !missing(group_id)
keep if round_number == 13
* The two extraction rules are carried separately, not just as the "either"
* indicator: the Fixed blueprint imposes BOTH, so "has some rule" hides whether
* a group's enforceable standard is as strict as the blueprint's.
gen byte enf_area   = (_gr_area_rule   == 1) if !missing(_gr_area_rule)
gen byte enf_effort = (_gr_effort_rule == 1) if !missing(_gr_effort_rule)
lab var enf_area   "Fishing-area rule in force (round 13)"
lab var enf_effort "Fishing-method rule in force (round 13)"

* Both extraction rules together. Fixed imposes both, so "either one" understates
* how far a group falls short of the blueprint.
gen byte enf_extraction = (enf_area == 1 & enf_effort == 1) ///
    if !missing(enf_area) & !missing(enf_effort)
lab var enf_extraction "Both extraction rules in force (round 13)"

* INTENSITY, not just adoption. The Fixed blueprint is monitoring Low (p = 0.2)
* and a 10 PHP fine, so a binary adopted/not cannot show that a group went
* ABOVE the blueprint. Open does: it holds the largest share of High monitoring
* (p = 0.6) and of the 40 PHP fine of any arm. Levels are 1 none, 2 low, 3 high
* for both variables.
gen byte enf_mon_lvl  = _gr_monitoring_rule if inrange(_gr_monitoring_rule, 1, 3)
gen byte enf_fine_lvl = _gr_fines_rule      if inrange(_gr_fines_rule, 1, 3)
lab var enf_mon_lvl  "Monitoring level (1 none, 2 low p=.2, 3 high p=.6)"
lab var enf_fine_lvl "Fine level (1 none, 2 = 10 PHP, 3 = 40 PHP)"

* Strictly above the imposed blueprint on at least one enforcement dimension.
gen byte enf_exceeds = (enf_extraction == 1 & (enf_mon_lvl == 3 | enf_fine_lvl == 3)) ///
    if !missing(enf_extraction) & !missing(enf_mon_lvl) & !missing(enf_fine_lvl)
lab var enf_exceeds "Bundle stricter than the Fixed blueprint (round 13)"

*-----------------------------------------------------------------------------
* Three-way comparison against the imposed blueprint.
*
* The blueprint is what Fixed receives: the area rule ON, the method rule ON,
* monitoring at Low, and the fine at 10 PHP. Each dimension is scored on its
* own ordinal scale, and the group is compared dimension by dimension.
*
*   3 More strict  never below the blueprint, above it on at least one dimension
*   2 Same         identical to the blueprint on all four dimensions
*   1 Less strict  below the blueprint on at least one dimension
*
* A group above on one dimension and below on another (the 40 PHP fine but no
* monitoring, say) counts as Less strict. That is not a tie-break, it follows
* from the design: the fine is levied inside `if group.monitoring_rule > 1`
* (fishery_game_P2/__init__.py:923-936), so without monitoring no fine is ever
* levied and no violator is ever identified. A large fine on top of no
* monitoring is inert, not strict.
*
* enf_bp_mixed flags those cases anyway so the count is reported rather than
* buried.
*-----------------------------------------------------------------------------
gen byte _bp_below = (enf_area == 0) + (enf_effort == 0) + ///
                     (enf_mon_lvl < 2) + (enf_fine_lvl < 2)
gen byte _bp_above = (enf_mon_lvl > 2) + (enf_fine_lvl > 2)

gen byte enf_vs_blueprint = .
replace enf_vs_blueprint = 2 if _bp_below == 0 & _bp_above == 0
replace enf_vs_blueprint = 3 if _bp_below == 0 & _bp_above >  0
replace enf_vs_blueprint = 1 if _bp_below >  0
label define bp_lbl 1 "Less strict" 2 "Same as blueprint" 3 "More strict", replace
label values enf_vs_blueprint bp_lbl
lab var enf_vs_blueprint "Bundle versus the Fixed blueprint (round 13)"

gen byte enf_bp_mixed = (_bp_below > 0 & _bp_above > 0)
lab var enf_bp_mixed "Above the blueprint on one dimension, below on another"

di _n "-- Bundle versus blueprint, by arm (round 13):"
tab treatment enf_vs_blueprint, row
di _n "-- Mixed cases (above on one dimension, below on another):"
tab treatment enf_bp_mixed, row
drop _bp_below _bp_above

* Constitutional rules. These apply only to Flexible (T3) and Open (T4);
* Fixed and Constrained have them imposed by design.
* _gr_rep_consution: 0 = majority vote, 1 = leader decides
* _gr_leader_half_period: 0 = 6-round term, 1 = 3-round term (half the phase)
* For Fixed (T1): majority vote, 6-round term (imposed)
* For Constrained (T2): majority vote (imposed), operational rules only
gen byte const_majority = (_gr_rep_consution == 0) ///
    if inlist(treatment, 3, 4) & !missing(_gr_rep_consution)
gen byte const_leader   = (_gr_rep_consution == 1) ///
    if inlist(treatment, 3, 4) & !missing(_gr_rep_consution)
gen byte const_term3    = (_gr_leader_half_period == 1) ///
    if inlist(treatment, 3, 4) & !missing(_gr_leader_half_period)
gen byte const_term6    = (_gr_leader_half_period == 0) ///
    if inlist(treatment, 3, 4) & !missing(_gr_leader_half_period)
* For Fixed and Constrained, the values are imposed: set explicitly
replace const_majority = 1 if inlist(treatment, 1, 2)
replace const_leader   = 0 if inlist(treatment, 1, 2)
replace const_term3    = 0 if inlist(treatment, 1, 2)
replace const_term6    = 1 if inlist(treatment, 1, 2)

collapse (firstnm) enf_monitoring enf_fine enf_rule_exists enf_functional ///
    enf_area enf_effort enf_extraction enf_mon_lvl enf_fine_lvl enf_exceeds ///
    enf_vs_blueprint enf_bp_mixed ///
    const_majority const_leader const_term3 const_term6, by(group_id)
tempfile ENF13
save `ENF13'

use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"          // played twice; first run not saved (matches 06)
keep if !missing(treatment) & !missing(group_id)
keep if period == 3

collapse (mean) destructive_choice100 prob_low100 high_state100, by(treatment group_id)
label variable destructive_choice100 "Destructive extraction rate (%)"
label variable prob_low100 "Deterioration probability (%)"
label variable high_state100 "High resource state (%)"

merge 1:1 group_id using `ENF13', assert(match) nogenerate
label variable enf_monitoring  "Monitoring adopted (round 13)"
label variable enf_fine        "Formal fine adopted (round 13)"
label variable enf_functional  "Functional enforcement (round 13)"

* Blueprint match: does the group's bundle contain everything Fixed imposes?
* Fixed is area + method + monitoring + fine, so this asks whether a group that
* chose its own rules ended up at least as strict as the imposed blueprint.
gen byte enf_blueprint = (enf_area == 1 & enf_effort == 1 & ///
                          enf_monitoring == 1 & enf_fine == 1)
label variable enf_blueprint "Bundle matches the Fixed blueprint (round 13)"

* Fixed has monitoring and fines imposed, so its groups are not informative
* about CHOICE. Flag rather than drop: the R script decides what to show, and
* panel A still needs all four arms.
gen byte chose_institution = inlist(treatment, 2, 3, 4)
label variable chose_institution "Arm chose its own rules (T2/T3/T4)"

assert _N == 84
export delimited "`FD'/figdata_group_phase3.csv", replace
di _n "wrote figdata_group_phase3.csv (" _N " groups)"
di "  monitoring adopted at round 13, by arm:"
tab treatment enf_monitoring


*=============================================================================
* B. EXPERIMENT: round x arm means  (endgame figure, panel A)
*=============================================================================

use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"          // played twice; first run not saved (matches 06)
keep if !missing(treatment) & !missing(group_id)

collapse (mean) destructive_choice100 prob_low100, by(treatment period round_number)
export delimited "`FD'/figdata_round_treatment.csv", replace
di _n "wrote figdata_round_treatment.csv (" _N " rows)"


*=============================================================================
* C. EXPERIMENT: round means by constitution, Flexible + Open, Phase 3
*-----------------------------------------------------------------------------
* `_gr_rep_consution` is the group's chosen decision procedure. The variable
* name carries a typo in the oTree export and is kept as-is so the deposited
* data and the code agree.
*   0 = majority vote, 1 = leader decides
*=============================================================================

use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"          // played twice; first run not saved (matches 06)
keep if inlist(treatment, 3, 4) & period == 3
keep if !missing(_gr_rep_consution)

collapse (mean) destructive_choice100 prob_low100, by(_gr_rep_consution round_number)
rename _gr_rep_consution leader_decides
label define const_lbl 0 "Majority vote" 1 "Leader decides", replace
label values leader_decides const_lbl

export delimited "`FD'/figdata_round_leader.csv", replace
di _n "wrote figdata_round_leader.csv (" _N " rows)"


*=============================================================================
* D. FIELD PANEL: village-year observations  (field figure, panels A-D)
*=============================================================================

use "$working_ANALYSIS/processed/panel_clean.dta", clear
* Village-year collapse, identical to 04_main_analysis.do. The published
* N = 47 and the lpoly curves are both computed on this, not on individuals.
collapse (mean) rule_compliance rule_involvement monitoring_failure rule_persistence lack_rules f6areap f6seasonp f6speciesp f6areac f6seasonc f6speciesc rule_change mpa years_since_mpa mpa_council_enforced mpa_council_monitoring mpa_council_sanctions trust_norm enforcement_norm f7enf, by(village_id year)
keep if mpa == 1
keep village_id year years_since_mpa lack_rules monitoring_failure rule_compliance ///
     rule_involvement
export delimited "`FD'/figdata_panel_points.csv", replace
di _n "wrote figdata_panel_points.csv (" _N " observations in MPA villages)"


*=============================================================================
* E. FIELD PANEL: Stata's local-polynomial fit, exported rather than re-smoothed
*-----------------------------------------------------------------------------
* The published caption states a local polynomial smoother with a 4-year
* bandwidth. Re-smoothing in R with a different estimator would silently change
* the curve, so the fit and its confidence band are computed here and R draws
* them as-is.
*=============================================================================

use "$working_ANALYSIS/processed/panel_clean.dta", clear
* Village-year collapse, identical to 04_main_analysis.do. The published
* N = 47 and the lpoly curves are both computed on this, not on individuals.
collapse (mean) rule_compliance rule_involvement monitoring_failure rule_persistence lack_rules f6areap f6seasonp f6speciesp f6areac f6seasonc f6speciesc rule_change mpa years_since_mpa mpa_council_enforced mpa_council_monitoring mpa_council_sanctions trust_norm enforcement_norm f7enf, by(village_id year)

tempfile lpolyall
local first = 1

foreach v in lack_rules monitoring_failure rule_compliance rule_involvement {
    preserve
    quietly {
        capture drop _lp_x _lp_y _lp_se
        lpoly `v' years_since_mpa if mpa == 1, bwidth(4) ci nograph ///
            generate(_lp_x _lp_y) se(_lp_se) n(100)
        keep _lp_x _lp_y _lp_se
        keep if !missing(_lp_x)
        gen str32 outcome = "`v'"
        gen lo = _lp_y - 1.96 * _lp_se
        gen hi = _lp_y + 1.96 * _lp_se
        rename (_lp_x _lp_y _lp_se) (years_since_mpa fit se)
        if `first' == 1 {
            save `lpolyall', replace
            local first = 0
        }
        else {
            append using `lpolyall'
            save `lpolyall', replace
        }
    }
    restore
}

use `lpolyall', clear
order outcome years_since_mpa fit se lo hi
export delimited "`FD'/figdata_panel_lpoly.csv", replace
di _n "wrote figdata_panel_lpoly.csv (" _N " fitted points)"


*=============================================================================
* F. FIELD PANEL: marginal predictions, N = 47 village-year regression
*-----------------------------------------------------------------------------
* Same specification as 04: enforcement participation on trust, MPA age, rule
* involvement and rule compliance, clustered on village.
*=============================================================================

use "$working_ANALYSIS/processed/panel_clean.dta", clear
* Village-year collapse, identical to 04_main_analysis.do. The published
* N = 47 and the lpoly curves are both computed on this, not on individuals.
collapse (mean) rule_compliance rule_involvement monitoring_failure rule_persistence lack_rules f6areap f6seasonp f6speciesp f6areac f6seasonc f6speciesc rule_change mpa years_since_mpa mpa_council_enforced mpa_council_monitoring mpa_council_sanctions trust_norm enforcement_norm f7enf, by(village_id year)

quietly reg f7enf trust_norm years_since_mpa rule_involvement rule_compliance, ///
    vce(cluster village_id)
local nobs = e(N)
di _n "field regression N = `nobs'"
assert e(N) == 47      // published N (village-year); SI table reports 47, 19 villages

tempfile marg
local first = 1

* GRIDS ARE BUILT FROM THE OBSERVED RANGE, not hard-coded.
* 04_main_analysis.do hard-codes at(rule_involvement = (0(20)100)) on a variable
* that runs 0 to 1, extrapolating 100x beyond the data and producing fitted
* values up to 677 days for an outcome that never exceeds 24. Building the grid
* from min/max makes that impossible. `scale` converts a 0-1 share to the 0-100
* axis the manuscript describes.
foreach spec in "trust_norm 1" "years_since_mpa 1" "rule_involvement 100" {
    local v     : word 1 of `spec'
    local scale : word 2 of `spec'

    quietly reg f7enf trust_norm years_since_mpa rule_involvement rule_compliance, ///
        vce(cluster village_id)
    quietly summarize `v'
    local lo = r(min)
    local hi = r(max)
    local st = (`hi' - `lo') / 9

    quietly margins, at(`v' = (`lo'(`st')`hi')) atmeans
    matrix M = r(table)'

    preserve
    quietly {
        clear
        svmat double M, names(col)
        gen str32 predictor = "`v'"
        gen double xval = (`lo' + (_n - 1) * `st') * `scale'
        keep predictor xval b ll ul
        rename (b ll ul) (fit lo hi)
        if `first' == 1 {
            save `marg', replace
        }
        else {
            append using `marg'
            save `marg', replace
        }
    }
    restore
    local first = 0
}

use `marg', clear
order predictor xval fit lo hi

* No prediction may sit outside the observed outcome range; that is what the
* hard-coded grid violated.
quietly summarize fit
assert r(max) <= 30 & r(min) >= -5

export delimited "`FD'/figdata_field_margins.csv", replace
di _n "wrote figdata_field_margins.csv (" _N " predicted points)"

di _n(2) "08_figure_data.do complete"

** EOF

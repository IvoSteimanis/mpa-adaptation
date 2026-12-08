*=============================================================================
* 06c_estimator_comparison.do
*-----------------------------------------------------------------------------
* Does the headline depend on the estimator? Four specifications on an identical
* sample, plus the variance decomposition the fixed-effects models discard.
*
* Motivation. Earlier analyses used a multilevel linear model with group and
* individual random effects; the primary specification uses study-site fixed effects with
* standard errors clustered on the group. Neither is the registered
* specification, which is multilevel LOGISTIC with a single group random
* intercept (estimated in 06b and reported as its own table). Rather than argue
* that one linear estimator is superior, we show that the estimate does not
* depend on the choice.
*
* Note on why they agree. The design is balanced: 21 study sites x 4 arms, one
* group per arm per site, five participants per group. Site means therefore
* difference out symmetrically across arms, so site fixed effects cannot move
* the treatment contrast by much. The case for the fixed-effects specification
* rests on clustering at the unit of assignment and on its compatibility with
* randomization inference, not on bias correction.
*
* Output: results/si/tables/rev_estimator_comparison.rtf
*         ICC appended to results/si/tables/rev_icc.csv
*
* Depends on: processed/fishery_game_long.dta
* Called from run.do after 06b_manuscript_cis.do.
*=============================================================================

version 16.1

if "$working_ANALYSIS" == "" {
    di as error "global working_ANALYSIS not set; run this from run.do or set it first."
    exit 198
}
if "$controls" == "" global controls age gender married only_elementary hh_size ymonth

local RES "$working_ANALYSIS/results/si/tables"


* LaTeX table fragments for the Quarto SI. Same estimates as before; only the
* output format changed. Notes live in the .qmd, not inside the fragment.
cap mkdir "$working_ANALYSIS/results/si/tables/tex"
local TEX "$working_ANALYSIS/results/si/tables/tex"

di _n(2) "{hline 78}"
di "06c. ESTIMATOR COMPARISON ON AN IDENTICAL SAMPLE"
di "{hline 78}"

use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"
encode village, gen(village_id)
keep if inlist(treatment, 1, 2, 3, 4) & !missing(group_id)

collapse (mean) destructive_choice100 destructive_choice $controls, ///
    by(treatment village_id unique_id round_number period group_id)
keep if period > 1

qui count
di "rows available: `r(N)' person-rounds (the estimation sample is smaller;"
di "  reghdfe and mixed drop observations with a missing control)"
qui levelsof group_id
di "groups: `r(r)'"

eststo clear

di _n "--- (1) multilevel linear, group + individual RE (the submitted spec) ---"
eststo m_2re: mixed destructive_choice100 i.treatment##i.period $controls ///
    || group_id: || unique_id: , vce(robust)

* The variance decomposition is the one thing the fixed-effects models cannot
* produce, and it is informative: most of the within-sample correlation sits at
* the individual level, not the group level.
estat icc

* Compute the ICCs from the variance components rather than from estat icc's
* return matrices. After a three-level model r(icc2) is 1x1 and holds only the
* individual-within-group value, and r(icc1) is not returned at all, so indexing
* them silently yields a missing group ICC. mixed parameterises the random parts
* as log standard deviations, so exponentiate and square.
local sd_g = exp(_b[lns1_1_1:_cons])   // group_id random intercept
local sd_i = exp(_b[lns2_1_1:_cons])   // unique_id within group_id
local sd_e = exp(_b[lnsig_e:_cons])    // residual
local v_g  = `sd_g'^2
local v_i  = `sd_i'^2
local v_e  = `sd_e'^2
local v_t  = `v_g' + `v_i' + `v_e'
local icc_grp  = `v_g' / `v_t'
local icc_indv = (`v_g' + `v_i') / `v_t'
di _n "ICC by level:  group = " %6.4f `icc_grp' "   individual|group = " %6.4f `icc_indv'
di    "  (should reproduce the estat icc table printed above)"

di _n "--- (2) multilevel linear, group RE only ---"
eststo m_1re: mixed destructive_choice100 i.treatment##i.period $controls ///
    || group_id: , vce(robust)

di _n "--- (3) reghdfe, study-site FE, cluster(group)  [PRIMARY] ---"
eststo r_vfe: reghdfe destructive_choice100 i.treatment##i.period $controls, ///
    absorb(village_id) cluster(group_id)

di _n "--- (4) areg, group FE, cluster(group) ---"
eststo a_gfe: areg destructive_choice100 i.treatment##i.period $controls, ///
    absorb(group_id) vce(cluster group_id)

esttab m_2re m_1re r_vfe a_gfe using "`TEX'/rev_estimator_comparison.tex", booktabs fragment ///
    keep(2.treatment#3.period 3.treatment#3.period 4.treatment#3.period) ///
    label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%6.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Mixed, 2 RE (submitted)" "Mixed, 1 RE" "Site FE (primary)" "Group FE") ///
    nonotes ///
    replace

* --- persist the ICC ---------------------------------------------------------
preserve
clear
set obs 2
gen str24 level = ""
gen double icc = .
replace level = "Group"                  in 1
replace icc   = `icc_grp'                in 1
replace level = "Individual within group" in 2
replace icc   = `icc_indv'               in 2
lab var level "Level"
lab var icc   "Intraclass correlation"
export delimited using "`RES'/rev_icc.csv", replace
di _n "ICC written: group = " %5.3f `icc_grp' ", individual|group = " %5.3f `icc_indv'
restore

di _n(2) "{hline 78}"
di "06c_estimator_comparison.do COMPLETE"
di "{hline 78}"

*** EOF

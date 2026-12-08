*=============================================================================
* 06b_manuscript_cis.do
*-----------------------------------------------------------------------------
* Confidence intervals for every coefficient quoted in the manuscript.
*
* The manuscript reports point estimates with 95% confidence intervals in
* square brackets, not standard errors. Reading intervals out of the run log is
* error-prone because reghdfe wraps interaction labels across several lines, so
* they are written here directly from r(table).
*
* Rebuilds the analysis sample exactly as 06_revision_analysis.do S0 does; this
* script is standalone and does not depend on 06's tempfiles.
*
* Output: results/si/tables/rev_cis.csv
*         columns: spec, term, b, se, ll, ul, p, nobs, ngrp
*
* Depends on: processed/fishery_game_long.dta
* Called from run.do after 06_revision_analysis.do.
*=============================================================================

version 16.1

if "$working_ANALYSIS" == "" {
    di as error "global working_ANALYSIS not set; run this from run.do or set it first."
    exit 198
}
if "$controls" == "" global controls age gender married only_elementary hh_size ymonth

local RES "$working_ANALYSIS/results/si/tables"

di _n(2) "{hline 78}"
di "06b. CONFIDENCE INTERVALS FOR MANUSCRIPT-QUOTED COEFFICIENTS"
di "{hline 78}"

*--- rebuild the analysis sample (mirrors 06 S0) ------------------------------
use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"
encode village, gen(village_id)

gen byte has_auth     = inlist(treatment, 3, 4)
lab var has_auth "Flexible or Open (groups choose the decision rule)"
gen byte endgame      = inlist(round_number, 17, 18)
gen byte esample_ok   = inlist(treatment, 1, 2, 3, 4) & !missing(group_id)

tempfile ANALYSIS
save `ANALYSIS', replace

*--- helper: pull b/se/ll/ul/p for one term out of r(table) -------------------
cap program drop postci
program define postci
    args hnd spec term
    tempname R
    matrix `R' = r(table)
    local cn : colnames `R'
    local pos : list posof "`term'" in cn
    if `pos' == 0 {
        di as error "   term not found in r(table): `term'  (spec: `spec')"
        exit
    }
    post `hnd' ("`spec'") ("`term'") (`R'[1,`pos']) (`R'[2,`pos']) ///
        (`R'[5,`pos']) (`R'[6,`pos']) (`R'[4,`pos']) (e(N)) (e(N_clust))
end

tempname CIS
tempfile CISDTA
postfile `CIS' str52 spec str42 term double b double se double ll double ul ///
    double pval double nobs double ngrp using "`CISDTA'", replace

*=============================================================================
* Individual-level outcome: non-compliance
*=============================================================================
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id)
tempfile IND
save `IND', replace

qui reghdfe destructive_choice100 i.treatment##i.period $controls if period > 1, ///
    absorb(village_id) cluster(group_id)
foreach t in 2.treatment#3.period 3.treatment#3.period 4.treatment#3.period {
    postci `CIS' "four-arm, non-compliance" "`t'"
}




* group fixed effects (field-assistant confound)
qui reghdfe destructive_choice100 i.treatment##i.period $controls if period > 1, ///
    absorb(group_id) cluster(group_id)
foreach t in 3.treatment#3.period 4.treatment#3.period {
    postci `CIS' "group FE, non-compliance" "`t'"
}

* dropping the final round
qui reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1 & round_number != 18, absorb(village_id) cluster(group_id)
foreach t in 2.treatment#3.period 3.treatment#3.period 4.treatment#3.period {
    postci `CIS' "drop round 18, four-arm" "`t'"
}

* dropping the final round of both governed phases (rounds 12 and 18); the stock
* resets at the start of each phase, so both are end-of-horizon rounds
qui reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1 & !inlist(round_number, 12, 18), absorb(village_id) cluster(group_id)
foreach t in 2.treatment#3.period 3.treatment#3.period 4.treatment#3.period {
    postci `CIS' "drop rounds 12 and 18, four-arm" "`t'"
}
* dropping the final two rounds of both governed phases (11-12, 17-18)
qui reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1 & !inlist(round_number, 11, 12, 17, 18), absorb(village_id) cluster(group_id)
foreach t in 2.treatment#3.period 3.treatment#3.period 4.treatment#3.period {
    postci `CIS' "drop rounds 11-12 and 17-18, four-arm" "`t'"
}

* Open minus Flexible (the equivalence contrast), 95% CI
qui reghdfe destructive_choice100 i.treatment##i.period $controls if period > 1, ///
    absorb(village_id) cluster(group_id)
lincom 4.treatment#3.period - 3.treatment#3.period
post `CIS' ("Open minus Flexible") ("contrast") (r(estimate)) (r(se)) ///
    (r(lb)) (r(ub)) (r(p)) (e(N)) (e(N_clust))

*=============================================================================
* Group-level outcome: deterioration probability
*=============================================================================
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) prob_low100 $controls, ///
    by(treatment has_auth village_id group_id round_number period)

qui reghdfe prob_low100 i.treatment##i.period $controls if period > 1, ///
    absorb(village_id) cluster(group_id)
foreach t in 2.treatment#3.period 3.treatment#3.period 4.treatment#3.period {
    postci `CIS' "four-arm, deterioration" "`t'"
}

*=============================================================================
* Phase-1 baseline equivalence
*=============================================================================
use `ANALYSIS', clear
keep if esample_ok & period == 1
collapse (mean) destructive_choice100 $controls, ///
    by(treatment village_id unique_id round_number group_id)
qui reghdfe destructive_choice100 i.treatment $controls, absorb(village_id) cluster(group_id)
foreach t in 2.treatment 3.treatment 4.treatment {
    postci `CIS' "Phase 1, non-compliance" "`t'"
}

use `ANALYSIS', clear
keep if esample_ok & period == 1
collapse (mean) prob_low100 $controls, by(treatment village_id group_id round_number)
qui reghdfe prob_low100 i.treatment $controls, absorb(village_id) cluster(group_id)
foreach t in 2.treatment 3.treatment 4.treatment {
    postci `CIS' "Phase 1, deterioration" "`t'"
}

*=============================================================================
* ANCOVA on Phase-1 group behaviour
*=============================================================================
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id)
qui bys group_id: egen base_p1 = mean(cond(period == 1, destructive_choice100, .))
qui reghdfe destructive_choice100 i.treatment##i.period c.base_p1##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
foreach t in 2.treatment#3.period 3.treatment#3.period 4.treatment#3.period {
    postci `CIS' "ANCOVA, non-compliance" "`t'"
}

*=============================================================================
* Endgame mechanism: leader channel
*=============================================================================
use `ANALYSIS', clear
keep if esample_ok & inlist(period, 2, 3)
gen byte end_phase = inlist(round_number, 11, 12, 17, 18)
gen byte shock     = (period == 3)
collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id ///
       _gr_rep_consution end_phase shock)

qui reghdfe destructive_choice100 i._gr_rep_consution##i.end_phase##i.shock $controls ///
    if has_auth == 1, absorb(village_id) cluster(group_id)
postci `CIS' "leader channel" "1._gr_rep_consution#1.end_phase"
postci `CIS' "leader channel" "1._gr_rep_consution#1.end_phase#1.shock"


*=============================================================================

*=============================================================================
* INFLUENCE OF SINGLE GROUPS ON THE REGISTERED FOUR-ARM DiD
*-----------------------------------------------------------------------------
* A standard influence diagnostic on the main specification.
*
* Why it exists. Plotting the Phase-3 group means for the figure showed one Open
* group at 63.3% destructive extraction against a next-highest of 13.3% and an
* Open median of 0. At the group-mean level the raw Open-minus-Fixed difference
* flips sign without it (+2.70 with, -0.22 without), so the headline arm needed
* a leverage check. The registered estimate is not a difference in group means
* (it is individual-round data, village fixed effects, P2 vs P3), so the flip
* does not carry over mechanically, but it had to be measured rather than
* assumed.
*
* Nothing is dropped from the headline estimate. This only reports how much of
* it any single group carries.
*
* Specification is identical to the "four-arm, non-compliance" block above:
*   reghdfe destructive_choice100 i.treatment##i.period $controls if period > 1,
*           absorb(village_id) cluster(group_id)
*
* Output: results/si/tables/rev_influence.csv, one row per omitted group, plus
*         named specifications appended to rev_cis.csv for the single most
*         influential group per arm.
*=============================================================================
di _n(2) "{hline 78}"
di "INFLUENCE: leave-one-group-out on the registered four-arm DiD"
di "{hline 78}"

use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id)
tempfile LOO
save `LOO', replace

* Baseline, the published estimate.
qui reghdfe destructive_choice100 i.treatment##i.period $controls if period > 1, ///
    absorb(village_id) cluster(group_id)
foreach t in 2 3 4 {
    local base`t' = _b[`t'.treatment#3.period]
}
di "baseline: Constrained `=string(`base2',"%6.3f")'  " ///
   "Flexible `=string(`base3',"%6.3f")'  Open `=string(`base4',"%6.3f")'"

* Phase-3 mean of each group, so the output identifies which group was dropped
* without anyone having to re-derive it.
preserve
keep if period == 3
collapse (mean) p3mean = destructive_choice100 (firstnm) g_arm = treatment, by(group_id)
tempfile GMEAN
save `GMEAN', replace
restore

qui levelsof group_id, local(GIDS)
local nG : word count `GIDS'
di "re-estimating with each of `nG' groups omitted in turn..."

tempname INF
tempfile INFDTA
postfile `INF' double group_id double g_arm double p3mean ///
    double b_constrained double b_flexible double b_open ///
    double d_constrained double d_flexible double d_open ///
    using "`INFDTA'", replace

quietly foreach g of local GIDS {
    use `LOO', clear
    drop if group_id == `g'
    cap reghdfe destructive_choice100 i.treatment##i.period $controls if period > 1, ///
        absorb(village_id) cluster(group_id)
    if _rc continue
    local b2 = _b[2.treatment#3.period]
    local b3 = _b[3.treatment#3.period]
    local b4 = _b[4.treatment#3.period]
    post `INF' (`g') (.) (.) (`b2') (`b3') (`b4') ///
        (`b2' - `base2') (`b3' - `base3') (`b4' - `base4')
}
postclose `INF'

use "`INFDTA'", clear
drop g_arm p3mean
merge 1:1 group_id using `GMEAN', keep(match master) nogenerate
lab var d_open        "Change in the Open coefficient when this group is omitted"
lab var d_flexible    "Change in the Flexible coefficient when this group is omitted"
lab var d_constrained "Change in the Constrained coefficient when this group is omitted"
lab var p3mean        "That group's own Phase-3 destructive extraction (%)"
compress
export delimited using "`RES'/rev_influence.csv", replace
di _n "wrote rev_influence.csv (" _N " omitted-group re-estimates)"

di _n "-- five groups whose omission moves the Open coefficient most:"
gen double absd_open = abs(d_open)
gsort -absd_open
format b_open d_open p3mean %8.3f
list group_id g_arm p3mean b_open d_open in 1/5, noobs

* Name the most influential group for each arm and append that specification to
* rev_cis.csv, so the manuscript can quote an interval rather than a point.
foreach a in open flexible constrained {
    if "`a'" == "open"        local tnum 4
    if "`a'" == "flexible"    local tnum 3
    if "`a'" == "constrained" local tnum 2
    preserve
    gen double _ad = abs(d_`a')
    gsort -_ad
    local worst = group_id[1]
    local wdelta = d_`a'[1]
    restore
    use `LOO', clear
    drop if group_id == `worst'
    qui reghdfe destructive_choice100 i.treatment##i.period $controls if period > 1, ///
        absorb(village_id) cluster(group_id)
    postci `CIS' "four-arm, excl. most influential (`a')" "`tnum'.treatment#3.period"
    di "  `a': omitting group `worst' moves the coefficient by " ///
       `=string(`wdelta',"%6.3f")' " pp"
    use "`INFDTA'", clear
    merge 1:1 group_id using `GMEAN', keep(match master) nogenerate
}
postclose `CIS'
use "`CISDTA'", clear
lab var spec "Specification"
lab var term "Coefficient"
lab var b    "Point estimate"
lab var ll   "95% CI lower"
lab var ul   "95% CI upper"
compress
export delimited using "`RES'/rev_cis.csv", replace

di _n "Confidence intervals written for " _N " coefficients -> rev_cis.csv"
format b se ll ul pval %8.3f
list spec term b ll ul, sepby(spec) noobs

di _n(2) "{hline 78}"
di "06b_manuscript_cis.do COMPLETE"
di "{hline 78}"

*** EOF

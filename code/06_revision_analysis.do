*=============================================================================
* 06_revision_analysis.do
*-----------------------------------------------------------------------------
* Primary specification (village fixed effects) and the supplementary analyses
* reported in the SI.
*
* Structure
*   S0  Setup, sample, and data-integrity checks
*   S1  Primary DiD with village fixed effects            (SI Table S6, Panel C)
*   S2  ANCOVA on Phase-1 group behaviour                 (SI Table S7)
*   S3  Pairwise treatment contrasts                      (SI Table S8)
*   S9  Phase-1 baseline equivalence                      (SI Table S5)
*   S13 Group fixed effects                               (SI Table S9)
*   S14 Preregistered specification                       (SI Table S11)
*   S15 Endgame mechanism: leader channel                 (SI Table S13)
*   S16 Dropping final rounds                             (SI Table S12)
*   S17 Registered winsorization                          (SI Table S11)
*   S19 Rule dimensions and destructive extraction        (scalars only)
*   S20 Pre-trends, Phase 1 -> 2, ecological drop-rounds  (SI Tables S6, S12)
*   S21 Sample robustness                                 (SI Table S9)
*   S22 Phase-2 levels                                    (SI Table S6, Panel D)
*   S23 Frequency of optional group discussions           (SI Table S15)
*
* Every scalar this script reports is posted to
* results/si/tables/rev_scalars.csv (section, quantity, value, note).
*
* NOTE ON `inlist()`: this script never uses `treatment > k`. In Stata missing
* is larger than any number, and `fishery_game_long.dta` contains one
* participant (18 rows) with a missing treatment/group_id, so `treatment > 1`
* would silently include them. See S0.
*
* Depends on: processed/fishery_game_long.dta (built by 03_merge_reshape.do)
* Called from run.do after 05_suppl_analysis.do.
*=============================================================================

version 16.1

* Standalone-safe: define what run.do/04 would otherwise provide.
if "$working_ANALYSIS" == "" {
    di as error "global working_ANALYSIS not set; run this from run.do or set it first."
    exit 198
}
if "$controls" == "" global controls age gender married only_elementary hh_size ymonth

cap mkdir "$working_ANALYSIS/results/si/tables"
cap mkdir "$working_ANALYSIS/results/si/figures"

local RES "$working_ANALYSIS/results/si/tables"


* LaTeX table fragments for the Quarto SI. Same estimates as before; only the
* output format changed. Notes live in the .qmd, not inside the fragment.
cap mkdir "$working_ANALYSIS/results/si/tables/tex"
local TEX "$working_ANALYSIS/results/si/tables/tex"

* --- Results sink ------------------------------------------------------------
* One long-format file for every scalar this script reports, so nothing the
* manuscript quotes exists only in a console transcript. Written at the end of
* the script to rev_scalars.csv.
tempfile RSINKDTA
postfile RSINK str8 section str52 quantity double value str90 note ///
    using "`RSINKDTA'", replace


*=============================================================================
* S0. SETUP, SAMPLE, DATA-INTEGRITY FLAGS
*=============================================================================
use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"          // played twice; first run not saved
encode village, gen(village_id)

di _n(2) "{hline 78}"
di "S0. SAMPLE AND DATA-INTEGRITY CHECKS"
di "{hline 78}"

* 03_merge_reshape.do merges on (village, unified_pl_id) and asserts that every
* village x arm cell holds exactly 5 participants. The checks below are a
* standing guard.

di _n "-- study-site x arm cells (expect 5 participants in every cell):"
preserve
keep if round_number == 1
contract village treatment, freq(n)
tab n, missing
di "   cells not equal to 5:"
list village treatment n if n != 5, noobs
restore

* --- Flag 1: participants with no treatment/group assignment -----------------
qui count if missing(treatment)
local n_stray = r(N)
di "Rows with missing treatment (and hence missing group_id): `n_stray'"
qui count if missing(treatment) & round_number == 1
di "  = `r(N)' participant(s) x 18 rounds"

* --- Flag 2: group sizes -----------------------------------------------------
preserve
keep if round_number == 1
bys group_id: gen byte n_members = _N if !missing(group_id)
di _n "Group-size distribution (participants per group):"
tab n_members, missing
di "Villages with an anomalous group size or a stray participant:"
gen byte anomalous = (n_members != 5 & !missing(group_id)) | missing(group_id)
levelsof village if anomalous, local(badvill) clean
di "  {result:`badvill'}"
restore

* Mark the affected villages so S12 can drop them.

* --- Analysis indicators -----------------------------------------------------
gen byte has_auth = inlist(treatment, 3, 4)
lab var has_auth "Flexible or Open (groups choose the decision rule)"
lab def authlbl 0 "Operational only (T1/T2)" 1 "Constitutional (T3/T4)", replace
lab val has_auth authlbl


gen byte endgame = inlist(round_number, 17, 18)
lab var endgame "Final 2 rounds"

* Analysis sample: drop the unassigned participant from every estimation.
gen byte esample_ok = inlist(treatment, 1, 2, 3, 4) & !missing(group_id)
qui count if !esample_ok
di _n "Observations excluded from all estimations (no arm/group): `r(N)'"

tempfile ANALYSIS
save `ANALYSIS', replace


*=============================================================================
* S1. PRIMARY DiD WITH VILLAGE FIXED EFFECTS
*-----------------------------------------------------------------------------
* Randomization was stratified by village: each of the 21 villages hosts
* exactly one group per arm.
* Village FE absorb the stratification; SEs cluster at the unit of assignment.
*=============================================================================
di _n(2) "{hline 78}"
di "S1. PRIMARY DiD, VILLAGE FIXED EFFECTS (Phase 2 -> Phase 3)"
di "{hline 78}"

* --- individual-level outcome ------------------------------------------------
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id)

eststo clear
eststo vfe_noncomp: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
estadd local villfe "Yes"

* --- group-level outcomes -----------------------------------------------------
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) prob_low100 high_state100 $controls, ///
    by(treatment has_auth village_id group_id round_number period)

eststo vfe_deter: reghdfe prob_low100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
estadd local villfe "Yes"
eststo vfe_state: reghdfe high_state100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
estadd local villfe "Yes"

esttab vfe_noncomp vfe_deter vfe_state using "`TEX'/rev_did_village_fe.tex", booktabs fragment ///
    keep(*.treatment#*.period) label nogaps se(%4.2f) b(%4.2f) ///
    stats(villfe N N_clust, labels("Village FE" "N" "Groups") fmt(%s %4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Destructive extraction" "Deterioration prob." "High resource state") ///
    nonotes ///
    replace


*=============================================================================
* S2. ANCOVA: CONDITIONING ON PHASE-1 GROUP BEHAVIOUR
*-----------------------------------------------------------------------------
* Constrained differs from the other arms in Phase 1 (before any
* institutions exist), so its Phase 2->3 stability may reflect that difference
* rather than the rule structure. Conditioning on the group's own Phase-1 mean
* removes the pre-treatment level difference from the DiD.
*=============================================================================
di _n(2) "{hline 78}"
di "S2. ANCOVA (conditioning on Phase-1 group behaviour)"
di "{hline 78}"

use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id)

* Group-level Phase-1 mean, broadcast to all rounds of that group.
bys group_id: egen base_p1 = mean(cond(period == 1, destructive_choice100, .))
lab var base_p1 "Group mean destructive extraction, Phase 1 (baseline)"

* NOTE ON SPECIFICATION. Adding base_p1 as a LEVEL control cannot change the
* DiD terms: in a balanced panel a time-invariant regressor is differenced out,
* so the interaction coefficients are numerically unchanged. That would not
* address the concern that a group behaving differently at
* baseline may also TREND differently. The informative specification therefore
* interacts baseline behaviour with phase, letting it absorb differential
* Phase-3 changes. The level-only column is retained to make the point visible.
eststo clear
eststo anc_raw: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
eststo anc_lev: reghdfe destructive_choice100 i.treatment##i.period $controls base_p1 ///
    if period > 1, absorb(village_id) cluster(group_id)
eststo anc_adj: reghdfe destructive_choice100 i.treatment##i.period c.base_p1##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)

* Same for the group-level ecological outcome.
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) prob_low100 $controls, ///
    by(treatment has_auth village_id group_id round_number period)
bys group_id: egen base_p1 = mean(cond(period == 1, prob_low100, .))

eststo anc_raw_d: reghdfe prob_low100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
eststo anc_adj_d: reghdfe prob_low100 i.treatment##i.period c.base_p1##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)

esttab anc_raw anc_lev anc_adj anc_raw_d anc_adj_d using "`TEX'/rev_ancova.tex", booktabs fragment ///
    keep(*.treatment#*.period base_p1 *.period#c.base_p1) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Destructive extraction" "+ Phase-1 level" "+ Phase-1 level x phase" "Deterioration prob." "+ Phase-1 level x phase") ///
    nonotes ///
    replace


*=============================================================================
* S3. COMPLETE PAIRWISE TREATMENT CONTRASTS
*-----------------------------------------------------------------------------
* Gelman & Stern (2006): comparing every arm with Fixed only, and reading
* "significant vs Fixed" against "not significant vs Fixed" as a difference
* between arms, is an error. All six pairwise contrasts are reported
* here whether or not they reach significance.
*=============================================================================
di _n(2) "{hline 78}"
di "S3. ALL PAIRWISE ARM CONTRASTS ON THE PHASE-3 DiD TERM"
di "{hline 78}"

tempname PW
postfile `PW' str24 outcome str14 arm_a str14 arm_b double diff se t p lo hi ///
    using "$working_ANALYSIS/results/si/tables/rev_pairwise_contrasts.dta", replace

local anames `" "Fixed" "Constrained" "Flexible" "Open" "'

foreach y in destructive_choice100 prob_low100 high_state100 {

    use `ANALYSIS', clear
    keep if esample_ok
    if "`y'" == "destructive_choice100" {
        collapse (mean) `y' $controls, ///
            by(treatment village_id unique_id round_number period group_id)
    }
    else {
        collapse (mean) `y' $controls, ///
            by(treatment village_id group_id round_number period)
    }

    qui reghdfe `y' i.treatment##i.period $controls if period > 1, ///
        absorb(village_id) cluster(group_id)

    di _n "--- outcome: `y' ---"
    forvalues a = 1/4 {
        forvalues b = 2/4 {
            if `b' > `a' {
                local la : word `a' of `anames'
                local lb : word `b' of `anames'
                * arm 1 is the omitted category, so its DiD term is 0.
                if `a' == 1  qui lincom `b'.treatment#3.period
                else         qui lincom `b'.treatment#3.period - `a'.treatment#3.period
                local d  = r(estimate)
                local s  = r(se)
                local t  = r(estimate)/r(se)
                local p  = 2*ttail(r(df), abs(`t'))
                local lo = `d' - invttail(r(df), .025)*`s'
                local hi = `d' + invttail(r(df), .025)*`s'
                di as txt "  `la' vs `lb': " as res %6.2f `d' as txt " (SE " %5.2f `s' "), p = " %5.3f `p'
                post `PW' ("`y'") ("`la'") ("`lb'") (`d') (`s') (`t') (`p') (`lo') (`hi')
            }
        }
    }
}
postclose `PW'

use "$working_ANALYSIS/results/si/tables/rev_pairwise_contrasts.dta", clear
format diff se t lo hi %6.2f
format p %5.3f
list, noobs sepby(outcome)
export delimited "`RES'/rev_pairwise_contrasts.csv", replace

* SI pairwise-contrast table -- .tex fragment. Gelman & Stern (2006): every pairwise arm contrast on the Phase-3 DiD term,
* not just each arm vs Fixed. Diff is arm_b minus arm_a by construction of the
* posting loop above. Each contrast is a lincom from a regression that was not
* stored as an eststo, so this is not an esttab table; written by hand with
* `file write`, matching the booktabs-fragment convention used elsewhere.
local TEXFRAG "$working_ANALYSIS/results/si/tables/tex/rev_pairwise_contrasts.tex"
tempname FH
file open `FH' using "`TEXFRAG'", write text replace
file write `FH' "                    &\multicolumn{1}{c}{Diff.}&\multicolumn{1}{c}{95\% CI}&\multicolumn{1}{c}{p}\\" _n
file write `FH' "\midrule" _n

local nobs = _N
local prev_out ""
forvalues i = 1/`nobs' {
    local out = outcome[`i']
    if "`out'" != "`prev_out'" {
        if "`out'" == "destructive_choice100"   local outlbl "Destructive extraction rate"
        else if "`out'" == "prob_low100"        local outlbl "Deterioration Probability"
        else if "`out'" == "high_state100"      local outlbl "High Resource State"
        else                                    local outlbl "`out'"
        if `i' > 1 file write `FH' "\\[2pt]" _n
        file write `FH' "\multicolumn{4}{l}{\textit{`outlbl'}}\\" _n
        file write `FH' "\midrule" _n
        local prev_out "`out'"
    }
    local aa = arm_a[`i']
    local bb = arm_b[`i']
    local dd = diff[`i']
    local pp = p[`i']
    local llo = lo[`i']
    local hhi = hi[`i']
    local star ""
    if `pp' < 0.01           local star "\sym{***}"
    else if `pp' < 0.05      local star "\sym{**}"
    else if `pp' < 0.10      local star "\sym{*}"
    file write `FH' "{\it `bb'} \$-\$ {\it `aa'}&" %5.2f (`dd') "`star'&[" %5.2f (`llo') ", " %5.2f (`hhi') "]&" %5.3f (`pp') "\\" _n
}
file close `FH'
di _n(2) "Pairwise contrasts (tex fragment) written to: `TEXFRAG'"


*=============================================================================
* S9. PHASE-1 BASELINE EQUIVALENCE  (bug-fixed; belongs in the SI)
*-----------------------------------------------------------------------------
* This table exists in 05_suppl_analysis.do but was omitted from the submitted
* SI while its p-values were quoted in prose. Two fixes:
*   (i)  group-level outcomes are collapsed to group-round (the original ran
*        them on the uncollapsed individual file, replicating each 5x);
*   (ii) `test` after `mixed` returns chi2, not F, so the F column was empty.
*=============================================================================
di _n(2) "{hline 78}"
di "S9. PHASE-1 BASELINE EQUIVALENCE (corrected)"
di "{hline 78}"

eststo clear

use `ANALYSIS', clear
keep if esample_ok & period == 1
collapse (mean) destructive_choice100 $controls, ///
    by(treatment village_id unique_id round_number group_id)
eststo p1_nc: reghdfe destructive_choice100 i.treatment $controls, ///
    absorb(village_id) cluster(group_id)
qui testparm i.treatment
estadd scalar joint_chi2 = r(F)
estadd scalar joint_p    = r(p)
di "Non-compliance: joint p = " %5.3f r(p)

use `ANALYSIS', clear
keep if esample_ok & period == 1
collapse (mean) prob_low100 high_state100 $controls, ///
    by(treatment village_id group_id round_number)     // <- group-round, the fix
foreach y in prob_low100 high_state100 {
    eststo p1_`y': reghdfe `y' i.treatment $controls, absorb(village_id) cluster(group_id)
    qui testparm i.treatment
    estadd scalar joint_chi2 = r(F)
    estadd scalar joint_p    = r(p)
    di "`y': joint p = " %5.3f r(p)
}

esttab p1_nc p1_prob_low100 p1_high_state100 using "`TEX'/rev_phase1_equivalence.tex", booktabs fragment ///
    keep(*.treatment) label nogaps se(%4.2f) b(%4.2f) ///
    stats(joint_p N N_clust, labels("Joint p (T2=T3=T4=0)" "N" "Groups") fmt(%5.3f %4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Destructive extraction" "Deterioration prob." "High resource state") ///
    nonotes ///
    replace


*=============================================================================
* S13. FIELD-ASSISTANT CONFOUND: GROUP FIXED EFFECTS
*-----------------------------------------------------------------------------
* One field assistant was assigned to each arm and stayed with it, presenting the treatment poster and writing the group
* discussion notes. Assistant identity is therefore collinear with treatment in
* all four arms, and the identity of the person who ran each game session was
* never recorded (oTree sets SESSION_FIELDS = []), so no assistant fixed effect
* is estimable.
*
* What can be said: the estimand is an interaction. Group fixed effects absorb
* everything time-invariant at group level, which includes the arm, the village
* and the assistant. The treatment MAIN effects are not identified under this
* specification and are absorbed; the treatment x Phase-3 interactions are, and
* they are what the paper reports. An additive, time-invariant assistant effect
* therefore cannot generate the headline.
*
* What cannot be ruled out: an assistant x phase effect, i.e. an assistant who
* delivered the Phase-3 climate-shock announcement differently, or whose groups
* responded differently to it. That is not testable with these data.
*=============================================================================
di _n(2) "{hline 78}"
di "S13. FIELD-ASSISTANT CONFOUND: GROUP FIXED EFFECTS"
di "{hline 78}"

eststo clear

use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment village_id unique_id round_number period group_id)
eststo gfe_nc: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1, absorb(group_id) cluster(group_id)
post RSINK ("S13") ("Flexible x P3, group FE (pp)") (_b[3.treatment#3.period]) ("destructive extraction")
post RSINK ("S13") ("Open x P3, group FE (pp)")     (_b[4.treatment#3.period]) ("destructive extraction")

* Group-level outcomes are estimated at the group-round level (one
* observation per group and round).
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) prob_low100 high_state100 $controls, ///
    by(treatment village_id group_id round_number period)
foreach y in prob_low100 high_state100 {
    eststo gfe_`y': reghdfe `y' i.treatment##i.period $controls ///
        if period > 1, absorb(group_id) cluster(group_id)
}

esttab gfe_nc gfe_prob_low100 gfe_high_state100 using "`TEX'/rev_assistant_group_fe.tex", booktabs fragment ///
    keep(*.treatment#*.period) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Destructive extraction" "Deterioration prob." "High resource state") ///
    nonotes ///
    replace


*=============================================================================
* S14. PRE-REGISTERED SPECIFICATION (AsPredicted #105870, Q5)
*-----------------------------------------------------------------------------
* The registered analysis plan specifies multilevel LOGISTIC regression with a
* group random intercept, treatment dummies and round effects. No multilevel
* logit exists elsewhere in this package: earlier analyses used multilevel
* LINEAR models (`mixed` on 0-100 rescaled outcomes) and the primary
* specification uses reghdfe. Both departures are defensible and neither is registered, so the
* registered model is estimated here and reported alongside.
*
* AMBIGUITY IN Q5, recorded rather than resolved silently. The registered text
* asks to "aggregate the data at the group level to obtain independent
* observations (one average per group)" AND to model "decisions (level 1) nested
* within groups (level 2)". Those are incompatible: aggregating to one value per
* group leaves no level-1 decisions. Only the second is estimable with a logit
* link on a binary outcome, so that is what is implemented.
*
* Q3 also registers area choice and gear choice as SEPARATE binary outcomes. The
* paper's non-compliance measure is the composite
* destructive_choice = (area | gear), built at 03_merge_reshape.do:418-419, and
* is not registered. Both registered components are estimated here.
*=============================================================================
di _n(2) "{hline 78}"
di "S14. PRE-REGISTERED SPECIFICATION: MULTILEVEL LOGIT"
di "{hline 78}"

eststo clear
use `ANALYSIS', clear
keep if esample_ok

* (a) The registered model as written: treatment dummies + round effects, all
*     18 rounds, group random intercept. Note it contains no phase interaction,
*     so it does not estimate the paper's DiD estimand.
cap noisily melogit destructive_choice i.treatment i.round_number || group_id:
if !_rc {
    eststo pap_reg
    post RSINK ("S14") ("Registered melogit: Flexible odds ratio") (exp(_b[3.treatment])) ("all rounds")
    post RSINK ("S14") ("Registered melogit: Open odds ratio")     (exp(_b[4.treatment])) ("all rounds")
}
else di as error "  melogit (registered spec) failed, rc=" _rc

* (b) The registered ESTIMATOR applied to the paper's estimand, so the linear vs
*     logistic choice can be judged holding the contrast fixed.
cap noisily melogit destructive_choice i.treatment##i.period i.round_number ///
    if period > 1 || group_id:
if !_rc {
    eststo pap_did
    post RSINK ("S14") ("Registered estimator, Flexible x P3 log-odds") (_b[3.treatment#3.period]) ("melogit DiD")
    post RSINK ("S14") ("Registered estimator, Open x P3 log-odds")     (_b[4.treatment#3.period]) ("melogit DiD")
}
else di as error "  melogit DiD failed, rc=" _rc

* (c) The two registered component outcomes, estimated separately as Q3 specifies.
foreach y in _pl_area_choice _pl_effort_choice {
    cap noisily melogit `y' i.treatment##i.period i.round_number if period > 1 || group_id:
    if !_rc eststo pap_`y'
    else di as error "  melogit on `y' failed, rc=" _rc
}

cap noisily esttab pap_reg pap_did pap__pl_area_choice pap__pl_effort_choice ///
    using "`TEX'/rev_preregistered_spec.tex", booktabs fragment ///
    keep(*.treatment *.treatment#*.period) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_g, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Registered model" "Registered estimator, DiD" "Area choice" "Gear choice") ///
    nonotes ///
    replace


*=============================================================================
* S15. ENDGAME MECHANISM: LEADER CHANNEL
*-----------------------------------------------------------------------------
* Flexible and Open groups choose their decision rule. The triple interaction
* leader x final-two-rounds x Phase 3 tests whether the leader-decides effect at
* the end of a phase differs under the climate shock (a difference in effects is
* tested directly, not inferred from two separate regressions). End of phase is
* defined identically in both phases (rounds 11-12 and 17-18).
*=============================================================================
di _n(2) "{hline 78}"
di "S15. ENDGAME MECHANISM: TRIPLE INTERACTIONS"
di "{hline 78}"

eststo clear
use `ANALYSIS', clear
keep if esample_ok & inlist(period, 2, 3)

* End of phase, defined identically in both phases: the last two rounds of each.
gen byte end_phase = inlist(round_number, 11, 12, 17, 18)
lab var end_phase "Final 2 rounds of the phase"
gen byte shock = (period == 3)
lab var shock "Phase 3 (climate shock)"

collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id ///
       _gr_rep_consution end_phase shock)

* --- Leader channel, T3+T4 (only these arms choose the decision rule) ---------
eststo lead3: reghdfe destructive_choice100 ///
    i._gr_rep_consution##i.end_phase##i.shock $controls if has_auth == 1, ///
    absorb(village_id) cluster(group_id)
cap post RSINK ("S15") ("Leader x endphase x shock (pp)") ///
    (_b[1._gr_rep_consution#1.end_phase#1.shock]) ("T3+T4; tests 'especially under shock'")
cap post RSINK ("S15") ("Leader x endphase x shock SE") ///
    (_se[1._gr_rep_consution#1.end_phase#1.shock]) ("cluster(group_id)")
cap post RSINK ("S15") ("Leader x endphase, Phase 2 base (pp)") ///
    (_b[1._gr_rep_consution#1.end_phase]) ("end-of-phase effect absent the shock")

esttab lead3 using "`TEX'/rev_endgame_channels.tex", booktabs fragment ///
    drop($controls _cons) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Leader channel (Flexible and Open)") ///
    nonotes ///
    replace


*=============================================================================
* S16. DROPPING FINAL ROUNDS UNDER THE PRIMARY SPECIFICATION
*-----------------------------------------------------------------------------
* Phase 2 -> 3 difference-in-differences under village FE, dropping round 18,
* rounds 12 and 18, and rounds 11-12 and 17-18.
*=============================================================================
di _n(2) "{hline 78}"
di "S16. DROP-ROUND ROBUSTNESS UNDER VILLAGE FE"
di "{hline 78}"

eststo clear
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id)

eststo dr_all: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
eststo dr_18: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1 & round_number != 18, absorb(village_id) cluster(group_id)
* Capture here, while these estimates are the active ones.
post RSINK ("S16") ("Constrained x P3, drop r18 (pp)") (_b[2.treatment#3.period]) ("four-arm, village FE")
post RSINK ("S16") ("Flexible x P3, drop r18 (pp)")    (_b[3.treatment#3.period]) ("four-arm, village FE")
post RSINK ("S16") ("Flexible x P3, drop r18 SE")      (_se[3.treatment#3.period]) ("cluster(group_id)")
post RSINK ("S16") ("Open x P3, drop r18 (pp)")        (_b[4.treatment#3.period]) ("four-arm, village FE")

eststo dr_1218: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1 & !inlist(round_number, 12, 18), absorb(village_id) cluster(group_id)
eststo dr_4: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1 & !inlist(round_number, 11, 12, 17, 18), absorb(village_id) cluster(group_id)

esttab dr_all dr_18 dr_1218 dr_4 using "`TEX'/rev_endgame_droprounds.tex", booktabs fragment ///
    keep(*.treatment#*.period) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("All rounds" "Drop r18" "Drop r12,18" "Drop r11-12,17-18") ///
    nonotes ///
    replace


*=============================================================================
* S17. REGISTERED WINSORIZATION (AsPredicted #105870, Q6)
*-----------------------------------------------------------------------------
* Q6 commits to limiting extreme survey responses at the 95th percentile. The
* package installs winsor2 and never calls it, so this registered step was never
* executed. The continuous survey covariates entering $controls are age and
* household size; the registered example (household income) is not among them.
*
* Applied here as a compliance check rather than in the main pipeline: if it
* moves nothing, the deviation is immaterial and is reported as such. If it
* moves a headline coefficient, that is a finding and the pipeline changes.
*=============================================================================
di _n(2) "{hline 78}"
di "S17. REGISTERED p95 WINSORIZATION OF SURVEY COVARIATES"
di "{hline 78}"

eststo clear
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment has_auth village_id unique_id round_number period group_id)

eststo w_raw: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
local b_raw = _b[4.treatment#3.period]

cap noisily winsor2 age hh_size, cuts(0 95) replace
local w_rc = _rc
if `w_rc' {
    di as error "  winsor2 failed (rc=`w_rc'); registered winsorization not applied."
    post RSINK ("S17") ("Winsorization applied") (0) ("winsor2 failed, rc=`w_rc'")
}
else {
    eststo w_p95: reghdfe destructive_choice100 i.treatment##i.period $controls ///
        if period > 1, absorb(village_id) cluster(group_id)
    local b_w = _b[4.treatment#3.period]
    di _n "Open x Phase 3: raw " %6.3f `b_raw' "  ->  winsorized " %6.3f `b_w'
    di    "Absolute change: " %6.4f abs(`b_w' - `b_raw') " pp"

    post RSINK ("S17") ("Winsorization applied")            (1)      ("age and hh_size, p95")
    post RSINK ("S17") ("Open x P3, raw controls (pp)")     (`b_raw') ("main specification")
    post RSINK ("S17") ("Open x P3, p95 controls (pp)")     (`b_w')   ("registered winsorization")
    post RSINK ("S17") ("Winsorization shift, Open (pp)")   (abs(`b_w' - `b_raw')) ("absolute change")

    cap noisily esttab w_raw w_p95 using "`TEX'/rev_registered_winsorization.tex", booktabs fragment ///
        keep(*.treatment#3.period) label nogaps se(%4.2f) b(%4.2f) ///
        stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
        star(* 0.10 ** 0.05 *** 0.01) ///
        mtitles("Controls as used" "Controls winsorized at p95") ///
        nonotes ///
        replace
}


*=============================================================================
* S19. DESCRIPTIVE REGRESSION: WHICH RULE DIMENSIONS PREDICT DESTRUCTIVE
*      EXTRACTION?
*-----------------------------------------------------------------------------
* DESCRIPTIVE, with ARM FIXED EFFECTS. Groups chose their own rules, so this
* is not identified by the randomization. The arm FE absorb everything that
* varies between arms, so the question becomes: among groups in the SAME arm
* that chose differently, does the bundle predict behaviour? That removes the
* arm confound and is the honest estimand.
*
* Reference category for the strictness variable: "Same as blueprint" (2).
* 11 of the 14 "More strict" groups are Open, so that coefficient is close to
* an Open dummy after the FE absorb. If it is empty or imprecise, that is the
* answer, not a failure of the regression.
*
* Also tests the monitoring split (the operative margin) and reports the joint
* F-test of all rule dimensions.
*
* Restricted to inlist(treatment,2,3,4): Fixed has rules imposed and its
* enforcement is constant across groups, so it cannot contribute within-arm
* variation.
*=============================================================================
di _n(2) "{hline 78}"
di "S19. DESCRIPTIVE: RULE DIMENSIONS AND DESTRUCTIVE EXTRACTION (WITH ARM FE)"
di "{hline 78}"

use `ANALYSIS', clear
keep if esample_ok
keep if inlist(treatment, 2, 3, 4)

* enf_vs_blueprint is computed in 08_figure_data.do (which runs AFTER 06), so it
* is not yet in the ANALYSIS tempfile. Reconstruct it here from the same raw
* variables 03_merge_reshape.do creates. The logic is identical to 08 and must
* stay in sync; see the enforcement-recode note in 03.
gen byte _enf_area   = (_gr_area_rule   == 1) if !missing(_gr_area_rule)
gen byte _enf_effort = (_gr_effort_rule == 1) if !missing(_gr_effort_rule)
gen byte _bp_below = (_enf_area == 0) + (_enf_effort == 0) + ///
                     (_gr_monitoring_rule < 2) + (_gr_fines_rule < 2)
gen byte _bp_above = (_gr_monitoring_rule > 2) + (_gr_fines_rule > 2)
gen byte enf_vs_blueprint = .
replace enf_vs_blueprint = 2 if _bp_below == 0 & _bp_above == 0
replace enf_vs_blueprint = 3 if _bp_below == 0 & _bp_above >  0
replace enf_vs_blueprint = 1 if _bp_below >  0
label define bp_lbl 1 "Less strict" 2 "Same as blueprint" 3 "More strict", replace
label values enf_vs_blueprint bp_lbl
drop _enf_area _enf_effort _bp_below _bp_above

collapse (mean) destructive_choice100 $controls ///
    enf_monitoring enf_fine enf_rule_exists enf_vs_blueprint, ///
    by(treatment village_id round_number period group_id)

* Reference for the strictness factor: Same as blueprint (2).
fvset base 2 enf_vs_blueprint

di _n "-- Specification 1: strictness vs blueprint, arm FE --"
eststo clear
eststo s19_strict: reghdfe destructive_choice100 ib2.enf_vs_blueprint##i.period ///
    $controls if period > 1, absorb(treatment village_id) cluster(group_id)
test 1.enf_vs_blueprint 3.enf_vs_blueprint ///
     1.enf_vs_blueprint#3.period 3.enf_vs_blueprint#3.period
post RSINK ("S19") ("Joint F: strictness (4 coefs)") (r(F)) ///
    ("p=" + string(r(p), "%6.4f") + " arm FE, village FE, cluster(group_id)")
cap post RSINK ("S19") ("Less strict x P3, coef") (_b[1.enf_vs_blueprint#3.period]) ///
    ("ref = Same as blueprint, arm FE")
cap post RSINK ("S19") ("Less strict x P3, SE") (_se[1.enf_vs_blueprint#3.period]) ("")
cap post RSINK ("S19") ("More strict x P3, coef") (_b[3.enf_vs_blueprint#3.period]) ///
    ("ref = Same as blueprint, arm FE")
cap post RSINK ("S19") ("More strict x P3, SE") (_se[3.enf_vs_blueprint#3.period]) ("")
cap post RSINK ("S19") ("S19 groups") (e(N_clust)) ("clusters")

di _n "-- Specification 2: monitoring split, arm FE --"
eststo s19_mon: reghdfe destructive_choice100 i.enf_monitoring##i.period ///
    $controls if period > 1, absorb(treatment village_id) cluster(group_id)
cap post RSINK ("S19") ("Monitoring x P3 (arm FE), coef") (_b[1.enf_monitoring#3.period]) ///
    ("arm FE, village FE, cluster(group_id)")
cap post RSINK ("S19") ("Monitoring x P3 (arm FE), SE") (_se[1.enf_monitoring#3.period]) ("")

di _n "-- Specification 3: individual dimensions, arm FE --"
eststo s19_dims: reghdfe destructive_choice100 ///
    i.enf_monitoring##i.period i.enf_fine##i.period i.enf_rule_exists##i.period ///
    $controls if period > 1, absorb(treatment village_id) cluster(group_id)
test 1.enf_monitoring#3.period 1.enf_fine#3.period 1.enf_rule_exists#3.period
post RSINK ("S19") ("Joint F: all rule dims x P3 (3 coefs)") (r(F)) ///
    ("p=" + string(r(p), "%6.4f") + " monitoring + fine + extraction rules, arm FE")

*=============================================================================
* S20. PRE-TRENDS, PHASE 1 -> 2, AND ECOLOGICAL DROP-ROUND CHECKS UNDER THE
*      PRIMARY SPECIFICATION
*-----------------------------------------------------------------------------
* Phase-2 pre-trend test and Phase 1 -> 2 comparison with the primary estimator
* (village FE, group-clustered SEs). Drop-round checks for the two group-level
* outcomes.
*=============================================================================
di _n(2) "{hline 78}"
di "S20. PRE-TRENDS, PHASE 1 -> 2, ECOLOGICAL DROP-ROUNDS (village FE)"
di "{hline 78}"

* --- individual-level outcome --------------------------------------------------
eststo clear
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) destructive_choice100 $controls, ///
    by(treatment village_id unique_id round_number period group_id)
lab var round_number "Round"
eststo pt_dx: reghdfe destructive_choice100 i.treatment##c.round_number $controls ///
    if period == 2, absorb(village_id) cluster(group_id)
eststo bg_dx: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period < 3, absorb(village_id) cluster(group_id)

* --- group-level outcomes -------------------------------------------------------
use `ANALYSIS', clear
keep if esample_ok
collapse (mean) prob_low100 high_state100 $controls, ///
    by(treatment village_id group_id round_number period)
lab var round_number "Round"
foreach y in prob_low100 high_state100 {
    local s = cond("`y'" == "prob_low100", "de", "hs")
    eststo pt_`s': reghdfe `y' i.treatment##c.round_number $controls ///
        if period == 2, absorb(village_id) cluster(group_id)
    eststo bg_`s': reghdfe `y' i.treatment##i.period $controls ///
        if period < 3, absorb(village_id) cluster(group_id)
    eststo d18_`s': reghdfe `y' i.treatment##i.period $controls ///
        if period > 1 & round_number != 18, absorb(village_id) cluster(group_id)
    eststo d1218_`s': reghdfe `y' i.treatment##i.period $controls ///
        if period > 1 & !inlist(round_number, 12, 18), absorb(village_id) cluster(group_id)
    eststo d4_`s': reghdfe `y' i.treatment##i.period $controls ///
        if period > 1 & !inlist(round_number, 11, 12, 17, 18), absorb(village_id) cluster(group_id)
}

esttab pt_dx pt_de pt_hs using "`TEX'/rev_pretrends_fe.tex", booktabs fragment ///
    keep(*.treatment#c.round_number) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Destructive extraction" "Deterioration prob." "High resource state") ///
    nonotes replace
esttab bg_dx bg_de bg_hs using "`TEX'/rev_baseline_governance_fe.tex", booktabs fragment ///
    keep(2.period *.treatment#2.period) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Destructive extraction" "Deterioration prob." "High resource state") ///
    nonotes replace
esttab d18_de d1218_de d4_de d18_hs d1218_hs d4_hs using "`TEX'/rev_droprounds_ecological.tex", ///
    booktabs fragment keep(*.treatment#3.period) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mgroups("Deterioration prob." "High resource state", pattern(1 0 0 1 0 0) ///
        prefix(\multicolumn{@span}{c}{) suffix(}) span erepeat(\cmidrule(lr){@span})) ///
    mtitles("Drop r18" "Drop r12,18" "Drop r11-12,17-18" "Drop r18" "Drop r12,18" "Drop r11-12,17-18") ///
    nonotes replace

*=============================================================================
* S21. SAMPLE ROBUSTNESS UNDER THE PRIMARY SPECIFICATION
*-----------------------------------------------------------------------------
* (a) Including Batonan-Sur, the study site that played twice (only the second
*     session was saved): 22 sites, 440 participants.
* (b) Restricting to participants who answered at least 2 (or 3) of the 4
*     comprehension questions correctly.
* Village fixed effects and standard errors clustered on the group, as in S1.
*=============================================================================
di _n(2) "{hline 78}"
di "S21. SAMPLE ROBUSTNESS (Batonan-Sur included; comprehension subsets)"
di "{hline 78}"

eststo clear
use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
keep if inlist(treatment, 1, 2, 3, 4) & !missing(group_id)
encode village, gen(village_id)
preserve
collapse (mean) destructive_choice100 $controls, ///
    by(treatment village_id unique_id round_number period group_id)
eststo bs_dest: reghdfe destructive_choice100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
restore
collapse (mean) prob_low100 high_state100 $controls, ///
    by(treatment village_id group_id round_number period)
eststo bs_prob: reghdfe prob_low100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
eststo bs_high: reghdfe high_state100 i.treatment##i.period $controls ///
    if period > 1, absorb(village_id) cluster(group_id)
esttab bs_dest bs_prob bs_high using "`TEX'/rev_robust_batonansur_fe.tex", booktabs fragment ///
    keep(*.treatment#3.period) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Destructive extraction" "Deterioration prob." "High resource state") ///
    nonotes replace

foreach c in 0 50 75 {
    use `ANALYSIS', clear
    keep if esample_ok
    if `c' > 0 {
        merge m:1 unified_pl_id village using "$working_ANALYSIS/data/clean/quiz.dta", ///
            keep(match) keepusing(r1 r2 r3 r4) nogenerate
        gen quiz100 = ((r1 + r2 + r3 + r4) / 4) * 100
        keep if quiz100 >= `c'
    }
    preserve
    collapse (mean) destructive_choice100 $controls, ///
        by(treatment village_id unique_id round_number period group_id)
    eststo cq_dest_`c': reghdfe destructive_choice100 i.treatment##i.period $controls ///
        if period > 1, absorb(village_id) cluster(group_id)
    restore
    collapse (mean) prob_low100 high_state100 $controls, ///
        by(treatment village_id group_id round_number period)
    eststo cq_prob_`c': reghdfe prob_low100 i.treatment##i.period $controls ///
        if period > 1, absorb(village_id) cluster(group_id)
    eststo cq_high_`c': reghdfe high_state100 i.treatment##i.period $controls ///
        if period > 1, absorb(village_id) cluster(group_id)
}
* Group-level outcomes are not shown: they are properties of the whole group, and
* with time-invariant controls in a balanced panel the restriction cannot move them.
esttab cq_dest_0 cq_dest_50 cq_dest_75 using "`TEX'/rev_robust_comprehension_fe.tex", ///
    booktabs fragment keep(*.treatment#3.period) label nogaps se(%4.2f) b(%4.2f) ///
    stats(N N_clust, labels("N" "Groups") fmt(%4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("All participants" "2+ of 4 correct" "3+ of 4 correct") ///
    nonotes replace

*=============================================================================
* S22. PHASE 2 LEVELS: DID THE ARCHITECTURES DIFFER UNDER STABLE CONDITIONS?
*-----------------------------------------------------------------------------
* Phase 2 only, each arm relative to Fixed, village fixed effects, standard
* errors clustered on the group. The joint test asks whether any arm differs.
*=============================================================================
di _n(2) "{hline 78}"
di "S22. PHASE 2 LEVELS BY ARM (village FE)"
di "{hline 78}"

eststo clear
use `ANALYSIS', clear
keep if esample_ok
preserve
collapse (mean) destructive_choice100 $controls, ///
    by(treatment village_id unique_id round_number period group_id)
eststo p2_de: reghdfe destructive_choice100 i.treatment $controls ///
    if period == 2, absorb(village_id) cluster(group_id)
qui testparm i.treatment
estadd scalar jointp = r(p)
restore
collapse (mean) prob_low100 high_state100 $controls, ///
    by(treatment village_id group_id round_number period)
eststo p2_dp: reghdfe prob_low100 i.treatment $controls ///
    if period == 2, absorb(village_id) cluster(group_id)
qui testparm i.treatment
estadd scalar jointp = r(p)
eststo p2_hs: reghdfe high_state100 i.treatment $controls ///
    if period == 2, absorb(village_id) cluster(group_id)
qui testparm i.treatment
estadd scalar jointp = r(p)
esttab p2_de p2_dp p2_hs using "`TEX'/rev_phase2_levels.tex", booktabs fragment ///
    keep(*.treatment) label nogaps se(%4.2f) b(%4.2f) ///
    stats(jointp N N_clust, labels("Joint p (all arms = Fixed)" "N" "Groups") fmt(%4.2f %4.0f %4.0f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Destructive extraction" "Deterioration prob." "High resource state") ///
    nonotes replace

*=============================================================================
* S23. FREQUENCY OF OPTIONAL GROUP DISCUSSIONS
*-----------------------------------------------------------------------------
* A discussion is held in a group-round when at least one member votes for it
* (_gr_discussion_voting). Reports the share of group-rounds with a discussion
* and the share of groups with at least one discussion, by phase and arm.
* Batonan-Sur is excluded, as in the analysis sample (84 groups).
*=============================================================================
di _n(2) "{hline 78}"
di "S23. DISCUSSION FREQUENCY BY PHASE AND ARM"
di "{hline 78}"

use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"
collapse (mean) d = _gr_discussion_voting, by(group_id treatment period round_number)
gen byte held = d > 0
qui levelsof group_id
assert r(r) == 84
tempfile GR
save `GR'
collapse (mean) gr_share = held, by(period)
tempfile A
save `A'
use `GR', clear
collapse (max) any = held, by(group_id treatment period)
preserve
collapse (mean) g_all = any, by(period)
merge 1:1 period using `A', nogenerate
tempfile B
save `B'
restore
collapse (mean) g_ = any, by(period treatment)
reshape wide g_, i(period) j(treatment)
merge 1:1 period using `B', nogenerate
sort period
list, noobs

tempname fh
file open `fh' using "`TEX'/discussion_rates.tex", write replace
file write `fh' "\begin{tabular}{lcccccc}" _n "\toprule" _n
file write `fh' " & Group-rounds & \multicolumn{5}{c}{Groups with at least one discussion} \\" _n
file write `fh' "\cmidrule(lr){3-7}" _n
file write `fh' " & All & All & \textit{Fixed} & \textit{Constrained} & \textit{Flexible} & \textit{Open} \\" _n "\midrule" _n
local lab1 "Phase 1 (baseline)"
local lab2 "Phase 2 (governance)"
local lab3 "Phase 3 (climate shock)"
forvalues p = 1/3 {
    file write `fh' "`lab`p''"
    foreach v in gr_share g_all g_1 g_2 g_3 g_4 {
        qui sum `v' if period == `p'
        file write `fh' " & " %4.1f (100 * r(mean))
    }
    file write `fh' " \\" _n
}
file write `fh' "\bottomrule" _n "\end{tabular}" _n
file close `fh'
di "wrote discussion_rates.tex"

*=============================================================================
* CLOSE THE RESULTS SINK
*=============================================================================
postclose RSINK
preserve
use "`RSINKDTA'", clear
lab var section  "Script section"
lab var quantity "Reported quantity"
lab var value    "Value"
lab var note     "Specification note"
compress
export delimited using "`RES'/rev_scalars.csv", replace
di _n "Scalars written to rev_scalars.csv: " _N " rows"
list section quantity value, sepby(section) noobs
restore


di _n(2) "{hline 78}"
di "06_revision_analysis.do COMPLETE"
di "{hline 78}"

*** EOF

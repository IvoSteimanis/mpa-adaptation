*--------------------------------------------------
* 04_main_analysis.do
*--------------------------------------------------
* Longitudinal village panel (2012, 2016, 2022): predicted enforcement
* participation as a function of trust in peers, MPA maturity and rule
* involvement (SI Fig. fig_governance_enforcement_predicted.png).
* The regression table behind this figure (survey_enforcement_predictors.tex)
* is written in 05_suppl_analysis.do. All experiment results are produced in
* 05, 06, 06b, 06c and 08 and the R figure scripts.
*--------------------------------------------------
*===========================================================================
* LONGITUDINAL PANEL: village-year collapse of the 2012, 2016 and 2022 waves
*===========================================================================

cap restore
preserve
use "$working_ANALYSIS/processed/panel_clean.dta", clear

* All participant-level derivations (monitoring_failure, lack_rules,
* rule_change, rule_persistence, mpa_council_* recodes, mpa default,
* monitoring_issue + monitoring_issue_norm, f11* labels, control
* covariates) are now in 01_clean_survey.do's panel-cleaning block.

sum f6dynam f6cyan f6mesh f6season f6area f6season f11incr f11stock f11alt f11enf f11notake if mpa==1
tab rule_change
tab mpa_council_enforced mpa_council_monitoring

sort village_id year

* Collapse to village-year level for the longitudinal analysis
collapse (mean) rule_compliance rule_involvement monitoring_failure rule_persistence lack_rules f6areap f6seasonp f6speciesp f6areac f6seasonc f6speciesc rule_change mpa years_since_mpa mpa_council_enforced mpa_council_monitoring mpa_council_sanctions trust_norm enforcement_norm f7enf, by(village_id year)

foreach x of varlist rule_involvement monitoring_failure {
		replace `x'= 100*`x'
}

xtset village_id year

lab def mpa_lbl 0 "No MPA" 1 "MPA",replace
lab val mpa mpa_lbl

* Village-year enforcement regimes — post-collapse thresholding (cannot move
* to 01 because the input is the village-year mean of participant-level shares).
* Threshold = 80 (the values are already on the 0-100 scale after the recode + scaling in 01).
gen village_rules = 0 if mpa_council_enforced<80
replace village_rules = 1 if mpa_council_enforced >= 80
replace village_rules = . if mpa_council_enforced==.
gen village_monitoring = 0 if mpa_council_monitoring<80
replace village_monitoring = 1 if mpa_council_monitoring >= 80
replace village_monitoring = . if mpa_council_monitoring==.
gen village_sanctions = 0 if mpa_council_sanctions<80
replace village_sanctions = 1 if mpa_council_sanctions >= 80
replace village_sanctions = . if mpa_council_sanctions==.

tab village_rules village_monitoring if mpa==1

bys year: sum rule_compliance rule_involvement monitoring_failure rule_persistence lack_rules



*****************
* SI figure: governance enforcement (3-panel marginsplot)
*****************

eststo governance_enforcement: reg f7enf trust_norm years_since_mpa rule_involvement rule_compliance, vce(cluster village_id)
margins, at(trust_norm = (60(10)100)) atmeans
marginsplot, ///
    title("{bf: A} Trust in peer fishers", size(10pt)) ///
    xtitle("Trust score", size(9pt)) ///
    ytitle("Enforcement (days/yr)", size(9pt)) ///
    yla(0(5)15, nogrid labsize(8pt)) xla(60(10)100, nogrid labsize(8pt)) ///
    recast(line) ///
    ciopts(recast(rarea) fcolor(gs8%30) lwidth(none)) ///
    plot1opts(lcolor("$c_T1_text") lwidth(medthick)) ///
    xsize(3.165) ysize(2)
gr save "$working_ANALYSIS/results/intermediate/trust_enforcment.gph", replace

reg f7enf trust_norm years_since_mpa rule_involvement rule_compliance, vce(cluster village_id)
margins, at(years_since_mpa = (1(5)26)) atmeans
marginsplot, ///
    title("{bf: B} MPA maturity", size(10pt)) ///
    xtitle("Maturity in years", size(9pt)) ///
    ytitle("") ///
    yla(0(5)15, nogrid labsize(8pt)) xla(1(5)26, nogrid labsize(8pt)) ///
    recast(line) ///
    ciopts(recast(rarea) fcolor(gs8%30) lwidth(none)) ///
    plot1opts(lcolor("$c_T1_text") lwidth(medthick)) ///
    xsize(3.165) ysize(2)
gr save "$working_ANALYSIS/results/intermediate/mpa_maturity_enforcement.gph", replace

reg f7enf trust_norm years_since_mpa rule_involvement rule_compliance, vce(cluster village_id)
margins, at(rule_involvement = (0(20)100)) atmeans
marginsplot, ///
    title("{bf: C} Rule involvement", size(10pt)) ///
    xtitle("Involvement score", size(9pt)) ///
    ytitle("") ///
    yla(0(5)15, nogrid labsize(8pt)) xla(0(20)100, nogrid labsize(8pt)) ///
    recast(line) ///
    ciopts(recast(rarea) fcolor(gs8%30) lwidth(none)) ///
    plot1opts(lcolor("$c_T1_text") lwidth(medthick)) ///
    xsize(3.165) ysize(2)
gr save "$working_ANALYSIS/results/intermediate/involvement_enforcement.gph", replace


gr combine  "$working_ANALYSIS/results/intermediate/trust_enforcment.gph" "$working_ANALYSIS/results/intermediate/mpa_maturity_enforcement.gph" "$working_ANALYSIS/results/intermediate/involvement_enforcement.gph" , xsize(6.5) ysize(2.5) imargin(small) rows(1) iscale(1)
gr save "$working_ANALYSIS/results/intermediate/figure3_governance_enforcement.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_governance_enforcement_predicted.png", replace  width(7800)


restore

**EOF

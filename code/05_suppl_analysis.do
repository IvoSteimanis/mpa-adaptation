*--------------------------------------------------
* Description
*--------------------------------------------------
/* 
This do-files produces the results for additional analysis performed in Supplementary Information.
*/
*--------------------------------------------------
* Load Dataset
*--------------------------------------------------

use "$working_ANALYSIS/processed/fishery_game_long.dta", clear

drop if  village=="Batonan-Sur" /// they played twice (first time data was not saved)

encode village, gen(village_id)

*--------------------------------------------------
* Preparation
*--------------------------------------------------
global controls age gender married only_elementary hh_size ymonth

* LaTeX table fragments for the Quarto SI. Same estimates as before; only the
* output format changed. Notes live in the .qmd, not inside the fragment.
cap mkdir "$working_ANALYSIS/results/si/tables/tex"
local TEX "$working_ANALYSIS/results/si/tables/tex"

* Survey-only socio-economic indicators specific to the suppl. balance table
gen fish_main_occup = 0
replace fish_main_occup = 1 if fishing_main_occ < 3
gen skipped_meals = 0
replace skipped_meals = 1 if meals_12_months>1
gen no_savings = 0
replace no_savings = 1 if savings==0
gen yes_debts = 0
replace yes_debts = 1 if debts ==2 | debts==3

label var fish_main_occup "Fishing as main occupation"
label var fishery "Average income from fishing"
label var fishing_years "Years engaged in fishing"
label var meals_12_months "Less than enough meals in the last 12 month"
label define meals_12_months 0 "Never" 1 "Some months but not every month" 2 "Almost every month" 3 "Almost every week" 4 "Almost every day"
label var skipped_meals "Undernutrition on a monthly or more frequent basis"
label var no_savings "No savings"
label var yes_debts "In debt with more than 1000 PhP"


*-----------------------------------------------------------
* Rule CHOICES across treatments before Game & Limited Changes
*-----------------------------------------------------------
** Suppl. Fig. 3 "Initial rule choices reveal flawed and inconsistent
** institutional designs" is built in PowerPoint, not Stata.
** Source file: Analysis/intial_rule_choices.pptx
** (The earlier Stata catplot draft has been removed -- it was missing the
** primary varlist and only ever ran under cap noisily.)

***************************

* (Suppl. Fig. -- "(Lack of) rule adaptation by treatment and phase")
* rule_change and individ_rule_change_call are now created in 03_merge_reshape.do.
bys  period: tab1 rule_change if treatment > 1

* (Supplem. Fig. 4 in  SI "(Lack of) rule adaptation by treatment and phase")
* rule_change and individ_rule_change_call are now created in 03_merge_reshape.do.

bys  period: tab1 rule_change if treatment > 1


cap restore
preserve
drop if treatment==1
drop if period==1

collapse (mean) rule_change individ_rule_change_call _gr_discussion_voting, by(group_id village_id treatment round_number)
xtset group_id round_number

twoway (scatter village_id round_number if rule_change!=0,           msymbol(diamond) msize(medlarge) mcolor(cranberry)) ///
       (scatter village_id round_number if individ_rule_change_call!=0, msymbol(circle)  msize(medsmall) mcolor(orange)) ///
       (scatter village_id round_number if _gr_discussion_voting!=0,    msymbol(square)  msize(vsmall)   mcolor(navy%70)), ///
    by(treatment, note("") rows(1) graphregion(margin(small))) ///
    ylab(1(1)21, valuelabel labsize(7pt) angle(0) noticks) ///
    ytitle("Village", size(9pt)) ///
    xla(7(1)18, nogrid labsize(8pt)) xtitle("Round number", size(9pt)) xline(12.5) ///
    subtitle(, size(10pt) margin(small) bcolor(none)) ///
    legend(order(1 "Successful rule change" 2 "Individual vote to change rules" 3 "Group discussion to change rules") rows(1) size(8pt) pos(6) ring(1)) ///
    xsize(5) ysize(2.5) scale(1)
gr save  "$working_ANALYSIS/results/intermediate/fig_rule_inertia_game.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_rule_inertia_game.png", replace width(3165)
restore




***************************
*** TABLES for SUPPLEMENTARY INFORMATION
***************************

*****************
* Supplem. Table 4 Balance table - Socio-economic characteristics of a sample
*****************

gen treat_1 = (treatment == 1)
gen treat_2 = (treatment == 2)
gen treat_3 = (treatment == 3)
gen treat_4 = (treatment == 4)

global depvarlist age gender married only_elementary hh_size ymonth fish_main_occup fishery fishing_years skipped_meals no_savings yes_debts

cap restore
preserve
duplicates drop unique_id, force

gen all = 1
cap which balancetable
if _rc ssc install balancetable, replace
cap noisily balancetable (mean if all==1) (mean if treatment==1) (mean if treatment==2) (mean if treatment==3) (mean if treatment==4) (diff treat_2 if treatment!=3&treatment!=4 ) (diff treat_3 if treatment!=2&treatment!=4) (diff treat_4 if treatment!=2&treatment!=3) $depvarlist using "$working_ANALYSIS/results/si/tables/balance_table.xls", replace format(%9.2fc) varlabels vce(robust) ctitles("All(`=_N')" "T1" "T2" "T3" "T4") pvalues
restore

*Below is Wilcoxon test for differences in treatmnets from T1 for all variables in depvarlist (control variables) /// I do this Wilcoxon ranksum test separately because I can't run it inside balancetable command. Balance table has columns with difference in means (ttest as far as I understood), but it's preferrable to use Wilcoxon test because it doesn't assume normal distribution of data as ttest does. However, as far I see, there is no difference in results between Wilcoxon and ttest.

cap restore
preserve
duplicates drop unique_id, force

foreach var of global depvarlist {
	ranksum `var' if treatment<3, exact by(treat_2)
	gen p_`var'_2 = r(p) 
	egen signif_level_`var'_2 = cut(p_`var'_2), at(0.001 0.05 0.1) label
	
}

foreach var of global depvarlist {	
	ranksum `var' if treatment!=2&treatment!=4, exact by(treat_3)
	gen p_`var'_3 = r(p)
	egen signif_level_`var'_3 = cut(p_`var'_3), at(0.001 0.05 0.1) label
}

foreach var of global depvarlist {	
	ranksum `var' if treatment!=2&treatment!=3, exact by(treat_4)
	gen p_`var'_4 = r(p)
	egen signif_level_`var'_4 = cut(p_`var'_4), at(0.001 0.05 0.1) label
}
restore

*****************
* Table S3 Panel A (Quarto SI) -- .tex fragment, same estimates as the
* balancetable command above (same $depvarlist, Fixed=T1 omitted arm).
* balancetable only writes .xls, so this is an estpost/esttab rewrite of the
* same comparison for the LaTeX pipeline. Columns: full sample, T1-T4 means,
* then T2-T1 / T3-T1 / T4-T1 differences with p-values.
*****************
cap restore
preserve
duplicates drop unique_id, force

gen byte is_fixed = (treatment == 1)

eststo clear
quietly estpost summarize $depvarlist
eststo bal_all
forvalues t = 1/4 {
    quietly estpost summarize $depvarlist if treatment == `t'
    eststo bal_t`t'
}
* estpost ttest, by(): diff = mean(byvar==0) - mean(byvar==1), confirmed
* empirically against the per-arm means above (e.g. HH size: T1=3.74,
* T3=3.12, so the printed T3-T1 column should read 3.12-3.74=-0.62; the
* posted b is indeed -0.62, matching. Before this fix the ttest direction
* was reversed, so is_fixed==1 for Fixed, so by(is_fixed) with 0=armX,
* 1=Fixed gives diff = armX - Fixed, the direction the SI note promises.
quietly estpost ttest $depvarlist if inlist(treatment, 1, 2), by(is_fixed)
eststo bal_d2
quietly estpost ttest $depvarlist if inlist(treatment, 1, 3), by(is_fixed)
eststo bal_d3
quietly estpost ttest $depvarlist if inlist(treatment, 1, 4), by(is_fixed)
eststo bal_d4

esttab bal_all bal_t1 bal_t2 bal_t3 bal_t4 bal_d2 bal_d3 bal_d4 ///
    using "`TEX'/balance_table.tex", booktabs fragment ///
    cells("mean(pattern(1 1 1 1 1 0 0 0) fmt(%9.2f)) b(pattern(0 0 0 0 0 1 1 1) fmt(%9.2f) star) p(pattern(0 0 0 0 0 1 1 1) fmt(%9.3f) par)") ///
    label nogaps ///
    mtitles("All" "{it:Fixed} (T1)" "{it:Constrained} (T2)" "{it:Flexible} (T3)" "{it:Open} (T4)" "T2$-$T1" "T3$-$T1" "T4$-$T1") ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    nonotes replace
di _n(2) "Balance table (tex fragment) written to: $working_ANALYSIS/results/si/tables/tex/balance_table.tex"
restore

*******************************
***Supplem. Table 8 - DESTRUCTIVE BEHAVIOR *** AKA *** Parallel trends test for Phase 2
*******************************

* 1. Round-by-round trajectories by treatment for the three main outcomes
*    (combined into a single SI figure: figureS_outcomes_over_rounds)

* --- Panel A: Destructive extraction over 18 rounds ---
cap restore
preserve
collapse (mean) destructive_choice100, by(treatment round_number)
twoway (line destructive_choice100 round_number if treatment==1, lp(solid)     recast(connected) lcolor("$c_T1_text") mcolor("$c_T1_text") msymbol(T)) ///
       (line destructive_choice100 round_number if treatment==2, lp(dash)      recast(connected) lcolor("$c_T2_text") mcolor("$c_T2_text") msymbol(S)) ///
       (line destructive_choice100 round_number if treatment==3, lp(shortdash) recast(connected) lcolor("$c_T3_text") mcolor("$c_T3_text") msymbol(D)) ///
       (line destructive_choice100 round_number if treatment==4, lp(longdash)  recast(connected) lcolor("$c_T4_text") mcolor("$c_T4_text") msymbol(O)), ///
       title("{bf:A} Destructive extraction rate", size(11pt)) ///
       legend(off) ///
       ytitle("Share of cases", size(9pt)) xtitle("Round number", size(9pt)) ///
       xla(1(1)18, nogrid labsize(8pt)) ///
       ylabel(0 "0%" 5 "5%" 10 "10%" 15 "15%" 20 "20%", nogrid labsize(8pt)) ///
       xline(6.5 12.5, lstyle(reference)) ///
       graphregion(margin(zero))
gr save "$working_ANALYSIS/results/intermediate/_traj_noncomp.gph", replace
restore

* --- Panel B: Deterioration probability over 18 rounds ---
cap restore
preserve
collapse (mean) prob_low100, by(treatment round_number)
twoway (line prob_low100 round_number if treatment==1, lp(solid)     recast(connected) lcolor("$c_T1_text") mcolor("$c_T1_text") msymbol(T)) ///
       (line prob_low100 round_number if treatment==2, lp(dash)      recast(connected) lcolor("$c_T2_text") mcolor("$c_T2_text") msymbol(S)) ///
       (line prob_low100 round_number if treatment==3, lp(shortdash) recast(connected) lcolor("$c_T3_text") mcolor("$c_T3_text") msymbol(D)) ///
       (line prob_low100 round_number if treatment==4, lp(longdash)  recast(connected) lcolor("$c_T4_text") mcolor("$c_T4_text") msymbol(O)), ///
       title("{bf:B} Deterioration Probability", size(11pt)) ///
       legend(off) ///
       ytitle("Probability of stock collapse", size(9pt)) xtitle("Round number", size(9pt)) ///
       xla(1(1)18, nogrid labsize(8pt)) ///
       ylabel(0 "0%" 20 "20%" 40 "40%" 60 "60%", nogrid labsize(8pt)) ///
       xline(6.5 12.5, lstyle(reference)) ///
       graphregion(margin(zero))
gr save "$working_ANALYSIS/results/intermediate/_traj_prob.gph", replace
restore

* --- Panel C: High-resource state over 18 rounds ---
cap restore
preserve
collapse (mean) high_state100, by(treatment round_number)
twoway (line high_state100 round_number if treatment==1, lp(solid)     recast(connected) lcolor("$c_T1_text") mcolor("$c_T1_text") msymbol(T)) ///
       (line high_state100 round_number if treatment==2, lp(dash)      recast(connected) lcolor("$c_T2_text") mcolor("$c_T2_text") msymbol(S)) ///
       (line high_state100 round_number if treatment==3, lp(shortdash) recast(connected) lcolor("$c_T3_text") mcolor("$c_T3_text") msymbol(D)) ///
       (line high_state100 round_number if treatment==4, lp(longdash)  recast(connected) lcolor("$c_T4_text") mcolor("$c_T4_text") msymbol(O)), ///
       title("{bf:C} High Resource State", size(11pt)) ///
       legend(on order(1 "{it:Fixed} (T1)" 2 "{it:Constrained} (T2)" 3 "{it:Flexible} (T3)" 4 "{it:Open} (T4)") rows(1) pos(6) ring(1) size(9pt)) ///
       ytitle("Share of groups", size(9pt)) xtitle("Round number", size(9pt)) ///
       xla(1(1)18, nogrid labsize(8pt)) ///
       ylabel(0 "0%" 20 "20%" 40 "40%" 60 "60%" 80 "80%" 100 "100%", nogrid labsize(8pt)) ///
       xline(6.5 12.5, lstyle(reference)) ///
       graphregion(margin(zero))
gr save "$working_ANALYSIS/results/intermediate/_traj_state.gph", replace
restore

* --- Combine 3 panels (single legend at bottom from Panel C) ---
grc1leg2 "$working_ANALYSIS/results/intermediate/_traj_noncomp.gph" ///
                    "$working_ANALYSIS/results/intermediate/_traj_prob.gph" ///
                    "$working_ANALYSIS/results/intermediate/_traj_state.gph", ///
            rows(3) xsize(7) ysize(8) ///
            legendfrom("$working_ANALYSIS/results/intermediate/_traj_state.gph") ///
            name(g_outcomes_rounds, replace)
gr save   g_outcomes_rounds "$working_ANALYSIS/results/intermediate/figureS_outcomes_over_rounds.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_outcomes_over_rounds.png", name(g_outcomes_rounds) replace width(2400)



*===========================================================================
* Fig. S7: Round-by-round trajectories of the two component decisions.
*   Panel A: share entering the protected spawning area (_pl_area_choice).
*   Panel B: share using intensive (destructive) methods (_pl_effort_choice).
*   Treatments overlaid as lines; phase boundaries marked.
* Fig. S8: Composition of destructive extraction, by treatment x phase.
*   Four-category partition: Compliant / Methods only / Area only / Both.
*   Compliant excluded from the bar; bars sum to 100% within each cell.
*===========================================================================

* Component-share variables for the trajectory figure.
cap drop area100
cap drop methods100
gen byte area100    = _pl_area_choice   * 100
gen byte methods100 = _pl_effort_choice * 100
label var area100    "Spawning area entry (%)"
label var methods100 "Intensive methods (%)"

* Joint partition variable for the composition figure.
cap drop choice4
gen byte choice4 = .
replace choice4 = 1 if _pl_area_choice == 0 & _pl_effort_choice == 0
replace choice4 = 2 if _pl_area_choice == 0 & _pl_effort_choice == 1
replace choice4 = 3 if _pl_area_choice == 1 & _pl_effort_choice == 0
replace choice4 = 4 if _pl_area_choice == 1 & _pl_effort_choice == 1
label define choice4_lbl 1 "Compliant" 2 "Methods only" 3 "Area only" 4 "Both", replace
label values choice4 choice4_lbl
label var choice4 "Joint area-method choice"

* --- Fig. S7: two-panel trajectories (area + methods) by treatment. ---
cap restore
preserve
collapse (mean) area100 methods100, by(treatment round_number)

twoway (line area100 round_number if treatment==1, lp(solid)     recast(connected) lcolor("$c_T1_text") mcolor("$c_T1_text") msymbol(T)) ///
       (line area100 round_number if treatment==2, lp(dash)      recast(connected) lcolor("$c_T2_text") mcolor("$c_T2_text") msymbol(S)) ///
       (line area100 round_number if treatment==3, lp(shortdash) recast(connected) lcolor("$c_T3_text") mcolor("$c_T3_text") msymbol(D)) ///
       (line area100 round_number if treatment==4, lp(longdash)  recast(connected) lcolor("$c_T4_text") mcolor("$c_T4_text") msymbol(O)), ///
       title("{bf:A} Spawning area entry", size(11pt)) ///
       legend(off) ///
       ytitle("Share of fisher-rounds", size(9pt)) xtitle("Round", size(9pt)) ///
       xla(1(1)18, nogrid labsize(8pt)) ///
       ylabel(0 "0%" 5 "5%" 10 "10%" 15 "15%", nogrid labsize(8pt)) ///
       xline(6.5 12.5, lpattern(dash) lcolor(gs10)) ///
       graphregion(margin(zero)) name(_traj_area, replace)
gr save "$working_ANALYSIS/results/intermediate/_traj_area.gph", replace

twoway (line methods100 round_number if treatment==1, lp(solid)     recast(connected) lcolor("$c_T1_text") mcolor("$c_T1_text") msymbol(T)) ///
       (line methods100 round_number if treatment==2, lp(dash)      recast(connected) lcolor("$c_T2_text") mcolor("$c_T2_text") msymbol(S)) ///
       (line methods100 round_number if treatment==3, lp(shortdash) recast(connected) lcolor("$c_T3_text") mcolor("$c_T3_text") msymbol(D)) ///
       (line methods100 round_number if treatment==4, lp(longdash)  recast(connected) lcolor("$c_T4_text") mcolor("$c_T4_text") msymbol(O)), ///
       title("{bf:B} Intensive (destructive) methods", size(11pt)) ///
       legend(on order(1 "{it:Fixed} (T1)" 2 "{it:Constrained} (T2)" 3 "{it:Flexible} (T3)" 4 "{it:Open} (T4)") rows(1) pos(6) size(9pt)) ///
       ytitle("Share of fisher-rounds", size(9pt)) xtitle("Round", size(9pt)) ///
       xla(1(1)18, nogrid labsize(8pt)) ///
       ylabel(0 "0%" 5 "5%" 10 "10%" 15 "15%", nogrid labsize(8pt)) ///
       xline(6.5 12.5, lpattern(dash) lcolor(gs10)) ///
       graphregion(margin(zero)) name(_traj_methods, replace)
gr save "$working_ANALYSIS/results/intermediate/_traj_methods.gph", replace

grc1leg2 "$working_ANALYSIS/results/intermediate/_traj_area.gph" ///
                    "$working_ANALYSIS/results/intermediate/_traj_methods.gph", ///
            rows(1) xsize(9) ysize(4) ///
            legendfrom("$working_ANALYSIS/results/intermediate/_traj_methods.gph") ///
            name(g_area_methods_traj, replace)
gr save   g_area_methods_traj "$working_ANALYSIS/results/intermediate/figureS7_area_methods_traj.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_area_methods_over_rounds.png", name(g_area_methods_traj) replace width(2400)
restore

* --- Composition of destructive extraction, by treatment x phase. ---
*     Each bar sums to 100% of non-compliers in its cell.
*     n_NC (count of non-compliant fisher-rounds) shown in each row label.
*     Severity-ramp colors: yellow -> orange -> red.
cap restore
preserve
gen byte _is_nc      = (choice4 > 1)
gen byte _is_methods = (choice4 == 2)
gen byte _is_area    = (choice4 == 3)
gen byte _is_both    = (choice4 == 4)

collapse (sum) _is_methods _is_area _is_both _is_nc, by(period treatment)

gen pct_methods = _is_methods / _is_nc * 100
gen pct_area    = _is_area    / _is_nc * 100
gen pct_both    = _is_both    / _is_nc * 100

local trt_names    `" "Fixed" "Constrained" "Flexible" "Open" "'
local phase_titles `" "Phase 1: Baseline" "Phase 2: Governance" "Phase 3: Climate shock" "'

forvalues p = 1/3 {
    cap label drop lbl_p`p'
    forvalues t = 1/4 {
        local nm : word `t' of `trt_names'
        qui sum _is_nc if treatment == `t' & period == `p', mean
        local nv = r(mean)
        label define lbl_p`p' `t' `"`nm' (n=`nv')"', modify
    }
    cap drop trt_lbl_p`p'
    gen trt_lbl_p`p' = treatment if period == `p'
    label values trt_lbl_p`p' lbl_p`p'

    local ttl : word `p' of `phase_titles'

    if `p' == 3 {
        * Use label() rather than order(). grc1leg2 refuses a legend whose keys
        * were suppressed or reordered by legend(order()) ("too few keys"), and
        * grc1leg 1.0.5 hit the same structure but failed silently. label()
        * renames all three keys without dropping any, so the combined legend
        * can be rebuilt. Key order is the varlist order: methods, area, both.
        local legopt `"legend(on label(1 "Methods only") label(2 "Area only") label(3 "Both") rows(1) pos(6) size(9pt))"'
    }
    else {
        local legopt "legend(off)"
    }

    graph hbar (sum) pct_methods pct_area pct_both if period == `p', ///
        over(trt_lbl_p`p', label(labsize(8pt))) ///
        stack ///
        bar(1, color("255 215 0")) ///
        bar(2, color("255 140 0")) ///
        bar(3, color("178 34 34")) ///
        blabel(bar, format(%2.0f) position(center) color(white) size(8pt)) ///
        `legopt' ///
        ytitle("Composition of destructive extraction (%)", size(9pt)) ///
        ylabel(0(25)100, nogrid labsize(8pt)) ///
        title("`ttl'", size(11pt)) ///
        graphregion(margin(zero)) name(_choice4_p`p', replace)
    gr save "$working_ANALYSIS/results/intermediate/_choice4_p`p'.gph", replace
}

* Plain -graph combine-, NOT grc1leg/grc1leg2.
*
* These panels are stacked -graph hbar-. Neither common-legend package can
* handle a bar graph's legend: grc1leg 1.0.5 failed silently, produced no
* graph, and the bare -gr export- that followed then wrote the PREVIOUS figure
* to this filename (this is how fig_choice4_byphase and other bar figures
* fig_punishment_descriptive and fig_rule_adaptation_by_panel came to be
* byte-identical copies of other figures in the 2026-09-08 build).
* grc1leg2 2.26 fails loudly on the same input: it cannot classify a bar
* graph's legend object, so it hits its -badlegend- trap ("too few keys").
* Only panel 3 carries a legend, so -graph combine- yields exactly one legend
* and needs no extraction step.
graph combine "$working_ANALYSIS/results/intermediate/_choice4_p1.gph" ///
                    "$working_ANALYSIS/results/intermediate/_choice4_p2.gph" ///
                    "$working_ANALYSIS/results/intermediate/_choice4_p3.gph", ///
            rows(1) xsize(11) ysize(4) ///
            name(g_choice4_bar, replace)
gr save   g_choice4_bar "$working_ANALYSIS/results/intermediate/figureS7b_choice4_bar.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_choice4_byphase.png", name(g_choice4_bar) replace width(2400)
restore

* --- Fig. S1 (renumbered): game earnings by treatment x phase ---
* Strip plot showing distribution of per-phase earnings across players, by treatment.
* Variables: P1_pl_total_payoff, P2_pl_total_payoff, P3_pl_total_payoff (PHP).
cap ssc install stripplot, replace

cap restore
preserve
use "$working_ANALYSIS/processed/fishery_game_wide.dta", clear

* Reshape phase-payoff variables to long
keep unique_id treatment P1_pl_total_payoff P2_pl_total_payoff P3_pl_total_payoff
rename P1_pl_total_payoff phase_payoff1
rename P2_pl_total_payoff phase_payoff2
rename P3_pl_total_payoff phase_payoff3
reshape long phase_payoff, i(unique_id) j(phase)
label define phase_lbl 1 "Phase 1 (baseline)" 2 "Phase 2 (governance)" 3 "Phase 3 (climate shock)", replace
label values phase phase_lbl

* Canonical treatment labels (T1=Fixed ... T4=Open) -- re-apply inline because
* the value label sometimes does not survive the keep + reshape above.
label define treat_lbl 1 "{it:Fixed}" 2 "{it:Constrained}" 3 "{it:Flexible}" 4 "{it:Open}", replace
label values treatment treat_lbl

stripplot phase_payoff if !missing(phase_payoff, treatment, phase), ///
    over(treatment) by(phase, cols(3) compact note("") title("") imargin(small)) ///
    vertical jitter(3) ///
    msymbol(oh) msize(0.9) mcolor(navy) ///
    box(lwidth(thin) blcolor(black) bfcolor(none) barwidth(0.45)) ///
    yla(100(50)400, nogrid labsize(8pt)) ///
    ytitle("Per-phase earnings (PHP)", size(9pt)) ///
    xla(, labsize(9pt)) xtitle("") ///
    subtitle(, size(10pt) margin(small) bcolor(none)) ///
    xsize(7) ysize(4) ///
    graphregion(margin(small) color(white))

gr save   "$working_ANALYSIS/results/intermediate/figureS_game_earnings.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_game_earnings_by_phase.png", replace width(2400)
restore

*===========================================================================
* SI Table S14: treatment effects on perceived autonomy, social cohesion and
* governance quality (alpha-averaged composites).
*===========================================================================

cap restore
preserve
keep if round_number == 1
duplicates drop unique_id, force

* --- Social Cohesion: 5-item alpha-averaged composite (alpha ≈ 0.72) ---
cap drop social_cohesion
alpha exp_cdp1 exp_cdp5 exp_cdp6 exp_cdp10 exp_cdp14, gen(social_cohesion) item
local alpha_sc : di %4.2f r(alpha)
di "Cronbach's alpha — Social Cohesion: `alpha_sc'"
lab var social_cohesion "Social Cohesion (perceived)"

* --- Governance Quality: 5-item alpha-averaged composite (alpha ≈ 0.80) ---
* Excluded by design (see SI S3.8 for rationale):
*   cdp13 ("impartial mediator") -- no third-party arbiter exists in any treatment
*   cdp17 ("leader had enough power") -- leader role endogenous to treatment
*   cdp16r ("excessive external regulation") -- measures perceived regulatory
*           burden, not internal governance quality; does not behave as a
*           manipulation check (corr with cdp18 = -0.18; 2-item alpha = 0.28).
cap drop governance_quality
alpha exp_cdp7 exp_cdp8 exp_cdp9 exp_cdp11 exp_cdp15, gen(governance_quality) item
local alpha_gq : di %4.2f r(alpha)
di "Cronbach's alpha — Governance Quality: `alpha_gq'"
lab var governance_quality "Governance Quality (perceived)"

* --- Standardize to z-scores ---
foreach var of varlist exp_cdp18 social_cohesion governance_quality {
    qui sum `var'
    cap drop z_`var'
    gen z_`var' = (`var' - r(mean)) / r(sd)
}
lab var z_exp_cdp18          "Autonomy (z-score)"
lab var z_social_cohesion    "Social Cohesion (perceived) (z-score)"
lab var z_governance_quality "Governance Quality (perceived) (z-score)"

* --- Cleaner display labels for control rows in Table S28 ---
lab var age              "Age in years"
lab var gender           "Female"
lab var married          "Married"
lab var only_elementary  "Only elementary education"
lab var hh_size          "HH size"
lab var ymonth           "HH income in PHP"

* --- Regressions: Autonomy, Social Cohesion, Governance Quality ---
* Six-column layout: each outcome reported without (cols 1, 3, 5) and with
* (cols 2, 4, 6) enumerator (assist) fixed effects so readers can see that
* between-RA variation in question delivery does not move the treatment
* coefficients.
eststo clear
eststo m_aut:    reg exp_cdp18            i.treatment $controls,           cluster(group_id)
estadd scalar R2  = e(r2)
estadd local FE   "No"
eststo m_aut_fe: reg exp_cdp18            i.treatment $controls i.assist,  cluster(group_id)
estadd scalar R2  = e(r2)
estadd local FE   "Yes"
eststo m_sc:     reg social_cohesion      i.treatment $controls,           cluster(group_id)
estadd scalar R2  = e(r2)
estadd local FE   "No"
eststo m_sc_fe:  reg social_cohesion      i.treatment $controls i.assist,  cluster(group_id)
estadd scalar R2  = e(r2)
estadd local FE   "Yes"
eststo m_gq:     reg governance_quality    i.treatment $controls,          cluster(group_id)
estadd scalar R2  = e(r2)
estadd local FE   "No"
eststo m_gq_fe:  reg governance_quality    i.treatment $controls i.assist, cluster(group_id)
estadd scalar R2  = e(r2)
estadd local FE   "Yes"

* ---------------------------------------------------------------------------
* Figure data: treatment effects on the perception outcomes.
*
* These are causal. The regressor is the randomly assigned arm (group level,
* stratified by village), so each coefficient is an ATE versus Fixed. The
* outcomes are measured post-treatment, which is fine for outcomes but means
* they must never be used as mediators for the behavioural result.
*
* All three outcomes are exported even though the main figure plots two. The
* figure shows perceived autonomy and social cohesion because those are the
* benefits the bottom-up co-management literature claims; governance quality is
* reported in the SI so the selection is visible rather than silent.
* ---------------------------------------------------------------------------
* NO preserve here. This block already runs inside the preserve/restore that
* wraps the perception regressions, and a nested preserve aborts with r(621).
* Loading the postfile below replaces the data in memory, which is harmless:
* esttab above works from stored estimates, and the outer restore puts the
* analysis data back.
tempname PF
tempfile PERCEP
postfile `PF' str24 outcome str14 arm double b se ll ul pval using `PERCEP', replace
foreach spec in aut sc gq {
    if "`spec'" == "aut" local oname "Perceived autonomy"
    if "`spec'" == "sc"  local oname "Social cohesion"
    if "`spec'" == "gq"  local oname "Governance quality"
    est restore m_`spec'
    forvalues t = 2/4 {
        if `t' == 2 local aname "Constrained"
        if `t' == 3 local aname "Flexible"
        if `t' == 4 local aname "Open"
        local b  = _b[`t'.treatment]
        local se = _se[`t'.treatment]
        local df = e(df_r)
        local tc = invttail(`df', 0.025)
        local p  = 2 * ttail(`df', abs(`b'/`se'))
        post `PF' ("`oname'") ("`aname'") (`b') (`se') ///
                  (`b' - `tc'*`se') (`b' + `tc'*`se') (`p')
    }
}
postclose `PF'
use `PERCEP', clear
export delimited using "$working_ANALYSIS/results/figdata/figdata_perceptions.csv", replace
di _n "wrote figdata_perceptions.csv (" _N " rows: 3 outcomes x 3 arms)"
list outcome arm b ll ul pval, noobs sepby(outcome)

esttab m_aut m_aut_fe m_sc m_sc_fe m_gq m_gq_fe ///
    using "`TEX'/cdp_treatment_effects.tex", booktabs fragment ///
    keep(2.treatment 3.treatment 4.treatment $controls _cons) ///
    nogaps label se(%4.2f) b(%4.2f) ///
    stats(FE N N_clust R2, labels("Enumerator FE" "N" "Clusters" "R-squared") fmt(%s %4.0f %4.0f %4.2f)) ///
    star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Autonomy" "Autonomy w/ FE" "Cohesion" "Cohesion w/ FE" "Gov. Quality" "Gov. Quality w/ FE") ///
    varlabels(_cons "Constant") ///
    nonotes replace

restore



*===========================================================================
* SI FIGURES (migrated from 04_main_analysis.do, 2026-05-07)
* All blocks below were originally in 04 but produce SI artefacts only;
* moving them here keeps 04 focused on main paper outputs (Figs 2-7).
*===========================================================================

*--------------------------------------------------------------------------
* SI Table -- survey_enforcement_predictors.rtf
* OLS of monthly enforcement participation (f7enf, days/year) on trust,
* MPA maturity, rule involvement and rule compliance. Cluster SE by village.
* Same regression feeds the marginsplot for Fig 3 in 04.
*--------------------------------------------------------------------------
cap restore
preserve
use "$working_ANALYSIS/processed/panel_clean.dta", clear
* Collapse to village-year (matching 04's longitudinal-panel collapse) so
* the SE matches the published Fig 3 marginsplot.
collapse (mean) f7enf trust_norm years_since_mpa rule_involvement rule_compliance, by(village_id year)

* Match 04_main_analysis.do scaling: rule_involvement is a 0-1 share at the
* village-year level after collapse; multiply by 100 so the regression
* coefficient is per percentage point (consistent with main-paper Fig. 3
* x-axis 0-100 and the SI body text "Rule involvement (0-100)").
replace rule_involvement = 100 * rule_involvement

* Variable labels for the table (esttab uses these in place of var names).
lab var trust_norm        "Trust in peers (60-100)"
lab var years_since_mpa   "MPA maturity (1-26)"
lab var rule_involvement  "Rule involvement (0-100)"
lab var rule_compliance   "Rule compliance (0-100)"
lab var f7enf             "Enforcement participation (days/year)"

eststo governance_enforcement: reg f7enf trust_norm years_since_mpa rule_involvement rule_compliance, vce(cluster village_id)
estadd scalar R2 = e(r2)
estadd scalar N_clusters = e(N_clust)

esttab governance_enforcement using "`TEX'/survey_enforcement_predictors.tex", booktabs fragment nogaps label se(%4.2f) b(%4.2f) stats(N N_clusters R2, labels("N (village-year)" "Villages" "R-squared") fmt(%4.0f %4.0f %4.2f)) star(* 0.10 ** 0.05 *** 0.01) varlabels(_cons "Constant") nonotes replace
restore

*--------------------------------------------------------------------------
* SI Figure -- fig_rule_adaptation_by_panel.png
* Operational vs constitutional rule changes and group discussion over rounds.
*--------------------------------------------------------------------------
cap restore
* EXTRA/ How often did they choose to change operational and constitutional rules over all rounds by treatments:

*operational
cap restore
preserve
collapse (mean)  _gr_oper_rule_voting _gr_cons_rule_voting _gr_discussion_voting, by(treatment round_number)

twoway (line _gr_cons_rule_voting round_number if treatment==1, lp(solid) recast(connected) msymbol(T)) ///
	(line _gr_cons_rule_voting round_number if treatment==2, lp(dash) recast(connected) msymbol(S)) ///
	(line _gr_cons_rule_voting round_number if treatment==3, lp(shortdash) recast(connected) msymbol(D)) ///
	(line _gr_cons_rule_voting round_number if treatment==4, lp(longdash) recast(connected) msymbol(O)) if round_number>6, title("{bf: A} Constitutional rule changes")  leg(on order(1 "{it:Fixed}" 2 "{it:Constrained}" 3 "{it:Flexible}" 4 "{it:Open}") size(small) rows(1)) ytitle("Share (in %)") xtitle("Round number")xla(7(1)18, nogrid) ylabel(0 "0%" 0.05 "5%" 0.1 "10%" 0.15 "20%", nogrid) 
gr save  "$working_ANALYSIS/results/intermediate/suppl_suppl_figureS5_rule_adaptation_a.gph", replace


twoway (line _gr_oper_rule_voting round_number if treatment==1, lp(solid) recast(connected) msymbol(T)) ///
	(line _gr_oper_rule_voting round_number if treatment==2, lp(dash) recast(connected) msymbol(S)) ///
	(line _gr_oper_rule_voting round_number if treatment==3, lp(shortdash) recast(connected) msymbol(D)) ///
	(line _gr_oper_rule_voting round_number if treatment==4, lp(longdash) recast(connected) msymbol(O)) if round_number>6, title("{bf: B} Operational rule changes")  leg(on order(1 "{it:Fixed}" 2 "{it:Constrained}" 3 "{it:Flexible}" 4 "{it:Open}") size(small) rows(3)) ytitle("Share (in %)") xtitle("Round number") xla(7(1)18, nogrid) ylabel(0 "0%" 0.05 "5%" 0.1 "10%" 0.15 "20%", nogrid)  
gr save  "$working_ANALYSIS/results/intermediate/suppl_suppl_figureS5_rule_adaptation_b.gph", replace


twoway (line _gr_discussion_voting round_number if treatment==1, lp(solid) recast(connected) msymbol(T)) ///
	(line _gr_discussion_voting round_number if treatment==2, lp(dash) recast(connected) msymbol(S)) ///
	(line _gr_discussion_voting round_number if treatment==3, lp(shortdash) recast(connected) msymbol(D)) ///
	(line _gr_discussion_voting round_number if treatment==4, lp(longdash) recast(connected) msymbol(O)) if round_number>6, title("{bf: C} Group discussion")  leg(on order(1 "{it:Fixed}" 2 "{it:Constrained}" 3 "{it:Flexible}" 4 "{it:Open}") size(small) rows(3)) ytitle("Share (in %)") xtitle("Round number") xla(7(1)18, nogrid) ylabel(0 "0%" 0.05 "5%" 0.1 "10%" 0.15 "20%", nogrid) 
gr save  "$working_ANALYSIS/results/intermediate/suppl_suppl_figureS5_rule_adaptation_c.gph", replace

restore

*combine graphs
grc1leg2  "$working_ANALYSIS/results/intermediate/suppl_suppl_figureS5_rule_adaptation_a" "$working_ANALYSIS/results/intermediate/suppl_suppl_figureS5_rule_adaptation_b" "$working_ANALYSIS/results/intermediate/suppl_suppl_figureS5_rule_adaptation_c", xsize(4) ysize(3) cols(2)  legendfrom("$working_ANALYSIS/results/intermediate/suppl_suppl_figureS5_rule_adaptation_a") name(g_rule_adaptation, replace)
gr save  g_rule_adaptation "$working_ANALYSIS/results/intermediate/suppl_suppl_figureS5_rule_adaptation_combined.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_rule_adaptation_by_panel.png", name(g_rule_adaptation) replace width(3165)
*--------------------------------------------------------------------------
* SI Figure -- fig_punishment_descriptive.png
* 2-panel descriptive: monetary punishment + thumbs-down signals per round, by treatment.
*--------------------------------------------------------------------------
cap restore
use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village=="Batonan-Sur"
***********************

*PUNISHMENT — descriptive only (formal regression dropped 2026-05-07)
* `any_punishment` and `n_punish` are now created in 03_merge_reshape.do.
tab n_punish if round_number==1
* 88% of players never punished, 7% punished once, 7 players punished more than 10 times
bys group_id: tab n_punish if treatment==2
bys treatment: tab n_punish


*--------------------------------------------------------------------------
* Suppl. Fig. (punishment) — 2-panel descriptive figure showing how rarely
* the formal punishment channels were used at the individual level.
* Substantive message: a small minority of players engaged each channel in
* any given round, with no systematic differences across treatments or phases.
*
* Plotting share-of-players (not totals) so the y-axis matches an individual
* outcome reading: "what fraction of fishers used this channel this round?"
* Panel A: share who paid any monetary punishment (>0 PHP).
* Panel B: share who sent any thumbs-down signal.
*--------------------------------------------------------------------------
cap restore
preserve

* Player-round binary indicators
* `any_punishment` (monetary) is created in 03_merge_reshape.do.
gen any_smiley = _pl_sum_smiley_sent > 0 if !missing(_pl_sum_smiley_sent)
lab var any_smiley "Any thumbs-down signal sent this round"

collapse (mean) any_punishment any_smiley, by(treatment round_number)

* Convert to percent (0-100) so axis reads as % of fishers
replace any_punishment = 100 * any_punishment
replace any_smiley     = 100 * any_smiley

* Panel A — Share of fishers who paid any monetary punishment, by round x treatment
twoway (line any_punishment round_number if treatment==1, lp(solid)     recast(connected) msymbol(T) lcolor("$c_T1_text") mcolor("$c_T1_text")) ///
       (line any_punishment round_number if treatment==2, lp(dash)      recast(connected) msymbol(S) lcolor("$c_T2_text") mcolor("$c_T2_text")) ///
       (line any_punishment round_number if treatment==3, lp(shortdash) recast(connected) msymbol(D) lcolor("$c_T3_text") mcolor("$c_T3_text")) ///
       (line any_punishment round_number if treatment==4, lp(longdash)  recast(connected) msymbol(O) lcolor("$c_T4_text") mcolor("$c_T4_text")), ///
    title("{bf:A} Share of fishers who paid to punish", size(11pt)) ///
    leg(on order(1 "{it:Fixed}" 2 "{it:Constrained}" 3 "{it:Flexible}" 4 "{it:Open}") size(9pt) rows(1)) ///
    ytitle("Share of fishers (%)", size(9pt)) ///
    xtitle("Round number", size(9pt)) ///
    xla(1(1)18, nogrid labsize(8pt)) yla(0(2)10, nogrid labsize(8pt)) ///
    xline(6.5 12.5, lstyle(reference)) ///
    xsize(3) ysize(2) ///
    graphregion(color(white)) plotregion(style(none))
gr save "$working_ANALYSIS/results/intermediate/punish_invest.gph", replace

* Panel B — Share of fishers who sent any thumbs-down signal, by round x treatment
twoway (line any_smiley round_number if treatment==1, lp(solid)     recast(connected) msymbol(T) lcolor("$c_T1_text") mcolor("$c_T1_text")) ///
       (line any_smiley round_number if treatment==2, lp(dash)      recast(connected) msymbol(S) lcolor("$c_T2_text") mcolor("$c_T2_text")) ///
       (line any_smiley round_number if treatment==3, lp(shortdash) recast(connected) msymbol(D) lcolor("$c_T3_text") mcolor("$c_T3_text")) ///
       (line any_smiley round_number if treatment==4, lp(longdash)  recast(connected) msymbol(O) lcolor("$c_T4_text") mcolor("$c_T4_text")), ///
    title("{bf:B} Share of fishers who sent a thumbs-down signal", size(11pt)) ///
    leg(on order(1 "{it:Fixed}" 2 "{it:Constrained}" 3 "{it:Flexible}" 4 "{it:Open}") size(9pt) rows(1)) ///
    ytitle("Share of fishers (%)", size(9pt)) ///
    xtitle("Round number", size(9pt)) ///
    xla(1(1)18, nogrid labsize(8pt)) yla(0(2)10, nogrid labsize(8pt)) ///
    xline(6.5 12.5, lstyle(reference)) ///
    xsize(3) ysize(2) ///
    graphregion(color(white)) plotregion(style(none))
gr save "$working_ANALYSIS/results/intermediate/punish_smileys.gph", replace
restore

grc1leg2 ///
    "$working_ANALYSIS/results/intermediate/punish_invest" ///
    "$working_ANALYSIS/results/intermediate/punish_smileys", ///
    xsize(6) ysize(2.5) rows(1) ///
    legendfrom("$working_ANALYSIS/results/intermediate/punish_invest") ///
    name(g_punish_descriptive, replace)
gr save  g_punish_descriptive "$working_ANALYSIS/results/intermediate/fig_punishment_descriptive.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_punishment_descriptive.png", name(g_punish_descriptive) replace width(3165)


*--------------------------------------------------------------------------
* SI Figure -- fig_problems_fisheries.png
* Strip plot: 7 perceived problem items by MPA status (post-experiment survey).
*--------------------------------------------------------------------------
*===========================================================================
* EXPERIMENT — GAME WIDE FORMAT — Suppl. figure on perceived problems related to fisheries (post-experiment survey items only).
*===========================================================================

**	The psychological impact of institutional design choice
use "$working_ANALYSIS/processed/fishery_game_wide.dta", clear

* Derived variables (married, only_elementary, exp_cdp16r) and the canonical
* treat_lbl now live in 03_merge_reshape.do.
global controls age gender married only_elementary hh_size ymonth

*problems related to fisheries — strip plot with box overlay (replaces bar-of-means)
sum f5corr f5law f5monits f5zone f5org f5rules f5togh
lab def mpa1 0 "No MPA" 1 "MPA", replace
lab value mpa mpa1

cap which catplot
if _rc cap ssc install catplot, replace

cap restore
preserve
rename f5corr  prob1
rename f5law   prob2
rename f5monits prob3
rename f5zone  prob4
rename f5org   prob5
rename f5rules prob6
rename f5togh  prob7

* Reduce to one obs per participant before reshape (these are survey items, not panel)
duplicates drop unique_id, force
reshape long prob, i(unique_id) j(prob_lab)

* Distinct labels for f5law and f5rules (see codebook)
lab def prob_lab1 1 "Corruption" 2 "Law enforcement" 3 "Monitoring" 4 "Zoning" ///
                  5 "Organization" 6 "Rule clarity" 7 "Togetherness", replace
lab val prob_lab prob_lab1

* Severity labels for the stacked-bar legend
lab def prob_severity 1 "1 (low)" 2 "2" 3 "3" 4 "4" 5 "5 (high)", replace
lab val prob prob_severity

* Stacked bar chart: 7 panels (one per item); within each panel two bars
* (No MPA vs MPA) normalized to 100% and split by Likert severity 1-5.
* Diverging palette so "low problem" reads green, "high problem" reads red,
* neutral mid-point grey -- the MPA vs non-MPA contrast pops visually.
* Pre-compute percentages within each (mpa x prob_lab) cell so each bar sums
* to exactly 100%. catplot's percent(mpa) ignores by(prob_lab) and normalises
* across all panels combined, capping bars at ~14% (1/7), which is the bug
* you saw earlier.
contract prob mpa prob_lab if !missing(prob, mpa, prob_lab)
bysort mpa prob_lab: egen _cell_n = total(_freq)
gen pct = 100 * _freq / _cell_n
keep prob mpa prob_lab pct
reshape wide pct, i(mpa prob_lab) j(prob)
* Fill cells with no observations at a given Likert level (otherwise graph bar
* drops the bar entirely instead of leaving a gap)
forvalues k = 1/5 {
    cap confirm variable pct`k'
    if _rc gen pct`k' = 0
    replace pct`k' = 0 if missing(pct`k')
    lab var pct`k' "`k'"
}

graph bar (mean) pct1 pct2 pct3 pct4 pct5, ///
    over(mpa) by(prob_lab, cols(4) note("") title("") imargin(small) ///
                 graphregion(margin(small))) ///
    stack ///
    bar(1, color("26 150 65"))   /// 1 = low problem
    bar(2, color("166 217 106")) /// 2
    bar(3, color("200 200 200")) /// 3 = neutral
    bar(4, color("253 174 97"))  /// 4
    bar(5, color("215 25 28"))   /// 5 = high problem
    blabel(bar, format(%3.0f) pos(center) size(7pt) color(black)) ///
    yla(0(20)100, nogrid labsize(8pt)) ///
    ytitle("Share of fishers (%)", size(9pt)) ///
    legend(rows(1) pos(6) ring(1) size(8pt) ///
        order(1 "1 (low)" 2 "2" 3 "3" 4 "4" 5 "5 (high)") ///
        title("Perceived severity", size(8pt))) ///
    xsize(8) ysize(5)

gr save "$working_ANALYSIS/results/intermediate/suppl_problems_fisheries.gph", replace
gr export "$working_ANALYSIS/results/si/figures/fig_problems_fisheries.png", replace width(3000)
cap restore
*===========================================================================
* SECTION S1.4 / S1.5 - PARTICIPANT PERCEPTION OF THE GAME
* Builds a single by-treatment summary table from the post-experiment
* survey items (renamed in 01_clean_survey.do):
*   - exp_understand                         comprehension self-report (1-5)
*   - exp_fun, exp_confusing, exp_difficult  multi-select 0/1 -> %
*   - exp_attention, exp_decision_others     yes/no 0/1 -> %
*   - exp_know_others                        integer (0-4)
*   - exp_realism_p1/p2/p3                   perceived realism per phase (1-5)
*   - exp_rule_area/method/monitoring/sanction  rule importance (1-5)
*===========================================================================

di _n(2) "============================================================"
di "PERCEPTION SUMMARY BY TREATMENT"
di "============================================================"

* round_number and group_id exist only in the long file.
cap restore
use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
preserve

* One observation per participant
keep if round_number == 1
duplicates drop unique_id, force

* Convert binary indicators (multi-select / yes-no) to percentages for display
foreach v in exp_fun exp_easy exp_interesting exp_frustrating exp_difficult ///
             exp_confusing exp_boring exp_tiring exp_attention exp_decision_others {
    cap confirm variable `v'
    if _rc == 0 replace `v' = `v' * 100
}

* Display labels (kept short for table width)
lab var exp_understand        "Understood instructions (1-5)"
lab var exp_fun               "Found game fun (%)"
lab var exp_confusing         "Found game confusing (%)"
lab var exp_difficult         "Found game difficult (%)"
lab var exp_attention         "Paid attention to others (%)"
lab var exp_decision_others   "Influenced by others' decisions (%)"
lab var exp_know_others       "Group members known privately (0-4)"
lab var exp_realism_p1        "Realism: Phase 1 - no rules (1-5)"
lab var exp_realism_p2        "Realism: Phase 2 - governance (1-5)"
lab var exp_realism_p3        "Realism: Phase 3 - climate shock (1-5)"
lab var exp_rule_area         "Rule importance: area restriction (1-5)"
lab var exp_rule_method       "Rule importance: method restriction (1-5)"
lab var exp_rule_monitoring   "Rule importance: monitoring (1-5)"
lab var exp_rule_sanction     "Rule importance: sanctions (1-5)"

local pvars exp_understand exp_fun exp_confusing exp_difficult ///
            exp_attention exp_decision_others exp_know_others ///
            exp_realism_p1 exp_realism_p2 exp_realism_p3 ///
            exp_rule_area exp_rule_method exp_rule_monitoring exp_rule_sanction

eststo clear
eststo all: estpost summarize `pvars'
eststo t1:  estpost summarize `pvars' if treatment==1
eststo t2:  estpost summarize `pvars' if treatment==2
eststo t3:  estpost summarize `pvars' if treatment==3
eststo t4:  estpost summarize `pvars' if treatment==4

esttab all t1 t2 t3 t4 ///
    using "`TEX'/perception_summary.tex", booktabs fragment ///
    replace cells("mean(fmt(%9.2f))") ///
    label nonumber noobs ///
    mtitle("All" "Fixed (T1)" "Constrained (T2)" "Flexible (T3)" "Open (T4)") ///
    title("Supplementary Table. Participant perception of the game by treatment") ///
    addnotes("Means by treatment from the post-experiment survey, one observation per participant (N=420)." ///
             "Items on a 1-5 scale unless marked '(\%)'; '(\%)' denotes the share of participants endorsing the option." ///
             "Treatments: T1 = Fixed Blueprint, T2 = Constrained Co-management, T3 = Flexible Co-management, T4 = Open Design." ///
             "exp_attention/exp_decision_others coded Yes=100/No=0 for percentage display.")

* Sample sizes and the full distribution for the realism block (used in the SI text)
di _n "Per-treatment Ns (one obs per participant):"
tab treatment

di _n "Distribution of comprehension-quiz score (%):"
* Re-merge quiz to print the underlying distribution alongside the perception block
merge m:1 unified_pl_id village using "$working_ANALYSIS/data/clean/quiz.dta", ///
    keep(match master) keepusing(r1 r2 r3 r4) generate(_mq2)
cap gen quiz100b = ((r1+r2+r3+r4)/4)*100
tab quiz100b

restore

di _n(2) "Perception summary table written to: $working_ANALYSIS/results/si/tables/tex/perception_summary.tex"


*===========================================================================
* END OF SI ANALYSIS
*===========================================================================
di _n(2) "============================================================"
di "05_suppl_analysis.do completed."
di "All SI tables and figures have been generated to $working_ANALYSIS/results/"
di "============================================================"



* EOF


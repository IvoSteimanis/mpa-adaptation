*=============================================================================
* 09_rule_revision.do
*-----------------------------------------------------------------------------
* Rule revision in the game: votes to change the rules, group discussions and
* the rule sets chosen in round 13. Exploratory and not preregistered; source
* of SI Fig. S9 and of the round-13 counts quoted in the Discussion.
*
* Question: is rare rule revision in the game a coordination failure (many
* members want a revision but the threshold is not reached), or low demand?
*
* Mechanics (otree/fishery_game_P2/__init__.py):
*   Discussion  : held if at least ONE of five members asks for it; generic
*                 question, not specific to rules (discussion_vote).
*   Rule revision, rounds 2-6 of Phases 2 and 3 (rounds 8-12, 14-18):
*     Constrained, Flexible: vote on operational rules; opens with a majority
*                 (share > 0.5), or by the leader alone under leader-decides
*                 (then only the leader is asked).
*     Open      : gate vote (majority), then constitutional (majority), then
*                 operational (majority or leader).
*   Round 1 of each phase (rounds 7, 13): all groups set rules; no vote.
*
* Outputs: results/figdata/figdata_revision_heatmap.csv (group x round, read
* by code/fig_revision_heatmap.R) and aggregates in results/rule_revision/:
*   funnel_by_arm_phase.csv   funnel_by_round.csv
*   votes_dist_any.csv        votes_dist_oper.csv  votes_dist_cons.csv
*   votes_dist_gate.csv       voter_persistence.csv  votes_per_voter.csv
*   discussion_persistence.csv
*
* Run from the replication_package root or from code/.
*=============================================================================

* 16.0, not the package's 16.1: uses nothing newer, and runs on a 16.0 install.
version 16.0
set more off

* Standalone: works from the package root or from code/ (the batch runner
* starts Stata in the do-file's own folder).
if "$working_ANALYSIS" == "" {
    global working_ANALYSIS: pwd
    capture confirm file "$working_ANALYSIS/processed/fishery_game_long.dta"
    if _rc global working_ANALYSIS "`c(pwd)'/.."
}
capture confirm file "$working_ANALYSIS/processed/fishery_game_long.dta"
if _rc {
    di as error "Project root looks wrong: $working_ANALYSIS"
    exit 601
}
cap mkdir "$working_ANALYSIS/results/rule_revision"
cap mkdir "$working_ANALYSIS/results/figdata"
local OUT "$working_ANALYSIS/results/rule_revision"
local FD  "$working_ANALYSIS/results/figdata"

*-----------------------------------------------------------------------------
* Sample: as in 06_revision_analysis.do (84 groups). inlist(), never
* `treatment > k`: one participant has a missing treatment.
*-----------------------------------------------------------------------------
use "$working_ANALYSIS/processed/fishery_game_long.dta", clear
drop if village == "Batonan-Sur"
keep if inlist(treatment, 1, 2, 3, 4)
qui levelsof group_id
assert r(r) == 84
assert !missing(id_in_gr)
egen long pid = group(group_id id_in_gr)
isid pid round_number
assert _N == 7560

gen byte v_any  = individ_rule_change_call == 1
gen byte v_oper = _pl_oper_rule_chg_chc == 1
gen byte v_cons = _pl_cons_rule_chg_chc == 1
gen byte v_gate = _pl_rule_chg_chc == 1
gen byte d_req  = _pl_discussion_choice == 1
gen byte opp    = inlist(treatment, 2, 3, 4) & ///
                  (inrange(round_number, 8, 12) | inrange(round_number, 14, 18))

di _n "CHECK: individual votes and revisions outside opportunity rounds (expect 0)"
count if v_any == 1 & opp == 0
count if rule_change == 1 & opp == 0

tempfile P
save `P'

*-----------------------------------------------------------------------------
* Check against SI Table S15 (19.8 / 5.6 / 0.6 percent of group-rounds)
*-----------------------------------------------------------------------------
preserve
collapse (max) held = _gr_discussion_voting, by(group_id period round_number)
replace held = (held > 0 & !missing(held))
collapse (mean) share_pct = held, by(period)
replace share_pct = 100 * share_pct
di _n "CHECK: discussion held, percent of group-rounds by phase"
list, noobs
restore

*-----------------------------------------------------------------------------
* Group-round data
*-----------------------------------------------------------------------------
collapse (sum) nv = v_any nv_oper = v_oper nv_cons = v_cons nv_gate = v_gate ///
               nd = d_req ///
         (max) rc = rule_change g_oper = _gr_oper_rule_voting ///
               g_cons = _gr_cons_rule_voting g_gate = _gr_rule_voting ///
               disc = _gr_discussion_voting rep = _gr_rep_consution opp ///
         (first) r_area = _gr_area_rule r_eff = _gr_effort_rule ///
               r_mon = _gr_monitoring_rule r_fine = _gr_fines_rule ///
               r_term = _gr_leader_half_period ///
         (count) npl = pid, by(group_id village treatment period round_number)
assert npl == 5
isid group_id round_number

* Did the rule set in force differ from the previous round?
gen byte changed = 0
foreach v in r_area r_eff r_mon r_fine r_term rep {
    bysort group_id (round_number): gen byte ch_`v' = _n > 1 ///
        & `v' != `v'[_n-1] & !missing(`v') & !missing(`v'[_n-1])
    replace changed = 1 if ch_`v' == 1
}
replace changed = . if round_number <= 7

* Timing: the discussion question is asked at the END of rounds 1-5 of a phase
* (DiscussionPage, round_number < NUM_ROUNDS); the revision vote comes at the
* START of rounds 2-6. The discussion that can feed a revision in round r is
* therefore the one recorded in round r-1.
bysort group_id (round_number): gen disc_prev = disc[_n-1]
by group_id: gen nd_prev = nd[_n-1]

di _n "CHECK: non-missing rule variables, Phases 2-3, by treatment"
table treatment if period > 1, c(n r_area n r_eff n r_mon n r_fine n rep)

* Direction of a rule-set change on the four operational dimensions
* (higher = stricter): 1 only stricter, -1 only weaker, 2 mixed,
* 3 constitutional rules only, 0 no change.
gen byte dir_up = 0
gen byte dir_dn = 0
foreach v in r_area r_eff r_mon r_fine {
    bysort group_id (round_number): replace dir_up = 1 if _n > 1 ///
        & `v' > `v'[_n-1] & !missing(`v') & !missing(`v'[_n-1])
    bysort group_id (round_number): replace dir_dn = 1 if _n > 1 ///
        & `v' < `v'[_n-1] & !missing(`v') & !missing(`v'[_n-1])
}
* Size of the change: netchg = sum of level changes over the four operational
* dimensions (area and method 0/1; monitoring and fines 1-3), so it runs from
* -6 (all weaker) to +6; ndim = number of rule dimensions that changed,
* constitutional ones included.
gen int netchg = 0
gen byte ndim = 0
foreach v in r_area r_eff r_mon r_fine {
    bysort group_id (round_number): replace netchg = netchg + (`v' - `v'[_n-1]) ///
        if _n > 1 & !missing(`v') & !missing(`v'[_n-1])
}
foreach v in r_area r_eff r_mon r_fine r_term rep {
    replace ndim = ndim + ch_`v'
}
replace netchg = 0 if changed != 1
replace ndim = 0 if changed != 1
gen byte direction = cond(changed != 1, 0, cond(dir_up & !dir_dn, 1, ///
                     cond(dir_dn & !dir_up, -1, cond(dir_up & dir_dn, 2, 3))))

tempfile G
save `G'

* Figure data for the heatmap (code/fig_revision_heatmap.R).
* asked = members who were put the
* rule-change question (the leader only under leader-decides in Constrained
* and Flexible; all five otherwise, including Open's gate vote).
preserve
keep if inlist(treatment, 2, 3, 4) & period > 1
gen byte asked = cond(inlist(treatment, 2, 3) & rep == 1, 1, 5)
replace asked = 0 if inlist(round_number, 7, 13)
di _n "CHECK: round-13 net change in operational strictness, by arm"
table netchg treatment if round_number == 13 & changed == 1
table ndim treatment if round_number == 13 & changed == 1
* Share of groups whose round-13 rule set differs from round 12, by arm, with
* Fisher exact tests (21 groups per arm; overall, then the three pairs).
* Exploratory and post hoc; pairwise p-values are not adjusted.
di _n "R13TEST overall"
tab changed treatment if round_number == 13, exact col
di "R13TEST_P overall " %6.4f r(p_exact)
foreach pr in "2 3" "2 4" "3 4" {
    local a : word 1 of `pr'
    local b : word 2 of `pr'
    qui tab changed treatment if round_number == 13 & inlist(treatment, `a', `b'), exact
    di "R13TEST_P `a' vs `b' " %6.4f r(p_exact)
}
* Operational rules only (drops the two constitutional-only changes in Flexible)
gen byte changed_op = changed == 1 & direction != 3
tab changed_op treatment if round_number == 13, exact col
di "R13TEST_P operational overall " %6.4f r(p_exact)
* Groups in which no member ever voted to change rules (rounds 8-12, 14-18)
bysort group_id: egen int nv_tot = total(nv)
egen byte tag_g = tag(group_id)
gen byte never = nv_tot == 0
di _n "NEVER: groups with no vote in any round, by arm"
tab never treatment if tag_g
drop nv_tot tag_g never changed_op
keep group_id treatment round_number nv asked rc rep disc_prev changed ///
     direction netchg ndim
order group_id treatment round_number
export delimited using "`FD'/figdata_revision_heatmap.csv", replace nolabel
restore

*-----------------------------------------------------------------------------
* A. Funnel by arm and phase
*-----------------------------------------------------------------------------
preserve
keep if opp == 1
gen byte one      = 1
gen byte anyv     = nv > 0
gen byte v3plus   = nv >= 3
gen byte failed   = anyv & rc == 0
gen byte fail1    = failed & nv == 1
gen byte fail2    = failed & nv == 2
gen byte fail3p   = failed & nv >= 3
gen byte rc_diff  = rc == 1 & changed == 1
gen byte diff_norc = rc == 0 & changed == 1
gen byte rc_disc  = rc == 1 & disc_prev == 1
gen byte anyv_disc = anyv & disc_prev == 1
collapse (sum) group_rounds = one person_votes = nv gr_anyvote = anyv ///
               gr_3plus = v3plus revisions = rc rev_rules_differ = rc_diff ///
               differ_no_rev = diff_norc failed fail1 fail2 fail3p ///
               disc_held = disc_prev disc_requests = nd_prev ///
               rev_with_disc = rc_disc anyvote_with_disc = anyv_disc, ///
         by(treatment period)
di _n "A. FUNNEL BY ARM AND PHASE"
list treatment period group_rounds person_votes gr_anyvote gr_3plus revisions ///
     rev_rules_differ differ_no_rev, noobs sepby(treatment)
list treatment period failed fail1 fail2 fail3p disc_held disc_requests ///
     rev_with_disc, noobs sepby(treatment)
di _n "A. TOTALS"
tabstat group_rounds person_votes gr_anyvote gr_3plus revisions ///
        rev_rules_differ differ_no_rev failed fail1 fail2 fail3p disc_held ///
        disc_requests rev_with_disc anyvote_with_disc, stat(sum) columns(statistics)
export delimited using "`OUT'/funnel_by_arm_phase.csv", replace
restore

* By round, including the phase-opening rounds 7 and 13
preserve
keep if inlist(treatment, 2, 3, 4) & period > 1
gen byte one  = 1
gen byte anyv = nv > 0
collapse (sum) groups = one person_votes = nv gr_anyvote = anyv ///
               revisions = rc rules_differ = changed, by(round_number)
di _n "A2. BY ROUND (rules_differ in round 13 = change at the prompted review)"
list, noobs
export delimited using "`OUT'/funnel_by_round.csv", replace
restore

* Round 13 review by arm
preserve
keep if inlist(treatment, 2, 3, 4) & round_number == 13
di _n "A3. GROUPS WHOSE RULE SET DIFFERS IN ROUND 13 FROM ROUND 12, BY ARM"
table treatment, c(n changed sum changed)
* Which dimension changed (a group can change several)
collapse (sum) groups_changed = changed area = ch_r_area method = ch_r_eff ///
               monitoring = ch_r_mon fines = ch_r_fine term = ch_r_term ///
               decision_rule = ch_rep (count) groups = changed, by(treatment)
list, noobs
export delimited using "`OUT'/round13_review_changes.csv", replace
restore

* Same decomposition for the within-phase changes (opportunity rounds)
preserve
keep if opp == 1 & changed == 1
collapse (sum) group_rounds_changed = changed area = ch_r_area ///
               method = ch_r_eff monitoring = ch_r_mon fines = ch_r_fine ///
               term = ch_r_term decision_rule = ch_rep, by(treatment)
di _n "A4. WITHIN-PHASE RULE CHANGES BY DIMENSION"
list, noobs
export delimited using "`OUT'/within_phase_changes_by_dimension.csv", replace
restore

* A5. Direction of the round-13 changes. Higher = stricter on every dimension
*     (area, method: 1 = restricted; monitoring, fines: 1 none, 2 low, 3 high).
*     Fixed is included as a placebo: its rule set cannot change.
preserve
keep if inlist(round_number, 12, 13)
foreach v in r_area r_eff r_mon r_fine {
    bysort group_id (round_number): gen d_`v' = `v' - `v'[_n-1] if _n == 2
    gen byte up_`v'   = d_`v' > 0 & !missing(d_`v')
    gen byte down_`v' = d_`v' < 0
}
keep if round_number == 13
gen byte any_up     = up_r_area | up_r_eff | up_r_mon | up_r_fine
gen byte any_down   = down_r_area | down_r_eff | down_r_mon | down_r_fine
gen byte only_up    = any_up & !any_down
gen byte only_down  = any_down & !any_up
gen byte mixed      = any_up & any_down
gen byte one        = 1
collapse (sum) groups = one changed only_up only_down mixed ///
               up_r_mon down_r_mon up_r_fine down_r_fine ///
               up_r_area down_r_area up_r_eff down_r_eff, by(treatment)
di _n "A5. ROUND 13 VERSUS ROUND 12: DIRECTION OF OPERATIONAL RULE CHANGES"
list treatment groups changed only_up only_down mixed, noobs
list treatment up_r_mon down_r_mon up_r_fine down_r_fine up_r_area ///
     down_r_area up_r_eff down_r_eff, noobs
export delimited using "`OUT'/round13_review_direction.csv", replace
restore

*-----------------------------------------------------------------------------
* B. Votes per group-round against the outcome, by decision rule
*    rep2: 0 majority, 1 leader decides, -1 not recorded
*-----------------------------------------------------------------------------
preserve
keep if opp == 1
gen rep2 = cond(missing(rep), -1, rep)
tempfile GO
save `GO'
contract treatment rep2 nv rc, freq(n)
di _n "B. ANY VOTE x REVISION OPENED"
list, noobs sepby(treatment)
export delimited using "`OUT'/votes_dist_any.csv", replace
foreach t in oper cons gate {
    use `GO', clear
    contract treatment rep2 nv_`t' g_`t', freq(n)
    di _n "B. VOTE TYPE: `t'"
    list, noobs sepby(treatment)
    export delimited using "`OUT'/votes_dist_`t'.csv", replace
}
restore

*-----------------------------------------------------------------------------
* C. Persistence: are the same people voting, and do failed voters retry?
*-----------------------------------------------------------------------------
use `P', clear
keep if opp == 1
merge m:1 group_id round_number using `G', keepusing(rc nv rep) ///
    keep(match) nogenerate
gen byte failvote = v_any == 1 & rc == 0
gen byte leadvote = v_any == 1 & _pl_leader_role == 1 & rep == 1
bysort pid: egen first_fail = min(cond(failvote, round_number, .))
gen byte later = v_any == 1 & round_number > first_fail & !missing(first_fail)
collapse (sum) votes = v_any fails = failvote later leadvotes = leadvote ///
         (min) first_fail, by(pid treatment)
gen byte persons     = 1
gen byte voters      = votes > 0
gen byte failers     = fails > 0
gen byte could_retry = failers & first_fail < 18
gen byte retried     = failers & later > 0
gen byte fail_twice  = fails >= 2
preserve
contract treatment votes, freq(n)
di _n "C. VOTES PER PERSON (opportunity rounds)"
list, noobs sepby(treatment)
export delimited using "`OUT'/votes_per_voter.csv", replace
restore
collapse (sum) persons voters votes failers could_retry retried fail_twice ///
               leadvotes, by(treatment)
di _n "C. VOTER PERSISTENCE BY ARM"
list, noobs
tabstat persons voters votes failers could_retry retried fail_twice leadvotes, ///
    stat(sum) columns(statistics)
export delimited using "`OUT'/voter_persistence.csv", replace

*-----------------------------------------------------------------------------
* D. Discussion requests: same people across phases? (all four arms)
*-----------------------------------------------------------------------------
use `P', clear
collapse (sum) req = d_req, by(pid treatment period)
reshape wide req, i(pid treatment) j(period)
gen byte persons   = 1
gen byte req_p1    = req1 > 0
gen byte req_p2    = req2 > 0
gen byte req_p3    = req3 > 0
gen byte p1_and_later = req_p1 & (req_p2 | req_p3)
gen byte later_only   = !req_p1 & (req_p2 | req_p3)
collapse (sum) persons req_p1 req_p2 req_p3 p1_and_later later_only ///
               n_req1 = req1 n_req2 = req2 n_req3 = req3, by(treatment)
di _n "D. DISCUSSION REQUESTERS BY ARM"
list, noobs
tabstat persons req_p1 req_p2 req_p3 p1_and_later later_only n_req1 n_req2 ///
    n_req3, stat(sum) columns(statistics)
export delimited using "`OUT'/discussion_persistence.csv", replace

di _n "FUNNEL_DONE"

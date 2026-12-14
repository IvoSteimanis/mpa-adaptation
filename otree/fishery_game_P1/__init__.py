from otree.api import *
import itertools

doc = """
This is the Period 1 of the fishery game where participants play the baseline version of the Fishery Game.
"""


class C(BaseConstants):
    NAME_IN_URL = 'P1'
    PLAYERS_PER_GROUP = 5
    NUM_ROUNDS = 6
    MAX_PUNISHMENT = cu(5)  # to be adjusted later
    P_MULTIPLIER = 2  # punishment multiplier
    EFFORT_MULTIPLIER = 1.1
    A_LOW = 40
    B_LOW = 30
    A_HIGH = 90
    B_HIGH = 60


class Subsession(BaseSubsession):
    pass


class Group(BaseGroup):
    treatment_group = models.IntegerField()
    low_state = models.BooleanField(initial=True,
                                    choices=[[True, 'Manubo nga kadamuon sang isda'], [False, 'Mataas nga kadamuon sang isda']])
    pr_low_state = models.BooleanField(initial=True)  # if the state was low in previous round
    pr2_low_state = models.BooleanField(initial=True)  # if the state was low in the round before previous
    fisher_entered = models.IntegerField(initial=0)  # how many fishermen entered area A
    someone_entered = models.BooleanField(choices=[[True, 'Yes'], [False, 'No']])
    fisher_not_entered = models.IntegerField(initial=0)  # how many entered area B
    fisher_high_effort = models.IntegerField(initial=0)  # how many fisher chose high effort independent of area
    someone_high_effort = models.BooleanField(choices=[[True, 'Yes'], [False, 'No']])
    fisher_high_A = models.IntegerField(initial=0)  # how many fisher chose high effort in area A
    fisher_high_B = models.IntegerField(initial=0)  # how many chose high effort in area B
    prev_fisher_entered = models.IntegerField(initial=0)  # how many fishermen entered area A in previous round
    probability = models.FloatField(initial=0)
    # probabilities
    change = models.BooleanField(initial=False, choices=[[True, 'Yes'], [False,
                                                                         'No']])  # if the area change has happened after random probability function was called
    pr_change = models.BooleanField(initial=False)  # if the change has happened in the previous round
    area_recovered = models.IntegerField(initial=0)
    pr1_area_recovered = models.IntegerField(initial=0)  # area_recovered previous round
    area_recovered_combined = models.IntegerField(initial=0,
                                                  choices=[
                                                      [0, 'Wala na uli-an (kinanglan pa sang 2 ka round)'],
                                                      [1, 'Medyo na uli -an (1 pa ka round ang kinahanglan)'],
                                                      [2, 'Nauli-an na gid'],
                                                  ]
                                                  )  # area_recovered combined last 2 rounds
    total_payoff = models.CurrencyField(initial=0)
    random_numb = models.FloatField(initial=0)

    discussion = models.FloatField(initial=None)
    discussion_voting = models.BooleanField(initial=False,
                                      choices=[[True, 'Madiskosyon.'],
                                               [False, 'Hindi na magdiskosyon.']])


def make_punishment_field(id_in_group):
    return models.IntegerField(initial=0,
                               label="Manug pangisda {}".format(id_in_group),
                               choices=[0, 1, 2, 3, 4, 5],
                               widget=widgets.RadioSelectHorizontal
                               )


def make_smiles_field(id_in_group):
    return models.IntegerField(initial=0,
                               choices=[
                                   [1, 'Yes'],
                                   [0, 'No'],
                               ],
                               widget=widgets.RadioSelectHorizontal,
                               label="Manug pangisda {}".format(id_in_group))


class Player(BasePlayer):
    area_choice = models.IntegerField(initial=None,
                                      choices=[[1, 'Lugar nga gina pangitlogan'], [0, 'Kinaandan nga lugar nga gina pangisdaan']],
                                      widget=widgets.RadioSelect
                                      )
    effort_choice = models.IntegerField(initial=None,
                                        choices=[[1, 'Ma id-id nga pamaagi'], [0, 'Normal nga pamaagi']],
                                        widget=widgets.RadioSelect
                                        )

    payoff_before_punishment = models.CurrencyField(initial=0)
    punish_p1 = make_punishment_field(1)
    punish_p2 = make_punishment_field(2)
    punish_p3 = make_punishment_field(3)
    punish_p4 = make_punishment_field(4)
    punish_p5 = make_punishment_field(5)
    cost_of_punishing = models.IntegerField()
    punishment_received = models.IntegerField()
    smiley_p1 = make_smiles_field(1)
    smiley_p2 = make_smiles_field(2)
    smiley_p3 = make_smiles_field(3)
    smiley_p4 = make_smiles_field(4)
    smiley_p5 = make_smiles_field(5)
    sum_smileys_down_received = models.IntegerField()
    sum_smileys_down_sent = models.IntegerField()

    unified_player_id_r1 = models.IntegerField(initial=None,
                                               min=21,
                                               max=40,
                                               label="Palihog butang sang imo participant number sa tablet:")
    area_choice_history = models.IntegerField()
    effort_history = models.IntegerField()
    cost_of_punishing_history = models.CurrencyField()
    punishment_received_history = models.CurrencyField()
    sum_smileys_down_received_history = models.IntegerField()
    sum_smileys_down_sent_history = models.IntegerField()

    discussion_choice = models.IntegerField(initial=0,
                                                    choices=[[1, 'Yes'], [0, 'No']],
                                                    widget=widgets.RadioSelectHorizontal,
                                                    label="Gusto mo mag istoryahanay sang bisan ano sa imo grupo?")


def get_self_field_punish(player: Player):
    return 'punish_p{}'.format(player.id_in_group)


def get_self_field_smile(player: Player):
    return 'smiley_p{}'.format(player.id_in_group)


def punishment_fields(player: Player):
    return ['punish_p{}'.format(p.id_in_group) for p in player.get_others_in_group()]


def smile_fields(player: Player):
    return ['smiley_p{}'.format(p.id_in_group) for p in player.get_others_in_group()]


# FUNCTIONS
# [[1, 2, 3, 4, 5], [6, 7, 8, 9, 10], [11, 12, 13, 14, 15], [16, 17, 18, 19, 20]]
def creating_session(subsession):
    new_structure = [[1, 2, 3, 4, 5], [6, 7, 8, 9, 10], [11, 12, 13, 14, 15], [16, 17, 18, 19, 20]]
    subsession.set_group_matrix(new_structure)


def random_area_change(group: Group):
    players = group.get_players()
    entered_a = [p.area_choice for p in players]
    group.fisher_entered = sum(entered_a)
    if group.fisher_entered > 0:
        group.someone_entered = True
    else:
        group.someone_entered = False
    group.fisher_not_entered = C.PLAYERS_PER_GROUP - group.fisher_entered
    print('entered:', group.fisher_entered)
    print('not entered:', group.fisher_not_entered)
    high_effort = [p.effort_choice for p in players]
    high_effort_a = [p.effort_choice * p.area_choice for p in players]
    group.fisher_high_effort = sum(high_effort)
    if group.fisher_high_effort > 0:
        group.someone_high_effort = True
    else:
        group.someone_high_effort = False
    group.fisher_high_A = sum(high_effort_a)
    group.fisher_high_B = group.fisher_high_effort - group.fisher_high_A
    print('high effort total:', group.fisher_high_effort)
    print('high effort A:', group.fisher_high_A)
    print('high effort B:', group.fisher_high_B)

    import random
    group.random_numb = random.random()
    group.random_numb = round(group.random_numb, 2)
    group.probability = round(group.probability, 2)
    print('START RANDOM: Round', group.round_number)
    print('Area state is low:', group.low_state)

    # start with whether Area A can recover and got to a high state from a low state
    # Determine switches from Low to High:
    if group.low_state:
        if group.fisher_entered == 0 and group.fisher_high_effort == 0:
            group.area_recovered = group.area_recovered + 1
            group.area_recovered_combined = group.area_recovered
        else:
            group.area_recovered = 0
            group.area_recovered_combined = group.area_recovered
            print('Recovery status this round:', group.area_recovered)
            print('Recovery status overall:', group.area_recovered)


    # Determine switches from High to Low:
    # Cases where no one entered but changes in the number of players applying high effort in area B
    else:
        print('program enters random')
        if group.fisher_entered == 0 and group.fisher_high_effort == 0:
            group.probability = 0.1
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 0 and group.fisher_high_effort == 1:
            group.probability = 0.1 + 0.05
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 0 and group.fisher_high_effort == 2:
            group.probability = 0.1 + 0.1
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 0 and group.fisher_high_effort == 3:
            group.probability = 0.1 + 0.15
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 0 and group.fisher_high_effort == 4:
            group.probability = 0.1 + 0.3
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 0 and group.fisher_high_effort == 5:
            group.probability = 0.1 + 0.5
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)

        # Cases where players enter A but everyone choses normal efforts
        elif group.fisher_entered == 1 and group.fisher_high_effort == 0:
            group.probability = 0.1 + 0.3
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_effort == 0:
            group.probability = 0.1 + 0.5
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 3 and group.fisher_high_effort == 0:
            group.probability = 0.1 + 0.8
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered > 3:
            group.probability = 1
            group.change = True
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)

        # Combinations of entering A and high effort: 1 player enters A
        elif group.fisher_entered == 1 and group.fisher_high_A == 1 and group.fisher_high_B == 0:
            group.probability = 0.1 + 0.3
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 1 and group.fisher_high_A == 1 and group.fisher_high_B == 1:
            group.probability = 0.1 + 0.3 + 0.05
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 1 and group.fisher_high_A == 0 and group.fisher_high_B == 1:
            group.probability = 0.1 + 0.05
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 1 and group.fisher_high_A == 0 and group.fisher_high_B == 2:
            group.probability = 0.1 + 0.1
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 1 and group.fisher_high_A == 0 and group.fisher_high_B == 3:
            group.probability = 0.1 + 0.15
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 1 and group.fisher_high_A == 0 and group.fisher_high_B == 4:
            group.probability = 0.1 + 0.3
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 1 and group.fisher_high_A == 1 and group.fisher_high_B == 2:
            group.probability = 0.1 + 0.3 + 0.1 + 0.1
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 1 and group.fisher_high_A == 1 and group.fisher_high_B == 3:
            group.probability = 0.1 + 0.3 + 0.1 + 0.15
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 1 and group.fisher_high_A == 1 and group.fisher_high_B == 4:
            group.probability = 0.1 + 0.3 + 0.1 + 0.3
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        # Combinations of entering A and high effort: 2 players enters A
        elif group.fisher_entered == 2 and group.fisher_high_A == 1 and group.fisher_high_B == 0:
            group.probability = 0.1 + 0.5 + 0.1
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 2 and group.fisher_high_B == 0:
            group.probability = 0.1 + 0.5 + 0.2
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 2 and group.fisher_high_B == 1:
            group.probability = 0.1 + 0.5 + 0.2 + 0.05
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 2 and group.fisher_high_B == 2:
            group.probability = 0.1 + 0.5 + 0.2 + 0.1
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 2 and group.fisher_high_B == 3:
            group.probability = 0.1 + 0.5 + 0.2 + 0.15
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 0 and group.fisher_high_B == 1:
            group.probability = 0.1 + 0.5 + 0.05
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 0 and group.fisher_high_B == 2:
            group.probability = 0.1 + 0.5 + 0.1
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 0 and group.fisher_high_B == 3:
            group.probability = 0.1 + 0.5 + 0.15
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 1 and group.fisher_high_B == 1:
            group.probability = 0.1 + 0.5 + 0.1 + 0.05
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 1 and group.fisher_high_B == 2:
            group.probability = 0.1 + 0.5 + 0.1 + 0.1
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 2 and group.fisher_high_A == 1 and group.fisher_high_B == 3:
            group.probability = 0.1 + 0.5 + 0.1 + 0.15
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)

        # Combinations of entering A and high effort: 3 players enters A
        elif group.fisher_entered == 3 and group.fisher_high_A == 0 and group.fisher_high_B == 1:
            group.probability = 0.1 + 0.8 + 0.05
            if group.random_numb <= group.probability:
                group.change = True
            else:
                group.change = False
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        elif group.fisher_entered == 3 and group.fisher_high_A > 0 and group.fisher_high_B >= 0:
            group.probability = 1
            group.change = True
            print('Random:', group.random_numb, 'VS', 'Group probability:', group.probability)
        # IF more than 3 players enter the resource goes for sure to a low state (see code above)
        else:
            print('problem')


def set_area_state(group: Group):
    if group.round_number > 1:
        current_round = group.in_round(group.round_number)
        previous_round = group.in_round(group.round_number - 1)
        group.pr_low_state = previous_round.low_state
        group.prev_fisher_entered = previous_round.fisher_entered
        group.pr1_area_recovered = previous_round.area_recovered
        print('low state in prev round', previous_round.low_state)
        group.area_recovered_combined = current_round.area_recovered + previous_round.area_recovered
        if group.low_state:
            if group.area_recovered_combined == 2:
                group.low_state = False
                print('Area recovered - nobody entered')
                group.change = True
                print('Area change?', group.change)
            elif group.area_recovered_combined == 1:
                group.low_state = True
                group.change = False
                if current_round.area_recovered == 0:
                    group.area_recovered_combined = 0
            else:
                group.low_state = True
                group.change = False
            print('combined recovery status:', group.area_recovered_combined)

        else:
            if group.change:
                group.low_state = True
                print('Area changed to low:', group.low_state)
                group.area_recovered_combined = 0
            else:
                group.low_state = group.low_state
                group.area_recovered_combined = 2


def set_payoffs(group: Group):
    players = group.get_players()

    for p in players:
        if group.low_state:
            if p.area_choice == 1 and p.effort_choice == 0:
                p.payoff = C.A_LOW
            elif p.area_choice == 1 and p.effort_choice == 1:
                p.payoff = C.A_LOW * C.EFFORT_MULTIPLIER
            elif p.area_choice == 0 and p.effort_choice == 0:
                p.payoff = C.B_LOW
            else:
                p.payoff = C.B_LOW * C.EFFORT_MULTIPLIER
        else:
            if p.area_choice == 1 and p.effort_choice == 0:
                p.payoff = C.A_HIGH
            elif p.area_choice == 1 and p.effort_choice == 1:
                p.payoff = C.A_HIGH * C.EFFORT_MULTIPLIER
            elif p.area_choice == 0 and p.effort_choice == 0:
                p.payoff = C.B_HIGH
            else:
                p.payoff = C.B_HIGH * C.EFFORT_MULTIPLIER


def set_payoffs_after_punishment(group: Group):
    players = group.get_players()

    for p in players:
        p.payoff_before_punishment = p.payoff
        self_field = get_self_field_punish(p)
        punishments_received = [getattr(other, self_field) for other in p.get_others_in_group()]
        p.punishment_received = sum(punishments_received) * C.P_MULTIPLIER
        punishments_sent = [getattr(p, field) for field in punishment_fields(p)]
        p.cost_of_punishing = sum(punishments_sent)

        self_field_smile = get_self_field_smile(p)
        smileys_down_received = [getattr(other, self_field_smile) for other in p.get_others_in_group()]
        p.sum_smileys_down_received = sum(smileys_down_received)
        smileys_down_sent = [getattr(p, field) for field in smile_fields(p)]
        p.sum_smileys_down_sent = sum(smileys_down_sent)

        p.payoff = p.payoff_before_punishment - p.punishment_received - p.cost_of_punishing
        if p.payoff < 0:
            p.payoff = 0
        else:
            p.payoff = p.payoff


def area_history(group: Group):
    if group.round_number > 1:
        pr1_round = group.in_round(group.round_number - 1)
        group.low_state = pr1_round.low_state
        group.pr_low_state = pr1_round.low_state
        group.pr_change = pr1_round.change
        group.fisher_entered = pr1_round.fisher_entered
        group.area_recovered_combined = pr1_round.area_recovered_combined
        if group.round_number > 2:
            pr2_round = group.in_round(group.round_number - 2)
            group.pr2_low_state = pr2_round.pr2_low_state

def discussion_vote(group: Group):
    players = group.get_players()

    d_choices = [p.discussion_choice for p in players]
    group.discussion = sum(d_choices) / C.PLAYERS_PER_GROUP

    if group.discussion > 0:
        group.discussion_voting = True
    else:
        group.discussion_voting = False



# PAGES
class GetID(Page):
    form_model = 'player'
    form_fields = ['unified_player_id_r1']

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.round_number == 1


class Introduction(Page):
    pass

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.round_number == 1


class area_choice(Page):
    form_model = 'player'
    form_fields = ['area_choice']

    @staticmethod
    def vars_for_template(player: Player):
        group = player.group
        return area_history(group)


class effort_choice(Page):
    form_model = 'player'
    form_fields = ['effort_choice']

    @staticmethod
    def vars_for_template(player):
        group = player.group
        return dict(
            a_low_high=C.A_LOW * 0.1,
            a_high_high=C.A_HIGH * 0.1,
            b_low_high=C.B_LOW * 0.1,
            b_high_high=C.B_HIGH * 0.1,
        )


class ResultsWaitPage(WaitPage):
    body_text = "Pag hulat sa iban nga partisipante mag desisyon."
    after_all_players_arrive = set_payoffs
    print('payoffs set')


class ResultsWaitPage2(WaitPage):
    after_all_players_arrive = random_area_change
    print('area status calculated')

    @staticmethod
    def vars_for_template(player: Player):
        group = player.group
        return group.random_numb


class Feedback(Page):
    pass


class Random(Page):
    @staticmethod
    def is_displayed(player):
        g = player.group
        return not g.low_state


class Social_Punishment(Page):
    form_model = 'player'
    get_form_fields = smile_fields

    @staticmethod
    def vars_for_template(player: Player):
        return dict(
            other_players=player.get_others_in_group(),
        )


class Monetary_Punishment(Page):
    form_model = 'player'
    get_form_fields = punishment_fields

    @staticmethod
    def vars_for_template(player: Player):
        return dict(
            other_players=player.get_others_in_group(),
        )

    @staticmethod
    def error_message(player, values):
        tot_pun = sum([int(i) for i in values.values()])
        if tot_pun > player.participant.payoff:
            return 'Hindi ka pwede ka pondo sang subra {} para buhinan ang kita sang iban nga manug hampang'.format(
                player.participant.payoff)


class ResultsWaitPage3(WaitPage):
    after_all_players_arrive = set_area_state
    print('area state set')


class ResultsWaitPage4(WaitPage):
    after_all_players_arrive = set_payoffs_after_punishment


class Results(Page):
    @staticmethod
    def vars_for_template(player: Player):
        participant = player.participant
        participant.area_choice_history = [p.field_display('area_choice') for p in player.in_all_rounds()]
        participant.effort_history = [p.field_display('effort_choice') for p in player.in_all_rounds()]
        participant.cost_of_punishing_history = [p.cost_of_punishing for p in player.in_all_rounds()]
        participant.punishment_received_history = [p.punishment_received for p in player.in_all_rounds()]
        participant.sum_smileys_down_received_history = [p.sum_smileys_down_received for p in player.in_all_rounds()]
        participant.sum_smileys_down_sent_history = [p.sum_smileys_down_sent for p in player.in_all_rounds()]
        return dict(area_choice_history=participant.area_choice_history, effort_history=participant.effort_history,
                    cost_of_punishing_history=participant.cost_of_punishing_history,
                    punishment_received_history=participant.punishment_received_history,
                    sum_smileys_down_received_history=participant.sum_smileys_down_received_history,
                    sum_smileys_down_sent_history=participant.sum_smileys_down_sent_history)


class DiscussionPage(Page):
    form_model = 'player'
    form_fields = ['discussion_choice']

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.round_number < C.NUM_ROUNDS


class ResultsWaitPage5(WaitPage):
    after_all_players_arrive = discussion_vote

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.round_number < C.NUM_ROUNDS


class DiscussionPage_Feedback(Page):

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.round_number < C.NUM_ROUNDS


class EndPage(Page):
    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.round_number == C.NUM_ROUNDS


page_sequence = [
                    GetID,
                    Introduction,
                    area_choice,
                    effort_choice,
                    ResultsWaitPage,
                    ResultsWaitPage2,
                    Feedback,
                    Random,
                    Social_Punishment,
                    Monetary_Punishment,
                    ResultsWaitPage3,
                    ResultsWaitPage4,
                    Results,
                    DiscussionPage,
                    ResultsWaitPage5,
                    DiscussionPage_Feedback,
                    EndPage
                ]

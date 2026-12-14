from otree.api import *
import itertools

doc = """
This is the Period 2 of the fishery game where participants plays the game with 4 different treatments.
"""


class C(BaseConstants):
    NAME_IN_URL = 'P2'
    PLAYERS_PER_GROUP = 5
    NUM_ROUNDS = 6
    MAX_PUNISHMENT = 10  # to be adjusted later
    P_MULTIPLIER = 2  # punishment multiplier
    EFFORT_MULTIPLIER = 1.1
    A_LOW = 40
    B_LOW = 30
    A_HIGH = 90
    B_HIGH = 60

    PUNISHMENT_SCHEDULE = {
        0: 0,
        1: -2,
        2: -4,
        3: -6,
        4: -8,
        5: -10,
        6: -12,
        7: -14,
        8: -16,
        9: -18,
        10: -20,
    }

    #    MAJORITY = int(PLAYERS_PER_GROUP / 2) + 1

    CHOICES_LEADER = [1, 2, 3, 4, 5]
    MAJORITY = int(PLAYERS_PER_GROUP / 2) + 1

    CHOICES_MONITORING = [1, 2, 3]
    CHOICES_FINES = [1, 2, 3]
    #    CHOICES_MONITORING = ['No monitoring', 'Low level', 'High level']
    #    CHOICES_FINES = ['No fines', 'Low level', 'High level']

    CHARACTERISTICS = [
        dict(name='area_choice_char', label="Lugar nga gin pili"),
        dict(name='effort_choice_char', label="Pamaagi nga gin pili"),
        dict(name='smileys_sent_char', label="Ginpadala nga reaksyon"),
        dict(name='smileys_received_char', label="Nabaton nga reaksyon"),
        dict(name='punish_sent_char', label="Kwarta nga ginpundo para mabuhinan ang kita sang iban"),
        dict(name='punish_received_char', label="Kwarta nga ginbuhin sa imo kita tungod sa iban"),
        dict(name='reveal_nothing_char', label="Hindi pagpakita"),
    ]


class Subsession(BaseSubsession):
    pass


class Group(BaseGroup):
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
    probability_detect = models.FloatField(initial=0)
    # probabilities
    change = models.BooleanField(initial=False, choices=[[True, 'Yes'], [False,
                                                                         'No']])  # if the area change has happened after random probability function was called
    pr_change = models.BooleanField(initial=False)  # if the change has happened in the previous round
    area_recovered = models.IntegerField(initial=0,
                                         min=0,
                                         max=2
                                         )
    pr1_area_recovered = models.IntegerField(initial=0)  # area_recovered previous round
    area_recovered_combined = models.IntegerField(initial=0,
                                                  choices=[
                                                      [0, 'Wala na uli-an (kinanglan pa sang 2 ka round)'],
                                                      [1, 'Medyo na uli -an (1 pa ka round ang kinahanglan)'],
                                                      [2, 'Nauli-an na gid'],
                                                  ]
                                                  )  # area_recovered combined last 2 rounds
    total_payoff = models.CurrencyField(initial=0)

    decision_making = models.FloatField(initial=None)
    term_limit = models.FloatField(initial=None)

    leader = models.IntegerField()

    area_choosing = models.FloatField()
    effort_choosing = models.FloatField()

    area_rule = models.BooleanField(initial=None,
                                    choices=[[False, 'Wala'], [True, 'Ara lang sa lugar nga Pangisdaan']])
    effort_rule = models.BooleanField(initial=None,
                                      choices=[[False, 'Wala'], [True, 'Ara lang sa normal nga pamaagi']])

    monitoring_rule = models.IntegerField(choices=[[1, 'Wala'], [2, 'Nubo: (1:5)'], [3, 'Mataas (3:5)']])
    fines_rule = models.IntegerField(choices=[[1, 'Wala multa'], [2, 'Gamay (PHP 10.00)'], [3, 'Taas (PHP 40.00)']])

    oper_rule_change = models.FloatField(initial=None)
    oper_rule_voting = models.BooleanField(initial=False,
                                              choices=[[True, 'Islan ang pagsulondan.'],
                                                       [False, 'Amo man sa gihapon nga pagsulondan.']])

    constit_rule_change = models.FloatField(initial=None)
    constit_rule_voting = models.BooleanField(initial=False,
                                           choices=[[True, 'Islan ang pagsulondan.'],
                                                    [False, 'Amo man sa gihapon nga pagsulondan.']])

    rule_change = models.FloatField(initial=None)
    rule_voting = models.BooleanField(initial=False,
                                           choices=[[True, 'Islan ang pagsulondan.'],
                                                    [False, 'Amo man sa gihapon nga pagsulondan.']])

    leader_half_period = models.BooleanField(initial=False,
                                              choices=[[True, '3 rounds'], [False, '6 rounds']])
    rep_constitution = models.BooleanField(initial=False,
                                           choices=[[False, 'Ginpili sang kadam-an'], [True, 'Desisyon sang leader']])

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
                                      widget=widgets.RadioSelectHorizontal
                                      )
    effort_choice = models.IntegerField(initial=None,
                                        choices=[[1, 'Ma id-id nga pamaagi'], [0, 'Normal nga pamaagi']],
                                        widget=widgets.RadioSelectHorizontal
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

    area_choice_char = models.BooleanField(blank=True)
    effort_choice_char = models.BooleanField(blank=True)
    smileys_sent_char = models.BooleanField(blank=True)
    smileys_received_char = models.BooleanField(blank=True)
    punish_sent_char = models.BooleanField(blank=True)
    punish_received_char = models.BooleanField(blank=True)
    reveal_nothing_char = models.BooleanField(blank=True)

    unified_player_id_r2 = models.IntegerField(initial=None,
                                               min=21,
                                               max=40,
                                               label="Palihog butang sang imo participant number sa tablet:")
    area_choice_history = models.IntegerField(initial=None)
    effort_history = models.IntegerField(initial=None)
    cost_of_punishing_history = models.CurrencyField(initial=None)
    punishment_received_history = models.CurrencyField(initial=None)
    sum_smileys_down_received_history = models.IntegerField(initial=None)
    sum_smileys_down_sent_history = models.IntegerField(initial=None)

    decision_making_choice = models.IntegerField(initial=None,
                                                 choices=[[1, 'Desisyon sang leader'],
                                                          [0, 'Ginpili sang kadam-an']],
                                                 widget=widgets.RadioSelectHorizontal,
                                                 )
    term_limit_choice = models.IntegerField(initial=None,
                                            choices=[[0, '6 rounds'], [1, '3 rounds']],
                                            widget=widgets.RadioSelectHorizontal,
                                            )

    area_rule_choice = models.IntegerField(initial=None,
                                           choices=[[0, 'Wala'], [1, 'Ara lang sa lugar nga Pangisdaan']])
    effort_rule_choice = models.IntegerField(initial=None,
                                             choices=[[0, 'Wala'], [1, 'Ara lang sa normal nga pamaagi']])
    monitoring_rule_choice = models.IntegerField(initial=None,
                                                 choices=[[1, 'Wala'], [2, 'Nubo: (1:5)'], [3, 'Mataas (3:5)']])
    fines_rule_choice = models.IntegerField(initial=None,
                                                 choices=[[1, 'Wala'], [2, 'Gamay (PHP 10.00)'], [3, 'Taas (PHP 40.00)']])

    vote = models.IntegerField()
    leader_role = models.BooleanField(initial=False)

    oper_rule_change_choice = models.IntegerField(initial=0,
                                                    choices=[[1, 'Yes'], [0, 'No']],
                                                    widget=widgets.RadioSelectHorizontal,
                                                    label="Gusto mo islan ang pagsulondan sa pagpangisda?")

    constit_rule_change_choice = models.IntegerField(initial=0,
                                                    choices=[[1, 'Yes'], [0, 'No']],
                                                    widget=widgets.RadioSelectHorizontal,
                                                    label="Gusto mo islan ang pagsulondan sang konseho?")

    rule_change_choice = models.IntegerField(initial=0,
                                                    choices=[[1, 'Yes'], [0, 'No']],
                                                    widget=widgets.RadioSelectHorizontal,
                                                    label="Gusto mo islan ang pagsulondan?")

    detection_area = models.BooleanField(initial=False)
    detection_effort = models.BooleanField(initial=False)
    payoff_before_monitoring = models.CurrencyField(initial=0)
    payoff_p1 = models.CurrencyField()
    random_numb_detect = models.FloatField(initial=0)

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

        # Cases where players enter A but everyone chooses normal efforts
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
            group.change = True
            print('Random:', group.random_numb, 'VS', 'Group probability: 1')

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
            group.change = True
            print('Random:', group.random_numb, 'VS', 'Group probability: 1')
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


def set_constit_rules(group: Group):
    players = group.get_players()

    dm_choices = [p.decision_making_choice for p in players]
    group.decision_making = sum(dm_choices) / C.PLAYERS_PER_GROUP
    tl_choices = [p.term_limit_choice for p in players]
    group.term_limit = sum(tl_choices) / C.PLAYERS_PER_GROUP

    if group.decision_making > 0.5:
        group.rep_constitution = True
        if group.term_limit > 0.5:
            group.leader_half_period = True
        else:
            group.leader_half_period = False
    else:
        group.rep_constitution = False
        if group.term_limit > 0.5:
            group.leader_half_period = True
        else:
            group.leader_half_period = False


def set_leader_role(group: Group):
    players = group.get_players()
    print('start setting leaders role')

    for p in players:
        if p.id_in_group == group.leader:
            p.leader_role = True
            print('player', p.id_in_group, group.leader, 'is a leader,', 'leader role est:', p.leader_role)
        else:
            p.leader_role = False
            print('player', p.id_in_group, 'is not a leader')


def set_operat_rules(group: Group):
    players = group.get_players()

    if not group.rep_constitution:
        if group.id_in_subsession == 1:
            group.area_rule = True
            group.effort_rule = True
            group.monitoring_rule = 2
            group.fines_rule = 2

        else:
            ar_choices = [p.area_rule_choice for p in players]
            group.area_choosing = sum(ar_choices) / C.PLAYERS_PER_GROUP
            print('area choosing:', group.area_choosing)
            er_choices = [p.effort_rule_choice for p in players]
            group.effort_choosing = sum(er_choices) / C.PLAYERS_PER_GROUP
            print('effort choosing:', group.effort_choosing)

            if group.area_choosing > 0.5:
                group.area_rule = True
                if group.effort_choosing > 0.5:
                    group.effort_rule = True
                else:
                    group.effort_rule = False
            else:
                group.area_rule = False
                if group.effort_choosing > 0.5:
                    group.effort_rule = True
                else:
                    group.effort_rule = False
    else:
        for p in players:
            if p.leader_role:
                group.area_rule = p.area_rule_choice
                group.effort_rule = p.effort_rule_choice
                group.monitoring_rule = p.monitoring_rule_choice
                group.fines_rule = p.fines_rule_choice


def vote_reset(group: Group):
    players = group.get_players()
    for p in players:
        p.vote = None
    print('votes reset')


def payoff_reset(group: Group):
    players = group.get_players()
    for p in players:
        participants = p.participant
        if group.round_number == 1:
            p.payoff_p1 = participants.payoff
            participants.payoff = 0
    print('payoff reset')


def operational_rules_change(group: Group):
    players = group.get_players()

    if not group.rep_constitution:
        orc_choices = [p.oper_rule_change_choice for p in players]
        group.oper_rule_change = sum(orc_choices) / C.PLAYERS_PER_GROUP

        if group.oper_rule_change > 0.5:
            group.oper_rule_voting = True
        else:
            group.oper_rule_voting = False
    else:
        for p in players:
            if p.leader_role:
                group.oper_rule_voting = p.oper_rule_change_choice


def constitutional_rules_change(group: Group):
    players = group.get_players()

    crc_choices = [p.constit_rule_change_choice for p in players]
    group.constit_rule_change = sum(crc_choices) / C.PLAYERS_PER_GROUP

    if group.constit_rule_change > 0.5:
        group.constit_rule_voting = True
    else:
        group.constit_rule_voting = False


def rules_change(group: Group):
    players = group.get_players()

    rc_choices = [p.rule_change_choice for p in players]
    group.rule_change = sum(rc_choices) / C.PLAYERS_PER_GROUP

    if group.rule_change > 0.5:
        group.rule_voting = True
    else:
        group.rule_voting = False


def constit_rules_history(group: Group):
    players = group.get_players()

    if group.round_number > 1:
        pr1_round = group.in_round(group.round_number - 1)
        group.leader_half_period = pr1_round.leader_half_period
        group.rep_constitution = pr1_round.rep_constitution
        for p in players:
            pl_pr1_round = p.in_round(group.round_number - 1)
            p.leader_role = pl_pr1_round.leader_role


def operat_rule_history(group: Group):

    if group.round_number > 1:
        pr1_round = group.in_round(group.round_number - 1)
        group.area_rule = pr1_round.area_rule
        group.effort_rule = pr1_round.effort_rule
        group.monitoring_rule = pr1_round.monitoring_rule
        group.fines_rule = pr1_round.fines_rule


def set_monitoring(group: Group):
    players = group.get_players()
    import random

    for p in players:
        if group.monitoring_rule == 2:
            print('Monitoring choice:', group.monitoring_rule)

            group.probability_detect = 0.2

            if p.area_choice == 1 and group.area_rule:
                if p.effort_choice == 1 and group.effort_rule:
                    print('Area rule:', group.area_rule)
                    p.random_numb_detect = random.random()
                    p.random_numb_detect = round(p.random_numb_detect, 2)
                    print('START DETECTION RANDOM: Round', group.round_number)
                    if p.random_numb_detect <= group.probability_detect:
                        p.detection_area = True
                    else:
                        p.detection_area = False

                    print('Random:', p.random_numb_detect, 'VS', 'Group probability:', group.probability_detect)
                    print('Player', p.id_in_group, ', Detection:', p.detection_area)

                    print('Effort rule:', group.effort_rule)
                    p.random_numb_detect = random.random()
                    p.random_numb_detect = round(p.random_numb_detect, 2)
                    print('START DETECTION RANDOM: Round', group.round_number)

                    if p.random_numb_detect <= group.probability_detect:
                        p.detection_effort = True
                    else:
                        p.detection_effort = False
                    print('Random:', p.random_numb_detect, 'VS', 'Group probability:', group.probability_detect)
                    print('Player', p.id_in_group, ', Detection:', p.detection_effort)

                else:
                    print('Area rule:', group.area_rule)
                    p.random_numb_detect = random.random()
                    p.random_numb_detect = round(p.random_numb_detect, 2)
                    print('START DETECTION RANDOM: Round', group.round_number)
                    if p.random_numb_detect <= group.probability_detect:
                        p.detection_area = True
                    else:
                        p.detection_area = False
                    print('Random:', p.random_numb_detect, 'VS', 'Group probability:', group.probability_detect)
                    print('Player', p.id_in_group, ', Detection:', p.detection_area)

            else:
                if p.effort_choice == 1 and group.effort_rule:
                    print('Effort rule:', group.effort_rule)
                    p.random_numb_detect = random.random()
                    p.random_numb_detect = round(p.random_numb_detect, 2)
                    print('START DETECTION RANDOM: Round', group.round_number)

                    if p.random_numb_detect <= group.probability_detect:
                        p.detection_effort = True
                    else:
                        p.detection_effort = False
                    print('Random:', p.random_numb_detect, 'VS', 'Group probability:', group.probability_detect)
                    print('Player', p.id_in_group, ', Detection:', p.detection_effort)

        elif group.monitoring_rule == 3:
            print('Monitoring choice:', group.monitoring_rule)
            group.probability_detect = 0.6

            if p.area_choice == 1 and group.area_rule:
                if p.effort_choice == 1 and group.effort_rule:
                    print('Area rule:', group.area_rule)
                    p.random_numb_detect = random.random()
                    p.random_numb_detect = round(p.random_numb_detect, 2)
                    print('START DETECTION RANDOM: Round', group.round_number)
                    if p.random_numb_detect <= group.probability_detect:
                        p.detection_area = True
                    else:
                        p.detection_area = False

                    print('Random:', p.random_numb_detect, 'VS', 'Group probability:', group.probability_detect)
                    print('Player', p.id_in_group, ', Detection:', p.detection_area)

                    print('Effort rule:', group.effort_rule)
                    p.random_numb_detect = random.random()
                    p.random_numb_detect = round(p.random_numb_detect, 2)
                    print('START DETECTION RANDOM: Round', group.round_number)

                    if p.random_numb_detect <= group.probability_detect:
                        p.detection_effort = True
                    else:
                        p.detection_effort = False
                    print('Random:', p.random_numb_detect, 'VS', 'Group probability:', group.probability_detect)
                    print('Player', p.id_in_group, ', Detection:', p.detection_effort)

                else:
                    print('Area rule:', group.area_rule)
                    p.random_numb_detect = random.random()
                    p.random_numb_detect = round(p.random_numb_detect, 2)
                    print('START DETECTION RANDOM: Round', group.round_number)
                    if p.random_numb_detect <= group.probability_detect:
                        p.detection_area = True
                    else:
                        p.detection_area = False
                    print('Random:', p.random_numb_detect, 'VS', 'Group probability:', group.probability_detect)
                    print('Player', p.id_in_group, ', Detection:', p.detection_area)

            else:
                if p.effort_choice == 1 and group.effort_rule:
                    print('Effort rule:', group.effort_rule)
                    p.random_numb_detect = random.random()
                    p.random_numb_detect = round(p.random_numb_detect, 2)
                    print('START DETECTION RANDOM: Round', group.round_number)

                    if p.random_numb_detect <= group.probability_detect:
                        p.detection_effort = True
                    else:
                        p.detection_effort = False
                    print('Random:', p.random_numb_detect, 'VS', 'Group probability:', group.probability_detect)
                    print('Player', p.id_in_group, ', Detection:', p.detection_effort)


def if_payoff_is_zero(player: Player, payoff):
    if payoff < 0:
        player.payoff = 0
    else:
        player.payoff = payoff
    return player.payoff


def set_payoffs_after_monitoring(group: Group):
    players = group.get_players()

    for p in players:
        p.payoff_before_monitoring = p.payoff
        if group.monitoring_rule > 1:
            if group.fines_rule == 2:
                if p.detection_area or p.detection_effort:
                    p.payoff = p.payoff_before_monitoring - 10
                    p.payoff = if_payoff_is_zero(p, payoff=p.payoff)
            elif group.fines_rule == 3:
                if p.detection_area or p.detection_effort:
                    p.payoff = p.payoff_before_monitoring - 40
                    p.payoff = if_payoff_is_zero(p, payoff=p.payoff)


def monitoring_fee(group: Group):
    players = group.get_players()
    for p in players:
        if group.monitoring_rule == 2:
            p.payoff = p.payoff - 2
            p.payoff = if_payoff_is_zero(p, payoff=p.payoff)
        elif group.monitoring_rule == 3:
            p.payoff = p.payoff - 8
            p.payoff = if_payoff_is_zero(p, payoff=p.payoff)


def discussion_vote(group: Group):
    players = group.get_players()

    d_choices = [p.discussion_choice for p in players]
    group.discussion = sum(d_choices) / C.PLAYERS_PER_GROUP

    if group.discussion > 0:
        group.discussion_voting = True
    else:
        group.discussion_voting = False

# PAGES

class Introduction(WaitPage):
    after_all_players_arrive = payoff_reset

    @staticmethod
    def vars_for_template(player: Player):
        participant = player.participant
        return dict(area_choice_history=participant.area_choice_history, effort_history=participant.effort_history,
                    cost_of_punishing_history=participant.cost_of_punishing_history,
                    punishment_received_history=participant.punishment_received_history,
                    sum_smileys_down_received_history=participant.sum_smileys_down_received_history,
                    sum_smileys_down_sent_history=participant.sum_smileys_down_sent_history)


class WelcomePage(Page):
    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.round_number == 1


class DataTransfer(WaitPage):
    after_all_players_arrive = constit_rules_history

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.round_number > 1


class DiscussionT4(Page):
    @staticmethod
    def is_displayed(player):
        group = player.group
        return player.round_number == 1 and group.id_in_subsession == 4


class RulesChangeT4(Page):
    form_model = 'player'
    form_fields = ['rule_change_choice']

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.id_in_subsession == 4 and player.round_number > 1


class ResultsWaitPage000(WaitPage):
    after_all_players_arrive = rules_change

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.id_in_subsession == 4 and player.round_number > 1


class RulesChangeT4_Feedback(Page):
    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.id_in_subsession == 4 and player.round_number > 1


class ResultsWaitPage0000(WaitPage):
    pass


class ConstitRulesChange(Page):
    form_model = 'player'
    form_fields = ['constit_rule_change_choice']

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.id_in_subsession == 4 and player.round_number > 1 and group.rule_voting


class ResultsWaitPage00(WaitPage):
    after_all_players_arrive = constitutional_rules_change

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.id_in_subsession == 4 and player.round_number > 1 and group.rule_voting


class ConstitRulesChange_Feedback(Page):
    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.id_in_subsession == 4 and player.round_number > 1 and group.rule_voting


class ConstitRulesT1T2(Page):
    pass

    @staticmethod
    def is_displayed(player):
        group = player.group
        return group.id_in_subsession < 3 and player.round_number == 1


class ConstitRulesT3(Page):
    form_model = 'player'
    form_fields = ['decision_making_choice', 'term_limit_choice']

    @staticmethod
    def is_displayed(player):
        group = player.group
        if player.round_number == 1:
            return group.id_in_subsession > 2
        elif player.round_number == 4:
            if group.id_in_subsession == 3:
                return group.leader_half_period
        else:
            return group.constit_rule_voting


class LeaderElection0(Page):
    pass

    @staticmethod
    def is_displayed(player):
        group = player.group
        return player.round_number == 4 and group.id_in_subsession == 4 and group.leader_half_period


class LeaderElection1(Page):
    form_model = 'player'

    @staticmethod
    def get_form_fields(player: Player):
        return [char['name'] for char in C.CHARACTERISTICS]

    @staticmethod
    def error_message(player: Player, values):
        # print('values is', values)
        num_selected = 0
        for char in C.CHARACTERISTICS:
            if values[char['name']]:
                num_selected += 1
        if num_selected < 1:
            return "ikaw magapili sang duwa sa mga masunod."

    @staticmethod
    def is_displayed(player):
        group = player.group
        if player.round_number == 4:
            return group.id_in_subsession > 2 and group.leader_half_period
        else:
            return player.round_number == 1


class ResultsWaitPage1(WaitPage):
    after_all_players_arrive = vote_reset


class LeaderElection2(Page):
    form_model = 'player'

    @staticmethod
    def is_displayed(player):
        group = player.group
        if player.round_number == 4:
            return group.id_in_subsession > 2 and group.leader_half_period
        else:
            return player.round_number == 1

    @staticmethod
    def vars_for_template(player: Player):
        player = player.group
        return dict(other_players=player.get_players())

    @staticmethod
    def js_vars(player: Player):
        return dict(my_id=player.id_in_group)

    @staticmethod
    def live_method(player: Player, data):
        group = player.group

        if 'vote' in data:
            try:
                vote = int(data['vote'])
            except Exception:
                print('Invalid message received', data)
                return
            if not vote in C.CHOICES_LEADER:
                print('Invalid message received', data)
                return
            player.vote = vote
        players = group.get_players()

        tallies = {vote: 0 for vote in C.CHOICES_LEADER}
        votes = []
        for p in players:
            vote = p.field_maybe_none('vote')
            if vote is not None:
                tallies[vote] += 1
                if tallies[vote] >= C.MAJORITY:
                    group.leader = vote
                    return {0: dict(finished=True)}
            votes.append([p.id_in_group, vote])

        # if you don't want to show who voted, use 'tallies' instead of 'votes'.
        return {0: dict(votes=votes, tallies=tallies)}

    @staticmethod
    def error_message(player: Player, values):
        group = player.group
        # anti-cheating measure
        if group.field_maybe_none('leader') is None:
            return "Wala pa na tapos ang amo ni nga page."


class ResultsWaitPage2(WaitPage):
    after_all_players_arrive = vote_reset


class ResultsWaitPage3(WaitPage):
    after_all_players_arrive = set_leader_role

    @staticmethod
    def is_displayed(player):
        group = player.group
        if player.round_number == 4:
            return group.id_in_subsession > 2 and group.leader_half_period
        else:
            return player.round_number == 1


class ResultsWaitPage4(WaitPage):
    after_all_players_arrive = set_constit_rules
    print('constitutional rules set')

    @staticmethod
    def is_displayed(player):
        group = player.group
        if player.round_number == 1:
            return group.id_in_subsession > 2
        elif player.round_number == 4:
            if group.id_in_subsession == 3:
                return group.leader_half_period
        else:
            return group.constit_rule_voting


class LeaderElection_Feedback(Page):
    @staticmethod
    def is_displayed(player):
        group = player.group
        if player.round_number == 4:
            return group.id_in_subsession > 2 and group.leader_half_period
        else:
            return player.round_number == 1


class OperatRulesChange_Democr(Page):
    form_model = 'player'
    form_fields = ['oper_rule_change_choice']

    @staticmethod
    def is_displayed(player):
        group = player.group
        x = [2, 3]
        if group.id_in_subsession in x:
            return player.round_number > 1 and not group.rep_constitution
        elif group.id_in_subsession == 4:
            return player.round_number > 1 and not group.rep_constitution and group.rule_voting


class OperatRulesChange_Represent(Page):
    form_model = 'player'
    form_fields = ['oper_rule_change_choice']

    @staticmethod
    def is_displayed(player):
        group = player.group
        x = [2, 3]
        if group.id_in_subsession in x:
            return player.round_number > 1 and group.rep_constitution and player.leader_role
        elif group.id_in_subsession == 4:
            return player.round_number > 1 and group.rep_constitution and player.leader_role and group.rule_voting


class ResultsWaitPage0(WaitPage):
    after_all_players_arrive = operational_rules_change

    @staticmethod
    def is_displayed(player):
        group = player.group
        x = [2, 3]
        if group.id_in_subsession in x:
            return player.round_number > 1
        elif group.id_in_subsession == 4:
            return player.round_number > 1 and group.rule_voting


class OperatRulesChange_Feedback(Page):
    pass

    @staticmethod
    def is_displayed(player):
        group = player.group
        x = [2, 3]
        if group.id_in_subsession in x:
            return player.round_number > 1
        elif group.id_in_subsession == 4:
            return player.round_number > 1 and group.rule_voting


class ResultsWaitPage01(WaitPage):
    after_all_players_arrive = vote_reset


class OperatRulesT1(Page):
    pass

    @staticmethod
    def is_displayed(player):
        group = player.group
        return player.round_number == 1 and group.id_in_subsession == 1


class OperatRulesT2T3_Represent(Page):
    pass

    @staticmethod
    def is_displayed(player):
        g = player.group
        return player.round_number == 1 and g.id_in_subsession > 1 and g.rep_constitution and not player.leader_role


class OperatRulesT2T3_RepresentLeader(Page):
    form_model = 'player'
    form_fields = ['area_rule_choice', 'effort_rule_choice', 'monitoring_rule_choice', 'fines_rule_choice']

    @staticmethod
    def is_displayed(player):
        g = player.group
        if player.round_number > 1:
            return g.id_in_subsession > 1 and g.rep_constitution and g.oper_rule_voting and player.leader_role
        else:
            return g.id_in_subsession > 1 and g.rep_constitution and player.leader_role


class OperatRulesT2T3_1(Page):
    form_model = 'player'
    form_fields = ['area_rule_choice', 'effort_rule_choice']

    @staticmethod
    def is_displayed(player):
        g = player.group
        if player.round_number > 1:
            return g.id_in_subsession > 1 and not g.rep_constitution and g.oper_rule_voting
        else:
            return g.id_in_subsession > 1 and not g.rep_constitution


class OperatRulesT2T3_2(Page):
    @staticmethod
    def js_vars(player: Player):
        return dict(my_id=player.id_in_group)

    @staticmethod
    def live_method(player: Player, data):
        group = player.group
        print('monitoring rules start')

        if 'vote' in data:
            try:
                vote = int(data['vote'])
            except Exception:
                print('Invalid message received', data)
                return
            if not vote in C.CHOICES_MONITORING:
                print('Invalid message received', data)
                return
            player.vote = vote
        players = group.get_players()

        tallies = {vote: 0 for vote in C.CHOICES_MONITORING}
        votes = []
        for p in players:
            vote = p.field_maybe_none('vote')
            if vote is not None:
                tallies[vote] += 1
                if tallies[vote] >= C.MAJORITY:
                    group.monitoring_rule = vote
                    return {0: dict(finished=True)}
            votes.append([p.id_in_group, vote])

        # if you don't want to show who voted, use 'tallies' instead of 'votes'.
        #        print('monitoring rule number:', group.monitoring_rule)
        return {0: dict(votes=votes, tallies=tallies)}

    @staticmethod
    def is_displayed(player):
        g = player.group
        if player.round_number > 1:
            return g.id_in_subsession > 1 and not g.rep_constitution and g.oper_rule_voting
        else:
            return g.id_in_subsession > 1 and not g.rep_constitution

    @staticmethod
    def error_message(player: Player, values):
        group = player.group
        # anti-cheating measure
        if group.field_maybe_none('monitoring_rule') is None:
            return "Wala pa na tapos ang amo ni nga page."


class ResultWaitPage5(WaitPage):
    after_all_players_arrive = vote_reset

    @staticmethod
    def is_displayed(player):
        g = player.group
        if player.round_number > 1:
            return g.id_in_subsession > 1 and not g.rep_constitution and g.oper_rule_voting
        else:
            return g.id_in_subsession > 1 and not g.rep_constitution


class OperatRulesT2T3_3(Page):

    @staticmethod
    def js_vars(player: Player):
        return dict(my_id=player.id_in_group)

    @staticmethod
    def live_method(player: Player, data):
        group = player.group
        print('fines rules start')

        if 'vote' in data:
            try:
                vote = int(data['vote'])
            except Exception:
                print('Invalid message received', data)
                return
            if not vote in C.CHOICES_FINES:
                print('Invalid message received', data)
                return
            player.vote = vote
        players = group.get_players()

        tallies = {vote: 0 for vote in C.CHOICES_FINES}
        votes = []
        for p in players:
            vote = p.field_maybe_none('vote')
            if vote is not None:
                tallies[vote] += 1
                if tallies[vote] >= C.MAJORITY:
                    group.fines_rule = vote
                    return {0: dict(finished=True)}
            votes.append([p.id_in_group, vote])

        # if you don't want to show who voted, use 'tallies' instead of 'votes'.
        #        print('fines rule number:', group.fines_rule)
        return {0: dict(votes=votes, tallies=tallies)}

    @staticmethod
    def is_displayed(player: Player):
        g = player.group
        if player.round_number > 1:
            return g.id_in_subsession > 1 and not g.rep_constitution and g.oper_rule_voting
        else:
            return g.id_in_subsession > 1 and not g.rep_constitution

    @staticmethod
    def error_message(player: Player, values):
        group = player.group
        # anti-cheating measure
        if group.field_maybe_none('fines_rule') is None:
            return "Wala pa na tapos ang amo ni nga page."


class ResultWaitPage6(WaitPage):
    after_all_players_arrive = set_operat_rules

    @staticmethod
    def is_displayed(player):
        group = player.group
        return player.round_number == 1 or group.oper_rule_voting


class ResultWaitPage61(WaitPage):
    after_all_players_arrive = operat_rule_history

    @staticmethod
    def is_displayed(player):
        group = player.group
        return player.round_number > 1 and not group.oper_rule_voting


class OperatRulesT2T3_Feedback(Page):
    @staticmethod
    def is_displayed(player):
        g = player.group
        if player.round_number > 1:
            return g.oper_rule_voting and g.id_in_subsession > 1
        else:
            return g.id_in_subsession > 1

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
        return dict(
            a_low_high=C.A_LOW * 0.1,
            a_high_high=C.A_HIGH * 0.1,
            b_low_high=C.B_LOW * 0.1,
            b_high_high=C.B_HIGH * 0.1,
        )


class ResultsWaitPage7(WaitPage):
    body_text = "Pag hulat sa iban nga partisipante mag desisyon."
    after_all_players_arrive = set_payoffs
    print('payoffs set')


class ResultsWaitPage71(WaitPage):
    after_all_players_arrive = set_monitoring
    print("monitoring set")


class ResultsWaitPage72(WaitPage):
    after_all_players_arrive = set_payoffs_after_monitoring
    print("payoffs after monitoring set")

    @staticmethod
    def vars_for_template(player: Player):
        return player.random_numb_detect


class ResultsWaitPage8(WaitPage):
    after_all_players_arrive = random_area_change
    print('area status calculated')

    @staticmethod
    def vars_for_template(player: Player):
        group = player.group
        return group.random_numb


class Feedback(Page):
    @staticmethod
    def vars_for_template(player: Player):
        players = player.group.get_players()
        high_effort_history = ['Manug pangisda {}'.format(p.id_in_group) for p in players if p.effort_choice == 1]
        area_a_entered_history = ['Manug pangisda {}'.format(p.id_in_group) for p in players if p.area_choice == 1]
        return dict(high_effort_history=high_effort_history,
                    area_a_entered_history=area_a_entered_history)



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
        players = player.group.get_players()
        high_effort_history = ['Manug pangisda {}'.format(p.id_in_group) for p in players if p.effort_choice == 1]
        area_a_entered_history = ['Manug pangisda {}'.format(p.id_in_group) for p in players if p.area_choice == 1]
        return dict(high_effort_history=high_effort_history,
                    area_a_entered_history=area_a_entered_history,
                    other_players=player.get_others_in_group())


class Monetary_Punishment(Page):
    form_model = 'player'
    get_form_fields = punishment_fields

    @staticmethod
    def vars_for_template(player: Player):
        players = player.group.get_players()
        high_effort_history = ['Manug pangisda {}'.format(p.id_in_group) for p in players if p.effort_choice == 1]
        area_a_entered_history = ['Manug pangisda {}'.format(p.id_in_group) for p in players if p.area_choice == 1]
        return dict(high_effort_history=high_effort_history,
                    area_a_entered_history=area_a_entered_history,
                    other_players=player.get_others_in_group(),
                    schedule=C.PUNISHMENT_SCHEDULE.items()
                    )


    @staticmethod
    def error_message(player, values):
        tot_pun = sum([int(i) for i in values.values()])
        if tot_pun > player.payoff:
            return 'Hindi ka pwede ka pondo sang subra {} para buhinan ang kita sang iban nga manug hampang'.format(player.payoff)


class ResultsWaitPage9(WaitPage):
    after_all_players_arrive = set_area_state
    print('area state set')


class ResultsWaitPage10(WaitPage):
    after_all_players_arrive = set_payoffs_after_punishment


class ResultsWaitPage11(WaitPage):
    after_all_players_arrive = monitoring_fee
    print('monitoring fee has been paid')


class Results(Page):
    pass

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
                 Introduction,
                 WelcomePage,
                 DataTransfer,
                 DiscussionT4,
                 RulesChangeT4,
                 ResultsWaitPage000,
                 RulesChangeT4_Feedback,
                 ResultsWaitPage0000,
                 ConstitRulesChange,
                 ResultsWaitPage00,
                 ConstitRulesChange_Feedback,
                 ConstitRulesT1T2,
                 ConstitRulesT3,
                 LeaderElection0,
                 LeaderElection1,
                 ResultsWaitPage1,
                 LeaderElection2,
                 ResultsWaitPage2,
                 ResultsWaitPage3,
                 ResultsWaitPage4,
                 LeaderElection_Feedback,
                 OperatRulesChange_Democr,
                 OperatRulesChange_Represent,
                 ResultsWaitPage0,
                 OperatRulesChange_Feedback,
                 ResultsWaitPage01,
                 OperatRulesT1,
                 OperatRulesT2T3_Represent,
                 OperatRulesT2T3_RepresentLeader,
                 OperatRulesT2T3_1,
                 OperatRulesT2T3_2,
                 ResultWaitPage5,
                 OperatRulesT2T3_3,
                 ResultWaitPage6,
                 ResultWaitPage61,
                 OperatRulesT2T3_Feedback,
                 area_choice,
                 effort_choice,
                 ResultsWaitPage7,
                 ResultsWaitPage71,
                 ResultsWaitPage72,
                 ResultsWaitPage8,
                 Feedback,
                 Random,
                 Social_Punishment,
                 Monetary_Punishment,
                 ResultsWaitPage9,
                 ResultsWaitPage10,
                 ResultsWaitPage11,
                 Results,
                 DiscussionPage,
                 ResultsWaitPage5,
                 DiscussionPage_Feedback,
                 EndPage
                 ]

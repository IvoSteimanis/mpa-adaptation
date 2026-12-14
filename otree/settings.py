from os import environ


SESSION_CONFIGS = [
    dict(
        name='fishery_game',
        display_name="Fishery Game",
        app_sequence=[
            'fishery_game_P1',
            'fishery_game_P2',
            'fishery_game_P3',
        ],
        num_demo_participants=20,
    )
]

# if you set a property in SESSION_CONFIG_DEFAULTS, it will be inherited by all configs
# in SESSION_CONFIGS, except those that explicitly override it.
# the session config can be accessed from methods in your apps as self.session.config,
# e.g. self.session.config['participation_fee']

SESSION_CONFIG_DEFAULTS = dict(
    real_world_currency_per_point=1.00, participation_fee=0.00, doc=""
)

DATABASE_URL = environ.get('DATABASE_URL')  # removed for publication

# ADMIN_PASSWORD removed for publication; set OTREE_ADMIN_PASSWORD
PRODUCTION = 1 # uncomment this line to enable production mode
AUTH_LEVEL = environ.get('OTREE_AUTH_LEVEL')
DEBUG = False

PARTICIPANT_FIELDS = ['area_choice_history', 'effort_history', 'cost_of_punishing_history',
                      'punishment_received_history', 'sum_smileys_down_received_history',
                      'sum_smileys_down_sent_history']
SESSION_FIELDS = []

# ISO-639 code
# for example: de, fr, ja, ko, zh-hans
LANGUAGE_CODE = 'en'

# e.g. EUR, GBP, CNY, JPY
REAL_WORLD_CURRENCY_CODE = 'PHP'
USE_POINTS = False
POINTS_CUSTOM_NAME = 'units'


ADMIN_USERNAME = 'admin'
# for security, best to set admin password in an environment variable
ADMIN_PASSWORD = environ.get('OTREE_ADMIN_PASSWORD')

DEMO_PAGE_INTRO_HTML = """
Fishery Game.
"""


SECRET_KEY = environ.get('OTREE_SECRET_KEY')  # removed for publication

INSTALLED_APPS = ['otree']

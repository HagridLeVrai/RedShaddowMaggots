class_name Partie
## Ce qui passe d'un écran à l'autre.

const DIFFICULTES := [
	{"nom": "Intern", "niveau": 1, "critique": 0.05, "rate": 0.35},
	{"nom": "Temp", "niveau": 3, "critique": 0.12, "rate": 0.2},
	{"nom": "Manager", "niveau": 6, "critique": 0.25, "rate": 0.08},
]

static var equipe: Array = ["biscoteau", "jarre", "baguette"]
static var adversaires: Array = [] ## vide = tirage au hasard
static var boss := "" ## un de Loufoques.BOSS : il remplace l'équipe adverse
static var carte := "" ## vide = au hasard parmi Scene3D.CARTES
static var difficulte := 0
static var auto_au_depart := false ## pour les tests
static var graine := 0

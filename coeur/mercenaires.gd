class_name Mercenaires
## Fiches des 9 classes : statistiques, actions et textes. Les personnages loufoques sont dans Loufoques.
##
## Une action :
##   cible  : "ennemi", "ennemis", "allie", "allies" ou "soi"
##   coups  : un multiplicateur d'attaque par coup, chaque coup se joue au bon moment
##   effets : appliqués une fois l'action finie, voir Combat._appliquer_effet ; "sur" change qui les reçoit ("soi" ou "equipe")
##   recharge : tours d'attente ; uber : vrai si l'action vide la jauge d'Über
##   geste  : animation à jouer (la vue s'en sert, pas les règles)
##   fenetre : largeur du bon moment, 1 = normale, moins = plus dur

const ATTAQUE := "Offense"
const DEFENSE := "Defense"
const SOUTIEN := "Support"

## Chaque rôle est avantagé contre le suivant.
const AVANTAGE := {ATTAQUE: SOUTIEN, SOUTIEN: DEFENSE, DEFENSE: ATTAQUE}

const ORDRE := ["scout", "soldier", "pyro", "demoman", "heavy", "engineer", "medic", "sniper", "spy"]

const FICHES := {
	"scout": {
		"nom": "Scout", "role": ATTAQUE, "pv": 820, "attaque": 118, "defense": 70, "vitesse": 122, "taille": 0.98,
		"actions": [
			{"id": "deux_cartouches", "nom": "Both Barrels", "texte": "Two shots at point-blank range. He calls that accuracy.",
				"cible": "ennemi", "coups": [0.55, 0.55], "geste": "fusil"},
			{"id": "batte", "nom": "Batter Up", "texte": "A critical hit stuns the target for one turn.",
				"cible": "ennemi", "coups": [1.25], "geste": "melee", "recharge": 3,
				"effets": [{"type": "etourdi", "tours": 1, "si_critique": true}]},
			{"id": "canette", "nom": "Sponsored Soda", "texte": "Dodges everything for 2 turns and acts again right away. Tastes like metal.",
				"cible": "soi", "coups": [], "geste": "boisson", "uber": true,
				"effets": [{"type": "esquive", "tours": 2}, {"type": "initiative", "valeur": 100.0}]},
		]},
	"soldier": {
		"nom": "Soldier", "role": ATTAQUE, "pv": 1050, "attaque": 121, "defense": 88, "vitesse": 96, "taille": 1.0,
		"actions": [
			{"id": "roquette", "nom": "Rocket", "texte": "One rocket for the target, shrapnel for the neighbors.",
				"cible": "ennemi", "coups": [1.05], "eclats": 0.35, "geste": "roquette"},
			{"id": "saut", "nom": "Rocket Jump", "texte": "He takes off, pays with his own legs, and lands shovel first.",
				"cible": "ennemi", "coups": [1.9], "geste": "saut", "recharge": 3, "fenetre": 0.8,
				"effets": [{"type": "recul", "valeur": 0.07}]},
			{"id": "discours", "nom": "Pep Talk", "texte": "The whole team deals mini-crits for 2 turns. Nobody was listening.",
				"cible": "allies", "coups": [], "geste": "cri", "uber": true,
				"effets": [{"type": "minicrits", "tours": 2}, {"type": "initiative", "valeur": 25.0}]},
		]},
	"pyro": {
		"nom": "Pyro", "role": ATTAQUE, "pv": 960, "attaque": 112, "defense": 82, "vitesse": 104, "taille": 0.98,
		"actions": [
			{"id": "flammes", "nom": "Mmmph", "texte": "Three puffs of fire. The target burns for 3 turns.",
				"cible": "ennemi", "coups": [0.3, 0.3, 0.3], "geste": "flammes", "effets": [{"type": "brulure", "tours": 3}]},
			{"id": "souffle", "nom": "Mmph mmph", "texte": "A big blast of air that delays the target and blows its buffs away.",
				"cible": "ennemi", "coups": [0.6], "geste": "flammes", "recharge": 3,
				"effets": [{"type": "initiative", "valeur": -50.0}, {"type": "dissipe"}]},
			{"id": "arc_en_ciel", "nom": "MMMPH!!", "texte": "Every enemy gets some. Those already burning take crits.",
				"cible": "ennemis", "coups": [0.55, 0.55], "geste": "flammes", "uber": true, "crit_si": "brulure",
				"effets": [{"type": "brulure", "tours": 3}]},
		]},
	"demoman": {
		"nom": "Demoman", "role": DEFENSE, "pv": 1000, "attaque": 124, "defense": 86, "vitesse": 94, "taille": 1.0,
		"actions": [
			{"id": "grenade", "nom": "Rolling Grenade", "texte": "It rolls, it bounces, it always finds someone.",
				"cible": "ennemi", "coups": [1.1], "eclats": 0.25, "geste": "grenade"},
			{"id": "bombes", "nom": "Sticky Bombs", "texte": "Plants bombs on every enemy. They go off on his next turn.",
				"cible": "ennemis", "coups": [], "geste": "grenade", "recharge": 3, "effets": [{"type": "bombes", "valeur": 0.95}]},
			{"id": "charge", "nom": "Bottle Charge", "texte": "He charges. If he gets the kill, he keeps 20% attack as a souvenir.",
				"cible": "ennemi", "coups": [2.6], "geste": "melee", "uber": true, "effets": [{"type": "trophee", "valeur": 0.2}]},
		]},
	"heavy": {
		"nom": "Heavy", "role": DEFENSE, "pv": 1500, "attaque": 104, "defense": 104, "vitesse": 78, "taille": 1.08,
		"actions": [
			{"id": "rafale", "nom": "Overpriced Burst", "texte": "Five volleys. The bullets come out of his paycheck.",
				"cible": "ennemi", "coups": [0.24, 0.24, 0.24, 0.24, 0.24], "geste": "minigun"},
			{"id": "sandwich", "nom": "Sandwich Break", "texte": "Restores 30% health, to himself or to whichever teammate looks sad.",
				"cible": "allie", "coups": [], "geste": "mange", "recharge": 3, "effets": [{"type": "soin", "valeur": 0.30}]},
			{"id": "grosse_colere", "nom": "Big Tantrum", "texte": "Hoses everyone down and draws enemy attacks for 2 turns.",
				"cible": "ennemis", "coups": [0.32, 0.32, 0.32, 0.32], "geste": "minigun", "uber": true,
				"effets": [{"type": "provocation", "tours": 2, "sur": "soi"}]},
		]},
	"engineer": {
		"nom": "Engineer", "role": DEFENSE, "pv": 1000, "attaque": 112, "defense": 84, "vitesse": 98, "taille": 0.96,
		"actions": [
			{"id": "pompe", "nom": "Shotgun", "texte": "An honest shot, from a man with eleven PhDs.",
				"cible": "ennemi", "coups": [1.05], "geste": "fusil"},
			{"id": "tourelle", "nom": "Side Job", "texte": "Builds a sentry or upgrades it, up to level 3. It fires at the start of his turn.",
				"cible": "soi", "coups": [], "geste": "construit", "recharge": 2, "effets": [{"type": "tourelle", "valeur": 1}]},
			{"id": "heures_sup", "nom": "Overtime", "texte": "The sentry jumps to level 3 and empties itself on the whole enemy team.",
				"cible": "ennemis", "coups": [0.6, 0.6], "geste": "construit", "uber": true, "effets": [{"type": "tourelle", "valeur": 3, "sur": "soi"}]},
		]},
	"medic": {
		"nom": "Medic", "role": SOUTIEN, "pv": 920, "attaque": 96, "defense": 80, "vitesse": 108, "taille": 0.98,
		"actions": [
			{"id": "seringues", "nom": "Blood Test", "texte": "Three syringes. He gets half the damage back as health.",
				"cible": "ennemi", "coups": [0.32, 0.32, 0.32], "geste": "fusil", "vol": 0.5},
			{"id": "rayon", "nom": "Healing Beam", "texte": "Restores 28% health, even past the maximum. Side effects are non-refundable.",
				"cible": "allie", "coups": [], "geste": "soigne", "recharge": 2, "effets": [{"type": "soin", "valeur": 0.28, "surplus": true}, {"type": "purge"}]},
			{"id": "uber", "nom": "ÜberCharge", "texte": "He and one ally become untouchable for 2 turns.",
				"cible": "allie", "coups": [], "geste": "soigne", "uber": true,
				"effets": [{"type": "invulnerable", "tours": 2}, {"type": "invulnerable", "tours": 2, "sur": "soi"}]},
		]},
	"sniper": {
		"nom": "Sniper", "role": SOUTIEN, "pv": 780, "attaque": 134, "defense": 66, "vitesse": 100, "taille": 1.02,
		"actions": [
			{"id": "tir_tete", "nom": "Between the Eyes", "texte": "A single shot, hard to line up. When it lands, it hurts even more than a normal crit.",
				"cible": "ennemi", "coups": [1.05], "geste": "fusil", "fenetre": 0.6, "bonus_critique": 0.6},
			{"id": "bocal", "nom": "Suspicious Jar", "texte": "Every enemy takes mini-crits for 2 turns. Don't ask what's in it.",
				"cible": "ennemis", "coups": [], "geste": "grenade", "recharge": 4, "effets": [{"type": "trempe", "tours": 2}]},
			{"id": "vieux_metier", "nom": "A Real Job", "texte": "One enormous shot that ignores defense.",
				"cible": "ennemi", "coups": [3.0], "geste": "fusil", "uber": true, "perce": true, "fenetre": 0.7},
		]},
	"spy": {
		"nom": "Spy", "role": SOUTIEN, "pv": 760, "attaque": 124, "defense": 68, "vitesse": 114, "taille": 1.0,
		"actions": [
			{"id": "revolver", "nom": "Service Revolver", "texte": "He shoots while looking away, for elegance.",
				"cible": "ennemi", "coups": [1.05], "geste": "fusil"},
			{"id": "montre", "nom": "Knockoff Watch", "texte": "Invisible for 2 turns: nobody can target him, and his next hit counts double.",
				"cible": "soi", "coups": [], "geste": "disparait", "recharge": 3, "effets": [{"type": "invisible", "tours": 2}]},
			{"id": "dans_le_dos", "nom": "Exit Interview", "texte": "A knife in the back. Finishes off targets below 25% health.",
				"cible": "ennemi", "coups": [2.4], "geste": "melee", "uber": true, "acheve": 0.25, "fenetre": 0.8},
		]},
}

static func fiche(classe: String) -> Dictionary:
	return FICHES[classe] if FICHES.has(classe) else Loufoques.FICHES[classe]

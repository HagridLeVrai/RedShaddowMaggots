class_name Loufoques
## Fiches des personnages loufoques : des mercenaires officiels étirés et affublés. Leur allure est dans Silhouettes.
##
## En plus de ce que décrit Mercenaires, une action peut dire à la vue :
##   objet, taille, nombre : ce qui est lancé ou tombe du ciel, sa plus grande dimension en mètres, combien par cible (0 = un seul pour tous)
##   couleur : teinte de l'effet ; membre : bras ou jambe qui s'étire ; gonfle : taille multipliée pendant le geste
##   replique : phrase dite au lancement (un moment de Son.voix) ; bruit : son du contact ; annonce : texte affiché en grand, sur une mire de télévision avec mire
##   boss : ce que deviennent ses PV et sa vitesse (multipliés) quand il se bat seul contre une équipe, et le texte affiché quand il s'énerve
##   loterie : un des lots est tiré à chaque fois ; sa force multiplie celle des coups

const ATTAQUE := Mercenaires.ATTAQUE
const DEFENSE := Mercenaires.DEFENSE
const SOUTIEN := Mercenaires.SOUTIEN

const ORDRE := ["tete", "biscoteau", "moustique", "gateau", "jarre", "distributeur", "baguette", "colombe", "pootis", "crabe", "botte", "larsen", "lampe", "pendule", "tonneau", "robotor", "pauling", "hale", "torse_nu", "costaud", "pyrof"]
## Ceux qui savent se battre seuls contre toute une équipe (voir Combattant.promouvoir).
const BOSS := ["robotor", "hale"]
## Mis de côté (belzebroche retiré le 29 décembre 2026), faciles à remettre dans ORDRE.
const RESERVE := ["bras_courts", "bocal", "fee", "zygo", "allo", "godasse", "pigeon", "chantier", "tele", "belzebroche"]

const FICHES := {
	"robotor": {
		"nom": "Big Bullion", "titre": "24 karats, zero mercy", "role": DEFENSE, "pv": 1540, "attaque": 104, "defense": 112, "vitesse": 74, "taille": 1.0,
		"boss": {"pv": 2.8, "vitesse": 2.2, "cri": "THE MARKET PANICS"},
		"actions": [
			{"id": "petite_monnaie", "nom": "Petty Cash", "texte": "Six solid gold bullets. He wants them back afterwards.",
				"cible": "ennemi", "coups": [0.19, 0.19, 0.19, 0.19, 0.19, 0.19], "geste": "minigun", "couleur": Color("ffcf3a")},
			{"id": "valeur_refuge", "nom": "Safe Investment", "texte": "His price climbs: he regains 15% health and deals mini-crits for 2 turns.",
				"cible": "soi", "coups": [], "geste": "antenne", "bruit": "caisse", "annonce": "Gold is up.", "recharge": 4,
				"effets": [{"type": "soin", "valeur": 0.15}, {"type": "minicrits", "tours": 2}]},
			{"id": "krach", "nom": "Market Crash", "texte": "He goes up, and up, then crashes on everyone. Enemies are delayed.",
				"cible": "ennemis", "coups": [1.15], "geste": "ecrase", "bruit": "enclume", "uber": true, "effets": [{"type": "initiative", "valeur": -30.0}]},
		]},
	"pauling": {
		"nom": "Miss Pauling", "titre": "Your file has already been shredded", "role": SOUTIEN, "pv": 940, "attaque": 108, "defense": 80, "vitesse": 112, "taille": 1.0,
		"actions": [
			{"id": "priorite", "nom": "Right of Way", "texte": "She came from the left. The honk comes after.",
				"cible": "ennemi", "coups": [0.95], "geste": "charge", "bruit": "klaxon"},
			{"id": "note_de_frais", "nom": "Expense Report", "texte": "A package falls on a coworker: 28% health and no more debuffs. Sign here, in triplicate.",
				"cible": "allie", "coups": [], "geste": "voeu", "objet": "medikit", "taille": 0.9, "couleur": Color("b46be0"), "recharge": 3,
				"effets": [{"type": "soin", "valeur": 0.28}, {"type": "purge"}]},
			{"id": "sans_temoin", "nom": "No Witnesses", "texte": "The whole team vanishes from the records. Everyone's next attack counts double.",
				"cible": "allies", "coups": [], "geste": "antenne", "bruit": "invisible", "annonce": "Nothing happened here.", "uber": true,
				"effets": [{"type": "invisible", "tours": 2}]},
		]},
	"hale": {
		"nom": "Saxton Hale", "titre": "The boss. Shirt optional", "role": ATTAQUE, "pv": 1120, "attaque": 130, "defense": 86, "vitesse": 92, "taille": 1.0,
		"boss": {"pv": 3.4, "vitesse": 1.7, "cri": "HE ROLLS UP HIS CHEST HAIR"},
		"actions": [
			{"id": "poignee_de_main", "nom": "Firm Handshake", "texte": "The deal is sealed. So is the jaw.",
				"cible": "ennemi", "coups": [1.1], "geste": "melee", "bruit": "poing"},
			{"id": "entretien", "nom": "Job Interview", "texte": "One question only, asked with the forehead. A critical hit stuns the applicant.",
				"cible": "ennemi", "coups": [1.45], "geste": "charge", "bruit": "donk", "recharge": 3, "effets": [{"type": "etourdi", "tours": 1, "si_critique": true}]},
			{"id": "plan_social", "nom": "Downsizing", "texte": "He jumps very high and cuts some positions. All enemies are delayed.",
				"cible": "ennemis", "coups": [1.2], "geste": "ecrase", "gonfle": 1.4, "bruit": "tombe", "uber": true, "effets": [{"type": "initiative", "valeur": -20.0}]},
		]},
	"bocal": {
		"nom": "Mister Jar", "titre": "Vintage 1968, do not shake", "role": SOUTIEN, "pv": 960, "attaque": 114, "defense": 76, "vitesse": 96, "taille": 1.0,
		"actions": [
			{"id": "eclaboussure", "nom": "Splash", "texte": "A free sample. The target is soaked: it will take mini-crits.",
				"cible": "ennemi", "coups": [0.85], "geste": "jet", "objet": "urinejar", "taille": 0.6, "couleur": Color("e8d24a"), "bruit": "bocal",
				"effets": [{"type": "trempe", "tours": 1}]},
			{"id": "cuvee", "nom": "Special Reserve", "texte": "Pours the whole team a glass and restores 22% health. Nobody asks about the year.",
				"cible": "allies", "coups": [], "geste": "distribue", "objet": "urinejar", "taille": 0.5, "couleur": Color("e8d24a"), "recharge": 3,
				"effets": [{"type": "soin", "valeur": 0.22}]},
			{"id": "grandes_eaux", "nom": "Grand Fountain", "texte": "He shakes himself. All enemies are soaked, delayed, and lose their buffs and their dignity.",
				"cible": "ennemis", "coups": [0.6], "geste": "onde", "couleur": Color("e8d24a"), "bruit": "bocal", "uber": true,
				"effets": [{"type": "trempe", "tours": 2}, {"type": "initiative", "valeur": -35.0}, {"type": "dissipe"}]},
		]},
	"tete": {
		"nom": "Big Head", "titre": "All head, nothing underneath", "role": ATTAQUE, "pv": 960, "attaque": 124, "defense": 84, "vitesse": 98, "taille": 1.0,
		"actions": [
			{"id": "coup_de_boule", "nom": "Headbutt", "texte": "He runs, he leans, gravity does the rest.",
				"cible": "ennemi", "coups": [1.1], "geste": "charge", "bruit": "donk"},
			{"id": "tete_a_tete", "nom": "Head to Head", "texte": "A forehead to forehead discussion. A critical hit stuns the target.",
				"cible": "ennemi", "coups": [1.4], "geste": "pique", "bruit": "poele", "recharge": 3, "effets": [{"type": "etourdi", "tours": 1, "si_critique": true}]},
			{"id": "grosse_tete", "nom": "Swelled Head", "texte": "His head doubles in size, then lands on everyone.",
				"cible": "ennemis", "coups": [1.2], "geste": "ecrase", "gonfle": 2.2, "uber": true, "effets": [{"type": "initiative", "valeur": -20.0}]},
		]},
	"biscoteau": {
		"nom": "Major Gains", "titre": "Never trained his legs", "role": ATTAQUE, "pv": 1120, "attaque": 128, "defense": 84, "vitesse": 84, "taille": 1.0,
		"actions": [
			{"id": "droite_gauche", "nom": "Right, Left", "texte": "Two punches. He forgot which one is the right.",
				"cible": "ennemi", "coups": [0.55, 0.55], "geste": "melee"},
			{"id": "accordeon", "nom": "Accordion", "texte": "His arm crosses the field, the hand shows up later. The target is delayed.",
				"cible": "ennemi", "coups": [1.5], "geste": "caoutchouc", "membre": "bras_D", "bruit": "poing", "recharge": 2, "effets": [{"type": "initiative", "valeur": -30.0}]},
			{"id": "ovation", "nom": "Standing Ovation", "texte": "He claps very hard. The blast hits everyone, and a critical hit stuns.",
				"cible": "ennemis", "coups": [1.2], "geste": "onde", "couleur": Color("ffe9c4"), "bruit": "applaudit", "uber": true,
				"effets": [{"type": "etourdi", "tours": 1, "si_critique": true}]},
		]},
	"fee": {
		"nom": "Punch Fairy", "titre": "Grants wishes straight to the jaw", "role": DEFENSE, "pv": 1480, "attaque": 100, "defense": 104, "vitesse": 78, "taille": 1.1,
		"actions": [
			{"id": "perlimpinpin", "nom": "Pixie Dust", "texte": "Five volleys of glitter. 12 gauge.",
				"cible": "ennemi", "coups": [0.24, 0.24, 0.24, 0.24, 0.24], "geste": "minigun", "couleur": Color("ff8fd0")},
			{"id": "voeu", "nom": "Get Well Wish", "texte": "A health kit falls from the sky onto a teammate. Restores 30% health, despite the bump.",
				"cible": "allie", "coups": [], "geste": "voeu", "objet": "medikit", "taille": 0.9, "couleur": Color("ff8fd0"), "recharge": 3,
				"effets": [{"type": "soin", "valeur": 0.30}]},
			{"id": "il_etait_une_fois", "nom": "Once Upon a Time", "texte": "Tells the whole enemy team a story, and draws attacks for 2 turns.",
				"cible": "ennemis", "coups": [0.34, 0.34, 0.34, 0.34], "geste": "minigun", "couleur": Color("ff8fd0"), "uber": true,
				"effets": [{"type": "provocation", "tours": 2, "sur": "soi"}]},
		]},
	"zygo": {
		"nom": "Doctor Grin", "titre": "Smiles most when it's serious", "role": SOUTIEN, "pv": 900, "attaque": 98, "defense": 78, "vitesse": 106, "taille": 1.0,
		"actions": [
			{"id": "blague", "nom": "Joking Aside", "texte": "A laugh that goes through armor: it ignores defense.",
				"cible": "ennemi", "coups": [0.8], "geste": "rires", "perce": true},
			{"id": "rire_jaune", "nom": "Awkward Laugh", "texte": "Everyone waits for the punchline. Enemies are delayed.",
				"cible": "ennemis", "coups": [], "geste": "rigole", "couleur": Color("f0d24b"), "recharge": 3, "effets": [{"type": "initiative", "valeur": -35.0}]},
			{"id": "fou_rire", "nom": "Laughing Fit", "texte": "The whole enemy team is doubled over for one turn.",
				"cible": "ennemis", "coups": [0.4], "geste": "rires", "uber": true, "effets": [{"type": "etourdi", "tours": 1}]},
		]},
	"moustique": {
		"nom": "Olympic Mosquito", "titre": "Stings, runs, repeats", "role": ATTAQUE, "pv": 780, "attaque": 116, "defense": 66, "vitesse": 126, "taille": 1.0,
		"actions": [
			{"id": "piqure", "nom": "Sting", "texte": "Three stings. He keeps half the damage as health.",
				"cible": "ennemi", "coups": [0.34, 0.34, 0.34], "geste": "pique", "bruit": "couteau", "vol": 0.5},
			{"id": "bzzz", "nom": "Bzzzz", "texte": "Impossible to catch for 2 turns. Impossible to ignore, too.",
				"cible": "soi", "coups": [], "geste": "vole", "recharge": 4, "effets": [{"type": "esquive", "tours": 2}]},
			{"id": "don_du_sang", "nom": "Blood Drive", "texte": "He stings every enemy and shares with the team, who never asked for it.",
				"cible": "ennemis", "coups": [0.7], "geste": "zigzag", "bruit": "couteau", "uber": true, "effets": [{"type": "soin", "valeur": 0.15, "sur": "equipe"}]},
		]},
	"allo": {
		"nom": "Hello Sasha", "titre": "You are number 47 in the queue", "role": DEFENSE, "pv": 1440, "attaque": 116, "defense": 106, "vitesse": 82, "taille": 1.0,
		"actions": [
			{"id": "driing", "nom": "Riiing", "texte": "He rings in the target's ear until it picks up.",
				"cible": "ennemi", "coups": [1.0], "geste": "onde", "couleur": Color("bfe3ff"), "bruit": "sonnerie"},
			{"id": "attente", "nom": "On Hold", "texte": "The Four Seasons, on a loop. The target almost loses its turn.",
				"cible": "ennemi", "coups": [0.5], "geste": "jet", "objet": "props_2fort__telephone001", "taille": 1.1, "bruit": "cloche", "recharge": 3,
				"effets": [{"type": "initiative", "valeur": -60.0}]},
			{"id": "hotline", "nom": "Hotline", "texte": "All enemies call him for 2 turns. He heals 35% and answers nobody.",
				"cible": "soi", "coups": [], "geste": "antenne", "bruit": "sonnerie", "annonce": "Estimated wait time: 47 years.", "uber": true,
				"effets": [{"type": "provocation", "tours": 2}, {"type": "soin", "valeur": 0.35}]},
		]},
	"gateau": {
		"nom": "Agent Meringue", "titre": "Undercover at every birthday party", "role": SOUTIEN, "pv": 830, "attaque": 130, "defense": 66, "vitesse": 112, "taille": 1.0,
		"actions": [
			{"id": "bougie", "nom": "Blow Out the Candle", "texte": "A revolver shot, while singing off-key.",
				"cible": "ennemi", "coups": [1.05], "geste": "fusil"},
			{"id": "part", "nom": "Slice of Cake", "texte": "A slice for everyone: 18% health, and no more debuffs. No forks.",
				"cible": "allies", "coups": [], "geste": "distribue", "objet": "items__medkit_large_bday", "taille": 0.6, "couleur": Color("ffd9ec"), "recharge": 3,
				"effets": [{"type": "soin", "valeur": 0.18}, {"type": "purge"}]},
			{"id": "surprise", "nom": "Surprise!", "texte": "He jumps out from behind the cake, which is his head. Finishes off targets below 25% health.",
				"cible": "ennemi", "coups": [2.4], "geste": "surprise", "uber": true, "acheve": 0.25, "fenetre": 0.8},
		]},
	"godasse": {
		"nom": "Sergeant Bigfoot", "titre": "Size 84", "role": ATTAQUE, "pv": 1000, "attaque": 116, "defense": 90, "vitesse": 92, "taille": 1.0,
		"actions": [
			{"id": "coup_de_pied", "nom": "Kick in the Rear", "texte": "His leg crosses the field. The shoe was already there.",
				"cible": "ennemi", "coups": [1.1], "geste": "caoutchouc", "membre": "jambe_D", "bruit": "pietine"},
			{"id": "saut_de_puce", "nom": "Hopscotch", "texte": "He lands on the target with both feet and splashes the neighbors. Tricky to time.",
				"cible": "ennemi", "coups": [1.7], "geste": "ecrase", "eclats": 0.3, "recharge": 3, "fenetre": 0.8},
			{"id": "semelle", "nom": "Divine Sole", "texte": "A boot falls from the sky onto the whole enemy team. It's his size.",
				"cible": "ennemis", "coups": [1.3], "geste": "chute", "objet": "pyro__boot_hat", "taille": 5.5, "nombre": 0, "bruit": "tombe", "uber": true},
		]},
	"pigeon": {
		"nom": "Doctor Pigeon", "titre": "Takes bread as payment", "role": SOUTIEN, "pv": 900, "attaque": 96, "defense": 78, "vitesse": 110, "taille": 1.0,
		"actions": [
			{"id": "voyageur", "nom": "Carrier Pigeon", "texte": "A colleague delivered by registered mail, to the face. Delays the target a little.",
				"cible": "ennemi", "coups": [1.0], "geste": "jet", "objet": "medic__archimedes", "taille": 1.0, "couleur": Color("f4f1ea"), "bruit": "baffe1", "effets": [{"type": "initiative", "valeur": -15.0}]},
			{"id": "miettes", "nom": "Sandwich Crumbs", "texte": "Restores 28% health, even past the maximum, and clears debuffs. The crumbs were on the floor.",
				"cible": "allie", "coups": [], "geste": "voeu", "objet": "c_sandwich", "taille": 1.0, "couleur": Color("f0d9a0"), "recharge": 2,
				"effets": [{"type": "soin", "valeur": 0.28, "surplus": true}, {"type": "purge"}]},
			{"id": "nuee", "nom": "Flock", "texte": "Two waves of pigeons on the enemies. The team regains 20% health.",
				"cible": "ennemis", "coups": [0.5, 0.5], "geste": "chute", "objet": "medic__archimedes", "taille": 1.0, "nombre": 3, "couleur": Color("f4f1ea"), "bruit": "baffe2", "uber": true,
				"effets": [{"type": "soin", "valeur": 0.2, "sur": "equipe"}]},
		]},
	"chantier": {
		"nom": "Roadwork Rick", "titre": "Detour through the jaw", "role": DEFENSE, "pv": 1300, "attaque": 104, "defense": 100, "vitesse": 84, "taille": 1.0,
		"actions": [
			{"id": "panneau", "nom": "Sign Smack", "texte": "The signs were very clear.",
				"cible": "ennemi", "coups": [1.1], "geste": "melee"},
			{"id": "route_barree", "nom": "Road Closed", "texte": "He blocks the way: enemies must target him for 2 turns. He regains 15% health.",
				"cible": "soi", "coups": [], "geste": "barrage", "objet": "props_gameplay__orange_cone001", "taille": 1.0, "recharge": 4,
				"effets": [{"type": "provocation", "tours": 2}, {"type": "soin", "valeur": 0.15}]},
			{"id": "goudron", "nom": "Fresh Tar", "texte": "All enemies burn for 3 turns and move in slow motion.",
				"cible": "ennemis", "coups": [0.55, 0.55], "geste": "flammes", "uber": true,
				"effets": [{"type": "brulure", "tours": 3}, {"type": "initiative", "valeur": -30.0}]},
		]},
	"tele": {
		"nom": "Cathode Ray", "titre": "Live from your defeat", "role": DEFENSE, "pv": 1230, "attaque": 117, "defense": 96, "vitesse": 90, "taille": 1.0,
		"actions": [
			{"id": "teleachat", "nom": "Home Shopping", "texte": "A random item comes out of the screen: a duck, a stove... or a cow.",
				"cible": "ennemi", "coups": [1.0], "geste": "jet", "loterie": [
					{"nom": "A duck. 9.99", "objet": "items__target_duck", "taille": 0.9, "force": 0.5, "bruit": "donk"},
					{"nom": "A phone, busy", "objet": "props_2fort__telephone001", "taille": 1.1, "force": 0.9, "bruit": "sonnerie"},
					{"nom": "A stove, like new", "objet": "props_forest__kitchen_stove", "taille": 1.5, "force": 1.15, "bruit": "enclume"},
					{"nom": "A safe, empty", "objet": "props_spytech__safe", "taille": 1.4, "force": 1.35, "bruit": "enclume"},
					{"nom": "A COW", "objet": "props_2fort__cow001_reference", "taille": 2.8, "force": 1.75, "bruit": "tombe"},
				]},
			{"id": "zapping", "nom": "Channel Surfing", "texte": "He changes the target's channel: no more buffs, and a good delay.",
				"cible": "ennemi", "coups": [0.6], "geste": "onde", "couleur": Color("cfd8e6"), "bruit": "neige", "recharge": 3,
				"effets": [{"type": "initiative", "valeur": -40.0}, {"type": "dissipe"}]},
			{"id": "pub", "nom": "Commercial Break", "texte": "For one turn, nobody can touch the team. It's the law.",
				"cible": "allies", "coups": [], "geste": "antenne", "bruit": "chaine2", "annonce": "We'll be right back after this.", "mire": true, "uber": true,
				"effets": [{"type": "invulnerable", "tours": 1}]},
		]},
	"jarre": {
		"nom": "The Piss Jar", "titre": "Bottled at the source", "role": SOUTIEN, "pv": 940, "attaque": 112, "defense": 76, "vitesse": 98, "taille": 1.0,
		"actions": [
			{"id": "debordement", "nom": "Overflow", "texte": "He leans a little too far. The target is soaked: it will take mini-crits.",
				"cible": "ennemi", "coups": [0.9], "geste": "ecrase", "couleur": Color("e8d24a"), "bruit": "bocal", "effets": [{"type": "trempe", "tours": 1}]},
			{"id": "degustation", "nom": "Tasting", "texte": "Notes of honey, hay and regret. Restores 22% health to the whole team.",
				"cible": "allies", "coups": [], "geste": "distribue", "objet": "urinejar", "taille": 0.5, "couleur": Color("e8d24a"), "recharge": 3,
				"effets": [{"type": "soin", "valeur": 0.22}]},
			{"id": "crue", "nom": "Flood of the Century", "texte": "Lid off. Every enemy is soaked, delayed and stripped of buffs.",
				"cible": "ennemis", "coups": [0.6], "geste": "onde", "couleur": Color("e8d24a"), "bruit": "bocal", "uber": true,
				"effets": [{"type": "trempe", "tours": 2}, {"type": "initiative", "valeur": -35.0}, {"type": "dissipe"}]},
		]},
	"distributeur": {
		"nom": "Pisspenser", "titre": "Warm drinks, no change given", "role": DEFENSE, "pv": 1420, "attaque": 104, "defense": 106, "vitesse": 76, "taille": 1.0,
		"actions": [
			{"id": "tirage", "nom": "On Tap", "texte": "It serves before you've picked. The target is soaked for one turn.",
				"cible": "ennemi", "coups": [0.85], "geste": "jet", "objet": "urinejar", "taille": 0.6, "couleur": Color("e8d24a"), "bruit": "bocal",
				"effets": [{"type": "trempe", "tours": 1}]},
			{"id": "tournee", "nom": "Drinks on the House", "texte": "It's lukewarm, it's free: 18% health for the whole team, and no more debuffs.",
				"cible": "allies", "coups": [], "geste": "distribue", "objet": "medikit", "taille": 0.6, "couleur": Color("e8d24a"), "recharge": 3,
				"effets": [{"type": "soin", "valeur": 0.18}, {"type": "purge"}]},
			{"id": "hors_service", "nom": "Out of Order", "texte": "Enemies bang on the machine for 2 turns. It repairs itself by 35% and keeps the coins.",
				"cible": "soi", "coups": [], "geste": "antenne", "bruit": "tourelle_finie", "annonce": "Out of order. Please shake.", "uber": true,
				"effets": [{"type": "provocation", "tours": 2}, {"type": "soin", "valeur": 0.35}]},
		]},
	"baguette": {
		"nom": "Heavy Fairy", "titre": "Three wishes, zero refunds", "role": DEFENSE, "pv": 1460, "attaque": 104, "defense": 104, "vitesse": 78, "taille": 1.1,
		"actions": [
			{"id": "coup_de_baguette", "nom": "Wand Whack", "texte": "Magic is all in the wrist.",
				"cible": "ennemi", "coups": [1.1], "geste": "melee", "couleur": Color("ff8fd0")},
			{"id": "souhait", "nom": "Wish Granted", "texte": "A health kit falls from the sky onto a teammate. Restores 30% health, bump included.",
				"cible": "allie", "coups": [], "geste": "voeu", "replique": "choisi", "objet": "medikit", "taille": 0.9, "couleur": Color("ff8fd0"), "recharge": 3,
				"effets": [{"type": "soin", "valeur": 0.30}]},
			{"id": "minuit", "nom": "Past Midnight", "texte": "The spell is broken, and so are the noses. He then draws attacks for 2 turns.",
				"cible": "ennemis", "coups": [1.2], "geste": "onde", "couleur": Color("ff8fd0"), "bruit": "poing", "uber": true,
				"effets": [{"type": "provocation", "tours": 2, "sur": "soi"}]},
		]},
	"colombe": {
		"nom": "Archimedes", "titre": "Has seen everyone's insides", "role": SOUTIEN, "pv": 800, "attaque": 104, "defense": 70, "vitesse": 122, "taille": 1.0,
		"actions": [
			{"id": "coup_de_bec", "nom": "Peck Peck Peck", "texte": "Three little pecks, well placed. He keeps half the damage as health.",
				"cible": "ennemi", "coups": [0.33, 0.33, 0.33], "geste": "pique", "bruit": "couteau", "vol": 0.5},
			{"id": "greffe", "nom": "Surprise Transplant", "texte": "He brings back an organ. Restores 28% health, even past the maximum, and clears debuffs.",
				"cible": "allie", "coups": [], "geste": "voeu", "objet": "medikit", "taille": 0.7, "couleur": Color("f4f1ea"), "recharge": 2,
				"effets": [{"type": "soin", "valeur": 0.28, "surplus": true}, {"type": "purge"}]},
			{"id": "volee", "nom": "The Whole Aviary", "texte": "Two waves of colleagues on the enemies. The team regains 20% health.",
				"cible": "ennemis", "coups": [0.5, 0.5], "geste": "chute", "objet": "medic__archimedes", "taille": 1.0, "nombre": 3, "couleur": Color("f4f1ea"), "bruit": "baffe2", "uber": true,
				"effets": [{"type": "soin", "valeur": 0.2, "sur": "equipe"}]},
		]},
	"pootis": {
		"nom": "Pootis", "titre": "Waiting for his dispenser since 2007", "role": ATTAQUE, "pv": 1180, "attaque": 126, "defense": 88, "vitesse": 80, "taille": 1.0,
		"actions": [
			{"id": "gifle", "nom": "Double Slap", "texte": "Tiny arms, big hands. It evens out.",
				"cible": "ennemi", "coups": [0.55, 0.55], "geste": "melee", "bruit": "baffe1"},
			{"id": "pose_ici", "nom": "Pootis Penser Here!", "texte": "His dispenser finally gets delivered, on someone else's head. Splashes the neighbors.",
				"cible": "ennemi", "coups": [1.6], "geste": "chute", "replique": "choisi", "objet": "buildables__dispenser_light", "taille": 1.7, "nombre": 0, "bruit": "enclume", "eclats": 0.3, "recharge": 3},
			{"id": "gueule", "nom": "POOTIS!", "texte": "He repeats his order, louder. All enemies are blown back and delayed.",
				"cible": "ennemis", "coups": [1.2], "geste": "onde", "replique": "choisi", "couleur": Color("ffe9c4"), "bruit": "explosion1", "gonfle": 1.5, "uber": true,
				"effets": [{"type": "initiative", "valeur": -30.0}]},
		]},
	"bras_courts": {
		"nom": "Short Arms", "titre": "Can't reach his own sandwich", "role": ATTAQUE, "pv": 1180, "attaque": 126, "defense": 88, "vitesse": 80, "taille": 1.0,
		"actions": [
			{"id": "gifle", "nom": "Double Slap", "texte": "Tiny arms, big hands. It evens out.",
				"cible": "ennemi", "coups": [0.55, 0.55], "geste": "melee", "bruit": "baffe1"},
			{"id": "pose_ici", "nom": "Special Delivery", "texte": "A dispenser, dropped on someone's head. Splashes the neighbors.",
				"cible": "ennemi", "coups": [1.6], "geste": "chute", "objet": "buildables__dispenser_light", "taille": 1.7, "nombre": 0, "bruit": "enclume", "eclats": 0.3, "recharge": 3},
			{"id": "gueule", "nom": "Big Mouth", "texte": "He yells what he can't grab. All enemies are blown back and delayed.",
				"cible": "ennemis", "coups": [1.2], "geste": "onde", "couleur": Color("ffe9c4"), "bruit": "explosion1", "gonfle": 1.5, "uber": true,
				"effets": [{"type": "initiative", "valeur": -30.0}]},
		]},
	"crabe": {
		"nom": "Spy Crab", "titre": "Stealthy, but only sideways", "role": ATTAQUE, "pv": 800, "attaque": 124, "defense": 68, "vitesse": 118, "taille": 1.0,
		"actions": [
			{"id": "pince", "nom": "Ankle Pinch", "texte": "He comes in from the side, as always. A critical hit stuns the target.",
				"cible": "ennemi", "coups": [1.05], "geste": "pique", "bruit": "claque", "effets": [{"type": "etourdi", "tours": 1, "si_critique": true}]},
			{"id": "maree_basse", "nom": "Low Tide", "texte": "He stares at the ceiling. Nowhere to be found for 2 turns, and nobody dares ask.",
				"cible": "soi", "coups": [], "geste": "vole", "recharge": 4, "effets": [{"type": "esquive", "tours": 2}]},
			{"id": "plateau", "nom": "Seafood Platter", "texte": "He zigzags around pinching everyone, without ever straightening his knees.",
				"cible": "ennemis", "coups": [1.15], "geste": "zigzag", "bruit": "claque", "uber": true, "effets": [{"type": "initiative", "valeur": -20.0}]},
		]},
	"torse_nu": {
		"nom": "Buff Soldier", "titre": "Court-martialed for one missing shirt", "role": DEFENSE, "pv": 1240, "attaque": 116, "defense": 98, "vitesse": 88, "taille": 1.0,
		"actions": [
			{"id": "bras_nus", "nom": "Right to Bare Arms", "texte": "Two punches, protected by the Constitution.",
				"cible": "ennemi", "coups": [0.55, 0.55], "geste": "melee"},
			{"id": "pecs", "nom": "Flex Break", "texte": "Enemies can't look away: they must target him for 2 turns. He regains 15% health.",
				"cible": "soi", "coups": [], "geste": "antenne", "bruit": "clairon", "annonce": "Left one. Right one. Left one.", "recharge": 4,
				"effets": [{"type": "provocation", "tours": 2}, {"type": "soin", "valeur": 0.15}]},
			{"id": "tenue_reglementaire", "nom": "Dress Code Violation", "texte": "He lands on the whole enemy team, chest first. They lose their buffs and some dignity.",
				"cible": "ennemis", "coups": [1.15], "geste": "ecrase", "uber": true, "effets": [{"type": "initiative", "valeur": -25.0}, {"type": "dissipe"}]},
		]},
	"costaud": {
		"nom": "Muscly Pyro", "titre": "Mmmph day is leg day", "role": ATTAQUE, "pv": 1080, "attaque": 120, "defense": 86, "vitesse": 92, "taille": 1.0,
		"actions": [
			{"id": "deux_series", "nom": "Two Sets of Chop", "texte": "Two swings of the axe. Always crits on a burning target.",
				"cible": "ennemi", "coups": [0.5, 0.5], "geste": "melee", "crit_si": "brulure"},
			{"id": "echauffement", "nom": "Warm-Up", "texte": "A stretch so intense that the target catches fire for 3 turns.",
				"cible": "ennemi", "coups": [0.6], "geste": "onde", "couleur": Color("ff8a2a"), "bruit": "feu", "recharge": 2, "effets": [{"type": "brulure", "tours": 3}]},
			{"id": "record", "nom": "Personal Best", "texte": "A running start, then everything into one hit. Always crits on a burning target.",
				"cible": "ennemi", "coups": [2.4], "geste": "charge", "bruit": "hache", "uber": true, "crit_si": "brulure"},
		]},
	"pyrof": {
		"nom": "Female Pyro", "titre": "Mmmph mmph, but politely", "role": ATTAQUE, "pv": 900, "attaque": 118, "defense": 76, "vitesse": 114, "taille": 1.0,
		"actions": [
			{"id": "bien_affutee", "nom": "Axe Nicely", "texte": "One clean swing of the axe. The target loses its place in line.",
				"cible": "ennemi", "coups": [1.0], "geste": "melee", "effets": [{"type": "initiative", "valeur": -15.0}]},
			{"id": "coucou", "nom": "Mmph, Behind You", "texte": "Gone in a puff of smoke, back with an axe. Tricky to time.",
				"cible": "ennemi", "coups": [1.75], "geste": "surprise", "recharge": 3, "fenetre": 0.8},
			{"id": "tournee", "nom": "House Warming", "texte": "A visit to every enemy, with a gift each. They burn for 3 turns.",
				"cible": "ennemis", "coups": [0.8], "geste": "zigzag", "bruit": "hache", "uber": true, "effets": [{"type": "brulure", "tours": 3}]},
		]},
	"botte": {
		"nom": "American Boot", "titre": "Twice the size, left one still missing", "role": ATTAQUE, "pv": 1020, "attaque": 118, "defense": 92, "vitesse": 90, "taille": 1.0,
		"actions": [
			{"id": "savate", "nom": "Kickoff", "texte": "It takes its own run-up.",
				"cible": "ennemi", "coups": [1.1], "geste": "charge", "bruit": "pietine"},
			{"id": "talon", "nom": "Heel Drop", "texte": "It jumps on the target and splashes the neighbors. Tricky to time.",
				"cible": "ennemi", "coups": [1.7], "geste": "ecrase", "eclats": 0.3, "recharge": 3, "fenetre": 0.8},
			{"id": "soldes", "nom": "Everything Must Go", "texte": "The rest of the stock falls from the sky onto the other team.",
				"cible": "ennemis", "coups": [0.65, 0.65], "geste": "chute", "objet": "pyro__boot_hat", "taille": 1.4, "nombre": 3, "bruit": "tombe", "uber": true},
		]},
	"larsen": {
		"nom": "Madame Feedback", "titre": "Your call is very important to her", "role": SOUTIEN, "pv": 900, "attaque": 104, "defense": 78, "vitesse": 108, "taille": 1.0,
		"actions": [
			{"id": "test_micro", "nom": "Testing, One, Two", "texte": "A mic check straight in the ear. Ignores defense.",
				"cible": "ennemi", "coups": [0.85], "geste": "onde", "couleur": Color("7fc4d6"), "bruit": "sonnerie", "perce": true},
			{"id": "rappel", "nom": "Read the Rules", "texte": "Article 12, paragraph 3: enemies lose their buffs and fall behind schedule.",
				"cible": "ennemis", "coups": [], "geste": "rigole", "couleur": Color("7fc4d6"), "recharge": 3, "effets": [{"type": "initiative", "valeur": -30.0}, {"type": "dissipe"}]},
			{"id": "exercice", "nom": "Fire Drill", "texte": "Everyone exits calmly. For one turn, nobody can touch the team.",
				"cible": "allies", "coups": [], "geste": "antenne", "bruit": "sonnerie", "annonce": "This is a drill. Except for you.", "uber": true,
				"effets": [{"type": "invulnerable", "tours": 1}]},
		]},
	"belzebroche": {
		"nom": "Beelzebroil", "titre": "Slow roast, fast damnation", "role": DEFENSE, "pv": 1320, "attaque": 108, "defense": 100, "vitesse": 82, "taille": 1.0,
		"actions": [
			{"id": "coup_de_poele", "nom": "Frying Pan", "texte": "Genuine cast iron, guaranteed for eternity.",
				"cible": "ennemi", "coups": [1.1], "geste": "melee", "bruit": "poele"},
			{"id": "pacte", "nom": "Fine Print", "texte": "Enemies must target him for 2 turns. He regains 15% health, and their signatures.",
				"cible": "soi", "coups": [], "geste": "antenne", "bruit": "cloche", "annonce": "Sign here, here and here.", "recharge": 4,
				"effets": [{"type": "provocation", "tours": 2}, {"type": "soin", "valeur": 0.15}]},
			{"id": "thermostat", "nom": "Thermostat 666", "texte": "All enemies burn for 3 turns. Remember to flip them halfway through.",
				"cible": "ennemis", "coups": [0.55, 0.55], "geste": "flammes", "uber": true, "effets": [{"type": "brulure", "tours": 3}]},
		]},
	"lampe": {
		"nom": "Mister Lamppost", "titre": "Secret agent, visible from two miles away", "role": SOUTIEN, "pv": 860, "attaque": 116, "defense": 72, "vitesse": 114, "taille": 1.0,
		"actions": [
			{"id": "pleins_feux", "nom": "High Beams", "texte": "He shines right in the target's face. It loses its buffs and a little time.",
				"cible": "ennemi", "coups": [0.95], "geste": "onde", "couleur": Color("fff2b8"), "bruit": "clic", "effets": [{"type": "initiative", "valeur": -15.0}, {"type": "dissipe"}]},
			{"id": "extinction", "nom": "Lights Out", "texte": "Light off: nowhere to be found for 2 turns. He bumps into things too.",
				"cible": "soi", "coups": [], "geste": "vole", "recharge": 4, "effets": [{"type": "esquive", "tours": 2}]},
			{"id": "court_circuit", "nom": "Short Circuit", "texte": "The whole block goes dark. A critical hit stuns the enemies.",
				"cible": "ennemis", "coups": [1.1], "geste": "onde", "couleur": Color("fff2b8"), "bruit": "explosion2", "uber": true,
				"effets": [{"type": "etourdi", "tours": 1, "si_critique": true}]},
		]},
	"pendule": {
		"nom": "Ten to Noon", "titre": "Has been waiting for you for an hour", "role": ATTAQUE, "pv": 820, "attaque": 116, "defense": 68, "vitesse": 124, "taille": 1.0,
		"actions": [
			{"id": "tic_tac", "nom": "Tick, Tock", "texte": "One slap per second, for two seconds.",
				"cible": "ennemi", "coups": [0.55, 0.55], "geste": "melee", "bruit": "donk"},
			{"id": "retard", "nom": "Train Delay", "texte": "The target is kindly asked to wait. It loses almost a whole turn.",
				"cible": "ennemi", "coups": [0.6], "geste": "charge", "bruit": "cloche", "recharge": 3, "effets": [{"type": "initiative", "valeur": -60.0}]},
			{"id": "heure_d_hiver", "nom": "Daylight Saving", "texte": "He sets everyone back an hour, with his head.",
				"cible": "ennemis", "coups": [1.0], "geste": "zigzag", "bruit": "cloche", "uber": true, "effets": [{"type": "initiative", "valeur": -45.0}]},
		]},
	"tonneau": {
		"nom": "Uncle Keg", "titre": "Barrel-aged, and it shows", "role": DEFENSE, "pv": 1440, "attaque": 106, "defense": 104, "vitesse": 78, "taille": 1.0,
		"actions": [
			{"id": "roule", "nom": "Roll Out the Barrel", "texte": "He builds up speed. He doesn't know how to stop.",
				"cible": "ennemi", "coups": [1.05], "geste": "charge", "bruit": "tombe"},
			{"id": "coup_de_seau", "nom": "False Bottom", "texte": "He tucks his head in: enemies must target him for 2 turns. He regains 15% health.",
				"cible": "soi", "coups": [], "geste": "antenne", "bruit": "donk", "annonce": "Nobody's home.", "recharge": 4,
				"effets": [{"type": "provocation", "tours": 2}, {"type": "soin", "valeur": 0.15}]},
			{"id": "mise_en_perce", "nom": "Tapping the Keg", "texte": "He crashes down on everyone. It smells of oak for weeks.",
				"cible": "ennemis", "coups": [1.2], "geste": "ecrase", "bruit": "tombe", "uber": true, "effets": [{"type": "initiative", "valeur": -20.0}]},
		]},
}

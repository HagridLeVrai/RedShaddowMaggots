extends SceneTree
## godot --headless --path . -s tests/test_coeur.gd
## Vérifie les règles, puis joue des centaines de combats pour mesurer l'équilibrage.

const COMBATS := 700 ## par profil de joueur

var erreurs := 0
var critique := 0.15 ## chance de coup parfait de l'ordinateur

func verifie(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		print("ÉCHEC : ", message)

func _init() -> void:
	regles()
	campagne_auto()
	boss_auto()
	print("Erreurs : ", erreurs)
	quit(1 if erreurs else 0)

func duel(a: String, b: String) -> Combat:
	return Combat.new([Combattant.new(a, 0, 0)], [Combattant.new(b, 1, 0)], 7)

func tour_de(c: Combat, qui: Combattant) -> void:
	for x in c.tous():
		x.initiative = 0.0
	qui.initiative = 100.0
	c.prochain()

func joue(c: Combat, id: String, cible: Combattant, moment := Combat.Moment.BON, adresse := Combat.Moment.BON) -> void:
	var action := c.actif.action(id)
	c.lancer(c.actif, action, cible)
	for i in action.coups.size():
		c.frapper(moment, adresse)
	c.conclure()

func regles() -> void:
	# Le moment change les dégâts, et une parade parfaite les réduit de 75 %.
	var pertes := {}
	for m in [0, 1, 2]:
		var c := duel("soldier", "soldier")
		tour_de(c, c.camps[0][0])
		joue(c, "roquette", c.camps[1][0], m)
		pertes[m] = c.camps[1][0].pv_max - c.camps[1][0].pv
	verifie(pertes[0] < pertes[1] and pertes[1] < pertes[2], "le moment doit compter %s" % pertes)
	for m in [0, 2]:
		var c := duel("soldier", "soldier")
		tour_de(c, c.camps[1][0])
		joue(c, "roquette", c.camps[0][0], m)
		pertes[m] = c.camps[0][0].pv_max - c.camps[0][0].pv
	verifie(absf(pertes[2] / pertes[0] - 0.25) < 0.02, "parade parfaite %s" % pertes)

	# Übercharge : plus aucun dégât, et elle finit par s'arrêter.
	var c := duel("medic", "soldier")
	var medic: Combattant = c.camps[0][0]
	var soldier: Combattant = c.camps[1][0]
	medic.uber = 100.0
	tour_de(c, medic)
	joue(c, "uber", medic)
	tour_de(c, soldier)
	joue(c, "roquette", medic)
	verifie(medic.pv == medic.pv_max, "invulnérable")
	for i in 2:
		tour_de(c, medic)
		joue(c, "seringues", soldier)
	verifie(not medic.a("invulnerable"), "l'Übercharge s'arrête")

	# Recharge : 3 tours d'attente.
	c = duel("heavy", "scout")
	var heavy: Combattant = c.camps[0][0]
	heavy.pv = 500
	tour_de(c, heavy)
	joue(c, "sandwich", heavy)
	verifie(heavy.pv == 950, "sandwich : %s" % heavy.pv)
	for i in 3:
		verifie(not heavy.disponible(heavy.action("sandwich")), "sandwich en recharge %d" % i)
		tour_de(c, heavy)
		joue(c, "rafale", c.camps[1][0], 0)
	verifie(heavy.disponible(heavy.action("sandwich")), "sandwich de retour")

	# Bombes : rien à la pose, explosion au tour suivant du Demoman.
	c = duel("demoman", "heavy")
	var cible: Combattant = c.camps[1][0]
	tour_de(c, c.camps[0][0])
	joue(c, "bombes", cible)
	verifie(cible.pv == cible.pv_max and cible.a("bombes"), "bombes posées")
	tour_de(c, c.camps[0][0])
	verifie(cible.pv < cible.pv_max and not cible.a("bombes"), "bombes explosées")

	# Spy invisible : pas ciblable s'il a un collègue, et coup doublé.
	var spy := Combattant.new("spy", 0, 0)
	var pote := Combattant.new("heavy", 0, 1)
	c = Combat.new([spy, pote], [Combattant.new("soldier", 1, 0)], 7)
	tour_de(c, spy)
	joue(c, "montre", spy)
	verifie(c.ciblables(c.camps[1][0], {"cible": "ennemi"}) == [pote], "Spy invisible")
	tour_de(c, spy)
	joue(c, "revolver", c.camps[1][0])
	verifie(not spy.a("invisible"), "Spy visible après le tir")

	# Étourdi : le tour est perdu, puis tout revient à la normale.
	c = duel("scout", "heavy")
	tour_de(c, c.camps[0][0])
	joue(c, "batte", c.camps[1][0], Combat.Moment.PARFAIT)
	for x in c.tous():
		x.initiative = 0.0
	c.camps[1][0].initiative = 100.0
	verifie(c.prochain() == null, "Heavy étourdi")
	verifie(not c.camps[1][0].a("etourdi"), "étourdi un seul tour")

	# Tourelle : monte de niveau et tire toute seule.
	c = duel("engineer", "heavy")
	tour_de(c, c.camps[0][0])
	joue(c, "tourelle", c.camps[0][0])
	tour_de(c, c.camps[0][0])
	verifie(c.camps[1][0].pv < c.camps[1][0].pv_max, "la tourelle tire")

	# Loterie : un lot est tiré, et sa force change les dégâts.
	var forces := {}
	for graine in range(1, 30):
		c = Combat.new([Combattant.new("tele", 0, 0)], [Combattant.new("allo", 1, 0)], graine)
		tour_de(c, c.camps[0][0])
		joue(c, "teleachat", c.camps[1][0])
		forces[c.en_cours().objet] = c.camps[1][0].pv_max - c.camps[1][0].pv
	verifie(forces.size() == 5, "les 5 lots sortent : %s" % forces.size())
	verifie(forces.props_2fort__cow001_reference > 2.5 * forces.items__target_duck, "la vache fait plus mal que le canard")

	# Effet "equipe" : une attaque sur les ennemis soigne toute l'équipe de l'auteur, pas eux.
	var moustique := Combattant.new("moustique", 0, 0)
	pote = Combattant.new("heavy", 0, 1)
	pote.pv = 700
	c = Combat.new([moustique, pote], [Combattant.new("soldier", 1, 0)], 7)
	moustique.uber = 100.0
	tour_de(c, moustique)
	joue(c, "don_du_sang", c.camps[1][0])
	verifie(pote.pv == 925, "don du sang : %s" % pote.pv)
	verifie(c.camps[1][0].pv < c.camps[1][0].pv_max, "les ennemis ne sont pas soignés")

	# Page de pub : toute l'équipe est intouchable au tour suivant, et seulement celui-là.
	var tele := Combattant.new("tele", 0, 0)
	pote = Combattant.new("heavy", 0, 1)
	soldier = Combattant.new("soldier", 1, 0)
	c = Combat.new([tele, pote], [soldier], 7)
	tele.uber = 100.0
	tour_de(c, tele)
	joue(c, "pub", tele)
	tour_de(c, soldier)
	joue(c, "roquette", pote)
	verifie(pote.pv == pote.pv_max, "la pub protège l'équipe")
	for x in [tele, pote]:
		tour_de(c, x)
		joue(c, x.actions[0].id, soldier)
	verifie(not tele.a("invulnerable") and not pote.a("invulnerable"), "la pub s'arrête")

func partie(a: Array, b: Array, adresse_joueur: Array, graine: int, niveaux := [1, 1], boss := false) -> Dictionary:
	var rouges := []
	var bleus := []
	for i in a.size():
		rouges.append(Combattant.new(a[i], 0, i, niveaux[0]))
	for i in b.size():
		bleus.append(Combattant.new(b[i], 1, i, niveaux[1]))
		if boss:
			bleus[i].promouvoir()
	var c := Combat.new(rouges, bleus, graine)
	while c.gagnant() == -1 and c.tours < 400:
		var qui := c.prochain()
		c.vider_journal()
		if qui == null:
			continue
		var choix := Cerveau.choisir(c, qui)
		c.lancer(qui, choix.action, choix.cible)
		for i in choix.action.coups.size():
			var t := c.hasard.randf()
			var m := 2 if t < adresse_joueur[0] else (1 if t < adresse_joueur[1] else 0)
			c.frapper(m, 2 if c.hasard.randf() < critique else 1)
		c.conclure()
		for e in c.vider_journal():
			if e.type == "degats" and (is_nan(e.valeur) or e.valeur < 0):
				erreurs += 1
	if c.tours >= 400:
		erreurs += 1
		print("Combat sans fin : ", a, b)
	return {"gagnant": c.gagnant(), "tours": c.tours}

## Une équipe au hasard contre chaque boss, aux trois difficultés du jeu.
func boss_auto() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 43
	for b in Loufoques.BOSS:
		for profil in [["debutant", [0.1, 0.55]], ["moyen", [0.3, 0.8]], ["fort", [0.65, 0.95]]]:
			var ligne := []
			for d in Partie.DIFFICULTES:
				var v := 0
				var t := 0
				critique = d.critique
				for n in 300:
					var tirage: Array = (Loufoques.ORDRE + Mercenaires.ORDRE).filter(func(x): return x != b)
					var a := []
					for i in 3:
						a.append(tirage.pop_at(r.randi() % tirage.size()))
					var p := partie(a, [b], profil[1], n + 1, [3, d.niveau], true)
					t += p.tours
					v += 1 if p.gagnant == 0 else 0
				ligne.append("%s %d %% (%.0f tours)" % [d.nom, v / 3, t / 300.0])
			print("boss %s, joueur %s : %s" % [b, profil[0], ", ".join(ligne)])
	critique = 0.15

func campagne_auto() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 42
	var joues := {}
	var gagnes := {}
	var tous: Array = Loufoques.ORDRE + Mercenaires.ORDRE
	for profil in [["debutant", [0.1, 0.55]], ["moyen", [0.3, 0.8]], ["fort", [0.65, 0.95]]]:
		var v := 0
		var t := 0
		for n in COMBATS:
			var tirage := tous.duplicate()
			var a := []
			var b := []
			for i in 3:
				a.append(tirage.pop_at(r.randi() % tirage.size()))
			tirage = tous.duplicate()
			for i in 3:
				b.append(tirage.pop_at(r.randi() % tirage.size()))
			var p := partie(a, b, profil[1], n + 1)
			t += p.tours
			for x in a:
				joues[x] = joues.get(x, 0) + 1
				if p.gagnant == 0:
					gagnes[x] = gagnes.get(x, 0) + 1
			if p.gagnant == 0:
				v += 1
		print("3 contre 3, joueur %s : %d %% de victoires, %.1f tours" % [profil[0], 100 * v / COMBATS, t / float(COMBATS)])
	for x in tous:
		print("  %-9s %d %%" % [x, 100 * gagnes.get(x, 0) / joues[x]])

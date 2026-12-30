extends Scene3D
## Met en scène un Combat : lit son journal et transforme chaque événement en images.

signal choix_fait

var combat: Combat
var acteurs := {} ## Combattant -> Acteur
var camera: CameraCombat
var effets: Effets3D
var hud: Hud
var gags: Gags

var _action: Dictionary = {}
var _cible: Acteur
var _choisit := false
var _vue_choix := "" ## ce que montre la caméra pendant le choix : "ennemis" ou "equipe"
var _canon_lance := false ## le minigun est en action, entre sa mise en route et son arrêt
var _rafales := 0 ## rafales en train de partir : appuyer tôt sur l'anneau lance la suivante avant la fin de l'autre
var _bilan := {"parfaits": 0, "parades": 0, "degats": 0.0, "plus_gros": 0.0}
## Distance entre le milieu du terrain et chaque équipe.
const LIGNE := 3.0
## Gestes où l'attaquant quitte sa place : la caméra doit le suivre.
const BOUGENT := ["melee", "flammes", "saut", "ecrase", "charge", "pique", "surprise", "zigzag"]
## Bruit de l'arme de mêlée de chaque classe.
const CONTACTS := {"scout": "batte", "soldier": "hache", "demoman": "bouteille", "spy": "couteau"}

func _ready() -> void:
	planter_le_decor()
	camera = CameraCombat.new()
	add_child(camera)
	camera.make_current()
	effets = Effets3D.new()
	add_child(effets)
	_former_les_equipes()
	hud = Hud.new()
	add_child(hud)
	hud.barres.camera = camera
	camera.coupee.connect(hud.apres_coupe)
	hud.barres.acteurs = acteurs.values()
	hud.auto = Partie.auto_au_depart
	hud.action_choisie.connect(_sur_action)
	hud.quitter.connect(func(): _changer("res://vue/accueil.tscn"))
	hud.rejouer.connect(func(): _changer("res://vue/combat_3d.tscn"))
	gags = Gags.creer(camera, effets, hud)
	add_child(gags)
	_boucle()

func _changer(scene: String) -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(scene)

func _former_les_equipes() -> void:
	var r := RandomNumberGenerator.new()
	if Partie.graine:
		r.seed = Partie.graine
	var bleus: Array = [Partie.boss] if Partie.boss else Partie.adversaires.duplicate()
	var tirage := Loufoques.ORDRE.filter(func(x): return not x in Partie.equipe)
	while not Partie.boss and bleus.size() < Partie.equipe.size():
		bleus.append(tirage.pop_at(r.randi() % tirage.size()))
	var niveau: int = Partie.DIFFICULTES[Partie.difficulte].niveau
	var camps := [[], []]
	for i in Partie.equipe.size():
		camps[0].append(Combattant.new(Partie.equipe[i], 0, i, 3))
	for i in bleus.size():
		camps[1].append(Combattant.new(bleus[i], 1, i, niveau))
	if Partie.boss:
		camps[1][0].promouvoir()
	combat = Combat.new(camps[0], camps[1], Partie.graine)
	for camp in 2:
		var n: int = camps[camp].size()
		for i in n:
			var rang := i - (n - 1) / 2.0
			var z := rang * 1.95 - 0.2
			var x := (-1.0 if camp == 0 else 1.0) * (LIGNE + rang * 0.5) # en éventail, pour que personne ne cache personne
			var a := Acteur.creer(camps[camp][i], Vector3(x, 0, z))
			add_child(a)
			acteurs[camps[camp][i]] = a

func pause(duree: float) -> void:
	await get_tree().create_timer(duree, true, false, false).timeout

# --- Déroulé ----------------------------------------------------------------

func _boucle() -> void:
	Son.musique("combat%d" % (1 + randi() % 2))
	await pause(0.6)
	hud.annoncer("GET TO WORK!")
	if lieu:
		hud.bandeau("Today's job site", lieu, 0)
	acteurs[combat.camps[0].pick_random()].dire("choisi", 1.0, true)
	await pause(1.2)
	if Partie.boss:
		await _presenter(acteurs[combat.camps[1][0]], {"nom": "%d HP, one against all" % combat.camps[1][0].pv_max})
		camera.plan_large()
		for x in acteurs.values():
			x.montrer(true)
			x.se_poser()
		await pause(0.6)
	while combat.gagnant() == -1:
		var c := combat.prochain()
		hud.montrer_ordre([combat.actif] + combat.prevision(6))
		await _lire()
		if c == null:
			await pause(0.5)
			continue
		var choix := {}
		if c.camp == 0 and not hud.auto:
			choix = await _demander(c)
		else:
			camera.plan_large()
			await pause(0.35)
			choix = Cerveau.choisir(combat, c)
		await _jouer_action(c, choix.action, choix.cible)
	await _terminer()

func _terminer() -> void:
	var gagne := combat.gagnant() == 0
	Engine.time_scale = 1.0
	var centre := Vector3(-LIGNE if gagne else LIGNE, 0, -0.2)
	camera.plan_groupe(centre, 1.0 if gagne else -1.0)
	Son.musique("victoire" if gagne else "defaite", false)
	var survivants := combat.vivants(combat.gagnant())
	if not survivants.is_empty():
		acteurs[survivants.pick_random()].dire("joie", 1.0, true)
	for c in survivants:
		acteurs[c].jouer("victoire", 6.0)
		acteurs[c].modele.grimacer({"rire": 3.0}, 60.0)
	await pause(1.6)
	hud.fin(gagne, [
		"%d turns, %d perfect hits, %d perfect blocks" % [combat.tours, _bilan.parfaits, _bilan.parades],
		"%d damage dealt, biggest hit: %d" % [_bilan.degats, _bilan.plus_gros]])
	set_meta("fini", true) # lu par tests/combat_complet.gd

# --- Choix du joueur --------------------------------------------------------

func _demander(c: Combattant) -> Dictionary:
	var a: Acteur = acteurs[c]
	a.jouer("vise", 6.0)
	a.dire("oui", 0.4)
	_choisit = true
	_prendre(c, c.actions[0])
	while _choisit:
		await get_tree().process_frame
		if hud.auto and _choisit: # AUTO activé pendant le choix
			_choisit = false
			_nettoyer_choix()
			return Cerveau.choisir(combat, c)
	_nettoyer_choix()
	return {"action": _action, "cible": _cible.c}

func _nettoyer_choix() -> void:
	_vue_choix = ""
	for x in acteurs.values():
		x.montrer(true)
	hud.cacher_actions()
	hud.conseil("")
	hud.barres.ciblables = []
	hud.barres.cible = null

func _prendre(c: Combattant, action: Dictionary) -> void:
	_action = action
	var liste := combat.ciblables(c, action).map(func(x): return acteurs[x])
	hud.barres.ciblables = liste
	if _cible == null or not _cible in liste:
		_cible = liste[0]
		if action.cible == "allie": # le plus abîmé d'abord
			for x in liste:
				if x.c.pv / x.c.pv_max < _cible.c.pv / _cible.c.pv_max:
					_cible = x
	hud.barres.cible = _cible
	hud.montrer_actions(c, action)
	var vue := "equipe" if action.cible in ["allie", "allies", "soi"] else "ennemis"
	if vue == _vue_choix:
		return
	_vue_choix = vue
	camera.couper()
	for x in combat.camps[0]:
		acteurs[x].montrer(vue == "equipe" or x == c or not x.vivant())
	if vue == "equipe":
		camera.plan_groupe(Vector3(-LIGNE, 0, -0.2), 1.0)
	else:
		camera.plan_choix(acteurs[c])

func _sur_action(action: Dictionary) -> void:
	if not _choisit:
		return
	if action.id == _action.get("id", ""):
		_valider()
	else:
		_prendre(combat.actif, action)

func _valider() -> void:
	if _choisit and _cible:
		_choisit = false

func _acteur_sous(point: Vector2) -> Acteur:
	var trouve: Acteur
	var proche := 95.0
	for a: Acteur in hud.barres.ciblables:
		var d := minf(camera.unproject_position(a.modele.centre()).distance_to(point), camera.unproject_position(a.global_position + Vector3.UP * 1.6).distance_to(point) + 15.0)
		if d < proche:
			proche = d
			trouve = a
	return trouve

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if hud.anneau.actif:
			hud.anneau.appuyer()
		elif _choisit:
			var a := _acteur_sous(e.position)
			if a:
				_cible = a
				_valider()
	elif e is InputEventMouseMotion and _choisit:
		var a := _acteur_sous(e.position)
		if a:
			_cible = a
			hud.barres.cible = a
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE, KEY_ENTER:
				if hud.anneau.actif:
					hud.anneau.appuyer()
				else:
					_valider()
			KEY_1, KEY_2, KEY_3, KEY_KP_1, KEY_KP_2, KEY_KP_3:
				var i: int = (e.keycode - KEY_1) if e.keycode <= KEY_9 else (e.keycode - KEY_KP_1)
				if _choisit and combat.actif.disponible(combat.actif.actions[i]):
					_sur_action(combat.actif.actions[i])
			KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_TAB:
				if _choisit:
					var l: Array = hud.barres.ciblables
					var pas := -1 if e.keycode in [KEY_LEFT, KEY_UP] else 1
					_cible = l[posmod(l.find(_cible) + pas, l.size())]
					hud.barres.cible = _cible

func _exit_tree() -> void:
	Son.lacher()

# --- Actions ----------------------------------------------------------------

func _jouer_action(c: Combattant, action: Dictionary, cible: Combattant) -> void:
	var a: Acteur = acteurs[c]
	var b: Acteur = acteurs[cible]
	var cibles := combat.lancer(c, action, cible)
	action = combat.en_cours() # avec une loterie, c'est le lot tiré
	hud.barres.vedettes = [a] + cibles.map(func(x): return acteurs[x])
	if action.has("eclats"):
		hud.barres.vedettes = [a] + combat.camps[1 - c.camp].map(func(x): return acteurs[x])
	var uber: bool = action.get("uber", false)
	if uber or action.has("replique"):
		a.dire(action.get("replique", "uber"), 1.0, true)
	if uber and c.titre:
		await _presenter(a, action)
	else:
		await _annoncer(a, action)
	_effacer_les_autres(hud.barres.vedettes)
	await _lire()
	if action.coups.is_empty():
		await _action_simple(a, b, action, cibles)
	else:
		await _action_a_coups(a, b, action, cibles)
	combat.conclure()
	await _lire()
	hud.barres.vedettes = []
	camera.couper()
	camera.plan_large()
	for x in acteurs.values():
		x.montrer(true)
	await a.rentrer()
	await pause(0.15)

## Carton de présentation avant l'Über d'un loufoque : gros plan, grimace, nom et devise.
func _presenter(a: Acteur, action: Dictionary) -> void:
	for x in acteurs.values():
		x.montrer(x == a or not x.c.vivant())
	a.de_face()
	a.jouer("pret", 12.0)
	a.modele.grimacer(Silhouettes.particularite(a.c.classe, "vedette", {"rire": 3.5}), 1.8)
	a.modele.rebondir(7.0)
	camera.couper()
	camera.plan_visage(a, 1.45 * Silhouettes.particularite(a.c.classe, "cadre", 0.4) * (Acteur.TAILLE_BOSS if a.c.boss else 1.0))
	Son.bruit("carton", 0.0, 0.0)
	hud.barres.hide()
	await hud.carton(a.c.nom, a.c.titre, action.nom, a.c.camp)
	hud.barres.show()
	camera.couper()

## Avant chaque action, un plan d'une demi-seconde sur celui qui la fait, en entier, avec le nom du coup.
func _annoncer(a: Acteur, action: Dictionary) -> void:
	for x in acteurs.values():
		x.montrer(x == a or not x.c.vivant())
	hud.barres.hide()
	camera.couper()
	camera.plan_corps(a, 1.08)
	a.jouer("pret" if action.coups.is_empty() else "vise", 12.0)
	a.modele.rebondir(3.5)
	hud.bandeau(a.c.nom, action.nom, a.c.camp, action.get("uber", false))
	await pause(0.62)
	hud.barres.show()
	camera.couper()

## Les collègues qui boucheraient la vue s'effacent le temps de l'action.
func _effacer_les_autres(vedettes: Array) -> void:
	for x in acteurs.values():
		x.montrer(x in vedettes or not x.c.vivant())

func _action_simple(a: Acteur, b: Acteur, action: Dictionary, cibles: Array) -> void:
	if action.geste in Gags.SIMPLES:
		await gags.simple(a, b, action, cibles.map(func(x): return acteurs[x]))
		return
	var couleur: Color = Modele.COULEURS[a.c.camp]
	match action.geste:
		"soigne":
			camera.plan_groupe(a.base.lerp(b.base, 0.5), a.sens)
			if a != b:
				a.regarder(b.global_position)
			a.jouer("soigne")
			Son.bruit("rayon_plein" if action.get("uber", false) else "rayon", 0.0, 0.0)
			await pause(0.45)
			if a != b:
				effets.rayon(a.modele.bouche(), b.modele.centre(), couleur, 0.9)
			effets.souffle(b.modele.centre(), couleur)
			await pause(0.6)
		"mange", "boisson":
			camera.plan_corps(a)
			a.jouer("boit", 7.0)
			if action.geste == "mange":
				a.dire("sandwich", 1.0, true)
			else:
				Son.bruit("canette_ouvre")
				get_tree().create_timer(0.4).timeout.connect(Son.bruit.bind("canette_boit"))
			await pause(1.3)
			for x in cibles:
				effets.souffle(acteurs[x].modele.centre(), Style.VERT)
			if b != a:
				camera.plan_corps(b)
				await pause(0.4)
		"cri":
			camera.plan_corps(a)
			a.jouer("crie")
			if a.c.classe == "soldier":
				Son.bruit("clairon", 0.0, 0.0)
			await pause(1.1)
			camera.plan_groupe(Vector3(a.base.x, 0, -0.2), a.sens)
			for x in cibles:
				effets.souffle(acteurs[x].modele.centre(), couleur)
			await pause(0.5)
		"construit":
			camera.plan_corps(a)
			a.jouer("construit")
			for i in 3:
				a.jouer("frappe", 20.0)
				await pause(ModeleTF2.CONTACT)
				Son.bruit("cle")
				effets.impact(a.modele.bouche_melee())
				await pause(0.18)
		"disparait":
			camera.plan_corps(a)
			a.jouer("disparait")
			await pause(0.45)
			Son.bruit("invisible", 0.0, 0.0)
			effets.fumee(a.modele.centre())
			await pause(0.3)
		"grenade":
			camera.plan_action(a, cibles.map(func(x): return acteurs[x]))
			a.jouer("lance", 14.0)
			await pause(0.3)
			for x in cibles:
				if action.id != "bocal":
					Son.bruit("colle")
				elif x != cibles[0]:
					continue # un seul bocal pour tout le monde
				effets.grenade(a.modele.bouche(), acteurs[x].global_position + Vector3(-0.3 * a.sens, 0.2, 0), 0.55, "urinejar" if action.id == "bocal" else "bombe", a.c.camp)
				await pause(0.16)
			await pause(0.45)
			if action.id == "bocal":
				Son.bruit("bocal")
			for x in cibles:
				if action.id == "bocal":
					effets.souffle(acteurs[x].modele.centre(), Color("e8d24a"), 30)
		_:
			await pause(0.5)

func _action_a_coups(a: Acteur, b: Acteur, action: Dictionary, cibles: Array) -> void:
	var groupe: bool = action.cible == "ennemis"
	var but := Vector3(LIGNE * a.sens, 0, -0.2) if groupe else b.base
	var defense := a.c.camp == 1
	var geste: String = action.geste
	var vus: Array = cibles.map(func(x): return acteurs[x])
	if action.has("eclats"): # les voisins éclaboussés comptent aussi
		vus = combat.vivants(1 - a.c.camp).map(func(x): return acteurs[x])
	if groupe or action.has("eclats") or geste in BOUGENT:
		camera.plan_action(a, vus, defense)
	elif defense:
		camera.plan_defense(a.base, but)
	else:
		camera.plan_echange(a.base, but)
	match geste:
		"melee":
			await a.aller(b.base + Vector3(-(1.25 + (0.5 if a.c.boss or b.c.boss else 0.0)) * a.sens, 0, 0.1), 0.45, 0.0, true)
			a.regarder(b.global_position)
			if not defense:
				camera.plan_duel(a, b)
		"flammes":
			await a.aller(but + Vector3((-3.0 if groupe else -2.4) * a.sens, 0, 0.1), 0.4)
			a.regarder(but)
			a.jouer("vise")
		"saut":
			a.jouer("construit", 16.0)
		"construit":
			a.jouer("crie")
		_ when geste in Gags.COUPS:
			await gags.preparer(a, b, action, but)
			if geste in ["pique", "surprise"] and not defense:
				camera.plan_duel(a, b)
		_:
			a.regarder(but)
			a.jouer("vise")
	var viser := func() -> Vector2:
		return camera.unproject_position(but + Vector3.UP * 1.1 if groupe else b.modele.centre())
	if geste == "minigun":
		_canon_lance = true
		Son.tenir("minigun_monte", false)
	for i in action.coups.size():
		if cibles.all(func(x): return not x.vivant()):
			break
		var duree := 0.95 if i == 0 else 0.55
		if geste in ["saut", "ecrase", "chute", "charge", "caoutchouc", "onde", "rires", "zigzag"]: # le temps de voir venir
			duree = 1.35 if i == 0 else 0.9
		hud.anneau.lancer(duree, action.get("fenetre", 1.0), defense, viser)
		if not hud.auto:
			Engine.time_scale = 1.0 # le rythme des anneaux ne change pas en x2
			hud.conseil("Press when the ring meets the circle" if combat.tours <= 6 else "")
		else:
			_appui_auto(duree)
		_animer_coup(a, b, action, cibles, duree)
		var moment: int = await hud.anneau.attendre()
		combat.frapper(moment, _adresse_adverse())
		_compter(moment, defense)
		await _lire()
	if geste == "minigun":
		_canon_lance = false
		if _rafales == 0: # sinon la dernière rafale s'en charge en finissant
			Son.tenir("minigun_descend", false)
	hud.conseil("")
	Engine.time_scale = 2.0 if hud.rapide else 1.0
	await pause(0.35)

## Ce qui se voit pendant que l'anneau se ferme ; l'impact tombe pile à la fin.
func _animer_coup(a: Acteur, b: Acteur, action: Dictionary, cibles: Array, duree: float) -> void:
	var debout := cibles.filter(func(x): return x.vivant()).map(func(x): return acteurs[x])
	if action.geste in Gags.COUPS:
		gags.coup(a, b, action, debout, duree)
		return
	var points := debout.map(func(x): return x.modele.centre())
	a.modele.grimacer({"colere": 2.0}, duree + 0.3)
	match action.geste:
		"melee":
			a.jouer("arme_melee", 12.0)
			await pause(duree - ModeleTF2.CONTACT)
			a.jouer("frappe", 30.0)
			Son.bruit("fouet")
			await pause(ModeleTF2.CONTACT)
			Son.bruit(Silhouettes.particularite(a.c.classe, "contact", CONTACTS.get(Silhouettes.classe(a.c.classe), "hache")))
		"roquette":
			var vol := 0.38
			await pause(duree - vol)
			a.modele.recul(1.8)
			Son.bruit("roquette")
			effets.roquette(a.modele.bouche(), b.modele.centre(), vol)
			await pause(vol)
			effets.explosion(b.modele.centre())
			Son.bruit("explosion%d" % randi_range(1, 3))
			camera.secouer(0.9)
		"grenade":
			var vol := 0.55
			await pause(duree - vol)
			a.modele.recul(1.4)
			effets.grenade(a.modele.bouche(), b.modele.centre(), vol, "grenade", a.c.camp)
			Son.bruit("grenade")
			await pause(vol)
			effets.explosion(b.modele.centre(), 0.85)
			Son.bruit("bombe%d" % randi_range(1, 2))
			camera.secouer(0.7)
		"saut":
			await pause(0.3)
			effets.explosion(a.global_position + Vector3.UP * 0.1, 0.7)
			Son.bruit("roquette", -4.0)
			Son.bruit("explosion1")
			camera.secouer(0.6)
			a.aller(b.base + Vector3(-1.1 * a.sens, 0, 0.1), duree - 0.3, 3.4, true)
			await pause(duree - 0.3 - ModeleTF2.CONTACT)
			a.jouer("frappe", 30.0)
			await pause(ModeleTF2.CONTACT)
			Son.bruit("hache")
			effets.poussiere(a.global_position)
			camera.secouer(0.8)
		"flammes":
			await pause(duree - 0.3)
			a.modele.recul(0.5)
			if action.id == "souffle":
				Son.bruit("souffle")
				effets.air(a.modele.bouche(), b.modele.centre())
				return
			Son.tenir("flammes", false) # la deuxième gerbe remplace la première
			for p in points:
				effets.flammes(a.modele.bouche(), p, 0.3, 70 / points.size())
		"minigun":
			await pause(maxf(0.0, duree - 0.28))
			_rafales += 1
			Son.tenir("minigun")
			for i in 4:
				a.modele.recul(0.5)
				for p in points:
					effets.tir(a.modele.bouche(), p + Vector3(randf_range(-0.2, 0.2), randf_range(-0.35, 0.35), randf_range(-0.2, 0.2)), action.get("couleur", Color("ffe9a8")))
				await pause(0.07)
			_rafales -= 1
			if _rafales == 0: # entre deux rafales, le canon tourne à vide ; après la dernière, il ralentit et se tait
				Son.tenir("minigun_tourne" if _canon_lance else "minigun_descend", _canon_lance)
		"construit":
			await pause(duree - 0.2)
			if a.tourelle:
				a.tourelle.viser(Vector3(LIGNE * a.sens, 0, 0))
				a.tourelle.tirer()
			for i in 3:
				Son.bruit("tourelle")
				for p in points:
					effets.tir(_canon(a), p)
				await pause(0.06)
		_:
			await pause(duree - 0.07)
			a.modele.recul(1.3)
			Son.bruit("fusil_" + Silhouettes.classe(a.c.classe))
			effets.tir(a.modele.bouche(), b.modele.centre())

## Bout du canon de la tourelle, ou de l'arme s'il n'y a pas de tourelle.
func _canon(a: Acteur) -> Vector3:
	return a.tourelle.bouche() if a.tourelle else a.modele.bouche()

func _appui_auto(duree: float) -> void:
	var t := randf()
	var ecart := randf_range(-0.03, 0.03) if t < 0.25 else (-0.12 if t < 0.88 else -0.3)
	await pause(maxf(0.0, duree + ecart))
	hud.anneau.appuyer()

func _adresse_adverse() -> int:
	var d: Dictionary = Partie.DIFFICULTES[Partie.difficulte]
	var t := randf()
	return Combat.Moment.PARFAIT if t < d.critique else (Combat.Moment.RATE if t > 1.0 - d.rate else Combat.Moment.BON)

func _compter(moment: int, defense: bool) -> void:
	if moment == Combat.Moment.PARFAIT:
		_bilan["parades" if defense else "parfaits"] += 1

# --- Journal ----------------------------------------------------------------

func _lire() -> void:
	for e in combat.vider_journal():
		var a: Acteur = acteurs[e.qui]
		var haut := a.global_position + Vector3.UP * a.modele.hauteur
		match e.type:
			"degats":
				_montrer_degats(a, e, haut)
				if e.source in ["bombe", "brulure", "tourelle", "recul"]:
					await pause(0.3)
			"soin":
				hud.voler("+%d" % e.valeur, haut, Style.VERT, 32)
				if e.valeur > a.c.pv_max * 0.1 and combat.actif != a.c:
					a.dire("merci", 0.6)
			"mort":
				a.jouer("mort", 9.0)
				a.dire("mort", 1.0, true)
				if a.tourelle:
					Son.bruit("tourelle_casse")
				a.montrer_tourelle(0)
				if e.get("auteur") and e.auteur.camp != a.c.camp and e.auteur.vivant():
					get_tree().create_timer(0.8).timeout.connect(acteurs[e.auteur].dire.bind("tue", 0.8))
				camera.secouer(0.4)
				hud.voler("FIRED!", haut, Style.CREME, 30)
				if a.c.boss: # sa chute termine le combat : on la regarde en entier
					camera.plan_corps(a, 1.25)
				if a.modele.has_signal("tombe") and a.modele.recette.has("chute"):
					await a.modele.tombe
					Son.bruit("ecrase")
					effets.poussiere(a.global_position - a.global_basis.z * 0.9)
					camera.secouer(0.7)
					await pause(0.6)
				else:
					await pause(1.2 if a.c.boss else 0.55)
			"tourelle_tire":
				camera.plan_echange(a.base, acteurs[e.cible].base)
				await pause(0.35)
				if a.tourelle:
					a.tourelle.viser(acteurs[e.cible].global_position)
					a.tourelle.tirer()
				for i in 3:
					Son.bruit("tourelle")
					effets.tir(_canon(a), acteurs[e.cible].modele.centre())
					await pause(0.08)
			"tourelle":
				camera.plan_chantier(a.base, a.sens)
				a.montrer_tourelle(e.valeur)
				Son.bruit("tourelle_finie", 0.0, 0.0)
				effets.poussiere(a.global_position + Vector3(0.85 * a.sens, 0.2, 0.9))
				await pause(Tourelle.DUREE_CHANTIER)
				hud.voler("LEVEL %d" % e.valeur, haut, Style.JAUNE, 26)
				await pause(0.4)
			"esquive":
				hud.voler("MISS!", haut, Style.CREME, 28)
			"invulnerable":
				hud.voler("INVINCIBLE", haut, Color("e9b8ff"), 26)
				Son.bruit("invulnerable", -3.0)
				effets.impact(a.modele.centre())
			"saute":
				hud.voler("K.O.", haut, Style.JAUNE, 34)
				await pause(0.4)
			"etat":
				if e.etat == "invulnerable":
					Son.bruit("invulnerable", 0.0, 0.0)
				if e.etat == "brulure":
					Son.bruit("feu")
					a.dire("feu", 0.5)
				if e.etat == "etourdi":
					a.pose = "rire" if combat.en_cours().geste == "rires" else "sonne"
					a.se_poser()
				if Barres.ETATS.has(e.etat):
					hud.voler(Barres.ETATS[e.etat][0], haut, Barres.ETATS[e.etat][1].lightened(0.35), 24)
			"etat_fini":
				if e.etat == "etourdi":
					a.pose = "repos"
					a.se_poser()
			"initiative":
				hud.voler("DELAYED" if e.valeur < 0 else "SPED UP", haut, Style.JAUNE, 24)
			"trophee":
				hud.voler("ATTACK UP", haut, Style.JAUNE, 28)
			"acheve":
				hud.voler("FINISHED OFF", haut, Color("ff8a70"), 30)
			"rage":
				var cri: String = Mercenaires.fiche(a.c.classe).get("boss", {}).get("cri", "NOW HE'S ANGRY")
				hud.annoncer(cri, Color("ff8a70"), 1.5)
				Son.bruit("alarme", -4.0, 0.0)
				a.dire("uber", 1.0, true)
				a.modele.rebondir(9.0)
				a.modele.grimacer({"colere": 3.0, "ah": 2.0}, 2.0)
				camera.secouer(0.6)
				await pause(1.3)
			"mort_subite":
				hud.annoncer("SUDDEN DEATH", Color("ff8a70"), 1.6)
				await pause(1.2)

func _montrer_degats(a: Acteur, e: Dictionary, haut: Vector3) -> void:
	var critique: bool = e.get("critique", false)
	var parade: int = e.get("parade", 0)
	a.encaisser(critique)
	effets.impact(a.modele.centre(), critique)
	if e.source == "bombe":
		effets.explosion(a.modele.centre(), 0.8)
		Son.bruit("bombe%d" % randi_range(1, 2))
		camera.secouer(0.6)
	if critique:
		camera.secouer(0.5)
		Son.bruit("crit%d" % randi_range(1, 2) if a.c.camp == 1 else "crit_recu")
	elif a.c.camp == 1:
		Son.bruit("touche", -9.0)
	if a.c.vivant():
		a.dire("aie" if e.valeur > a.c.pv_max * 0.16 else "mal", 0.65)
	if e.auteur and e.auteur.camp == 0 and a.c.camp == 1:
		_bilan.degats += e.valeur
		_bilan.plus_gros = maxf(_bilan.plus_gros, e.valeur)
	var couleur := Color("8cff66") if critique else (Style.JAUNE if e.get("minicrit", false) else Color("ff6a50"))
	if a.c.camp == 0 and parade == Combat.Moment.PARFAIT:
		couleur = Style.BLEU.lightened(0.45)
		hud.voler("PERFECT BLOCK", haut + Vector3.UP * 0.3, couleur, 26)
	elif critique:
		hud.voler("CRITICAL HIT!", haut + Vector3.UP * 0.3, couleur, 28)
	hud.voler("-%d" % e.valeur, haut, couleur, 40 if critique else 32)

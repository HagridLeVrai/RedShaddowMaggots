class_name Gags
extends Node
## Les gestes des personnages loufoques : objets lancés ou tombés du ciel, membres en caoutchouc, ondes, coups de tête...
## Combat3D s'en sert quand le geste d'une action porte un de ces noms.

const COUPS := ["jet", "chute", "ecrase", "onde", "charge", "pique", "zigzag", "caoutchouc", "surprise", "rires"]
const SIMPLES := ["distribue", "voeu", "vole", "barrage", "rigole", "antenne"]
const ELAN := ModeleTF2.CONTACT
const BLANC := Color("f4efe4")

var camera: CameraCombat
var effets: Effets3D
var hud: Hud

static func creer(p_camera: CameraCombat, p_effets: Effets3D, p_hud: Hud) -> Gags:
	var g := Gags.new()
	g.camera = p_camera
	g.effets = p_effets
	g.hud = p_hud
	return g

func _pause(duree: float) -> void:
	await get_tree().create_timer(maxf(0.0, duree), true, false, false).timeout

func _milieu(acteurs: Array) -> Vector3:
	return acteurs.reduce(func(total, x): return total + x.global_position, Vector3.ZERO) / maxf(1.0, acteurs.size())

## Le contact : bruit, secousse, éclaboussure, et la victime vibre.
func _choc(victimes: Array, action: Dictionary, force := 8.0) -> void:
	Son.bruit(action.get("bruit", "poing"))
	camera.secouer(clampf(force / 9.0, 0.3, 1.3))
	for x: Acteur in victimes:
		x.modele.rebondir(-force)
		if action.has("couleur"):
			effets.eclabousser(x.modele.centre(), action.couleur)

# --- Attaques -----------------------------------------------------------------

## Se mettre en place avant le premier anneau.
func preparer(a: Acteur, b: Acteur, action: Dictionary, but: Vector3) -> void:
	match action.geste:
		"pique":
			await a.aller(b.base + Vector3(-1.55 * a.sens, 0, 0.1), 0.45, 0.0, true)
			a.regarder(b.global_position)
			a.jouer("arme_melee")
		"surprise":
			a.jouer("disparait")
			await _pause(0.3)
			Son.bruit("invisible", 0.0, 0.0)
			effets.fumee(a.modele.centre())
			a.efface = true
			await _pause(0.4)
			a.global_position = b.base + Vector3(1.35 * a.sens, 0, 0.1)
			a.regarder(b.global_position)
			a.jouer("arme_melee")
			a.efface = false
			effets.fumee(a.modele.centre())
			Son.bruit("visible", 0.0, 0.0)
		_:
			a.regarder(but)
			a.jouer("vise")

## Ce qui se voit pendant que l'anneau se ferme ; le contact tombe pile à la fin.
func coup(a: Acteur, b: Acteur, action: Dictionary, victimes: Array, duree: float) -> void:
	var groupe: bool = action.cible == "ennemis"
	var milieu := _milieu(victimes)
	a.modele.grimacer({"colere": 2.4, "ah": 1.2}, duree + 0.4)
	match action.geste:
		"jet":
			var vol := 0.5
			await _pause(duree - vol - ELAN)
			a.jouer("frappe", 30.0)
			await _pause(ELAN)
			a.modele.rebondir(4.0)
			Son.bruit("file")
			effets.lancer(action.objet, a.modele.centre() + Vector3.UP * 0.5, b.modele.centre(), vol, action.taille, a.c.camp)
			await _pause(vol)
			_choc([b], action, 5.0 + 3.0 * action.get("force", 1.0))
		"chute":
			var vol := 0.42
			a.jouer("crie")
			if action.nombre == 0:
				effets.chute(action.objet, milieu, duree - vol, vol, action.taille, a.c.camp, 0.9)
			for x: Acteur in victimes:
				for i in action.nombre:
					var ecart := Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)) if i else Vector3.ZERO
					effets.chute(action.objet, x.global_position + ecart, duree - vol + 0.09 * i, vol, action.taille, a.c.camp, 0.25)
			await _pause(duree - vol)
			Son.bruit("file")
			await _pause(vol)
			_choc(victimes, action, 11.0 if action.nombre == 0 else 6.0)
			for x: Acteur in victimes:
				x.modele.aplatir(0.9 if action.nombre == 0 else 0.12)
				effets.poussiere(x.global_position)
			if action.nombre == 0:
				effets.onde(milieu, Color("d8b48c"), 4.5, 0.5)
		"ecrase":
			a.jouer("construit", 16.0)
			a.modele.rebondir(-9.0)
			await _pause(0.3)
			Son.bruit("ressort2")
			var saut := duree - 0.3
			if action.has("gonfle"):
				create_tween().tween_property(a.modele, "grandeur", a.modele.grandeur * action.gonfle, saut * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			a.aller(milieu if groupe else b.base, saut, 3.8, true)
			await _pause(saut)
			_choc(victimes, {"bruit": "ecrase"}, 11.0)
			a.modele.rebondir(-9.0)
			for x: Acteur in victimes:
				x.modele.aplatir(0.8)
			effets.poussiere(a.global_position)
			effets.onde(a.global_position, Color("d8b48c"), 4.5 if groupe else 2.6, 0.5)
			if action.has("gonfle"):
				await _pause(0.8)
				Son.bruit("ressort3")
				create_tween().tween_property(a.modele, "grandeur", a.modele.grandeur / action.gonfle, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		"onde":
			a.jouer("crie")
			a.modele.grimacer({"ah": 3.0, "colere": 1.5}, duree + 0.5)
			var vol := 0.42
			var avant := duree - vol
			for i in 3: # il prend son élan
				a.modele.rebondir(-3.5)
				if action.get("bruit", "") in ["applaudit", "sonnerie"]:
					Son.bruit(action.bruit)
				await _pause(avant / 3.0)
			a.modele.rebondir(8.0)
			if groupe:
				effets.onde(a.global_position, action.couleur, 10.5, vol * 1.4)
			else:
				effets.anneaux(a.modele.visage(), b.modele.centre(), action.couleur, vol)
			await _pause(vol)
			_choc(victimes, action, 8.0)
		"charge":
			a.jouer("court_melee", 20.0)
			a.pencher(0.75, 0.3)
			for i in 3: # il patine sur place
				effets.poussiere(a.global_position - Vector3(0.4 * a.sens, 0, 0))
				Son.bruit("pas%d" % (i + 1))
				await _pause((duree - 0.35) / 3.0)
			Son.bruit("file")
			a.glisser(b.base - Vector3(0.95 * a.sens, 0, 0), 0.35)
			await _pause(0.35)
			_choc([b], action, 10.0)
			a.modele.rebondir(-6.0)
			a.pencher(0.0, 0.35)
		"pique":
			await _pause(duree - 0.16)
			a.pencher(0.85, 0.16, 0.3)
			var t := create_tween()
			t.tween_property(a.modele, "position:z", 0.45, 0.16)
			t.tween_property(a.modele, "position:z", 0.0, 0.2)
			await _pause(0.16)
			_choc([b], action, 6.0)
			a.modele.rebondir(-4.0)
		"zigzag":
			a.jouer("court_melee", 20.0)
			Son.bruit("aile")
			await _pause(0.25)
			for x: Acteur in victimes:
				var pas := (duree - 0.25) / victimes.size()
				var la := x.global_position - Vector3(0.95 * a.sens, 0, 0)
				a.regarder(x.global_position)
				a.glisser(la, pas, Tween.EASE_IN_OUT)
				await _pause(pas - 0.05)
				a.pencher(0.9, 0.05, 0.12)
				await _pause(0.05)
				_choc([x], action, 5.0)
		"caoutchouc":
			var aller := 0.32
			await _pause(duree - aller - 0.3)
			Son.bruit("elastique")
			a.modele.rebondir(-5.0)
			await _pause(0.3)
			a.modele.etirer_vers(action.membre, b.modele.centre(), aller, 0.9)
			await _pause(aller)
			Son.bruit("claque")
			_choc([b], action, 11.0)
		"surprise":
			await _pause(duree - ELAN)
			a.jouer("frappe", 30.0)
			await _pause(ELAN)
			Son.bruit("fete")
			effets.confettis(a.modele.visage())
			_choc([b], {"bruit": "couteau"}, 10.0)
		"rires":
			a.jouer("rire")
			a.modele.grimacer({"rire": 4.5}, duree + 1.0)
			a.dire("rire", 1.0, true)
			var vol := 0.4
			for i in 3:
				hud.voler("HA", a.modele.visage() + Vector3(0.3 * a.sens, 0.15 * i, 0), Style.JAUNE, 34 + 8 * i, true)
				a.modele.rebondir(3.0)
				await _pause((duree - vol) / 3.0)
			for x: Acteur in victimes:
				effets.anneaux(a.modele.visage(), x.modele.centre(), Style.JAUNE, vol)
			await _pause(vol)
			_choc(victimes, {"bruit": "baffe1"}, 7.0)

# --- Soutien ------------------------------------------------------------------

func simple(a: Acteur, b: Acteur, action: Dictionary, cibles: Array) -> void:
	var couleur: Color = action.get("couleur", Modele.COULEURS[a.c.camp].lightened(0.3))
	match action.geste:
		"distribue":
			camera.plan_groupe(Vector3(a.base.x, 0, -0.2), a.sens)
			await _pause(0.35)
			a.jouer("frappe", 20.0)
			await _pause(ELAN)
			Son.bruit("file")
			for x: Acteur in cibles:
				effets.lancer(action.objet, a.modele.centre() + Vector3.UP * 0.6, x.modele.visage(), 0.55, action.taille, a.c.camp, 1.3, false)
			await _pause(0.55)
			Son.bruit("canette_boit" if action.objet == "urinejar" else "cadeau")
			for x: Acteur in cibles:
				x.modele.rebondir(6.0)
				x.modele.grimacer({"rire": 2.5}, 1.2)
				effets.souffle(x.modele.centre(), couleur)
			await _pause(0.6)
		"voeu":
			camera.plan_corps(b, 1.55) # de la place au-dessus de la tête
			a.jouer("crie")
			Son.bruit("magie")
			effets.souffle(b.modele.visage() + Vector3.UP * 1.2, couleur, 40)
			effets.chute(action.objet, b.global_position + Vector3.UP * b.modele.hauteur, 0.45, 0.35, action.taille, a.c.camp, 0.35)
			await _pause(0.8)
			Son.bruit("donk")
			b.modele.aplatir(0.18)
			b.modele.grimacer({"rire": 3.0}, 1.2)
			camera.secouer(0.4)
			effets.souffle(b.modele.centre(), couleur, 40)
			await _pause(0.7)
		"vole":
			camera.plan_corps(a)
			a.jouer("saute_melee")
			var t := create_tween()
			t.tween_method(func(f: float): a.modele.position = Vector3(sin(f * 12.0) * 0.5, sin(f * PI) * 1.1 + 0.1 * sin(f * 40.0) * sin(f * PI), 0.4 * sin(f * 9.0) * sin(f * PI)), 0.0, 1.0, 1.5)
			t.tween_callback(func(): a.modele.position = Vector3.ZERO)
			for i in 4:
				Son.bruit("aile", -2.0, 0.25)
				await _pause(0.37)
			Son.bruit("ressort1")
			await _pause(0.2)
		"barrage":
			camera.plan_corps(a)
			a.jouer("construit")
			for i in 3:
				effets.planter(action.objet, a.global_position + Vector3(1.0 * a.sens, 0, (i - 1) * 0.75), 1.8, action.taille)
				Son.bruit("pietine", 0.0, 0.15)
				a.modele.rebondir(-3.0)
				await _pause(0.28)
			Son.bruit("klaxon")
			await _pause(0.7)
		"rigole":
			camera.plan_corps(a)
			a.jouer("rire")
			a.modele.grimacer({"rire": 4.5}, 2.0)
			a.dire("rire", 1.0, true)
			for i in 5:
				hud.voler("HA", a.modele.visage() + Vector3(randf_range(-0.4, 0.4), 0.1 * i, 0), couleur, 32 + 5 * i, true)
				a.modele.rebondir(3.0)
				await _pause(0.2)
			camera.plan_action(a, cibles)
			for x: Acteur in cibles:
				x.modele.grimacer({"peur": 2.0, "oo": 1.0}, 1.5)
				effets.anneaux(a.modele.visage(), x.modele.centre(), couleur, 0.5)
			await _pause(0.6)
			for x: Acteur in cibles:
				hud.voler("?", x.modele.visage() + Vector3.UP * 0.3, BLANC, 46)
			await _pause(0.3)
		"antenne":
			a.jouer("crie")
			Son.bruit(action.bruit)
			if action.has("mire"):
				await hud.reclame(action.annonce)
			else:
				camera.plan_corps(a)
				hud.conseil(action.annonce)
				for i in 4:
					a.modele.rebondir(4.0)
					effets.onde(a.global_position, couleur, 1.6, 0.5)
					await _pause(0.35)
				hud.conseil("")
			camera.plan_groupe(Vector3(a.base.x, 0, -0.2), a.sens)
			for x: Acteur in cibles:
				x.modele.rebondir(5.0)
				effets.souffle(x.modele.centre(), couleur, 30)
			await _pause(0.5)

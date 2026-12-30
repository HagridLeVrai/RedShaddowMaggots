class_name ModeleTF2
extends Modele
## Un mercenaire officiel de TF2 : modèle, armes et animations d'origine.
## Les personnages loufoques sont les mêmes, étirés et affublés selon leur recette (voir Silhouettes et Loufoque).

const TIR := 0
const MELEE := 1
const SPECIAL := 2

const ARMES := {
	"scout": ["c_scattergun", "c_bat"], "soldier": ["c_rocketlauncher", "c_shovel"], "pyro": ["c_flamethrower", "c_fireaxe_pyro"],
	"demoman": ["c_grenadelauncher", "c_bottle", "c_stickybomb_launcher"], "heavy": ["c_minigun", "", "c_sandwich"],
	"engineer": ["c_shotgun", "c_wrench"], "medic": ["c_syringegun", "c_bonesaw", "c_medigun"],
	"sniper": ["c_sniperrifle", "c_machete", "urinejar"], "spy": ["c_revolver", "c_knife"],
}
## Temps entre le début du coup de mêlée et le contact, en secondes.
const CONTACT := 0.24

## Rôle demandé par le jeu -> animations possibles (la première qui existe est prise) et arme en main (-1 = mains vides).
signal tombe ## son dos vient de toucher le sol

const ROLES := {
	"repos": [["repos"], TIR], "vise": [["vise", "repos"], TIR], "court": [["court"], TIR], "court_melee": [["melee_court"], MELEE],
	"arme_melee": [["melee_repos"], MELEE], "frappe": [["melee"], MELEE], "lance": [["lance", "colle", "tir"], SPECIAL],
	"boit": [["boit", "mange", "crie"], SPECIAL], "soigne": [["soigne", "crie"], SPECIAL], "construit": [["construit", "crie"], -1],
	"crie": [["discours", "crie"], TIR], "saute": [["saute"], TIR], "saute_melee": [["saute", "melee_court"], MELEE], "touche": [["touche"], TIR], "tir": [["tir"], TIR],
	"souffle": [["souffle", "tir"], TIR], "sonne": [["sonne"], -1],
	"victoire": [["victoire"], -1], "defaite": [["defaite"], -1], "rire": [["rire"], -1],
	"crabe": [["crabe"], MELEE], "crabe_court": [["crabe_court"], MELEE],
	"manche": [["manche_repos"], MELEE], "manche_court": [["manche_court"], MELEE], "manche_frappe": [["manche"], MELEE], "manche_saute": [["manche_saute"], MELEE], "manche_touche": [["manche_touche"], MELEE], "manche_crie": [["manche_crie"], MELEE],
	"hache_crie": [["hache_crie"], MELEE], "hache_touche": [["hache_touche"], MELEE],
	"pret": [["pret"], TIR], "disparait": [["disparait", "repos"], -1],
}

var squelette: Skeleton3D
var anim: AnimationPlayer
var armes: Array = []
var recette := {}
var _role := ""
var _retour := "repos"
var _en_main := TIR
var _corps: Node3D ## la scène du modèle, que l'on monte ou descend pour garder les pieds au sol
var _places := {} ## os -> multiplicateur de longueur
var _elastique: Elastique
var _haut_bete := Vector3.UP
var _cote_bete := Vector3.RIGHT
var _bete: Skeleton3D ## le squelette de la bête posée telle quelle (clé « droit »), pour bouger sa tête
var _fige := false ## vrai le temps de changer de posture sans animation
var _appuis: Array = [] ## [os, point sous lui, rayon] : ce qui peut toucher le sol
var _visages: Array[MeshInstance3D] = []
var _humeur := {} ## grimace voulue en ce moment : {expression: dose}
var _traits := {} ## grimace affichée
var _fin_humeur := 0.0
var _fin_parole := 0.0
var _temps := 0.0

static func creer(classe: String, camp: int) -> ModeleTF2:
	var m := ModeleTF2.new()
	m._charger(classe, camp)
	return m

func _charger(id: String, camp: int) -> void:
	recette = Silhouettes.RECETTES.get(id, {})
	var classe := Silhouettes.classe(id)
	var n := AtelierTF2.charger(recette.get("modele", classe), camp, materiaux)
	add_child(n)
	_corps = n
	squelette = n.find_children("*", "Skeleton3D", true, false)[0]
	anim = AtelierTF2.mouvements(n, classe)
	anim.animation_finished.connect(_fini)
	if recette:
		_affubler(id, camp)
	else:
		_appuis = Loufoque.appuis(squelette, {})
	for arme in recette.get("armes", ARMES.get(classe, [])):
		if arme is Dictionary:
			armes.append(AtelierTF2.brandir(squelette, arme, camp, materiaux))
		else:
			armes.append(AtelierTF2.armer(squelette, arme, camp, materiaux, recette.get("arme", 1.0)) if arme != "" else null)
	if recette.has("dorure"):
		for m in materiaux:
			m.set_shader_parameter("dorure", recette.dorure)
	for m: MeshInstance3D in squelette.find_children("*", "MeshInstance3D", false, false):
		if m.get_blend_shape_count():
			_visages.append(m)

func _affubler(id: String, camp: int) -> void:
	var sans: Array = recette.get("sans", [])
	for m: MeshInstance3D in squelette.find_children("*", "MeshInstance3D", false, false):
		var nom := String(m.name)
		if recette.get("objet", false) or (nom.begins_with("corps_") and nom.trim_prefix("corps_") in sans) or (nom.begins_with("visage_") and "visage" in sans):
			m.queue_free()
			squelette.remove_child(m)
	if recette.has("seul"): # un seul morceau du corps, comme une chaussure
		var gardes := []
		for i in Loufoque.os_de(squelette, recette.seul):
			gardes += [i] + Loufoque.descendants(squelette, i)
		for m: MeshInstance3D in squelette.find_children("*", "MeshInstance3D", false, false):
			Loufoque.decouper(m, squelette, gardes, recette.get("plafond", 99.0))
	var mesures := Loufoque.mesurer(squelette, recette.get("corps", {}))
	Loufoque.etirer(squelette, anim, id, mesures, recette.get("penche", {}))
	for nom in recette.get("porte", []):
		Loufoque.porter(squelette, nom, camp, materiaux, mesures.peau)
	_places = mesures.place
	_appuis = [] if recette.get("objet", false) else Loufoque.appuis(squelette, mesures.peau)
	if recette.has("roue"): # assis sur un véhicule : c'est lui qui touche le sol
		_appuis = [[squelette.find_bone(recette.roue[0]), Vector3.ZERO, recette.roue[1]]]
	if recette.has("seul"): # le reste du corps est invisible : il ne touche pas le sol
		_appuis = _appuis.filter(func(x): return squelette.get_bone_name(x[0]) in ["bip_foot_R", "bip_toe_R"])
	for o in recette.get("objets", []):
		_appuis += Loufoque.poser(squelette, o, camp, materiaux).get_meta("coins")
	if recette.get("droit", false): # un objet ou une bête : il ne se tord pas avec les poses du mercenaire
		_corps.basis = Loufoque.DEBOUT
		var pose := (Basis.from_euler(recette.objets[0].get("r", Vector3.ZERO) * (PI / 180.0)) * Loufoque.DEBOUT).inverse()
		_haut_bete = pose * Vector3.UP
		_cote_bete = pose * Vector3.RIGHT
		_bete = squelette.get_child(-1).find_children("*", "Skeleton3D", true, false)[0]
	_elastique = Elastique.creer(squelette)
	grandeur = recette.get("grandeur", 1.0)
	_taille = grandeur

func _ready() -> void:
	scale = Vector3.ONE * grandeur
	jouer("repos")
	if _bete == null:
		anim.seek(randf() * anim.current_animation_length, true)
	if recette:
		_toucher_le_sol()
	if recette.has("seul"): # le morceau gardé vient au centre de sa place
		var ecart := global_basis.inverse() * ((squelette.global_transform * squelette.get_bone_global_pose(_appuis[0][0])).origin - global_position)
		_corps.position -= Vector3(ecart.x, 0.0, ecart.z)
	var tete := squelette.find_bone("bip_head")
	if tete >= 0:
		hauteur = (squelette.global_transform * squelette.get_bone_global_pose(tete)).origin.y - global_position.y + 0.3
	if _est_objet():
		hauteur = 0.0
	hauteur = maxf(hauteur, recette.get("haut", 0.0)) # penché au repos, il se redresse pour agir
	if recette: # chapeaux, gâteaux et cônes compris
		for x in _appuis:
			hauteur = maxf(hauteur, (squelette.global_transform * squelette.get_bone_global_pose(x[0]) * x[1]).y - global_position.y)

func _process(delta: float) -> void:
	_temps += delta
	_ressort(delta)
	if recette or _role == "mort":
		_toucher_le_sol()
	if _bete and _role != "mort":
		_picorer()
	if not _visages.is_empty():
		_grimacer(delta)

## Archimedes vit tout seul : de petits coups de tête, comme un pigeon, et des bonds quand il se déplace.
func _picorer() -> void:
	var os := _bete.find_bone("head")
	var pas := floorf(_temps * 1.6)
	var tour := sin(pas * 12.9898) * 0.45 if fmod(pas, 3.0) > 0.5 else 0.0
	var hoche := 0.0
	if _role in ["court", "court_melee", "saute", "saute_melee"]:
		_corps.position.y += absf(sin(_temps * 13.0)) * 0.16
		tour = 0.0
	elif _role in ["frappe", "crie", "rire", "victoire", "pret"]:
		hoche = sin(_temps * 16.0) * 0.35
		tour = 0.0
	elif _role in ["sonne", "defaite"]:
		hoche = 0.5
		tour = sin(_temps * 3.0) * 0.4
	var g := _bete.get_bone_global_rest(os).basis.get_rotation_quaternion()
	var but := _bete.get_bone_rest(os).basis.get_rotation_quaternion() * (g.inverse() * Quaternion(_haut_bete, tour) * Quaternion(_cote_bete, hoche) * g)
	_bete.set_bone_pose_rotation(os, _bete.get_bone_pose_rotation(os).slerp(but, 0.35))

## Des jambes étirées ou raccourcies décollent les pieds du sol : on y repose le corps à chaque image.
func _toucher_le_sol() -> void:
	if _fige:
		return
	var bas := 99.0
	var g := squelette.global_transform
	var poses := {}
	for x in _appuis:
		if not poses.has(x[0]):
			poses[x[0]] = g * squelette.get_bone_global_pose(x[0])
		bas = minf(bas, (poses[x[0]] * x[1]).y - x[2] * scale.y)
	_corps.global_position.y += global_position.y - bas + recette.get("sol", 0.0) * scale.y

## Membre en caoutchouc : « bras_D », « jambe_G »... part jusqu'au but en `aller` secondes, puis revient en `retour`.
func etirer_vers(membre: String, but: Vector3, aller: float, retour: float) -> void:
	_elastique.choisir(membre)
	_elastique.but = but
	var t := create_tween()
	t.tween_property(_elastique, "part", 1.0, aller).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_interval(0.25)
	t.tween_property(_elastique, "part", 0.0, retour).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## Fin de carrière : raide comme un piquet, il tombe en arrière d'un bloc. Les morts de TF2 comptent sur un moteur physique pour finir au sol.
func tomber() -> void:
	_role = "mort"
	if recette.has("chute"):
		_basculer()
		return
	_fige = true
	anim.stop(true)
	_equiper(-1)
	var assis := recette.has("roue") # reste en selle et verse sur le côté avec sa monture
	if not assis:
		squelette.reset_bone_poses()
		for i in _places:
			squelette.set_bone_pose_position(i, squelette.get_bone_rest(i).origin * _places[i])
	grimacer({"ah": 2.5, "peur": 1.5}, 60.0)
	await get_tree().process_frame # le squelette se met à jour à l'image suivante, le corps doit tourner en même temps
	if assis:
		_appuis += Loufoque.appuis(squelette, {})
	else:
		_corps.basis = Loufoque.DEBOUT
	_fige = false
	var t := create_tween()
	t.tween_interval(0.3)
	if _bete: # un oiseau finit sur le dos, pattes en l'air
		t.tween_property(self, "rotation:z", PI, 0.75).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		return
	t.tween_property(self, "rotation:z" if assis else "rotation:x", -PI / 2.0, 0.75).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

## La mort officielle, qui s'arrête en pleine chute parce que TF2 confie la suite à son moteur physique, puis la fin de la chute, à plat dos.
## `chute` donne les angles de quelques os une fois au sol, pour qu'il ne finisse pas au garde-à-vous.
func _basculer() -> void:
	_equiper(-1)
	grimacer({"douleur": 1.0}, 1.0)
	anim.play("mort", 0.12, 1.15)
	await anim.animation_finished
	anim.stop(true)
	var depart := []
	var arrivee := []
	var bassin := squelette.find_bone("bip_pelvis")
	for i in squelette.get_bone_count():
		depart.append(squelette.get_bone_pose(i))
		arrivee.append(squelette.get_bone_rest(i))
	var s := squelette.basis
	var couche := s.inverse() * Basis(Vector3.RIGHT, -PI / 2.0) * Loufoque.DEBOUT * s
	var g := squelette.get_bone_global_pose(bassin)
	var parent := squelette.get_bone_parent(bassin)
	var p := Transform3D(couche * squelette.get_bone_global_rest(bassin).basis, g.origin + s.inverse() * Vector3(0, 0, -0.12))
	arrivee[bassin] = p if parent < 0 else squelette.get_bone_global_pose(parent).affine_inverse() * p
	if parent >= 0:
		arrivee[parent] = depart[parent]
	for nom in recette.chute:
		var i := squelette.find_bone(nom)
		arrivee[i].basis = arrivee[i].basis * Basis.from_euler(recette.chute[nom] * (PI / 180.0))
	grimacer({"paupieres": 1.0}, 60.0) # les yeux se ferment
	var t := create_tween()
	t.tween_method(func(f: float):
		for i in depart.size():
			var x: Transform3D = depart[i].interpolate_with(arrivee[i], f)
			squelette.set_bone_pose_position(i, x.origin)
			squelette.set_bone_pose_rotation(i, x.basis.get_rotation_quaternion()), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t.finished
	rebondir(-4.0)
	tombe.emit()

# --- Visage -------------------------------------------------------------------

## Tire une tête pendant un moment : {expression: dose}. Au-delà de 1, la grimace dépasse ce que Valve avait prévu.
func grimacer(expressions: Dictionary, duree: float) -> void:
	_humeur = expressions
	_fin_humeur = _temps + duree

## Fait bouger la bouche au hasard, comme dans les vidéos, le temps d'une réplique.
func parler(duree: float) -> void:
	_fin_parole = _temps + duree

func _grimacer(delta: float) -> void:
	var voulu: Dictionary = _humeur if _temps < _fin_humeur else recette.get("visage", {})
	voulu = voulu.duplicate()
	var mesure: float = recette.get("mimique", 99.0) # dose maximale d'une expression : à 1, le visage reste celui de TF2
	for nom in voulu:
		voulu[nom] = minf(voulu[nom], mesure)
	if _temps < _fin_parole:
		var t := floorf(_temps * 11.0)
		voulu["ah"] = voulu.get("ah", 0.0) + absf(sin(t * 12.9898)) * (2.2 if recette and mesure > 2.0 else 1.3)
		voulu["oo"] = maxf(0.0, sin(t * 78.233)) * (1.6 if recette else 1.0)
	elif fmod(_temps + hauteur * 7.0, 3.7) < 0.12:
		voulu["paupieres"] = 1.0
	if mesure < 1.0: # visage strict : crier et grimacer en même temps ne doit pas additionner les déformations
		var total: float = voulu.values().reduce(func(t, x): return t + x, 0.0) - voulu.get("paupieres", 0.0)
		for nom in voulu:
			if nom != "paupieres" and total > mesure:
				voulu[nom] *= mesure / total
	for nom in voulu:
		_traits[nom] = _traits.get(nom, 0.0)
	for nom in _traits:
		_traits[nom] = lerpf(_traits[nom], voulu.get(nom, 0.0), 1.0 - exp(-delta * 22.0))
		for m in _visages:
			var i := m.find_blend_shape_by_name(nom)
			if i >= 0:
				m.set_blend_shape_value(i, _traits[nom])

func _equiper(place: int) -> void:
	_en_main = place
	for i in armes.size():
		if armes[i]:
			armes[i].visible = i == place

func a_role(nom: String) -> bool:
	return ROLES.has(nom) and ROLES[nom][0].any(func(x): return anim.has_animation(x))

## Certains loufoques se battent au corps à corps : leur arme de tir reste au vestiaire. Ceux qui sont « nus » n'ont que leurs mains.
func _role_de(nom: String) -> Array:
	var role: Array = ROLES[nom]
	if recette.get("posture", "") == "crabe":
		role = {"repos": ROLES.crabe, "vise": ROLES.crabe, "arme_melee": ROLES.crabe, "court": ROLES.crabe_court, "court_melee": ROLES.crabe_court}.get(nom, role)
	elif recette.get("posture", "") == "manche": # un Heavy qui tient un objet au lieu de se battre avec ses poings
		role = {"repos": ROLES.manche, "vise": ROLES.manche, "arme_melee": ROLES.manche, "court": ROLES.manche_court, "court_melee": ROLES.manche_court, "frappe": ROLES.manche_frappe,
			"saute": ROLES.manche_saute, "saute_melee": ROLES.manche_saute, "touche": ROLES.manche_touche, "tir": ROLES.manche_frappe, "crie": ROLES.manche_crie, "pret": ROLES.manche_crie}.get(nom, role)
	elif recette.get("posture", "") == "melee":
		role = {"repos": ROLES.arme_melee, "vise": ROLES.arme_melee, "court": ROLES.court_melee, "saute": ROLES.saute_melee}.get(nom, role)
		if role[1] == TIR:
			role = [role[0], MELEE]
	if recette.get("nu", false):
		role = [role[0], -1]
	elif recette.get("hache", false):
		role = {"crie": ROLES.hache_crie, "pret": ROLES.hache_crie, "victoire": ROLES.hache_crie, "touche": ROLES.hache_touche, "disparait": ROLES.arme_melee}.get(nom, role)
	return role

func jouer(nom: String, vivacite := 10.0) -> void:
	if _role == "mort":
		return
	if nom == "mort":
		tomber()
		return
	if not ROLES.has(nom):
		nom = "repos"
	var choix := ""
	var role := _role_de(nom)
	for x in role[0]:
		if anim.has_animation(x):
			choix = x
			break
	if choix == "":
		choix = "repos"
	var place: int = role[1]
	if place == SPECIAL and (armes.size() < 3 or armes[SPECIAL] == null):
		place = TIR
	if nom == "touche":
		place = _en_main
	_equiper(place)
	_role = nom
	if nom in ["repos", "vise", "arme_melee"]:
		_retour = nom
	if _bete:
		return
	anim.play(choix, clampf(1.4 / maxf(vivacite, 1.0), 0.04, 0.3))
	if nom in ["frappe", "touche", "tir"]:
		anim.seek(0.0)

func _fini(_nom: String) -> void:
	if _role == "mort":
		return
	if _role in ["rire", "sonne"] or (_role == "victoire" and recette.get("hache", false)): # tant que personne ne dit d'arrêter
		anim.play(anim.assigned_animation)
		return
	if _role in ["touche", "tir", "souffle", "frappe", "lance", "boit", "soigne", "construit", "crie", "pret", "disparait"]:
		jouer(_retour if _role in ["touche", "tir", "souffle"] else "repos", 6.0)

func recul(_force := 1.0) -> void:
	if _role == "tir" and anim.is_playing() and anim.get_animation(anim.current_animation).loop_mode != Animation.LOOP_NONE:
		return # rafale : l'animation tourne déjà en boucle
	if _role in ["lance", "construit", "crie"]:
		return
	jouer("tir", 30.0)

func bouche() -> Vector3:
	var place := _en_main if _en_main >= 0 else TIR
	if place < armes.size() and armes[place]:
		var b: Node = armes[place].find_child("attache_muzzle*", true, false)
		if b:
			return b.global_position
		return armes[place].global_position + global_basis.z * 0.5
	return super.bouche()

## Un simple objet n'a ni tête ni poitrine : on vise l'objet lui-même.
func _est_objet() -> bool:
	return recette.get("objet", false) or recette.has("seul")

func centre() -> Vector3:
	if _est_objet():
		return milieu()
	var os := squelette.find_bone("bip_spine_2")
	if os >= 0 and is_inside_tree():
		return squelette.global_transform * squelette.get_bone_global_pose(os).origin
	return super.centre()

func visage() -> Vector3:
	if _est_objet():
		return global_position + Vector3.UP * hauteur * recette.get("regard", 0.6) * ampleur()
	var os := squelette.find_bone("bip_head")
	if os >= 0 and is_inside_tree():
		return (squelette.global_transform * squelette.get_bone_global_pose(os)).origin + Vector3.UP * recette.get("visee", 0.08) * grandeur
	return super.visage()

func bouche_melee() -> Vector3:
	if armes.size() > MELEE and armes[MELEE]:
		return armes[MELEE].global_position + global_basis.z * 0.25
	return super.bouche_melee()

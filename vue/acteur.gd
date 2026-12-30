class_name Acteur
extends Node3D
## Un combattant sur le terrain : son modèle, sa place, ses déplacements et ses états visibles.

const TAILLE_BOSS := 1.5

var c: Combattant
var modele: Modele
var base: Vector3
var sens: float ## +1 = regarde vers la droite
var tourelle: Tourelle
var pose := "repos" ## ce qu'il fait entre deux actions : "sonne" ou "rire" quand il est étourdi
var efface := false ## vrai quand il boucherait la vue pendant l'action d'un autre

var _eclat := 0.0
var _couleur_eclat := Color.WHITE
var _temps := 0.0
var _fondu := 0.0
var _bombes: Array = []

static func creer(combattant: Combattant, place: Vector3) -> Acteur:
	var a := Acteur.new()
	a.c = combattant
	a.base = place
	a.sens = 1.0 if combattant.camp == 0 else -1.0
	a.position = place
	a.rotation.y = PI / 2.0 * a.sens
	a.modele = Modele.pour(combattant.classe, combattant.camp)
	if combattant.boss:
		a.modele.agrandir(TAILLE_BOSS)
	a.add_child(a.modele)
	return a

## Apparaît ou disparaît sans fondu, au moment d'une coupe.
func montrer(present: bool) -> void:
	efface = not present
	_fondu = 1.0 if efface else (0.72 if c.a("invisible") else 0.0)
	modele.visible = present
	modele.fondu(_fondu)

func jouer(nom: String, vivacite := 10.0) -> void:
	modele.jouer(nom, vivacite)

## Lance une réplique officielle, bouche en mouvement.
func dire(nom: String, chance := 1.0, important := false) -> void:
	modele.parler(Son.voix(c.classe, nom, chance, important))

## Retour à la pose d'attente, après un délai s'il le faut.
func se_poser(vivacite := 10.0) -> void:
	if c.vivant():
		jouer(pose, vivacite)

## Traverse le terrain sans changer de pose.
func glisser(vers: Vector3, duree: float, elan := Tween.EASE_IN) -> void:
	create_tween().tween_property(self, "global_position", vers, duree).set_trans(Tween.TRANS_QUAD).set_ease(elan)

## Penche tout le corps vers l'avant (en radians), puis le redresse après `retour` secondes.
func pencher(angle: float, duree: float, retour := 0.0) -> void:
	var t := create_tween()
	t.tween_property(modele, "rotation:x", angle, duree)
	if retour > 0.0:
		t.tween_property(modele, "rotation:x", 0.0, retour).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func aller(vers: Vector3, duree: float, saut := 0.0, melee := false) -> void:
	var depart := global_position
	if vers.distance_to(depart) > 0.05 and saut == 0.0:
		rotation.y = atan2(vers.x - depart.x, vers.z - depart.z)
	if saut > 0.0:
		Son.bruit("saut")
		jouer("saute_melee" if melee else "saute")
	else:
		jouer("court_melee" if melee else "court")
		for i in 2:
			get_tree().create_timer(0.1 + 0.2 * i).timeout.connect(Son.bruit.bind("pas%d" % randi_range(1, 4), -6.0))
	var t := create_tween()
	t.tween_method(func(f: float):
		global_position = depart.lerp(vers, f) + Vector3.UP * saut * 4.0 * f * (1.0 - f), 0.0, 1.0, duree)
	await t.finished

func regarder(point: Vector3) -> void:
	rotation.y = atan2(point.x - global_position.x, point.z - global_position.z)

func de_face() -> void:
	rotation.y = PI / 2.0 * sens

func rentrer() -> void:
	if global_position.distance_to(base) > 0.1:
		await aller(base, 0.38)
	global_position = base
	de_face()
	se_poser()

func encaisser(critique: bool) -> void:
	_eclat = 1.0
	_couleur_eclat = Color("8cff66") if critique else Color("ffffff")
	modele.rebondir(-9.0 if critique else -5.0)
	modele.grimacer({"douleur": 2.6, "ah": 1.0} if critique else {"douleur": 1.8}, 0.7)
	if c.vivant():
		jouer("touche", 24.0)
		get_tree().create_timer(0.22).timeout.connect(se_poser)

func montrer_tourelle(niveau: int) -> void:
	if niveau <= 0:
		if tourelle:
			tourelle.queue_free()
			tourelle = null
		return
	if tourelle == null:
		tourelle = Tourelle.new(c.camp)
		tourelle.position = Vector3(1.2 * sens, 0, 0.8) # dans le repère de l'acteur
		add_child(tourelle)
	tourelle.monter(niveau)

func _process(delta: float) -> void:
	_temps += delta
	_eclat = move_toward(_eclat, 0.0, delta * 5.0)
	var couleur := _couleur_eclat
	var force := _eclat * 1.2
	if _eclat <= 0.01:
		var equipe: Color = Modele.COULEURS[c.camp]
		if c.a("invulnerable"):
			couleur = equipe.lightened(0.2)
			force = 1.5 + 0.35 * sin(_temps * 6.0)
		elif c.a("brulure"):
			couleur = Color("ff7a1f")
			force = 0.45 + 0.25 * sin(_temps * 11.0)
		elif c.a("trempe"):
			couleur = Color("e8c81f")
			force = 0.45
		elif c.a("minicrits"):
			couleur = equipe.lightened(0.35)
			force = 0.5 + 0.2 * sin(_temps * 5.0)
	modele.lueur(couleur, force)
	var voulu := 1.0 if efface else (0.72 if c.a("invisible") else 0.0)
	_fondu = move_toward(_fondu, voulu, delta * (5.0 if efface or _fondu > 0.8 else 1.8))
	modele.visible = _fondu < 0.99
	if tourelle:
		tourelle.visible = not efface
	_coller_les_bombes(c.a("bombes") and c.vivant())
	modele.fondu(_fondu)

## Les bombes collantes posées sur lui restent visibles jusqu'à l'explosion.
func _coller_les_bombes(presentes: bool) -> void:
	if presentes == not _bombes.is_empty():
		return
	for b in _bombes:
		b.queue_free()
	_bombes.clear()
	if presentes:
		var liste: Array[ShaderMaterial] = []
		for x in [Vector3(-0.35, 0.1, 0.5), Vector3(0.1, 0.1, 0.75), Vector3(0.5, 0.1, 0.4)]:
			var b := AtelierTF2.charger("bombe", 1 - c.camp, liste)
			b.position = x
			b.rotation = Vector3(randf(), randf(), randf()) * TAU
			add_child(b)
			_bombes.append(b)

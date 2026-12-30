class_name CameraCombat
extends Camera3D
## Caméra qui change de plan selon l'action. On lui donne un plan, elle glisse jusqu'à lui, ou y saute après couper().

signal coupee ## la caméra vient de sauter à un nouveau plan

var _place := Vector3(0, 3, 9)
var _regard := Vector3(0, 1, 0)
var _vise := Vector3(0, 1, 0)
var _angle := 45.0
var _douceur := 4.0
var _secousse := 0.0
var _temps := 0.0
var _suivi: Callable ## rend [place, regard] tant que le plan suit quelqu'un
var _coupe := false

func _ready() -> void:
	couper()
	plan_large()

## Le prochain plan arrive d'un coup, comme une coupe au montage.
func couper() -> void:
	_coupe = true

func _plan(place: Vector3, regard: Vector3, angle := 45.0, douceur := 4.0, suivi := Callable()) -> void:
	_suivi = suivi
	if suivi.is_valid():
		var s: Array = suivi.call()
		place = s[0]
		regard = s[1]
	_place = place
	_regard = regard
	_angle = angle
	_douceur = douceur
	if _coupe:
		_coupe = false
		global_position = _place
		_vise = _regard
		fov = _angle
		look_at(_vise, Vector3.UP)
		coupee.emit()

## `suivi` rend [point à garder à l'écran, éloignement], `ecart` va de ce point à la caméra.
func _suivre(suivi: Callable, ecart: Vector3, angle: float, douceur: float) -> void:
	_plan(Vector3.ZERO, Vector3.ZERO, angle, douceur, func() -> Array:
		var s: Array = suivi.call()
		return [s[0] + ecart * s[1], s[0]])

func plan_large() -> void:
	_plan(Vector3(0, 2.6, 8.5), Vector3(0, 0.95, -0.4), 44.0, 3.0)

## Au tour du joueur : lui de dos d'un côté, l'équipe d'en face de l'autre, et personne pour la cacher. Ses collègues doivent s'effacer.
func plan_choix(a: Acteur) -> void:
	var en_face := Vector3(-signf(a.base.x) * 3.0, 0, -0.2)
	var d := (en_face - a.base).normalized()
	var cote := -1.0 if a.base.z > 1.0 else 1.0 # la caméra reste à l'intérieur du terrain, loin des murs et des poteaux
	var place := a.base - d * 2.7 + d.cross(Vector3.UP) * 2.4 * cote + Vector3(0, 1.9, 0)
	var vers := Vector3(en_face.x - place.x, 0, en_face.z - place.z).normalized().rotated(Vector3.UP, deg_to_rad(11.0 * cote))
	_plan(place, place + vers * 8.0 + Vector3(0, -0.95, 0), 38.0, 4.0)

## Attaquant et cible dans le cadre. Les collègues qui boucheraient la vue s'effacent, voir Combat3D.
## `recul` éloigne la caméra quand toute une équipe doit tenir dans le cadre.
func plan_echange(a: Vector3, b: Vector3, recul := 0.0) -> void:
	var sens := signf(b.x - a.x)
	var loin := maxf(3.0, a.distance_to(b)) * 0.5 + 2.1 + recul
	var place := a.lerp(b, 0.5) + Vector3(-0.4 * sens, 0, 0.92).normalized() * loin + Vector3(0, 1.35, 0)
	var haut := Vector3(0, 1.1, 0)
	var milieu := ((a + haut - place).normalized() + (b + haut - place).normalized()).normalized() # à égale distance des deux bords
	_plan(place, place + milieu * loin, 48.0, 5.0)

## Toute l'action dans le cadre, en continu : l'attaquant, qu'il coure, saute ou tombe du ciel, et chacune de ses cibles.
## La caméra garde le même côté et recule ou s'avance juste ce qu'il faut. En défense, elle se tient plutôt derrière ceux qui encaissent.
func plan_action(a: Acteur, cibles: Array, defense := false) -> void:
	var cote := Vector3((0.4 if defense else -0.4) * a.sens, 0.2, 0.92)
	if cibles.size() > 1: # d'un peu plus haut et en travers de leur rang, pour que personne ne cache personne
		cote = Vector3(-0.6 * a.sens, 0.42, 0.85)
	cote = cote.normalized()
	_plan(Vector3.ZERO, Vector3.ZERO, 46.0, 13.0, func() -> Array: return _cadrer([a] + cibles, cote, 46.0))

## Rend [place, regard] pour que des personnages tiennent entiers dans l'image, vus depuis la direction `cote`.
func _cadrer(acteurs: Array, cote: Vector3, angle: float) -> Array:
	var droite := Vector3.UP.cross(cote).normalized()
	var haut := cote.cross(droite)
	var ecran := get_viewport().get_visible_rect().size
	var pente := tan(deg_to_rad(angle) / 2.0)
	var pentes := Vector2(pente * ecran.x / ecran.y * 0.84, pente * 0.76) # de la marge pour les barres de vie et le bandeau
	var points: Array[Vector3] = []
	for x: Acteur in acteurs:
		var pied: Vector3 = x.modele.global_position
		var large: float = 0.5 * maxf(1.0, x.modele.ampleur())
		for y in [0.0, maxf(0.9, x.modele.hauteur * maxf(1.0, x.modele.ampleur()))]:
			for e in [-large, large]:
				var p: Vector3 = pied + Vector3.UP * y + droite * e
				points.append(Vector3(p.dot(droite), p.dot(haut), p.dot(cote)))
	# Chaque point impose au moins « distance >= profondeur + |écart| / pente » : on cherche le centre qui demande le moins de recul.
	var centre := Vector2.ZERO
	var loin := 0.0
	for axe in 2:
		var plus := -INF # du côté droit ou du haut
		var moins := -INF
		for p in points:
			plus = maxf(plus, p.z + p[axe] / pentes[axe])
			moins = maxf(moins, p.z - p[axe] / pentes[axe])
		centre[axe] = (plus - moins) / 2.0 * pentes[axe]
		loin = maxf(loin if axe else -INF, (plus + moins) / 2.0)
	var devant := points.reduce(func(m, p): return maxf(m, p.z), -INF) as float
	loin = maxf(loin, devant + 2.6)
	var place := droite * centre.x + haut * centre.y + cote * loin
	place.y = maxf(place.y, 0.5)
	return [place, place - cote * 5.0]

## Corps à corps : les deux de profil, en grand.
func plan_duel(a: Acteur, b: Acteur) -> void:
	var haut := maxf(a.modele.hauteur, b.modele.hauteur) + 0.7
	var milieu := a.global_position.lerp(b.global_position, 0.5)
	milieu.y = haut * 0.46
	_plan(milieu + Vector3(-0.32 * a.sens, 0.12, 0.95) * haut * 1.42, milieu, 40.0, 7.0)

## Derrière celui qui va encaisser, un peu décalé, l'attaquant en face.
func plan_defense(attaquant: Vector3, cible: Vector3) -> void:
	var d := (attaquant - cible).normalized()
	var cote := d.cross(Vector3.UP) * (1.0 if d.x > 0.0 else -1.0)
	_plan(cible - d * 2.9 + cote * 1.35 + Vector3(0, 1.75, 0), cible + d * 3.0 + cote * 0.35 + Vector3(0, 1.0, 0), 50.0, 5.0)

## Un personnage en entier, de trois quarts face. Le cadre suit ses bonds et sa taille du moment.
func plan_corps(a: Acteur, marge := 1.0) -> void:
	var haut := maxf(1.9 if a.modele.hauteur > 1.0 else 1.1, a.modele.hauteur + 0.45) * marge # de plus près pour une simple chaussure
	_suivre(func() -> Array: return [a.modele.milieu(), maxf(1.0, a.modele.ampleur())],
		Vector3(0.78 * a.sens, 0.1, 0.62) * haut * 1.5, 40.0, 7.0)

## Gros plan sur un visage, `cadre` = demi-hauteur visible en mètres. Il reste dans la moitié haute, le carton prend le bas.
func plan_visage(a: Acteur, cadre: float) -> void:
	_suivre(func() -> Array: return [a.modele.visage() - Vector3.UP * cadre * 0.38, 1.0],
		Vector3(0.94 * a.sens, 0.08, 0.34) * cadre * 3.2, 35.0, 9.0)

func plan_chantier(engineer: Vector3, sens: float) -> void:
	_plan(engineer + Vector3(3.6 * sens, 1.5, 2.3), engineer + Vector3(0.45 * sens, 0.75, -0.5), 46.0, 6.0)

func plan_groupe(centre: Vector3, sens: float) -> void:
	_plan(centre + Vector3(4.9 * sens, 1.7, 2.4), centre + Vector3(0, 0.95, 0), 48.0, 4.5)

func secouer(force: float) -> void:
	_secousse = maxf(_secousse, force)

func _process(delta: float) -> void:
	_temps += delta
	if _suivi.is_valid():
		var s: Array = _suivi.call()
		_place = s[0]
		_regard = s[1]
	var p := 1.0 - exp(-_douceur * delta)
	global_position = global_position.lerp(_place, p)
	_vise = _vise.lerp(_regard, p)
	fov = lerpf(fov, _angle, p)
	look_at(_vise, Vector3.UP)
	_secousse = move_toward(_secousse, 0.0, delta * 1.6)
	h_offset = sin(_temps * 71.0) * _secousse * 0.18
	v_offset = cos(_temps * 83.0) * _secousse * 0.18

extends "res://vue/combat_3d.gd"
## Le terrain de jeu de tests/gags.gd : au lieu d'un combat, on y joue une seule action.

var acteur := ""
var rang_action := 0
var camp := 0
var rang_cible := 1
var suivi := [] ## une ligne par image, pour tests/cadrage.gd
var _note := false
var _au_coup := []

func _boucle() -> void:
	await pause(0.2)
	var c: Combattant = combat.camps[camp].filter(func(x): return x.classe == acteur)[0]
	combat.actif = c
	c.uber = 100.0
	for x in combat.camps[camp]:
		x.pv = x.pv_max * 0.6
	hud.montrer_ordre([c] + combat.prevision(6))
	var action: Dictionary = c.actions[rang_action]
	var cibles := combat.ciblables(c, action)
	set_meta("parti", true)
	await _jouer_action(c, action, cibles[mini(rang_cible, cibles.size() - 1)])
	await pause(0.4)
	set_meta("fini", true)

func _action_a_coups(a: Acteur, b: Acteur, action: Dictionary, cibles: Array) -> void:
	_au_coup = [a] + cibles.map(func(x): return acteurs[x])
	_note = true
	await super(a, b, action, cibles)
	_note = false

func _action_simple(a: Acteur, b: Acteur, action: Dictionary, cibles: Array) -> void:
	_au_coup = [a] + cibles.map(func(x): return acteurs[x])
	_note = action.cible == "ennemis" and action.geste == "grenade"
	await super(a, b, action, cibles)
	_note = false

func _process(_delta: float) -> void:
	if _note:
		suivi.append(_au_coup.map(_part_visible))

## Part du personnage dans l'image, de 0 à 1 ; négative s'il est caché derrière un autre.
func _part_visible(a: Acteur) -> float:
	var ecran := get_viewport().get_visible_rect().size
	var dedans := 0
	var caches := 0
	var haut: float = maxf(0.3, a.modele.hauteur - 0.15)
	for i in 5:
		var p: Vector3 = a.modele.global_position + a.modele.global_basis.y.normalized() * haut * i / 4.0
		if camera.is_position_behind(p):
			continue
		var e := camera.unproject_position(p)
		if not Rect2(Vector2.ZERO, ecran).grow(-ecran.y * 0.02).has_point(e):
			continue
		dedans += 1
		for x: Acteur in acteurs.values():
			if x == a or not x.modele.visible or not x.c.vivant():
				continue
			# corps = colonne de 0,3 m de rayon
			var c := camera.global_position
			var d := (p - c)
			var t := Vector2(x.modele.global_position.x - c.x, x.modele.global_position.z - c.z).dot(Vector2(d.x, d.z)) / Vector2(d.x, d.z).length_squared()
			var q := c + d * t
			if t > 0.05 and t < 0.93 and Vector2(q.x - x.modele.global_position.x, q.z - x.modele.global_position.z).length() < 0.3 and q.y > x.modele.global_position.y and q.y < x.modele.global_position.y + x.modele.hauteur:
				caches += 1
				break
	return (dedans - caches) / 5.0

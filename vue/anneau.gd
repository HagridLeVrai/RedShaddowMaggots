class_name Anneau
extends Control
## L'anneau qui se ferme sur la cible. Appuyer quand il touche le cercle = coup critique ou parade.

signal fini(moment: int)

const PARFAIT := 0.075
const BON := 0.17
const RAYON := 46.0

var duree := 0.8
var fenetre := 1.0
var temps := 0.0
var actif := false
var defense := false
var suivre: Callable ## rend la position à l'écran
var _resultat := -1
var _apres := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func lancer(p_duree: float, p_fenetre: float, p_defense: bool, p_suivre: Callable) -> void:
	duree = p_duree
	fenetre = p_fenetre
	defense = p_defense
	suivre = p_suivre
	temps = 0.0
	_resultat = -1
	_apres = 0.0
	actif = true
	queue_redraw()

func appuyer() -> void:
	if not actif or _resultat >= 0:
		return
	var ecart := absf(temps - duree)
	if ecart <= PARFAIT * fenetre:
		_resultat = Combat.Moment.PARFAIT
	elif ecart <= BON * fenetre:
		_resultat = Combat.Moment.BON
	else:
		_resultat = Combat.Moment.RATE

## Moment retenu. Si rien n'a encore été pressé, on laisse la petite marge de retard.
func attendre() -> int:
	while actif:
		await get_tree().process_frame
	return maxi(_resultat, Combat.Moment.RATE)

func _process(delta: float) -> void:
	if not actif and _apres <= 0.0:
		return
	temps += delta
	if actif and ((_resultat >= 0 and temps >= duree) or temps >= duree + BON * fenetre):
		actif = false
		_apres = 0.25
		fini.emit(maxi(_resultat, 0))
	elif not actif:
		_apres -= delta
	queue_redraw()

func _draw() -> void:
	if not actif and _apres <= 0.0:
		return
	var p: Vector2 = suivre.call()
	var teinte := Style.BLEU.lightened(0.3) if defense else Style.JAUNE
	var alpha := 1.0 if actif else _apres / 0.25
	if _resultat >= 0:
		teinte = [Color("9a8f86"), Style.CREME, Color("8cff66")][_resultat]
	draw_circle(p, RAYON, Color(0, 0, 0, 0.28 * alpha))
	draw_arc(p, RAYON, 0, TAU, 56, Color(teinte, alpha), 6.0, true)
	if actif and _resultat < 0:
		var reste := (duree - temps) / duree
		var r := RAYON + maxf(reste, -0.12) * 120.0
		var proche := absf(temps - duree) <= PARFAIT * fenetre
		draw_arc(p, r, 0, TAU, 56, Color("8cff66") if proche else Color(1, 1, 1, 0.95), 5.0, true)
	elif _resultat >= 0:
		draw_arc(p, RAYON + (1.0 - alpha) * 40.0, 0, TAU, 56, Color(teinte, alpha), 5.0, true)
	var mot := "BLOCK!" if defense else "FIRE!"
	if actif and _resultat < 0:
		var t := Style.TITRE.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		draw_string_outline(Style.TITRE, p + Vector2(-t.x / 2, 9), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color(0, 0, 0, 0.7))
		draw_string(Style.TITRE, p + Vector2(-t.x / 2, 9), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Style.CREME)

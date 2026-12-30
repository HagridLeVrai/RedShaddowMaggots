class_name Barres
extends Control
## Barres de vie et états dessinés au-dessus des combattants.

const ETATS := {
	"brulure": ["ON FIRE", Color("e0692a")], "etourdi": ["K.O.", Color("c9a227")], "trempe": ["SOAKED", Color("c7ad1c")],
	"bombes": ["STICKIES", Color("c0392b")], "esquive": ["DODGE", Color("7fb069")], "minicrits": ["MINI-CRITS", Color("d98b2b")],
	"invulnerable": ["INVINCIBLE", Color("b05acb")], "invisible": ["CLOAKED", Color("7a8b99")], "provocation": ["TAUNTING", Color("c0392b")],
}

var acteurs: Array = []
var camera: Camera3D
var cible: Acteur
var ciblables: Array = []
var vedettes: Array = [] ## pendant une action, seuls ceux-là gardent leur barre ; vide = tout le monde
var bandeaux: Array[Control] = [] ## le haut de l'interface : barres et textes passent dessous
var _pv_vus := {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	queue_redraw()

func ecran(point: Vector3) -> Vector2:
	return camera.unproject_position(point)

## Descend un rectangle de l'écran jusqu'à ce qu'il ne touche plus ni l'interface du haut, ni `autres`.
func degager(r: Rect2, autres: Array = []) -> Rect2:
	var occupes: Array = bandeaux.map(func(x): return x.get_global_rect()) + autres
	occupes.sort_custom(func(a, b): return a.position.y < b.position.y)
	r.position.y = maxf(r.position.y, 4.0)
	for o: Rect2 in occupes:
		if o.intersects(r):
			r.position.y = o.end.y + 4.0
	return r

func _draw() -> void:
	if camera == null:
		return
	var tri := acteurs.duplicate()
	tri.sort_custom(func(a, b): return camera.global_position.distance_to(a.global_position) > camera.global_position.distance_to(b.global_position))
	for a: Acteur in tri:
		if not a.c.vivant() or a.efface:
			continue
		var tete := a.global_position + Vector3.UP * (a.modele.hauteur + 0.32)
		if camera.is_position_behind(tete):
			continue
		var p := ecran(tete)
		var distance := camera.global_position.distance_to(tete)
		if distance < 1.6 or not (vedettes.is_empty() or a in vedettes):
			continue
		if a in ciblables:
			_viseur(a, a == cible)
		_barre(a, p, clampf(8.0 / distance, 0.75, 1.25))

func _viseur(a: Acteur, choisi: bool) -> void:
	var p := ecran(a.modele.centre())
	var r := 44.0 if choisi else 30.0
	var col := Style.JAUNE if choisi else Color(1, 1, 1, 0.55)
	for i in 4:
		var angle := TAU * i / 4.0 + (Time.get_ticks_msec() / 900.0 if choisi else PI / 4.0)
		draw_arc(p, r, angle - 0.35, angle + 0.35, 10, col, 5.0 if choisi else 3.0, true)

func _barre(a: Acteur, p: Vector2, k: float) -> void:
	var c := a.c
	var l := (230.0 if c.boss else 112.0) * k
	var h := 11.0 * k
	var au_dessus := 24.0 * k # la place du nom
	var coin := degager(Rect2(p - Vector2(l / 2.0, au_dessus), Vector2(l, au_dessus + h + 9.0 * k))).position + Vector2(0, au_dessus)
	var part := clampf(c.pv / c.pv_max, 0.0, 1.0)
	var vue: float = lerpf(_pv_vus.get(a, part), part, 0.12)
	_pv_vus[a] = vue
	draw_rect(Rect2(coin - Vector2(2, 2), Vector2(l + 4, h + 9 * k)), Color(0.08, 0.06, 0.05, 0.85))
	draw_rect(Rect2(coin, Vector2(l * maxf(vue, part), h)), Color("f3efe2"))
	var teinte := Style.VERT if part > 0.5 else (Style.JAUNE if part > 0.25 else Color("e0482f"))
	draw_rect(Rect2(coin, Vector2(l * part, h)), teinte)
	if c.pv > c.pv_max:
		draw_rect(Rect2(coin, Vector2(l * (c.pv / c.pv_max - 1.0) * 2.0, h)), Color("d9fff0"))
	draw_rect(Rect2(coin + Vector2(0, h + 2 * k), Vector2(l * c.uber / 100.0, 4 * k)), Color("e07bff") if c.uber >= 100.0 else Color("9d5fb5"))
	var taille := int(17 * k)
	var nom := "%s" % c.nom
	draw_string_outline(Style.TITRE, coin + Vector2(1, -6 * k), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 6, Color(0, 0, 0, 0.75))
	draw_string(Style.TITRE, coin + Vector2(1, -6 * k), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Modele.COULEURS[c.camp].lightened(0.45))
	var x := coin.x - 2
	var y := coin.y + h + 10 * k
	for etat in c.etats:
		if not ETATS.has(etat):
			continue
		var mot: String = ETATS[etat][0]
		var t := int(12 * k)
		var large := Style.gras().get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x + 8 * k
		if x > coin.x and x + large > coin.x + l + 24:
			x = coin.x - 2
			y += 18 * k
		draw_rect(Rect2(x, y, large, 16 * k), ETATS[etat][1])
		draw_string(Style.gras(), Vector2(x + 4 * k, y + 12.5 * k), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, t, Color.WHITE)
		x += large + 3 * k

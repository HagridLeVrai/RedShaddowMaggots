class_name Hud
extends CanvasLayer
## L'interface du combat : ordre de jeu, actions, textes qui volent, fin de partie.

signal action_choisie(action: Dictionary)
signal quitter
signal rejouer

const MONTEE := 62.0 ## de combien monte un texte qui vole

var barres: Barres
var anneau: Anneau
var auto := false
var rapide := false

var _racine: Control
var _ordre: HBoxContainer
var _actions: HBoxContainer
var _bloc_actions: VBoxContainer
var _description: RichTextLabel
var _conseil: Label
var _annonce: Label
var _boutons: Array = []
var _volants: Array[Dictionary] = [] ## les textes qui volent, du plus ancien au plus récent
var _bouton_auto: Button
var _bouton_vitesse: Button

func _ready() -> void:
	_racine = Control.new()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_racine)
	barres = Barres.new()
	_racine.add_child(barres)
	anneau = Anneau.new()
	_racine.add_child(anneau)

	_ordre = HBoxContainer.new()
	_ordre.add_theme_constant_override("separation", 6)
	_ordre.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_ordre.position = Vector2(16, 14)
	_racine.add_child(_ordre)

	var coin := HBoxContainer.new()
	coin.add_theme_constant_override("separation", 8)
	coin.anchor_left = 1.0
	coin.anchor_right = 1.0
	coin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coin.offset_right = -16
	coin.offset_top = 14
	_racine.add_child(coin)
	_bouton_auto = Style.bouton("AUTO")
	_bouton_auto.pressed.connect(func():
		auto = not auto
		Style.habiller(_bouton_auto, Style.ORANGE if auto else Style.FOND_CLAIR))
	coin.add_child(_bouton_auto)
	_bouton_vitesse = Style.bouton("x1")
	_bouton_vitesse.pressed.connect(func():
		rapide = not rapide
		_bouton_vitesse.text = "x2" if rapide else "x1"
		Style.habiller(_bouton_vitesse, Style.ORANGE if rapide else Style.FOND_CLAIR)
		Engine.time_scale = 2.0 if rapide else 1.0)
	coin.add_child(_bouton_vitesse)
	coin.add_child(Style.bouton_son())
	var sortie := Style.bouton("QUIT")
	sortie.pressed.connect(func(): quitter.emit())
	coin.add_child(sortie)
	barres.bandeaux = [_ordre, coin]

	_bloc_actions = VBoxContainer.new()
	_bloc_actions.anchor_left = 0.5
	_bloc_actions.anchor_right = 0.5
	_bloc_actions.anchor_top = 1.0
	_bloc_actions.anchor_bottom = 1.0
	_bloc_actions.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bloc_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bloc_actions.offset_bottom = -16
	_bloc_actions.add_theme_constant_override("separation", 8)
	_racine.add_child(_bloc_actions)
	var fond := PanelContainer.new()
	fond.add_theme_stylebox_override("panel", Style.boite(Color(Style.FOND, 0.88), Color.TRANSPARENT, 0, 10))
	_bloc_actions.add_child(fond)
	_description = Style.paragraphe(21)
	_description.fit_content = true
	_description.custom_minimum_size = Vector2(760, 0)
	fond.add_child(_description)
	_actions = HBoxContainer.new()
	_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_actions.add_theme_constant_override("separation", 10)
	_bloc_actions.add_child(_actions)
	_bloc_actions.hide()

	_conseil = Style.texte("", 22, Style.CREME, Style.TITRE)
	_conseil.add_theme_constant_override("outline_size", 8)
	_conseil.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_conseil.anchor_left = 0.5
	_conseil.anchor_right = 0.5
	_conseil.anchor_top = 1.0
	_conseil.anchor_bottom = 1.0
	_conseil.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_conseil.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_conseil.offset_bottom = -30
	_racine.add_child(_conseil)

	_annonce = Style.texte("", 44, Style.CREME, Style.TITRE)
	_annonce.add_theme_constant_override("outline_size", 14)
	_annonce.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.07, 0.85))
	_annonce.anchor_left = 0.5
	_annonce.anchor_right = 0.5
	_annonce.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_annonce.offset_top = 92
	_annonce.modulate.a = 0.0
	_racine.add_child(_annonce)

func montrer_ordre(liste: Array, tetes := true) -> void:
	for x in _ordre.get_children():
		x.queue_free()
	if not tetes:
		return
	for i in liste.size():
		var c: Combattant = liste[i]
		var p := PanelContainer.new()
		var couleur: Color = Modele.COULEURS[c.camp]
		p.add_theme_stylebox_override("panel", Style.boite(couleur if i == 0 else couleur.darkened(0.25), Style.JAUNE if i == 0 else Color.TRANSPARENT, 3 if i == 0 else 0, 4))
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var h := HBoxContainer.new()
		p.add_child(h)
		var image := TextureRect.new()
		image.texture = Style.portrait(c.classe, c.camp)
		image.custom_minimum_size = Vector2.ONE * (64 if i == 0 else 48)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(image)
		if i == 0:
			h.add_child(Style.texte(c.nom + " ", 20, Style.CREME, Style.TITRE))
		_ordre.add_child(p)

func montrer_actions(c: Combattant, choisie: Dictionary) -> void:
	for b in _actions.get_children():
		_actions.remove_child(b)
		b.queue_free()
	_boutons.clear()
	for i in c.actions.size():
		var x: Dictionary = c.actions[i]
		var b := Style.bouton("")
		b.custom_minimum_size = Vector2(226, 66)
		var libre := c.disponible(x)
		var uber: bool = x.get("uber", false)
		b.text = x.nom
		if uber:
			b.text += "\nÜBER" if libre else "\nÜber %d/100" % int(c.uber)
		elif not libre:
			b.text += "\nin %d turn%s" % [c.recharges[x.id], "s" if c.recharges[x.id] > 1 else ""]
		b.disabled = not libre
		Style.habiller(b, Color("7b3f91") if uber else (Style.ORANGE.darkened(0.15) if x.id == choisie.get("id", "") else Style.FOND_CLAIR), 21,
			Style.JAUNE if x.id == choisie.get("id", "") else Color.TRANSPARENT)
		b.pressed.connect(func(): action_choisie.emit(x))
		_actions.add_child(b)
		_boutons.append(b)
	_description.text = "[center]%s[/center]" % Style.lisible(choisie.get("texte", ""))
	_bloc_actions.show()

func cacher_actions() -> void:
	_bloc_actions.hide()

func conseil(contenu: String) -> void:
	_conseil.text = contenu

func annoncer(contenu: String, couleur := Style.CREME, duree := 1.1) -> void:
	_annonce.text = contenu
	_annonce.add_theme_color_override("font_color", couleur)
	var t := create_tween()
	t.tween_property(_annonce, "modulate:a", 1.0, 0.12)
	t.tween_interval(duree)
	t.tween_property(_annonce, "modulate:a", 0.0, 0.25)

## Bandeau en bas à gauche : qui agit, et avec quoi.
func bandeau(nom: String, action: String, camp: int, special := false) -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(c)
	var h := _racine.size.y
	var titre := Style.texte(action.to_upper(), 46, Color("f3d3ff") if special else Style.CREME, Style.TITRE)
	var qui := Style.texte(nom, 24, Style.JAUNE, Style.TITRE)
	var large := maxf(titre.get_minimum_size().x, qui.get_minimum_size().x) + 90.0
	var bande := Polygon2D.new()
	bande.polygon = PackedVector2Array([Vector2(-60, h * 0.745), Vector2(large + 26, h * 0.73), Vector2(large, h * 0.86), Vector2(-60, h * 0.88)])
	bande.color = Color(Modele.COULEURS[camp].darkened(0.1), 0.93)
	c.add_child(bande)
	for x in [[qui, 0.742], [titre, 0.777]]:
		x[0].position = Vector2(34, h * x[1])
		x[0].add_theme_constant_override("outline_size", 8)
		x[0].add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.06, 0.85))
		c.add_child(x[0])
	c.position.x = -large - 80.0
	var t := create_tween()
	t.tween_property(c, "position:x", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_interval(1.25)
	t.tween_property(c, "position:x", -large - 80.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(c.queue_free)

## Un texte qui monte au-dessus de `point`, un endroit du terrain, et qui le suit quand la caméra bouge.
## Il évite ceux qui volent déjà, sauf si on lui laisse le droit de les chevaucher.
func voler(contenu: String, point: Vector3, couleur: Color, taille := 30, chevauche := false) -> void:
	var l := Style.texte(contenu, taille, couleur, Style.TITRE)
	l.add_theme_constant_override("outline_size", 9)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.05, 0.85))
	_racine.add_child(l)
	l.pivot_offset = l.get_minimum_size() / 2.0
	l.scale = Vector2(1.5, 1.5)
	var v := {"texte": l, "point": point, "ecart": Vector2(randf_range(-26, 26), randf_range(-10, 10)), "chevauche": chevauche, "descente": 0.0, "monte": 0.0}
	_volants.append(v)
	_degager_volant(v)
	_placer_volant(v)
	var t := create_tween()
	t.tween_property(l, "scale", Vector2.ONE, 0.12)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.6)
	t.parallel().tween_method(func(k): v.monte = k, 0.0, 1.0, 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func():
		_volants.erase(v)
		l.queue_free())

## Le rectangle de l'écran où un texte finit sa montée.
func _arrivee(v: Dictionary) -> Rect2:
	var grand: Vector2 = v.texte.get_minimum_size()
	return Rect2(barres.ecran(v.point) + v.ecart + Vector2(0, v.descente - MONTEE) - grand / 2.0, grand)

func _degager_volant(v: Dictionary) -> void:
	v.descente = 0.0
	var r := _arrivee(v)
	var avant := [] if v.chevauche else _volants.slice(0, _volants.find(v)).map(_arrivee)
	v.descente = barres.degager(r, avant).position.y - r.position.y

func _placer_volant(v: Dictionary) -> void:
	v.texte.visible = not barres.camera.is_position_behind(v.point)
	v.texte.position = _arrivee(v).position + Vector2(0, MONTEE * (1.0 - v.monte))

func _process(_delta: float) -> void:
	_volants.map(_placer_volant)

## La caméra vient de sauter à un autre plan : tout ce qui colle au terrain se replace avant que l'image s'affiche.
func apres_coupe() -> void:
	_volants.map(_degager_volant)
	_volants.map(_placer_volant)
	barres.queue_redraw()
	anneau.queue_redraw()

## Carton de présentation, comme dans les vidéos : le nom, la devise, et ce qui va arriver.
func carton(nom: String, titre: String, action: String, camp: int) -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(c)
	var l := _racine.size.x
	var h := _racine.size.y
	var bande := Polygon2D.new()
	bande.polygon = PackedVector2Array([Vector2(-200, h * 0.66), Vector2(l + 200, h * 0.60), Vector2(l + 200, h * 0.86), Vector2(-200, h * 0.92)])
	bande.color = Color(Modele.COULEURS[camp], 0.94)
	c.add_child(bande)
	var trait_clair := Polygon2D.new()
	trait_clair.polygon = PackedVector2Array([Vector2(-200, h * 0.645), Vector2(l + 200, h * 0.585), Vector2(l + 200, h * 0.60), Vector2(-200, h * 0.66)])
	trait_clair.color = Style.CREME
	c.add_child(trait_clair)
	var pente := atan2(-h * 0.06, l + 400.0)
	var lignes := [[nom.to_upper(), 84, Style.CREME, Style.TITRE, 0.665, 0.05], [titre, 32, Style.JAUNE, Style.TEXTE, 0.81, 0.075], [action.to_upper(), 40, Color("f3d3ff"), Style.TITRE, 0.525, 0.05]]
	var t := create_tween().set_parallel()
	for i in lignes.size():
		var x: Array = lignes[i]
		var e := Style.texte(x[0], x[1], x[2], x[3])
		e.add_theme_constant_override("outline_size", 12 if i != 1 else 8)
		e.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.06, 0.9))
		e.rotation = pente
		var place := Vector2(l * x[5], h * x[4])
		e.position = place + Vector2(l * (-0.9 if i % 2 == 0 else 0.9), 0)
		c.add_child(e)
		t.tween_property(e, "position", place, 0.28).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for b: Polygon2D in [bande, trait_clair]:
		b.position.x = l + 400.0
		t.tween_property(b, "position:x", 0.0, 0.18)
	await get_tree().create_timer(1.55, true, false, false).timeout
	var s := create_tween()
	s.tween_property(c, "position:x", -l * 1.4, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	s.tween_callback(c.queue_free)

## Mire de télévision avec un message, le temps d'une coupure pub.
func reclame(message: String) -> void:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(c)
	var couleurs := ["d8d8d8", "d6d44a", "4fd0d4", "4fc95a", "c85ac6", "cf4a42", "3e55c4"]
	for i in couleurs.size():
		var b := ColorRect.new()
		b.color = Color(couleurs[i])
		b.anchor_left = float(i) / couleurs.size()
		b.anchor_right = float(i + 1) / couleurs.size() + 0.001
		b.anchor_bottom = 1.0
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(b)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(centre)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.boite(Style.FOND, Style.CREME, 5, 26, 8))
	p.add_child(Style.texte(message, 40, Style.CREME, Style.TITRE))
	centre.add_child(p)
	await get_tree().create_timer(1.5, true, false, false).timeout
	c.queue_free()

func fin(gagne: bool, bilan: Array) -> void:
	cacher_actions()
	conseil("")
	var voile := ColorRect.new()
	voile.color = Color(0.08, 0.06, 0.05, 0.55)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.add_child(voile)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	voile.add_child(centre)
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", Style.boite(Style.FOND, Style.ROUGE if gagne else Style.BLEU, 4, 26, 10))
	centre.add_child(panneau)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panneau.add_child(v)
	var titre := Style.texte("VICTORY" if gagne else "DEFEAT", 60, Style.JAUNE if gagne else Style.CREME, Style.TITRE)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(titre)
	for ligne in bilan:
		var l := Style.texte(ligne, 21)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var encore := Style.bouton("PLAY AGAIN", 28, Style.ORANGE)
	encore.pressed.connect(func(): rejouer.emit())
	h.add_child(encore)
	var equipe := Style.bouton("CHANGE TEAM", 28)
	equipe.pressed.connect(func(): quitter.emit())
	h.add_child(equipe)

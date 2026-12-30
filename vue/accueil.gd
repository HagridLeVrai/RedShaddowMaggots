extends Scene3D
## Choix de l'équipe : à gauche les trois recrues en grand dans le décor, à droite tout le personnel en portraits.

const TAILLE_EQUIPE := 3
const PANNEAU := 600.0
const RECUL := 8.0 ## distance de la caméra aux recrues
const LARGEUR := 5.0 ## ce qu'il faut voir de terrain, en mètres, pour que les trois tiennent à gauche du panneau
const PLACES := [Vector3(-1.62, 0, -0.1), Vector3(0, 0, 0.7), Vector3(1.62, 0, -0.1)]
const BONJOUR := ["pret", "crie", "victoire", "rire"] ## les deux derniers se font les mains vides

const CREDITS := [
	["TEAM FORTRESS 2", "Characters, maps, sounds and music belong to Valve.\nThis is a free fan game, not affiliated with Valve."],
	["INSPIRATION", "The videos of Eltorro64Rus and STBlackST"],
	["SAXTON HALE", "Model by Maxxy, voice by MegapiemanPHD, Versus Saxton Hale mode by LizardOfOz"],
	["MISS PAULING", "Fan model by Crazyb2000 (Alfred Turner)"],
	["BUFF SOLDIER", "Fan model by American Badass"],
	["MUSCLY PYRO", "Fan model by Constructor, rig by MaxL, idea by Py-Bun and Uberchain"],
	["FEMALE PYRO", "Fan model by Alaxe"],
]

var camera: Camera3D
var _credits: Control
var _equipe: Array = ["", "", ""] ## qui occupe chaque place
var _figurines: Array = [null, null, null]
var _plaques: Array[Label] = []
var _anciennete: Array[int] = [] ## places prises, de la plus ancienne à la plus récente
var _cases := {} ## personnage -> bouton
var _boutons_difficulte: Array[Button] = []
var _boutons_boss := {} ## boss (vide = une équipe) -> bouton
var _racine: Control
var _nom: Label
var _titre: Label
var _role: Label
var _actions: RichTextLabel
var _go: Button

func _ready() -> void:
	planter_le_decor()
	camera = Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 1.6, RECUL + 0.3), Vector3(0, 1.28, 0.3))
	camera.make_current()
	_interface()
	get_viewport().size_changed.connect(_cadrer)
	_cadrer()
	Son.musique("accueil")
	for i in Partie.equipe.size():
		_placer(Partie.equipe[i], i, 0.25 + 0.18 * i)
	_montrer(Partie.equipe[-1])
	_rafraichir()

## Garde l'équipe entière au milieu de la partie libre, quelle que soit la forme de la fenêtre.
func _cadrer() -> void:
	var ecran := get_viewport().get_visible_rect().size
	var pente := maxf(tan(deg_to_rad(15.5)), LARGEUR * ecran.y / (2.0 * RECUL * maxf(200.0, ecran.x - PANNEAU)))
	camera.fov = rad_to_deg(atan(pente)) * 2.0
	camera.h_offset = PANNEAU / ecran.y * pente * RECUL

# --- L'équipe sur le terrain ------------------------------------------------

func _placer(id: String, place: int, delai := 0.0) -> void:
	_renvoyer(place)
	_equipe[place] = id
	_anciennete.append(place)
	var m := Modele.pour(id, 0)
	m.position = PLACES[place] + Vector3.UP * 5.0
	m.rotation.y = -PLACES[place].x * 0.12
	add_child(m)
	_figurines[place] = m
	var t := m.create_tween()
	t.tween_property(m, "position:y", 0.0, 0.3).set_delay(delai).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func():
		Son.bruit("pietine", -6.0)
		m.rebondir(-7.0)
		var combien := 2 if Silhouettes.particularite(id, "posture", "") == "manche" else (3 if Silhouettes.particularite(id, "hache", false) else 4)
		m.jouer(BONJOUR.slice(0, combien).pick_random(), 8.0))

func _renvoyer(place: int) -> void:
	_equipe[place] = ""
	_anciennete.erase(place)
	var m: Modele = _figurines[place]
	_figurines[place] = null
	if m:
		var t := m.create_tween()
		t.tween_property(m, "position:y", 6.0, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(m.queue_free)

## Une seule recrue parle à la fois : la nouvelle coupe la précédente.
func _faire_parler(id: String, moment: String) -> float:
	Son.taire()
	for m in _figurines:
		if m:
			m.parler(0.0)
	return Son.voix(id, moment, 1.0, true)

func _toucher(id: String) -> void:
	var place := _equipe.find(id)
	if place >= 0:
		_renvoyer(place)
	else:
		place = _equipe.find("")
		_placer(id, place if place >= 0 else _anciennete[0])
		_faire_parler(id, "choisi")
	_montrer(id)
	_rafraichir()

func _au_hasard() -> void:
	var tous := Loufoques.ORDRE + Mercenaires.ORDRE
	tous.shuffle()
	for i in TAILLE_EQUIPE:
		_placer(tous[i], i, 0.12 * i)
	_faire_parler(tous[0], "choisi")
	_montrer(tous[0])
	_rafraichir()

## Toucher une recrue sur le terrain la fait réagir et montre sa fiche.
func _unhandled_input(e: InputEvent) -> void:
	if _credits.visible:
		if e.is_action_pressed("ui_cancel"):
			_credits.hide()
		return
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var trouve := -1
	var proche := 130.0
	for i in TAILLE_EQUIPE:
		if _figurines[i]:
			var d := camera.unproject_position(_figurines[i].milieu()).distance_to(e.position)
			if d < proche:
				proche = d
				trouve = i
	if trouve < 0:
		return
	var m: Modele = _figurines[trouve]
	m.rebondir(-9.0)
	m.grimacer([{"douleur": 2.6, "ah": 1.5}, {"rire": 3.5}, {"colere": 3.0, "oo": 1.0}, {"peur": 3.0, "ah": 2.0}].pick_random(), 1.4)
	m.parler(_faire_parler(_equipe[trouve], ["aie", "joie", "choisi"].pick_random()))
	_montrer(_equipe[trouve])

func _process(_delta: float) -> void:
	for i in TAILLE_EQUIPE:
		_plaques[i].position = camera.unproject_position(PLACES[i] + Vector3(0, 0, 0.45)) - Vector2(_plaques[i].size.x / 2.0, 0)

# --- Interface --------------------------------------------------------------

func _interface() -> void:
	var couche := CanvasLayer.new()
	add_child(couche)
	_racine = Control.new()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche.add_child(_racine)
	for i in TAILLE_EQUIPE:
		var l := Style.texte("", 19, Style.CREME, Style.TITRE)
		l.add_theme_constant_override("outline_size", 9)
		l.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.07, 0.85))
		_racine.add_child(l)
		_plaques.append(l)
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", Style.boite(Color(Style.FOND, 0.94), Color.TRANSPARENT, 0, 16, 0))
	panneau.anchor_left = 1.0
	panneau.anchor_right = 1.0
	panneau.anchor_bottom = 1.0
	panneau.offset_left = -PANNEAU
	_racine.add_child(panneau)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	panneau.add_child(v)

	var haut := HBoxContainer.new()
	v.add_child(haut)
	var titre := Style.texte("PICK THREE MISFITS", 31, Style.CREME, Style.TITRE)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	haut.add_theme_constant_override("separation", 8)
	haut.add_child(titre)
	var merci := Style.bouton("CREDITS", 19)
	merci.pressed.connect(func(): _credits.show())
	haut.add_child(merci)
	haut.add_child(Style.bouton_son())
	v.add_child(Style.texte("THE FREAKS", 17, Style.JAUNE, Style.TITRE))
	v.add_child(_grille(Loufoques.ORDRE, 11, 46.0))
	v.add_child(Style.texte("THE REGULARS", 17, Style.JAUNE, Style.TITRE))
	v.add_child(_grille(Mercenaires.ORDRE, 9, 57.5))
	v.add_child(_fiche())

	var face := HBoxContainer.new()
	face.add_theme_constant_override("separation", 8)
	v.add_child(face)
	for id in [""] + Loufoques.BOSS:
		var b := Style.bouton("BOSS: " + Mercenaires.fiche(id).nom if id else "TEAM", 17)
		b.pressed.connect(func():
			Partie.boss = id
			if id:
				_montrer(id)
			_rafraichir())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		face.add_child(b)
		_boutons_boss[id] = b
	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 8)
	v.add_child(bas)
	for i in Partie.DIFFICULTES.size():
		var b := Style.bouton(Partie.DIFFICULTES[i].nom, 19)
		b.pressed.connect(func():
			Partie.difficulte = i
			_rafraichir())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bas.add_child(b)
		_boutons_difficulte.append(b)
	var fin := HBoxContainer.new()
	fin.add_theme_constant_override("separation", 8)
	v.add_child(fin)
	var hasard := Style.bouton("RANDOM", 24)
	hasard.pressed.connect(_au_hasard)
	fin.add_child(hasard)
	_go = Style.bouton("GET TO WORK!", 32, Style.ROUGE)
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_go.pressed.connect(func():
		Partie.equipe = _equipe.duplicate()
		get_tree().change_scene_to_file("res://vue/combat_3d.tscn"))
	fin.add_child(_go)
	_credits = _page_credits()
	_racine.add_child(_credits)

## L'écran des crédits, par-dessus tout le reste. Un clic n'importe où ou Échap le referme.
func _page_credits() -> Control:
	var page := PanelContainer.new()
	page.add_theme_stylebox_override("panel", Style.boite(Style.FOND, Color.TRANSPARENT, 0, 30, 0))
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.hide()
	page.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			page.hide())
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(v)
	var ligne := func(texte: String, taille: int, couleur: Color, police = null):
		var l := Style.texte(texte, taille, couleur, police) if police else Style.texte(texte, taille, couleur)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	ligne.call("CREDITS", 38, Style.CREME, Style.TITRE)
	for c in CREDITS:
		var ecart := Control.new()
		ecart.custom_minimum_size.y = 5
		ecart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ecart)
		ligne.call(c[0], 19, Style.JAUNE, Style.TITRE)
		ligne.call(c[1], 18, Style.CREME)
	var retour := Style.bouton("BACK", 24, Style.ROUGE)
	retour.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	retour.pressed.connect(page.hide)
	v.add_child(retour)
	return page

func _grille(qui: Array, colonnes: int, cote: float) -> GridContainer:
	var g := GridContainer.new()
	g.columns = colonnes
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for id in qui:
		var b := Style.bouton("")
		b.custom_minimum_size = Vector2.ONE * cote
		b.clip_contents = true
		b.pressed.connect(_toucher.bind(id))
		b.mouse_entered.connect(_montrer.bind(id))
		var image := TextureRect.new()
		image.texture = Style.portrait(id, 0)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		b.add_child(image)
		g.add_child(b)
		_cases[id] = b
	return g

func _fiche() -> Control:
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", Style.boite(Color(Style.FOND_CLAIR, 0.7), Color.TRANSPARENT, 0, 11))
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	cadre.add_child(v)
	var ligne := HBoxContainer.new()
	v.add_child(ligne)
	_nom = Style.texte("", 27, Style.CREME, Style.TITRE)
	_nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne.add_child(_nom)
	_role = Style.texte("", 17, Style.JAUNE, Style.TITRE)
	ligne.add_child(_role)
	_titre = Style.texte("", 16, Color(Style.CREME, 0.75))
	v.add_child(_titre)
	_actions = Style.paragraphe(19)
	_actions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_actions)
	return cadre

func _montrer(id: String) -> void:
	var f := Mercenaires.fiche(id)
	_nom.text = f.nom
	_titre.text = "\"%s\"" % f.titre if f.get("titre", "") else ""
	_titre.visible = _titre.text != ""
	_role.text = "%s   %d HP" % [f.role.to_upper(), f.pv]
	_role.add_theme_color_override("font_color", Style.ROLES[f.role].lightened(0.35))
	var lignes := []
	for x in f.actions:
		lignes.append("[color=#%s]%s%s:[/color] %s" % [Style.JAUNE.to_html(false), x.nom, " (Über)" if x.get("uber", false) else "", x.texte])
	_actions.text = Style.lisible("\n".join(lignes))

func _rafraichir() -> void:
	for id in _cases:
		var pris: bool = id in _equipe
		var couleur: Color = Style.ROLES[Mercenaires.fiche(id).role]
		for etat in ["normal", "hover", "pressed"]:
			var s := Style.boite(Style.FOND_CLAIR.lightened(0.18 if pris else (0.1 if etat == "hover" else 0.0)), Style.JAUNE if pris else couleur, 4 if pris else 0, 4)
			s.border_width_bottom = 4
			_cases[id].add_theme_stylebox_override(etat, s)
	for id in _boutons_boss:
		Style.habiller(_boutons_boss[id], Style.ROUGE if id == Partie.boss else Style.FOND_CLAIR, 17)
	for i in _boutons_difficulte.size():
		Style.habiller(_boutons_difficulte[i], Style.ORANGE if i == Partie.difficulte else Style.FOND_CLAIR, 19)
	for i in TAILLE_EQUIPE:
		_plaques[i].text = Mercenaires.fiche(_equipe[i]).nom if _equipe[i] else ""
		_plaques[i].reset_size()
	_go.disabled = "" in _equipe

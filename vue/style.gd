class_name Style
## Couleurs, polices et boutons de l'interface.

const FOND := Color("2a2420")
const FOND_CLAIR := Color("3d352f")
const CREME := Color("ebe2ca")
const ORANGE := Color("cf6a32")
const VERT := Color("8fd14f")
const JAUNE := Color("f0c24b")
const ROUGE := Color("b8383b")
const BLEU := Color("5885a2")
const ROLES := {"Offense": Color("c2543c"), "Defense": Color("4f86ad"), "Support": Color("6f9f4d")}

## Polices officielles de TF2. Il leur manque « », » et … : une police libre prend le relais.
static var TITRE: Font = _police(preload("res://polices/tf2build.ttf"))
static var TEXTE: Font = _police(preload("res://polices/tf2secondary.ttf"))

static func _police(officielle: FontFile) -> Font:
	var f := FontVariation.new()
	f.base_font = officielle
	f.fallbacks = [preload("res://polices/texte.ttf")]
	return f

## Portrait d'un personnage aux couleurs d'une équipe, fabriqué par outils/portraits.sh.
static func portrait(id: String, camp: int) -> Texture2D:
	var chemin := "res://interface/portraits/%s_%d.webp" % [id, camp]
	return load(chemin) if ResourceLoader.exists(chemin) else null

static func gras() -> Font:
	return TITRE

static func boite(fond: Color, bord := Color.TRANSPARENT, epaisseur := 0, marge := 12, rayon := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(epaisseur)
	s.set_corner_radius_all(rayon)
	s.set_content_margin_all(marge)
	return s

static func texte(contenu: String, taille: int, couleur := CREME, police: Font = null) -> Label:
	var l := Label.new()
	l.text = contenu.replace("Œ", "OE") if police == TITRE else contenu # cette lettre est vide dans la police officielle
	l.add_theme_font_override("font", police if police else TEXTE)
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	return l

## Texte sur plusieurs lignes, à remplir avec lisible().
static func paragraphe(taille: int) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("normal_font", TEXTE)
	l.add_theme_font_size_override("normal_font_size", taille)
	l.add_theme_color_override("default_color", CREME)
	return l

## Le « % » officiel est minuscule : on prend celui de la police libre.
static func lisible(contenu: String) -> String:
	return contenu.replace("%", "[font=res://polices/texte.ttf]%[/font]")

static func bouton(contenu: String, taille := 22, fond := FOND_CLAIR) -> Button:
	var b := Button.new()
	b.text = contenu
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Son.bruit("clic", 0.0, 0.0))
	b.mouse_entered.connect(func(): Son.bruit("survol", -8.0, 0.0))
	habiller(b, fond, taille)
	return b

static func habiller(b: Button, fond: Color, taille := 22, bord := Color("00000000")) -> void:
	b.add_theme_font_override("font", TITRE)
	b.add_theme_font_size_override("font_size", taille)
	for e in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(e, CREME)
	b.add_theme_color_override("font_disabled_color", Color(CREME, 0.4))
	var large := 3 if bord.a > 0.0 else 0
	b.add_theme_stylebox_override("normal", boite(fond, bord, large, 10))
	b.add_theme_stylebox_override("hover", boite(fond.lightened(0.1), bord, large, 10))
	b.add_theme_stylebox_override("pressed", boite(fond.darkened(0.15), bord, large, 10))
	b.add_theme_stylebox_override("disabled", boite(fond.darkened(0.3), bord, large, 10))

static func bouton_son() -> Button:
	var b := bouton("SOUND", 22, FOND_CLAIR if Son.coupe else ORANGE)
	b.pressed.connect(func():
		Son.coupe = not Son.coupe
		habiller(b, FOND_CLAIR if Son.coupe else ORANGE))
	return b

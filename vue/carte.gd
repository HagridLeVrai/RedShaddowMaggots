class_name Carte
extends Node3D
## Un morceau de carte officielle de TF2, converti par outils/bsp_vers_glb.py.

var fiche: Dictionary
var _dossier: String

static func dossier_de(nom: String) -> String:
	return "res://cartes/%s/" % nom

static func creer(nom: String) -> Carte:
	var c := Carte.new()
	c._charger(dossier_de(nom), nom)
	return c

func ciel() -> PanoramaSkyMaterial:
	var m := PanoramaSkyMaterial.new()
	m.panorama = load(_dossier + fiche.ciel)
	return m

func sens_du_soleil() -> Vector3:
	var d: Array = fiche.soleil.direction
	return Vector3(d[0], d[1], d[2])

func brumer(env: Environment) -> void:
	if fiche.brume == null:
		env.fog_enabled = false
		return
	var c: Array = fiche.brume.couleur
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color8(c[0], c[1], c[2])
	env.fog_depth_begin = fiche.brume.debut
	env.fog_depth_end = fiche.brume.fin
	env.fog_density = fiche.brume.densite

func _charger(dossier: String, nom: String) -> void:
	_dossier = dossier
	fiche = JSON.parse_string(FileAccess.get_file_as_string(dossier + nom + ".json"))
	var n: Node3D = load(dossier + nom + ".glb").instantiate()
	add_child(n)
	var lumiere: Texture2D = load(dossier + fiche.lumiere)
	var faites := {}
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # déjà dans la lumière précalculée
		for i in m.mesh.get_surface_count():
			var cle: String = m.mesh.surface_get_material(i).resource_name
			var lointain := String(m.name).begins_with("ciel_")
			var variante := cle + (" lointain" if lointain else "")
			if not faites.has(variante):
				faites[variante] = _matiere(fiche.matieres[cle], dossier, lumiere, lointain)
			m.set_surface_override_material(i, faites[variante])

func _matiere(r: Dictionary, dossier: String, lumiere: Texture2D, lointain: bool) -> Material:
	var image: Texture2D = load(dossier + r.image) if r.image else null
	if r.melange:
		var v := StandardMaterial3D.new()
		v.albedo_texture = image
		v.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		v.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		v.cull_mode = BaseMaterial3D.CULL_DISABLED if r.deux_faces else BaseMaterial3D.CULL_BACK
		if image == null:
			v.albedo_color = Color(1, 1, 1, 0.1)
		return v
	if r.eau:
		var e := ShaderMaterial.new()
		e.shader = preload("res://vue/eau.gdshader")
		return e
	var m := ShaderMaterial.new()
	if r.decoupe:
		m.shader = preload("res://vue/carte_decoupe.gdshader")
	else:
		m.shader = preload("res://vue/carte_deux_faces.gdshader") if r.deux_faces else preload("res://vue/carte.gdshader")
	m.set_shader_parameter("image", image)
	m.set_shader_parameter("lumiere", lumiere)
	m.set_shader_parameter("surdebit", fiche.surdebit)
	if r.image2:
		m.set_shader_parameter("image2", load(dossier + r.image2))
		m.set_shader_parameter("melange2", true)
	m.set_shader_parameter("sommets", r.sorte == "objet")
	m.set_shader_parameter("lumineux", 1.0 if r.lumineux else 0.0)
	m.set_shader_parameter("braise", r.braise)
	if lointain and fiche.brume_ciel:
		var b: Dictionary = fiche.brume_ciel
		m.set_shader_parameter("lointain", true)
		m.set_shader_parameter("brume_lointaine", Color(Color8(b.couleur[0], b.couleur[1], b.couleur[2]), b.densite))
		m.set_shader_parameter("brume_bornes", Vector2(b.debut, b.fin))
	return m

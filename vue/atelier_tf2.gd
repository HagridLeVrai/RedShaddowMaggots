class_name AtelierTF2
## Prépare les modèles officiels convertis : matières, équipe, armes en main.

const DOSSIER := "res://modeles/"

static var _fiches := {}

static func fiche(nom: String) -> Dictionary:
	if not _fiches.has(nom):
		_fiches[nom] = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + nom + ".json")).matieres
	return _fiches[nom]

static func existe(nom: String) -> bool:
	return ResourceLoader.exists(DOSSIER + nom + ".glb")

## Charge un modèle et lui donne les textures de son équipe. Les matières créées sont ajoutées à `liste`.
static func charger(nom: String, camp: int, liste: Array[ShaderMaterial]) -> Node3D:
	var n: Node3D = load(DOSSIER + nom + ".glb").instantiate()
	var f := fiche(nom)
	var faites := {}
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var d: Material = m.mesh.surface_get_material(i)
			if d == null or not f.has(d.resource_name):
				continue
			if not faites.has(d.resource_name):
				faites[d.resource_name] = _matiere(f[d.resource_name], camp)
				if faites[d.resource_name] is ShaderMaterial:
					liste.append(faites[d.resource_name])
			m.set_surface_override_material(i, faites[d.resource_name])
	return n

## Le lecteur d'animations du modèle. Un modèle de fan qui n'en a pas, mais qui a le squelette exact d'une classe, emprunte les siennes.
static func mouvements(n: Node3D, classe: String) -> AnimationPlayer:
	var siens := n.find_children("*", "AnimationPlayer", true, false)
	if siens:
		return siens[0]
	var source: Node3D = load(DOSSIER + classe + ".glb").instantiate()
	var prete: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
	n.find_children("*", "Skeleton3D", true, false)[0].get_parent().name = source.find_children("*", "Skeleton3D", true, false)[0].get_parent().name # les pistes commencent par ce nom
	var a := AnimationPlayer.new()
	a.name = "AnimationPlayer"
	n.add_child(a)
	a.add_animation_library("", prete.get_animation_library(""))
	source.free()
	return a

static func _matiere(r: Dictionary, camp: int) -> Material:
	var chemin = r.bleu if camp == 1 else r.rouge
	var image: Texture2D = load(DOSSIER + chemin) if chemin else null
	if r.melange:
		var v := StandardMaterial3D.new()
		v.albedo_texture = image
		v.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if r.additif: # le verre laisse passer la vue, le liquide beaucoup moins
			var liquide: bool = r.deux_faces
			v.albedo_color.a = 2.0 if liquide else 0.28
			v.roughness = 0.15
			v.render_priority = 0 if liquide else 1
		return v
	var m := ShaderMaterial.new()
	m.shader = preload("res://vue/tf2.gdshader")
	m.set_shader_parameter("image", image)
	if r.degrade:
		m.set_shader_parameter("degrade", load(DOSSIER + r.degrade))
		m.set_shader_parameter("a_degrade", true)
	m.set_shader_parameter("phong", minf(r.phong, 4.0))
	m.set_shader_parameter("exposant", clampf(r.exposant, 1.0, 60.0))
	m.set_shader_parameter("lisere", minf(r.lisere, 3.0))
	m.set_shader_parameter("lumineux", 1.0 if r.lumineux else 0.0)
	m.set_shader_parameter("braise", r.braise)
	m.set_shader_parameter("decoupe", r.decoupe)
	return m

## Met une arme dans la main : comme dans TF2, l'os de l'arme se pose sur l'os du même nom.
static func armer(squelette: Skeleton3D, nom: String, camp: int, liste: Array[ShaderMaterial], taille := 1.0) -> BoneAttachment3D:
	var arme := charger(nom, camp, liste)
	var os_arme: Skeleton3D = arme.find_children("*", "Skeleton3D", true, false)[0]
	for i in os_arme.get_bone_count():
		var os := os_arme.get_bone_name(i)
		if squelette.find_bone(os) >= 0 and os.begins_with("weapon_bone"):
			var prise := BoneAttachment3D.new()
			prise.bone_name = os
			squelette.add_child(prise)
			arme.transform = Transform3D(Basis.from_scale(Vector3.ONE * taille), Vector3.ZERO) * os_arme.get_bone_global_rest(i).affine_inverse()
			prise.add_child(arme)
			return prise
	push_error("Pas d'os commun entre l'arme %s et le personnage" % nom)
	arme.free()
	return null

## Met n'importe quel objet dans la main, tenu debout comme un manche : {nom, e: échelle, prise: hauteur de la main en mètres, r: rotation}.
static func brandir(squelette: Skeleton3D, o: Dictionary, camp: int, liste: Array[ShaderMaterial]) -> BoneAttachment3D:
	var n := baguette_magique() if o.nom == "baguette_magique" else charger(o.nom, camp, liste)
	var e: float = o.get("e", 1.0)
	n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(o.get("r", 0.0))) * Basis.from_scale(Vector3.ONE * e), Vector3(0, -o.get("prise", 0.2) * e, 0)) * Loufoque.redresse(n)
	var prise := BoneAttachment3D.new()
	prise.bone_name = "weapon_bone"
	squelette.add_child(prise)
	prise.add_child(n)
	return prise

## Baguette de fée faite maison : TF2 n'en a pas. Poignée rose cerclée d'or, tige nacrée torsadée d'un ruban, étoile à double face, deux rubans qui pendent.
static func baguette_magique() -> Node3D:
	var n := Node3D.new()
	const OR := Color("f5b92e")
	const ROSE := Color("f0609f")
	const NACRE := Color("fbf3ee")
	var ajouter := func(forme: Mesh, couleur: Color, place: Vector3, brille := 0.0, deux_faces := false) -> void:
		var m := MeshInstance3D.new()
		m.mesh = forme
		var matiere := StandardMaterial3D.new()
		matiere.albedo_color = couleur
		matiere.roughness = 0.32
		matiere.rim_enabled = true
		matiere.rim = 0.35
		matiere.emission_enabled = brille > 0.0
		matiere.emission = couleur
		matiere.emission_energy_multiplier = brille
		if deux_faces:
			matiere.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = matiere
		m.position = place
		n.add_child(m)
	var tube := func(bas: float, haut: float, long: float) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.bottom_radius = bas
		c.top_radius = haut
		c.height = long
		c.radial_segments = 16
		c.rings = 1
		return c
	var boule := func(rayon: float) -> SphereMesh:
		var b := SphereMesh.new()
		b.radius = rayon
		b.height = rayon * 2.0
		b.radial_segments = 16
		b.rings = 8
		return b
	const POIGNEE := 0.2
	const TIGE := 0.62
	ajouter.call(boule.call(0.038), OR, Vector3(0, -0.02, 0), 0.15)
	ajouter.call(tube.call(0.027, 0.025, POIGNEE), ROSE, Vector3(0, POIGNEE / 2.0, 0))
	for y in [0.012, POIGNEE]:
		ajouter.call(tube.call(0.034, 0.034, 0.022), OR, Vector3(0, y, 0), 0.15)
	ajouter.call(tube.call(0.02, 0.015, TIGE), NACRE, Vector3(0, POIGNEE + TIGE / 2.0, 0), 0.12)
	ajouter.call(_torsade(0.0215, 0.0165, TIGE, 5.0, 0.028), ROSE, Vector3(0, POIGNEE, 0), 0.0, true)
	var haut := POIGNEE + TIGE
	ajouter.call(boule.call(0.036), OR, Vector3(0, haut, 0), 0.15)
	ajouter.call(_etoile(0.2, 0.1, 0.03, 0.026), OR, Vector3(0, haut + 0.115, 0), 0.25)
	ajouter.call(_etoile(0.115, 0.057, 0.048, 0.034), Color("fff0b8"), Vector3(0, haut + 0.115, 0), 0.45)
	for cote in [-1.0, 1.0]:
		ajouter.call(_ruban(cote, 0.34 if cote > 0.0 else 0.27), ROSE, Vector3(0.012 * cote, haut - 0.01, 0.03), 0.1, true)
	return n

static func _maille(triangles: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for v in triangles:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## Étoile à cinq branches aux pointes adoucies : une tranche épaisse, puis deux faces en pente jusqu'au milieu.
static func _etoile(grand: float, petit: float, bosse: float, tranche: float) -> ArrayMesh:
	var bord := []
	for i in 5:
		var pointe := i * TAU / 5.0
		for angle in [-0.07, 0.0, 0.07]: # trois points au lieu d'un : la pointe est arrondie
			bord.append([pointe + angle, grand * (1.0 if angle == 0.0 else 0.95)])
		bord.append([pointe + PI / 5.0, petit])
	bord = bord.map(func(x): return Vector3(sin(x[0]) * x[1], cos(x[0]) * x[1], 0.0))
	var t := PackedVector3Array()
	var creux := Vector3(0, 0, tranche / 2.0)
	for i in bord.size():
		var a: Vector3 = bord[i]
		var b: Vector3 = bord[(i + 1) % bord.size()]
		t.append_array([Vector3(0, 0, bosse), a + creux, b + creux, Vector3(0, 0, -bosse), b - creux, a - creux])
		t.append_array([a + creux, a - creux, b - creux, a + creux, b - creux, b + creux])
	return _maille(t)

## Ruban enroulé autour d'une tige qui s'affine.
static func _torsade(bas: float, haut: float, long: float, tours: float, largeur: float) -> ArrayMesh:
	var t := PackedVector3Array()
	var pas := int(tours * 14.0)
	var point := func(i: int, y: float) -> Vector3:
		var f := i / float(pas)
		var r := lerpf(bas, haut, f)
		return Vector3(cos(f * tours * TAU) * r, clampf(f * long + y, 0.0, long), sin(f * tours * TAU) * r)
	for i in pas:
		var a: Vector3 = point.call(i, -largeur / 2.0)
		var b: Vector3 = point.call(i, largeur / 2.0)
		var c: Vector3 = point.call(i + 1, largeur / 2.0)
		var d: Vector3 = point.call(i + 1, -largeur / 2.0)
		t.append_array([a, b, c, a, c, d])
	return _maille(t)

## Ruban qui pend en ondulant, coupé en V au bout.
static func _ruban(cote: float, long: float) -> ArrayMesh:
	const PAS := 12
	const LARGE := 0.022
	var t := PackedVector3Array()
	var milieu := func(i: int) -> Vector3:
		var f := i / float(PAS)
		return Vector3(cote * (0.09 * sqrt(f) + 0.018 * sin(f * 9.0)), -long * f, 0.03 * sin(f * 7.0))
	for i in PAS:
		var a: Vector3 = milieu.call(i)
		var b: Vector3 = milieu.call(i + 1)
		var l := Vector3(LARGE, 0, 0.008)
		if i == PAS - 1: # l'encoche du bout
			t.append_array([a - l, a, b - l, a, a + l, b + l])
		else:
			t.append_array([a - l, a + l, b + l, a - l, b + l, b - l])
	return _maille(t)

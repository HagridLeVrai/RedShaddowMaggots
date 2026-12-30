class_name Effets3D
extends Node3D
## Balles, roquettes, flammes, explosions, soins. Tout se supprime tout seul.

func _emissif(couleur: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(couleur, alpha)
	m.vertex_color_use_as_albedo = true
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

static var _matieres := {}

## Matière des particules : un rond flou qui fait toujours face à la caméra. Le feu s'additionne à l'image.
func _doux(feu: bool) -> StandardMaterial3D:
	if not _matieres.has(feu):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if feu else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = t
		m.disable_fog = true
		m.disable_receive_shadows = true
		_matieres[feu] = m
	return _matieres[feu]

func _objet(forme: Mesh, matiere: Material, place: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = forme
	m.material_override = matiere
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = place
	return m

func _bouffee(place: Vector3, nombre: int, duree: float, couleurs: Array, taille: float, vitesse: float, opts := {}) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var s := QuadMesh.new()
	s.size = Vector2.ONE * taille * (3.0 if not opts.get("net", false) else 2.0)
	p.mesh = s
	p.material_override = _doux(opts.get("feu", false))
	p.angle_max = 360.0
	p.amount = nombre
	p.lifetime = duree
	p.one_shot = opts.get("unique", true)
	p.explosiveness = opts.get("explosif", 0.95)
	p.direction = opts.get("direction", Vector3.UP)
	p.spread = opts.get("ouverture", 180.0)
	p.initial_velocity_min = vitesse * 0.4
	p.initial_velocity_max = vitesse
	p.gravity = opts.get("gravite", Vector3(0, -3, 0))
	p.damping_min = opts.get("frein", 2.0)
	p.damping_max = p.damping_min * 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = opts.get("rayon", 0.05)
	p.local_coords = false
	var c := Curve.new()
	c.add_point(Vector2(0, opts.get("debut", 1.0)))
	c.add_point(Vector2(0.35, 1.0))
	c.add_point(Vector2(1, 1.0 if opts.get("grandit", false) else 0.0))
	p.scale_amount_curve = c
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var d := Gradient.new()
	d.offsets = PackedFloat32Array(range(couleurs.size()).map(func(i): return float(i) / maxf(1.0, couleurs.size() - 1)))
	d.colors = PackedColorArray(couleurs)
	p.color_ramp = d
	p.position = place # avant d'entrer dans la scène, sinon les premières particules partent du centre du terrain
	add_child(p)
	p.emitting = true
	if p.one_shot:
		get_tree().create_timer(duree * 2.0 + 0.2).timeout.connect(p.queue_free)
	return p

func eclair(place: Vector3, couleur := Color("ffd27a"), force := 3.0, duree := 0.1) -> void:
	var l := OmniLight3D.new()
	l.light_color = couleur
	l.light_energy = force
	l.omni_range = 5.0
	add_child(l)
	l.global_position = place
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, duree)
	t.tween_callback(l.queue_free)

func tir(depart: Vector3, arrivee: Vector3, couleur := Color("ffe9a8")) -> void:
	eclair(depart)
	_bouffee(depart, 6, 0.12, [couleur.lightened(0.4), couleur.darkened(0.2)], 0.09, 3.0, {"feu": true})
	var b := BoxMesh.new()
	b.size = Vector3(0.025, 0.025, 1.1)
	var m := _objet(b, _emissif(couleur), depart)
	m.look_at(arrivee, Vector3.UP)
	var t := create_tween()
	t.tween_property(m, "global_position", arrivee, 0.07)
	t.tween_callback(m.queue_free)

func impact(place: Vector3, critique := false) -> void:
	if critique:
		_bouffee(place, 26, 0.45, [Color("fffbe0"), Color("7dff5a"), Color("2fae3a")], 0.07, 6.0, {"feu": true})
		eclair(place, Color("8cff66"), 4.0, 0.2)
	else:
		_bouffee(place, 12, 0.3, [Color("fff3c4"), Color("e0592a")], 0.05, 4.0, {"feu": true})

func roquette(depart: Vector3, arrivee: Vector3, duree: float) -> void:
	eclair(depart, Color("ffb05a"), 4.0, 0.15)
	_bouffee(depart, 12, 0.35, [Color("ffd27a"), Color("77706a")], 0.1, 2.5)
	var m := _officiel("roquette", depart)
	var fumee := _bouffee(depart, 40, 0.5, [Color("ffb347"), Color("d8d2c8"), Color("a49d9400")], 0.13, 0.4, {"grandit": true, "unique": false, "explosif": 0.0, "gravite": Vector3(0, 0.6, 0), "debut": 0.4})
	var t := create_tween()
	t.tween_method(func(f: float):
		var avant := m.global_position
		m.global_position = depart.lerp(arrivee, f)
		if m.global_position.distance_to(avant) > 0.001:
			m.look_at(arrivee + (arrivee - depart), Vector3.UP, true)
		fumee.global_position = m.global_position, 0.0, 1.0, duree)
	t.tween_callback(func():
		m.queue_free()
		fumee.emitting = false)
	t.tween_interval(0.8)
	t.tween_callback(fumee.queue_free)

## Lance un objet officiel en cloche : "grenade", "bombe" ou "urinejar".
func grenade(depart: Vector3, arrivee: Vector3, duree: float, objet := "grenade", camp := 0) -> void:
	var m := _officiel(objet, depart, camp)
	var haut := 1.6
	var t := create_tween()
	t.tween_method(func(f: float):
		m.global_position = depart.lerp(arrivee, f) + Vector3.UP * haut * 4.0 * f * (1.0 - f)
		m.rotation += Vector3(0.3, 0.2, 0), 0.0, 1.0, duree)
	t.tween_callback(m.queue_free)

func _officiel(nom: String, place: Vector3, camp := 0) -> Node3D:
	var liste: Array[ShaderMaterial] = []
	var m := AtelierTF2.charger(nom, camp, liste)
	add_child(m)
	m.global_position = place
	return m

## Bouffée d'air du lance-flammes.
func air(depart: Vector3, arrivee: Vector3) -> void:
	var sens := (arrivee - depart).normalized()
	_bouffee(depart, 40, 0.35, [Color("ffffff"), Color("cfe3ee"), Color("a9bcc8")], 0.13, depart.distance_to(arrivee) * 4.5, {"explosif": 0.8, "direction": sens, "ouverture": 14.0, "gravite": Vector3.ZERO, "frein": 3.0, "debut": 0.4})

func explosion(place: Vector3, taille := 1.0) -> void:
	eclair(place, Color("ffb05a"), 8.0, 0.35)
	_bouffee(place, 18, 1.3, [Color(0.35, 0.31, 0.28, 0.9), Color(0.5, 0.46, 0.42, 0.7), Color(0.6, 0.57, 0.53, 0.0)], 0.4 * taille, 2.6 * taille, {"rayon": 0.3, "gravite": Vector3(0, 1.8, 0), "debut": 0.4, "grandit": true})
	_bouffee(place, 26, 0.45, [Color("e0c890"), Color("d98a2a"), Color("a83412"), Color("2a0a03")], 0.34 * taille, 5.5 * taille, {"rayon": 0.2, "gravite": Vector3(0, 1.5, 0), "frein": 7.0, "feu": true})
	_bouffee(place, 16, 0.7, [Color("ffd27a"), Color("d4481f")], 0.05, 9.0 * taille, {"gravite": Vector3(0, -12, 0), "frein": 0.5, "feu": true})

func flammes(depart: Vector3, arrivee: Vector3, duree := 0.35, nombre := 70) -> void:
	var sens := (arrivee - depart).normalized()
	var p := _bouffee(depart, nombre, 0.42, [Color("c98a3a"), Color("c9631a"), Color("8a2a0a"), Color("1c0602")], 0.3, depart.distance_to(arrivee) * 3.2, {"unique": false, "explosif": 0.0, "direction": sens, "ouverture": 9.0, "gravite": Vector3(0, 1.2, 0), "frein": 1.0, "debut": 0.25, "feu": true, "grandit": true})
	eclair(depart.lerp(arrivee, 0.5), Color("ff9b3d"), 3.0, duree + 0.2)
	var t := create_tween()
	t.tween_interval(duree)
	t.tween_callback(func(): p.emitting = false)
	t.tween_interval(0.6)
	t.tween_callback(p.queue_free)

func souffle(place: Vector3, couleur: Color, nombre := 24) -> void:
	_bouffee(place, nombre, 0.8, [couleur.lightened(0.4), couleur], 0.07, 1.8, {"rayon": 0.5, "gravite": Vector3(0, 1.6, 0), "debut": 0.5})

func fumee(place: Vector3) -> void:
	_bouffee(place, 26, 0.8, [Color("d6d2cc"), Color("8f8a84"), Color("8f8a8400")], 0.28, 1.6, {"grandit": true, "rayon": 0.35, "gravite": Vector3(0, 0.8, 0), "debut": 0.4})

func poussiere(place: Vector3) -> void:
	_bouffee(place, 18, 0.6, [Color("d8b48c"), Color("c09a74"), Color("c09a7400")], 0.2, 2.6, {"grandit": true, "rayon": 0.3, "gravite": Vector3(0, 0.4, 0), "ouverture": 80.0, "frein": 5.0})

## Rayon de soin entre deux personnages.
func rayon(depart: Vector3, arrivee: Vector3, couleur: Color, duree := 0.8) -> void:
	var points := 18
	for i in points:
		var f := float(i) / points
		var s := SphereMesh.new()
		s.radius = 0.06
		s.height = 0.12
		var place := depart.lerp(arrivee, f) + Vector3.UP * sin(f * PI) * 0.35
		var m := _objet(s, _emissif(couleur.lightened(0.25)), place)
		m.scale = Vector3.ONE * 0.01
		var t := create_tween()
		t.tween_interval(f * 0.25)
		t.tween_property(m, "scale", Vector3.ONE * 1.3, 0.12)
		t.tween_property(m, "scale", Vector3.ONE * 0.6, duree - 0.3)
		t.tween_property(m, "scale", Vector3.ONE * 0.01, 0.15)
		t.tween_callback(m.queue_free)

# --- Pour les personnages loufoques -------------------------------------------

## Objet officiel centré sur son point, `taille` = sa plus grande dimension en mètres.
func _piece(nom: String, taille: float, camp := 0) -> Node3D:
	var liste: Array[ShaderMaterial] = []
	var n := AtelierTF2.charger(nom, camp, liste)
	var socle := Loufoque.redresse(n)
	var b := Loufoque.boite(n, socle)
	var k := taille / maxf(b.size.x, maxf(b.size.y, b.size.z))
	var pivot := Node3D.new()
	pivot.add_child(n)
	n.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -b.get_center() * k) * socle
	pivot.set_meta("haut", b.size.y * k)
	return pivot

## Lance un objet en cloche. Il tournoie, et `rebond` le fait repartir en l'air après le choc.
func lancer(nom: String, depart: Vector3, arrivee: Vector3, duree: float, taille: float, camp := 0, haut := 1.4, rebond := true) -> void:
	var m := _piece(nom, taille, camp)
	add_child(m)
	m.global_position = depart
	var tour := Vector3(randf_range(4, 9), randf_range(-4, 4), randf_range(2, 6))
	var t := create_tween()
	t.tween_method(func(f: float):
		m.global_position = depart.lerp(arrivee, f) + Vector3.UP * haut * 4.0 * f * (1.0 - f)
		m.rotation = tour * f, 0.0, 1.0, duree)
	if rebond:
		var fuite := (arrivee - depart).normalized() * randf_range(1.0, 2.2) + Vector3(0, 0, randf_range(-1.5, 1.5))
		t.tween_method(func(f: float):
			m.global_position = arrivee + fuite * f + Vector3.UP * (1.6 * 4.0 * f * (1.0 - f) - (arrivee.y - taille * 0.3) * f)
			m.rotation = tour * (1.0 + f), 0.0, 1.0, 0.6)
		t.tween_property(m, "scale", Vector3.ONE * 0.01, 0.2)
	t.tween_callback(m.queue_free)

## Un objet tombe du ciel sur un point : son ombre grandit pendant `avance`, puis il s'écrase après `vol` secondes de chute.
func chute(nom: String, point: Vector3, avance: float, vol: float, taille: float, camp := 0, reste := 0.45) -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * taille * 1.3
	var ombre := _objet(q, _matiere_ombre(), Vector3(point.x, 0.04, point.z))
	ombre.scale = Vector3.ONE * 0.1
	var o := create_tween()
	o.tween_property(ombre, "scale", Vector3.ONE, avance + vol)
	o.tween_interval(reste)
	o.tween_property(ombre, "scale", Vector3.ONE * 0.01, 0.2)
	o.tween_callback(ombre.queue_free)
	var m := _piece(nom, taille, camp)
	add_child(m)
	m.visible = false
	var haut: float = m.get_meta("haut")
	var pose := point + Vector3.UP * haut * 0.5
	m.rotation.y = randf_range(-0.5, 0.5)
	var t := create_tween()
	t.tween_interval(avance)
	t.tween_callback(func(): m.visible = true)
	t.tween_method(func(f: float): m.global_position = pose + Vector3.UP * 9.0 * (1.0 - f * f), 0.0, 1.0, vol)
	t.tween_property(m, "scale", Vector3(1.25, 0.6, 1.25), 0.05)
	t.tween_property(m, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(0.0, reste - 0.3))
	t.tween_property(m, "scale", Vector3.ONE * 0.01, 0.2)
	t.tween_callback(m.queue_free)

## Pose un objet au sol : il jaillit, reste un moment puis disparaît.
func planter(nom: String, place: Vector3, duree: float, taille: float) -> void:
	var m := _piece(nom, taille)
	add_child(m)
	m.global_position = place + Vector3.UP * float(m.get_meta("haut")) * 0.5
	m.scale = Vector3.ONE * 0.01
	var t := create_tween()
	t.tween_property(m, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(duree)
	t.tween_property(m, "scale", Vector3.ONE * 0.01, 0.2)
	t.tween_callback(m.queue_free)

static var _noir: StandardMaterial3D

func _matiere_ombre() -> StandardMaterial3D:
	if _noir == null:
		_noir = _doux(false).duplicate()
		_noir.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		_noir.albedo_color = Color(0.08, 0.05, 0.03, 0.75)
	return _noir

func _tore(couleur: Color, alpha: float, epaisseur := 0.09) -> TorusMesh:
	var f := TorusMesh.new()
	f.inner_radius = 1.0 - epaisseur
	f.outer_radius = 1.0
	f.rings = 40
	f.ring_segments = 8
	f.material = _emissif(couleur, alpha)
	return f

func _anneau(couleur: Color, place: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _tore(couleur, 0.75)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = place
	return m

func _dissiper(m: MeshInstance3D, t: Tween, duree: float) -> void:
	t.parallel().tween_property(m.mesh.material, "albedo_color:a", 0.0, duree).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(m.queue_free)

## Ondes qui s'élargissent au sol.
func onde(centre: Vector3, couleur: Color, rayon: float, duree: float) -> void:
	for i in 3:
		var m := _anneau(couleur.lightened(0.15 * i), Vector3(centre.x, 0.12 + 0.35 * i, centre.z))
		m.scale = Vector3(0.1, 0.6, 0.1)
		var t := create_tween()
		t.tween_property(m, "scale", Vector3(rayon, rayon * 0.5, rayon), duree * (1.0 + 0.18 * i)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_dissiper(m, t, duree * (1.0 + 0.18 * i))
	_bouffee(centre, 40, duree * 1.2, [Color(couleur, 0.9), Color(couleur.lightened(0.3), 0.0)], 0.16, rayon * 2.4, {"explosif": 1.0, "ouverture": 90.0, "gravite": Vector3(0, -4, 0), "frein": 2.0, "rayon": 0.5})

## Ondes dressées qui filent d'un point à un autre, comme un son dans un dessin animé.
func anneaux(depart: Vector3, arrivee: Vector3, couleur: Color, duree: float, nombre := 4) -> void:
	for i in nombre:
		var m := _anneau(couleur.lightened(0.1 * i), depart)
		m.look_at(arrivee, Vector3.UP)
		m.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		m.scale = Vector3.ONE * 0.1
		m.visible = false
		var t := create_tween()
		t.tween_interval(duree * 0.14 * i)
		t.tween_callback(func(): m.visible = true)
		t.tween_property(m, "global_position", arrivee, duree * 0.72)
		t.parallel().tween_property(m, "scale", Vector3.ONE * 0.9, duree * 0.72)
		_dissiper(m, t, duree * 0.8)

func eclabousser(place: Vector3, couleur: Color) -> void:
	_bouffee(place, 34, 0.7, [couleur.lightened(0.35), couleur, Color(couleur, 0.0)], 0.1, 5.5, {"gravite": Vector3(0, -13, 0), "frein": 0.6, "net": true})
	_bouffee(place, 12, 0.6, [Color(couleur, 0.7), Color(couleur, 0.0)], 0.3, 1.6, {"grandit": true, "gravite": Vector3(0, -1, 0)})

func confettis(place: Vector3) -> void:
	for c in [Color("ff5a6e"), Color("ffd23f"), Color("4fc3f7"), Color("8fd14f")]:
		_bouffee(place, 16, 1.5, [c, c, Color(c, 0.0)], 0.05, 6.0, {"gravite": Vector3(0, -5, 0), "frein": 3.0, "ouverture": 70.0, "net": true})

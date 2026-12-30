class_name Loufoque
## Transforme un mercenaire officiel en personnage loufoque, comme dans les vidéos faites avec Garry's Mod :
## morceaux du corps grossis ou rapetissés, membres étirés, objets posés n'importe où.
## Les modèles et textures de Valve restent intacts : seuls leur taille et leur place à l'écran changent.

## Noms utilisés par les recettes -> os officiels. « _G » et « _D » visent un seul côté.
const NOMS := {
	"tete": "bip_head", "cou": "bip_neck", "bassin": "bip_pelvis", "ventre": "bip_spine_0", "taille": "bip_spine_1", "torse": "bip_spine_2",
	"poitrine": "bip_spine_3", "epaule": "bip_collar", "bras": "bip_upperArm", "avant_bras": "bip_lowerArm", "main": "bip_hand",
	"cuisse": "bip_hip", "tibia": "bip_knee", "pied": "bip_foot",
}
const COTES := ["epaule", "bras", "avant_bras", "main", "cuisse", "tibia", "pied"]
## Ces morceaux grossissent en bloc, avec tout ce qui y est accroché (doigts, orteils, mâchoire).
const BLOCS := ["tete", "main", "pied"]
## Les modèles de Valve sont rangés couchés : cette rotation les met debout, face à +Z.
const DEBOUT := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
const CACHE := 0.0001

static var _bibliotheques := {}

## Os visés par un nom de recette : [numéros].
static func os_de(s: Skeleton3D, nom: String) -> Array:
	var cote := ""
	if nom.ends_with("_G") or nom.ends_with("_D"):
		cote = "_L" if nom.ends_with("_G") else "_R"
		nom = nom.left(-2)
	var noms := []
	if nom in COTES:
		noms = [NOMS[nom] + cote] if cote else [NOMS[nom] + "_L", NOMS[nom] + "_R"]
	elif NOMS.has(nom):
		noms = [NOMS[nom]]
	else: # os officiel nommé en entier ou par son début : « prp_coat » vise tout le manteau
		noms = range(s.get_bone_count()).map(func(i): return s.get_bone_name(i)).filter(func(x): return x.begins_with(nom))
	return noms.map(func(x): return s.find_bone(x)).filter(func(x): return x >= 0)

static func descendants(s: Skeleton3D, os: int) -> Array:
	var r := []
	for i in s.get_bone_children(os):
		var n := s.get_bone_name(i)
		if not n.begins_with("weapon_bone") and not n.begins_with("effect"):
			r.append(i)
		r += descendants(s, i)
	return r

## Échelle de chaque os. Dans une recette : un nombre grossit le morceau sur place, [longueur, épaisseur] l'étire
## et pousse la suite du membre ([longueur, largeur, profondeur] pour le tronc), 0 le fait disparaître.
static func mesurer(s: Skeleton3D, corps: Dictionary) -> Dictionary:
	var peau := {} # os -> échelle de la chair
	var place := {} # os -> multiplicateur de sa distance à l'os parent
	for nom: String in corps:
		var v: Variant = corps[nom]
		for i: int in os_de(s, nom):
			if v is Array:
				var enfant := _suite(s, i)
				var axe := s.get_bone_rest(enfant).origin.abs().max_axis_index() if enfant >= 0 else Vector3.AXIS_X
				var e := Vector3.ONE * float(v[1])
				if v.size() > 2: # [longueur, largeur, profondeur] pour le tronc
					e.z = float(v[2])
				e[axe] = float(v[0])
				peau[i] = e
				for k in s.get_bone_children(i):
					place[k] = place.get(k, Vector3.ONE) * e
			else:
				var e := Vector3.ONE * maxf(float(v), CACHE)
				peau[i] = e
				if nom.trim_suffix("_G").trim_suffix("_D") in BLOCS:
					for k in descendants(s, i):
						peau[k] = e
						place[k] = e
					for k in s.get_bone_children(i): # l'arme reste dans la paume
						place[k] = e
	# le petit os d'appoint de l'avant-bras suit toujours l'avant-bras
	for c in ["L", "R"]:
		var a := s.find_bone("bip_lowerArm_" + c)
		var h := s.find_bone("hlp_forearm_" + c)
		if h >= 0 and peau.has(a):
			var e: Vector3 = peau[a]
			peau[h] = Vector3(e.y, e.x, e.y) # le long du membre, cet os-là est tourné sur Y
	return {"peau": peau, "place": place}

static func _suite(s: Skeleton3D, os: int) -> int:
	var mieux := -1
	for i in s.get_bone_children(os):
		var n := s.get_bone_name(i)
		if n.begins_with("bip_") and not n.begins_with("bip_collar") and not n.begins_with("bip_hip") and not "tag" in n and not "pack" in n and not "medal" in n:
			mieux = i
			break
	return mieux

## Applique les échelles à un maillage accroché au squelette.
static func habiller(m: MeshInstance3D, s: Skeleton3D, peau: Dictionary) -> void:
	var p: Skin = m.skin.duplicate()
	for i in p.get_bind_count():
		var os := s.find_bone(p.get_bind_name(i)) if p.get_bind_name(i) else p.get_bind_bone(i)
		if peau.has(os):
			p.set_bind_pose(i, Transform3D(Basis.from_scale(peau[os]), Vector3.ZERO) * p.get_bind_pose(i))
	m.skin = p

## Ne garde d'un maillage que les triangles attachés à ces os, et sous la hauteur `plafond` (en mètres, au repos).
static func decouper(m: MeshInstance3D, s: Skeleton3D, os: Array, plafond := 99.0) -> void:
	var gardes := {}
	for i in m.skin.get_bind_count():
		if (s.find_bone(m.skin.get_bind_name(i)) if m.skin.get_bind_name(i) else m.skin.get_bind_bone(i)) in os:
			gardes[i] = true
	var neuf := ArrayMesh.new()
	for x in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(x)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var liens: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var poids: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var n := liens.size() / points.size()
		var bon := func(v: int) -> bool:
			var total := 0.0
			for k in n:
				if gardes.has(liens[v * n + k]):
					total += poids[v * n + k]
			return total > 0.5
		var index := PackedInt32Array()
		var ancien: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, ancien.size(), 3):
			var coin := ancien.slice(t, t + 3)
			var dessous := Array(coin).any(func(v: int) -> bool: return points[v].x < plafond)
			if dessous and Array(coin).all(bon):
				index.append_array(coin)
		if index.is_empty():
			continue
		var servis := {}
		for v in index:
			servis[v] = true
		for v in points.size(): # coupe nette ; les modèles de TF2 sont couchés, leur hauteur est en x
			points[v] = Vector3(minf(points[v].x, plafond), points[v].y, points[v].z) if servis.has(v) else points[index[0]] # les sommets inutiles ne faussent pas la boîte
		a[Mesh.ARRAY_VERTEX] = points
		a[Mesh.ARRAY_INDEX] = index
		neuf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		neuf.surface_set_material(neuf.get_surface_count() - 1, m.get_active_material(x))
	m.mesh = neuf

## Étire le squelette et ses animations. Les animations étirées sont préparées une seule fois par recette.
## `penche` : {morceau: angles en degrés} pour redresser une tête, par exemple.
static func etirer(s: Skeleton3D, anim: AnimationPlayer, id: String, mesures: Dictionary, penche := {}) -> void:
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", false, false):
		if m.skin:
			habiller(m, s, mesures.peau)
	var place: Dictionary = mesures.place
	var tours := {}
	for nom in penche:
		for i in os_de(s, nom):
			var g := (Transform3D(DEBOUT, Vector3.ZERO) * s.get_bone_global_rest(i)).basis
			var q := (g.inverse() * Basis.from_euler(penche[nom] * (PI / 180.0)) * g).get_rotation_quaternion()
			tours[s.get_bone_name(i)] = q
			s.set_bone_pose_rotation(i, s.get_bone_rest(i).basis.get_rotation_quaternion() * q)
	if place.is_empty() and tours.is_empty():
		return
	for i in place:
		s.set_bone_pose_position(i, s.get_bone_rest(i).origin * place[i])
	if not _bibliotheques.has(id):
		var b := AnimationLibrary.new()
		var noms := {}
		for i in place:
			noms[s.get_bone_name(i)] = place[i]
		for nom in anim.get_animation_list():
			var a: Animation = anim.get_animation(nom).duplicate(true)
			for t in a.get_track_count():
				var os := String(a.track_get_path(t).get_concatenated_subnames())
				var choix := noms if a.track_get_type(t) == Animation.TYPE_POSITION_3D else (tours if a.track_get_type(t) == Animation.TYPE_ROTATION_3D else {})
				if choix.has(os):
					for k in a.track_get_key_count(t):
						a.track_set_key_value(t, k, a.track_get_key_value(t, k) * choix[os])
			b.add_animation(nom, a)
		_bibliotheques[id] = b
	anim.remove_animation_library("")
	anim.add_animation_library("", _bibliotheques[id])

## Porte un cosmétique à sa place officielle : ses os se posent sur ceux du mercenaire et suivent ses déformations.
static func porter(s: Skeleton3D, nom: String, camp: int, liste: Array[ShaderMaterial], peau: Dictionary) -> Array[MeshInstance3D]:
	var n := AtelierTF2.charger(nom, camp, liste)
	var r: Array[MeshInstance3D] = []
	var sien: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var p: Skin = m.skin.duplicate()
		for i in p.get_bind_count():
			var os := sien.find_bone(p.get_bind_name(i))
			while os >= 0 and s.find_bone(sien.get_bone_name(os)) < 0:
				os = sien.get_bone_parent(os)
			if os < 0:
				os = 0
			var chez_lui := sien.get_bone_name(os) if s.find_bone(sien.get_bone_name(os)) >= 0 else "bip_head"
			p.set_bind_name(i, chez_lui)
			p.set_bind_pose(i, sien.get_bone_global_rest(os).affine_inverse())
		m.skin = p
		m.get_parent().remove_child(m)
		m.owner = null
		s.add_child(m)
		m.skeleton = NodePath("..")
		habiller(m, s, peau)
		r.append(m)
	n.free()
	return r

## Points du corps qui peuvent toucher le sol, déformations comprises : [os, point dans le repère de l'os, rayon].
static func appuis(s: Skeleton3D, peau: Dictionary) -> Array:
	var r := []
	for c in ["L", "R"]:
		for nom in ["bip_foot_", "bip_toe_"]:
			var i := s.find_bone(nom + c)
			if i < 0 or peau.get(i, Vector3.ONE).x <= CACHE:
				continue
			var g := s.get_bone_global_rest(i)
			var semelle := g.affine_inverse() * Vector3(0.0, g.origin.y, g.origin.z) # au repos le sol est à x = 0
			r.append([i, semelle * peau.get(i, Vector3.ONE), 0.0])
	for x in [["bip_pelvis", 0.13], ["bip_spine_2", 0.13], ["bip_head", 0.13], ["bip_hand_L", 0.07], ["bip_hand_R", 0.07]]:
		var i := s.find_bone(x[0])
		if peau.get(i, Vector3.ONE).x > CACHE:
			r.append([i, Vector3.ZERO, x[1] * peau.get(i, Vector3.ONE).x])
	return r

## Boîte d'un modèle au repos, debout.
static func boite(n: Node3D, repere: Transform3D) -> AABB:
	var b := AABB()
	var premier := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var x: Node = m
		while x != n:
			t = (x as Node3D).transform * t
			x = x.get_parent()
		var a := repere * t * m.mesh.get_aabb()
		b = a if premier else b.merge(a)
		premier = false
	return b

## Points les plus à gauche, à droite, en haut, en bas, devant et derrière d'un objet, une fois posé par `monde`.
static func extremes(n: Node3D, monde: Transform3D) -> Array:
	var r := []
	for sens in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var mieux := -INF
		var point := Vector3.ZERO
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var t := n.transform
			for x in n.get_path_to(m).get_name_count() - 1:
				t = t * (n.get_node(NodePath(String(n.get_path_to(m).slice(0, x + 1)))) as Node3D).transform
			t = t * m.transform
			for f in m.mesh.get_surface_count():
				for v: Vector3 in m.mesh.surface_get_arrays(f)[Mesh.ARRAY_VERTEX]:
					var d: float = (monde * (t * v)).dot(sens)
					if d > mieux:
						mieux = d
						point = t * v
		r.append(point)
	return r

## Les cosmétiques et les constructions sont rangés couchés, comme les personnages ; les autres objets sont déjà debout.
static func redresse(n: Node3D) -> Transform3D:
	var couche := false
	for q: Skeleton3D in n.find_children("*", "Skeleton3D", true, false):
		couche = couche or range(q.get_bone_count()).any(func(i): return q.get_bone_name(i).begins_with("bip_") or q.get_bone_name(i) == "dispenserRoot")
	return Transform3D(DEBOUT if couche else Basis.IDENTITY, Vector3.ZERO)

## Pose un objet n'importe où : o = {nom, os, p, r, e, pivot}. Décalages en mètres depuis l'os, le personnage étant debout,
## bras le long du corps, face à +Z ; +X est sa gauche.
static func poser(s: Skeleton3D, o: Dictionary, camp: int, liste: Array[ShaderMaterial]) -> BoneAttachment3D:
	var os: int = os_de(s, o.os)[0]
	var avant := liste.size()
	var n := AtelierTF2.charger(o.nom, camp, liste)
	if o.has("teinte"):
		for m in liste.slice(avant):
			m.set_shader_parameter("repeint", o.teinte)
	if o.has("plumage"):
		for m in liste.slice(avant):
			m.set_shader_parameter("plumage", o.plumage)
	if o.has("garde"): # un seul morceau de l'objet, comme la tête d'un oiseau
		for q: Skeleton3D in n.find_children("*", "Skeleton3D", true, false):
			var gardes := []
			for nom in o.garde:
				gardes.append(q.find_bone(nom))
			for m: MeshInstance3D in q.find_children("*", "MeshInstance3D", true, false):
				decouper(m, q, gardes)
	var socle := redresse(n)
	var b := boite(n, socle)
	var pivot := b.get_center()
	match o.get("pivot", "centre"):
		"bas":
			pivot.y = b.position.y
		"haut":
			pivot.y = b.end.y
		"origine":
			pivot = Vector3.ZERO
	var g := Transform3D(DEBOUT, Vector3.ZERO) * s.get_bone_global_rest(os)
	var e: Variant = o.get("e", 1.0)
	var place := Transform3D(Basis.from_euler(o.get("r", Vector3.ZERO) * (PI / 180.0)) * Basis.from_scale(e if e is Vector3 else Vector3.ONE * float(e)), g.origin + o.get("p", Vector3.ZERO))
	n.transform = g.affine_inverse() * place * Transform3D(Basis.IDENTITY, -pivot) * socle
	var prise := BoneAttachment3D.new()
	prise.bone_name = s.get_bone_name(os)
	s.add_child(prise)
	prise.add_child(n)
	var coins := []
	for i in 8:
		coins.append([os, g.affine_inverse() * place * (b.get_endpoint(i) - pivot), 0.0])
	if o.get("precis", false): # incliné, sa boîte dépasse de partout : on prend ses vrais points extrêmes
		coins = extremes(n, g).map(func(x): return [os, x, 0.0])
	prise.set_meta("coins", coins)
	return prise

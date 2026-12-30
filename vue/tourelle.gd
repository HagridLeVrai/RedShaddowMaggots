class_name Tourelle
extends Node3D
## La tourelle de l'Engineer : construction, améliorations et tirs avec les modèles officiels.

const DUREE_CHANTIER := 1.3

var niveau := 0
var _camp := 0
var _modele: Node3D
var _anim: AnimationPlayer
var _tour := 0

func _init(camp := 0) -> void:
	_camp = camp

func monter(nouveau: int) -> void:
	var avant := niveau
	niveau = nouveau
	_tour += 1
	var tour := _tour
	if nouveau != avant and AtelierTF2.existe("chantier%d" % nouveau):
		_poser("chantier%d" % nouveau)
		_anim.play("monte", -1, _anim.get_animation("monte").length / DUREE_CHANTIER)
		await get_tree().create_timer(DUREE_CHANTIER).timeout
		if tour != _tour:
			return
	_poser("tourelle%d" % nouveau)
	_au_repos()

func _poser(nom: String) -> void:
	if _modele:
		_modele.queue_free()
	var liste: Array[ShaderMaterial] = []
	_modele = AtelierTF2.charger(nom, _camp, liste)
	add_child(_modele)
	_anim = _modele.find_children("*", "AnimationPlayer", true, false)[0]

## La première image de l'animation officielle regarde droit devant, la suite balaie les côtés.
func _au_repos() -> void:
	_anim.play("repos")
	_anim.seek(0.0, true)
	_anim.pause()

func viser(point: Vector3) -> void:
	var d := point - global_position
	global_rotation.y = atan2(d.x, d.z)

func tirer() -> void:
	if not _anim.has_animation("tir"):
		return
	_anim.play("tir")
	_anim.seek(0.0, true)
	var tour := _tour
	await get_tree().create_timer(0.3).timeout
	if tour == _tour:
		_au_repos()

func bouche() -> Vector3:
	for x in ["attache_muzzle", "attache_muzzle_l", "attache_muzzle_r"]:
		var b := _modele.find_child(x, true, false)
		if b:
			return b.global_position
	return global_position + Vector3.UP * 0.9

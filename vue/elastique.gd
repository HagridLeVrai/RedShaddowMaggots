class_name Elastique
extends SkeletonModifier3D
## Étire un bras ou une jambe jusqu'à un point du monde, comme un personnage en caoutchouc, puis le laisse revenir.

const MEMBRES := {
	"bras_D": ["bip_upperArm_R", "bip_lowerArm_R", "bip_hand_R", "hlp_forearm_R"],
	"bras_G": ["bip_upperArm_L", "bip_lowerArm_L", "bip_hand_L", "hlp_forearm_L"],
	"jambe_D": ["bip_hip_R", "bip_knee_R", "bip_foot_R", ""],
	"jambe_G": ["bip_hip_L", "bip_knee_L", "bip_foot_L", ""],
}

var but := Vector3.ZERO ## dans le monde
var part := 0.0 ## 0 = posture normale, 1 = le bout du membre touche le but
var _os: Array = []
var _peaux: Array = [] ## [Skin, numéro, pose d'origine, 0 = haut du membre / 1 = bas, axe]
var _allonge := [1.0, 1.0]
var _tendu := false

static func creer(s: Skeleton3D) -> Elastique:
	var e := Elastique.new()
	s.add_child(e)
	return e

func choisir(membre: String) -> void:
	_detendre()
	var s := get_skeleton()
	_os = MEMBRES[membre].map(func(x): return s.find_bone(x))
	_peaux.clear()
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", false, false):
		for i in m.skin.get_bind_count():
			var os := s.find_bone(m.skin.get_bind_name(i))
			if os < 0 or not os in _os or os == _os[2]:
				continue
			_peaux.append([m.skin, i, m.skin.get_bind_pose(i), 0 if os == _os[0] else 1, Vector3(1, 0, 0) if os != _os[3] else Vector3(0, 1, 0)])

## La chair suit l'allongement calculé à l'image précédente.
func _process(_delta: float) -> void:
	if part > 0.001:
		_tendu = true
		for x in _peaux:
			var k: float = _allonge[x[3]]
			x[0].set_bind_pose(x[1], Transform3D(Basis.from_scale(Vector3.ONE + x[4] * (k - 1.0)), Vector3.ZERO) * x[2])
	elif _tendu:
		_detendre()

func _detendre() -> void:
	_tendu = false
	for x in _peaux:
		x[0].set_bind_pose(x[1], x[2])

func _process_modification() -> void:
	if part <= 0.001 or _os.is_empty():
		return
	var s := get_skeleton()
	var haut := s.get_bone_global_pose(_os[0])
	var bas := s.get_bone_global_pose(_os[1])
	var bout := s.get_bone_global_pose(_os[2])
	var l1 := haut.origin.distance_to(bas.origin)
	var l2 := bas.origin.distance_to(bout.origin)
	var arrivee := bout.origin.lerp(s.global_transform.affine_inverse() * but, part)
	var ligne := arrivee - haut.origin
	var droit := smoothstep(0.0, 0.35, part)
	var coude := bas.origin.lerp(haut.origin + ligne * l1 / (l1 + l2), droit)
	haut.basis = _viser(haut.basis, coude - haut.origin)
	bas = Transform3D(_viser(bas.basis, arrivee - coude), coude)
	bout.origin = arrivee
	_allonge = [maxf(0.2, haut.origin.distance_to(coude) / l1), maxf(0.2, coude.distance_to(arrivee) / l2)]
	s.set_bone_global_pose(_os[0], haut)
	s.set_bone_global_pose(_os[1], bas)
	s.set_bone_global_pose(_os[2], bout)

## Tourne un os pour que son axe X, celui du membre, regarde dans cette direction.
static func _viser(b: Basis, vers: Vector3) -> Basis:
	if vers.length_squared() < 0.0001:
		return b
	return Basis(Quaternion(b.x.normalized(), vers.normalized())) * b

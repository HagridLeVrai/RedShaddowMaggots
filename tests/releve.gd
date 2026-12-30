extends RefCounted
## Note tous les cadrages montrés par la caméra pendant un test.
## outils/bsp_vers_glb.py --vues s'en sert pour ne garder que ce qu'on voit d'une carte.

var _vues: Array[Array] = []

func noter(c: Camera3D) -> void:
	if c == null:
		return
	var ou := c.get_camera_transform()
	var q := ou.basis.get_rotation_quaternion()
	_vues.append([ou.origin.x, ou.origin.y, ou.origin.z, q.x, q.y, q.z, q.w, c.fov].map(func(x): return snappedf(x, 0.001)))

func ecrire(chemin: String) -> void:
	FileAccess.open(chemin, FileAccess.WRITE).store_string(JSON.stringify(_vues))

extends SceneTree
## Planche des 9 classes dans une pose : -- <sortie.png> <animation> <instant 0-1> <camp> [arme 0/1/2]

const ARMES := {"scout": ["c_scattergun", "c_bat"], "soldier": ["c_rocketlauncher", "c_shovel"], "pyro": ["c_flamethrower", "c_fireaxe_pyro"],
	"demoman": ["c_grenadelauncher", "c_bottle", "c_stickybomb_launcher"], "heavy": ["c_minigun", "", "c_sandwich"], "engineer": ["c_shotgun", "c_wrench"],
	"medic": ["c_syringegun", "c_bonesaw", "c_medigun"], "sniper": ["c_sniperrifle", "c_machete", "urinejar"], "spy": ["c_revolver", "c_knife"]}

func _init() -> void:
	_faire.call_deferred()

func _faire() -> void:
	var a := OS.get_cmdline_user_args()
	var scene = load("res://vue/scene.gd").new()
	root.add_child(scene)
	scene.planter_le_decor()
	var A: GDScript = load("res://vue/atelier_tf2.gd")
	var cam := Camera3D.new()
	scene.add_child(cam)
	if a.size() > 5: # gros plan sur une classe
		cam.fov = 30
		var x := (int(a[5]) - 4) * 1.42
		cam.look_at_from_position(Vector3(x + 0.35, 1.75, 1.9), Vector3(x, 1.52, 0))
	else:
		cam.fov = 26
		cam.look_at_from_position(Vector3(0, 1.4, 11.5), Vector3(0, 0.95, 0))
	cam.make_current()
	var i := 0
	for nom in ARMES:
		var liste: Array[ShaderMaterial] = []
		var n: Node3D = A.charger(nom, int(a[3]), liste)
		scene.add_child(n)
		n.position = Vector3((i - 4) * 1.42, 0, 0)
		var anim: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		if i == 0:
			print(anim.get_animation_list())
		if anim.has_animation(a[1]):
			anim.play(a[1])
			anim.seek(anim.current_animation_length * float(a[2]), true)
			anim.pause()
		var sq: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var num := int(a[4]) if a.size() > 4 else 0
		if num < ARMES[nom].size() and ARMES[nom][num] != "":
			A.armer(sq, ARMES[nom][num], int(a[3]), liste)
		i += 1
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()

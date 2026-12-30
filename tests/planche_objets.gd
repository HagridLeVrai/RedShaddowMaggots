extends SceneTree
## Photo de près d'objets convertis : -- <sortie.png> <nom> <nom>...

func _init() -> void:
	_photo(OS.get_cmdline_user_args())

func _photo(a: PackedStringArray) -> void:
	await process_frame
	var s: Node3D = load("res://vue/scene.gd").new()
	root.add_child(s)
	s.planter_le_decor()
	var cam := Camera3D.new()
	s.add_child(cam)
	var A: GDScript = load("res://vue/atelier_tf2.gd")
	var n := a.size() - 1
	var modeles := []
	for i in n:
		var liste: Array[ShaderMaterial] = []
		var m: Node3D = A.charger(a[i + 1], i % 2, liste)
		m.position = Vector3((i - (n - 1) / 2.0) * 1.8, 0, 4)
		m.rotation.y = float(OS.get_environment("ANGLE")) if OS.has_environment("ANGLE") else 0.6
		s.add_child(m)
		var p: Array = m.find_children("*", "AnimationPlayer", true, false)
		if p:
			p[0].play(OS.get_environment("ANIM") if OS.has_environment("ANIM") else "repos")
			p[0].seek(p[0].current_animation_length * (float(OS.get_environment("INSTANT")) if OS.has_environment("INSTANT") else 0.0), true)
			p[0].speed_scale = 0.0
		modeles.append(m)
	cam.look_at_from_position(Vector3(0, 1.3, 4 + 0.75 * n), Vector3(0, 0.5, 4))
	cam.make_current()
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	for m in modeles:
		print(m.find_children("*", "AnimationPlayer", true, false).map(func(p): return p.get_animation_list()), m.find_children("attache*", "", true, false).map(func(x): return "%s %.2v" % [x.name, x.global_position - m.global_position]))
	root.get_texture().get_image().save_png(a[0])
	quit()

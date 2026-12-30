extends SceneTree
## Photos d'une carte : -- <carte> <dossier de sortie> <x,y,z,x2,y2,z2[,angle]>... (place de la caméra puis point visé, en mètres)

func _init() -> void:
	_visiter(OS.get_cmdline_user_args())

func _visiter(a: PackedStringArray) -> void:
	await process_frame
	var s := Node3D.new()
	root.add_child(s)
	var C: GDScript = load("res://vue/carte.gd")
	var c: Node3D = C.creer(a[0])
	s.add_child(c)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8fb2c9")
	if c.fiche.ciel:
		env.background_mode = Environment.BG_SKY
		env.sky = Sky.new()
		env.sky.sky_material = c.ciel()
	var we := WorldEnvironment.new()
	we.environment = env
	s.add_child(we)
	var soleil := DirectionalLight3D.new()
	s.add_child(soleil)
	if c.fiche.soleil:
		var d: Array = c.fiche.soleil.direction
		soleil.look_at(Vector3(d[0], d[1], d[2]), Vector3.UP)
	soleil.shadow_enabled = true
	var cam := Camera3D.new()
	s.add_child(cam)
	cam.far = 4000.0
	cam.make_current()
	var n := 0
	for i in range(2, a.size()):
		var v := Array(a[i].split(",")).map(func(x): return float(x))
		cam.fov = v[6] if v.size() > 6 else 60.0
		var haut := Vector3.UP if Vector2(v[0] - v[3], v[2] - v[5]).length() > 0.01 else Vector3.FORWARD
		cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), haut)
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		n += 1
		root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [a[1], a[0], n], 0.9)
	print("Visite : ", n, " photos")
	quit()

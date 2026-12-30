extends SceneTree
## Photographie chaque personnage pour les menus : interface/portraits/<id>_<camp>.webp, fond transparent. Voir portraits.sh.

const COTE := 160

func _init() -> void:
	_faire.call_deferred()

func _faire() -> void:
	var L: GDScript = load("res://coeur/loufoques.gd")
	var M: GDScript = load("res://coeur/mercenaires.gd")
	var S: GDScript = load("res://vue/silhouettes.gd")
	var T: GDScript = load("res://vue/modele_tf2.gd")
	var v := SubViewport.new()
	v.size = Vector2i(COTE, COTE) * 2
	v.transparent_bg = true
	v.own_world_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b9b4c8")
	env.environment.ambient_light_energy = 0.6
	v.add_child(env)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-35, 40, 0)
	v.add_child(soleil)
	var cam := Camera3D.new()
	cam.fov = 30.0
	v.add_child(cam)
	var choix := OS.get_cmdline_user_args() # quelques identifiants pour n'en refaire que certains
	for id in L.ORDRE + M.ORDRE:
		if choix and not id in choix:
			continue
		for camp in 2:
			var m = T.creer(id, camp)
			v.add_child(m)
			for k in 4:
				await process_frame
			var cadre: float = S.particularite(id, "cadre", 0.27)
			var p: Vector3 = m.visage()
			cam.look_at_from_position(p + Vector3(0.35, 0.08, 0.94) * cadre * 3.8, p)
			for k in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := v.get_texture().get_image()
			im.resize(COTE, COTE, Image.INTERPOLATE_LANCZOS)
			im.save_webp("res://interface/portraits/%s_%d.webp" % [id, camp], true, 0.86)
			m.queue_free()
			await process_frame
	quit()

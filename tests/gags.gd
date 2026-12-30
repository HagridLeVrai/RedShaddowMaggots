extends SceneTree
## Planche-contact d'une action dans la vraie scène de combat, une image toutes les `pas` secondes.
## xvfb-run -a godot --path . --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 20 --resolution 480x270 -s tests/gags.gd -- <dossier> <pas> <perso:rang de l'action[:1 pour l'équipe d'en face]>...

func _init() -> void:
	_faire(OS.get_cmdline_user_args())

func _faire(a: PackedStringArray) -> void:
	await process_frame
	var P: GDScript = load("res://coeur/partie.gd")
	P.auto_au_depart = true
	P.graine = 3
	P.carte = OS.get_environment("CARTE")
	for k in range(2, a.size()):
		var x := a[k].split(":")
		P.equipe = [x[0]] + ["heavy", "scout"].filter(func(c): return c != x[0])
		P.adversaires = ["soldier", "engineer", "medic"]
		var s: Node = Node3D.new()
		s.set_script(load("res://tests/scene_action.gd"))
		s.acteur = x[0]
		s.rang_action = int(x[1])
		if x.size() > 2: # c'est l'adversaire qui attaque
			s.camp = 1
			P.adversaires = P.equipe
			P.equipe = ["pyro", "engineer", "medic"]
		root.add_child(s)
		while not s.has_meta("parti"):
			await process_frame
		var images := []
		var t := 0.0
		var suivant := 0.0
		while not s.has_meta("fini") and images.size() < 40:
			if t >= suivant:
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				images.append(im)
				suivant += float(a[1])
			await process_frame
			t += root.get_process_delta_time()
		var l: Vector2i = images[0].get_size()
		var feuille := Image.create(l.x * 4, l.y * ceili(images.size() / 4.0), false, Image.FORMAT_RGB8)
		for i in images.size():
			feuille.blit_rect(images[i], Rect2i(Vector2i.ZERO, l), Vector2i(i % 4 * l.x, i / 4 * l.y))
		feuille.save_jpg("%s/%s.jpg" % [a[0], "_".join(x)], 0.85)
		print("%s, action %s : %.1f s, %d images" % [x[0], x[1], t, images.size()])
		s.queue_free()
		await process_frame
	quit()

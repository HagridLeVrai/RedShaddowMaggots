extends SceneTree
## Image de l'écran de chargement : -- <sortie.png>

## [qui, place, tourné de, grimace, agrandi]
const POSES := [
	["lampe", Vector3(-4.5, 0, -1.6), 0.3, {}], ["moustique", Vector3(-3.3, 0, -1.4), 0.3, {}], ["larsen", Vector3(-1.9, 0, -1.5), 0.15, {}], ["distributeur", Vector3(-0.5, 0, -1.3), 0.1, {}],
	["pendule", Vector3(0.55, 0, -1.7), 0.0, {}], ["gateau", Vector3(2.2, 0, -1.4), -0.1, {}], ["baguette", Vector3(4.25, 0, 0.5), -0.2, {"gentil": 1.0}], ["tonneau", Vector3(3.6, 0, -1.3), -0.3, {}],
	["robotor", Vector3(-1.1, 0, -3.3), 0.1, {}, 1.5], ["hale", Vector3(1.75, 0, -3.0), -0.1, {"rire": 2.0}, 1.5], ["pauling", Vector3(0.95, 0, 1.0), -0.45, {"sourire": 1.0}],
	["biscoteau", Vector3(-3.9, 0, 0.7), 0.35, {}], ["tete", Vector3(-2.7, 0, 1.2), 0.2, {"rire": 3.5}], ["jarre", Vector3(-1.5, 0, 1.0), 0.1, {}], ["pootis", Vector3(-0.3, 0, 0.9), 0.0, {}],
	["colombe", Vector3(2.0, 0, 2.2), -0.75, {}], ["crabe", Vector3(3.1, 0, 1.4), -0.4, {}], ["botte", Vector3(0.75, 0, 3.6), -0.5, {}]]

func _init() -> void:
	_photo(OS.get_cmdline_user_args()[0])

func _photo(sortie: String) -> void:
	await process_frame
	var s: Node3D = load("res://vue/scene.gd").new()
	root.add_child(s)
	load("res://coeur/partie.gd").carte = "2fort"
	s.planter_le_decor()
	var M: GDScript = load("res://vue/modele_tf2.gd")
	for x in POSES:
		var m: Node3D = M.creer(x[0], 0)
		if x.size() > 4:
			m.agrandir(x[4])
		m.position = x[1]
		m.rotation.y = x[2]
		s.add_child(m)
		m.anim.seek(0.4, true)
		m.grimacer(x[3], 60.0)
	var cam := Camera3D.new()
	s.add_child(cam)
	cam.fov = 40.0
	cam.look_at_from_position(Vector3(0, 1.75, 8.4), Vector3(0, 1.35, 0))
	cam.make_current()
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(sortie)
	quit()

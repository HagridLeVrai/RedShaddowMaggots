extends SceneTree
## xvfb-run godot --path . -s tests/captures.gd -- <scene> <dossier> <instants en secondes séparés par des virgules>
## Variables : MAIN=1 (combat manuel)  EQUIPE=scout,pyro,spy  ADVERSAIRES=...  GRAINE=5  CARTE=badwater  BOSS=robotor

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	_suivre(a[0], a[1], Array(a[2].split(",")).map(func(x): return float(x)))

func _suivre(scene: String, dossier: String, instants: Array) -> void:
	await process_frame
	var P: GDScript = load("res://coeur/partie.gd")
	P.auto_au_depart = OS.get_environment("MAIN") == ""
	P.graine = int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 5
	if OS.has_environment("EQUIPE"):
		P.equipe = Array(OS.get_environment("EQUIPE").split(","))
	if OS.has_environment("ADVERSAIRES"):
		P.adversaires = Array(OS.get_environment("ADVERSAIRES").split(","))
	P.boss = OS.get_environment("BOSS")
	P.carte = OS.get_environment("CARTE")
	change_scene_to_file("res://vue/%s.tscn" % scene)
	var t := 0.0
	var dernier := Time.get_ticks_msec()
	for x in instants:
		while t < x:
			await process_frame
			t += root.get_process_delta_time()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%05.1f.png" % [dossier, scene, x])
	print("Captures : ", instants.size(), " en ", (Time.get_ticks_msec() - dernier) / 1000.0, " s")
	quit()

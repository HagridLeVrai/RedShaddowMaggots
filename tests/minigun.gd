extends SceneTree
## Le son du minigun doit toujours finir par s'arrêter, même quand on appuie en avance sur les anneaux.
## godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/minigun.gd

func _init() -> void:
	_faire()

func _faire() -> void:
	await process_frame
	var P: GDScript = load("res://coeur/partie.gd")
	var rates := 0
	var essais := 0
	for perso in ["robotor", "heavy"]:
		for rang in ([0] if perso == "robotor" else [0, 2]):
			for avance in [0.0, 0.15, 0.3, 0.6, 9.0]: # 9 : tout de suite
				P.equipe = [perso, "scout", "medic"]
				P.adversaires = ["soldier", "engineer", "spy"]
				P.auto_au_depart = false
				P.graine = 3
				var s: Node = Node3D.new()
				s.set_script(load("res://tests/scene_action.gd"))
				s.acteur = perso
				s.rang_action = rang
				root.add_child(s)
				while not s.has_meta("fini"):
					if s.hud.anneau.actif and s.hud.anneau.temps >= s.hud.anneau.duree - avance:
						s.hud.anneau.appuyer()
					await process_frame
				for i in 30:
					await process_frame
				var son: AudioStreamPlayer = root.get_node("Son")._continu
				var nom: String = son.stream.resource_path.get_file().get_basename()
				essais += 1
				if son.playing and son.stream.loop:
					rates += 1
					print("RATÉ  %s, action %d, appui %.2f s en avance : « %s » tourne encore" % [perso, rang, avance, nom])
				s.queue_free()
				await process_frame
	print("minigun : %d essais, %d raté(s)" % [essais, rates])
	quit(1 if rates else 0)

extends SceneTree
## Vérifie que la caméra montre bien chaque attaque : part de l'attaquant et des cibles visible à l'écran, sans image.
## godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/cadrage.gd -- <part> <nombre de parts> [perso...]

## Avec VUES=fichier.json dans l'environnement, note aussi tous les cadrages, voir releve.gd.

var _releve = preload("res://tests/releve.gd").new()

func _init() -> void:
	_faire(OS.get_cmdline_user_args())

func _faire(a: PackedStringArray) -> void:
	await process_frame
	root.size = Vector2i(1280, 720) # sans écran, la fenêtre est carrée
	var P: GDScript = load("res://coeur/partie.gd")
	var L: GDScript = load("res://coeur/loufoques.gd")
	var M: GDScript = load("res://coeur/mercenaires.gd")
	var tous: Array = Array(a.slice(2)) if a.size() > 2 else L.ORDRE + M.ORDRE
	P.auto_au_depart = true
	var numero := 0
	for perso in tous:
		numero += 1
		if numero % int(a[1]) != int(a[0]):
			continue
		for camp in ([0, 1, 2] if perso in L.BOSS else [0, 1]): # 2 : en boss
			for k in M.fiche(perso).actions.size():
				if M.fiche(perso).actions[k].coups.is_empty() and M.fiche(perso).actions[k].geste != "grenade":
					continue
				for place in [0, 2, 1].slice(0, 2 if a.size() < 3 else 3):
					var autres := ["heavy", "scout", "soldier"].filter(func(c): return c != perso).slice(0, 2)
					var equipe := autres.duplicate()
					equipe.insert(place, perso)
					P.graine = 3 + place
					P.boss = perso if camp == 2 else ""
					P.equipe = ["engineer", "medic", "sniper"].map(func(c): return "spy" if c == perso else c) if camp else equipe
					P.adversaires = equipe if camp else ["engineer", "medic", "sniper"].map(func(c): return "spy" if c == perso else c)
					var s: Node = Node3D.new()
					s.set_script(load("res://tests/scene_action.gd"))
					s.acteur = perso
					s.camp = mini(camp, 1)
					s.rang_action = k
					s.rang_cible = (place + 1) % 3
					root.add_child(s)
					var image := 0
					while not s.has_meta("fini"):
						await process_frame
						image += 1
						if image % 2 and OS.has_environment("VUES"):
							_releve.noter(root.get_camera_3d())
					var n: float = maxf(1.0, s.suivi.size())
					var lui := 0.0
					var eux := 0.0
					var perdu := 0
					for x in s.suivi:
						lui += x[0]
						var pire: float = x.slice(1).min()
						eux += pire
						if x[0] < 0.55 or pire < 0.55:
							perdu += 1
					print("CADRE %s %d camp%d place%d %-10s lui %3d eux %3d perdu %3d %%" % [perso, k, camp, place, M.fiche(perso).actions[k].geste, lui / n * 100, eux / n * 100, perdu / n * 100])
					s.queue_free()
					await process_frame
	if OS.has_environment("VUES"):
		_releve.ecrire(OS.get_environment("VUES"))
	quit()

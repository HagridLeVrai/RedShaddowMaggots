extends SceneTree
## Joue des combats entiers à la souris et au clavier : clique sur les actions et sur les cibles, appuie dans l'anneau.
## godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_manuel.gd -- <première graine> <nombre> [relevé.json]
## Le relevé garde tous les cadrages vus, voir releve.gd.

var _releve = preload("res://tests/releve.gd").new()
var _rates := 0

func _init() -> void:
	_jouer(OS.get_cmdline_user_args())

func _clic(point: Vector2) -> void:
	for enfonce in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = enfonce
		e.position = point
		e.global_position = point
		root.push_input(e, true)

func _touche(code: Key) -> void:
	for enfonce in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = enfonce
		root.push_input(e, true)

func _verifier(quoi: String, vrai: bool) -> void:
	if not vrai:
		_rates += 1
		print("FAUX ", quoi)

func _jouer(a: PackedStringArray) -> void:
	await process_frame
	root.size = Vector2i(1280, 720)
	var tous: Array = Loufoques.ORDRE + Mercenaires.ORDRE
	Partie.auto_au_depart = false
	for graine in range(int(a[0]), int(a[0]) + int(a[1])):
		seed(graine)
		tous.shuffle()
		Partie.equipe = tous.slice(0, 3)
		Partie.adversaires = tous.slice(3, 6)
		Partie.boss = Loufoques.BOSS[graine / 2 % 2] if graine % 2 else "" # une fois sur deux
		Partie.difficulte = graine % 3
		Partie.graine = graine
		Partie.carte = Scene3D.CARTES.keys()[graine % Scene3D.CARTES.size()]
		change_scene_to_file("res://vue/combat_3d.tscn")
		await process_frame
		await process_frame
		var s := current_scene
		var choix := 0
		var appuis := 0
		var t := 0.0
		while t < 900.0 and not s.has_meta("fini"):
			await process_frame
			_releve.noter(root.get_camera_3d())
			t += root.get_process_delta_time()
			if s._choisit:
				var c: Combattant = s.combat.actif
				var possibles := c.actions.filter(func(x): return c.disponible(x))
				var action: Dictionary = possibles.pick_random()
				var i := c.actions.find(action)
				if action.id != s._action.id:
					_clic(s.hud._boutons[i].get_global_rect().get_center())
				await process_frame
				await process_frame
				_verifier("graine %d : bouton %s" % [graine, action.nom], s._action.id == action.id)
				var cibles: Array = s.hud.barres.ciblables
				var cible: Node3D = cibles.pick_random()
				_verifier("graine %d : cible visible pour %s" % [graine, action.nom], not cible.efface and root.get_visible_rect().has_point(s.camera.unproject_position(cible.modele.centre())))
				_clic(s.camera.unproject_position(cible.modele.centre()))
				_verifier("graine %d : %s vise %s, clic sur %s" % [graine, action.nom, s._cible.c.nom, cible.c.nom], s._cible == cible and not s._choisit)
				if s._choisit: # clic tombé à côté : on valide au clavier pour continuer
					_touche(KEY_SPACE)
				choix += 1
			elif s.hud.anneau.actif and randf() < 0.08:
				_touche(KEY_SPACE)
				appuis += 1
		_verifier("graine %d : combat fini" % graine, s.has_meta("fini"))
		print("graine %d : %s contre %s, %d choix, %d appuis, %d tours, gagnant %d" % [graine, Partie.equipe, Partie.boss if Partie.boss else Partie.adversaires, choix, appuis, s.combat.tours, s.combat.gagnant()])
	print("%d vérification(s) ratée(s)" % _rates)
	if a.size() > 2:
		_releve.ecrire(a[2])
	quit(_rates)

extends SceneTree
## Joue des combats entiers en automatique dans la vraie vue 3D, jusqu'à l'écran de fin.
## godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/combat_complet.gd -- <première graine> <nombre> [relevé.json]
## Le relevé garde tous les cadrages vus, voir releve.gd.

var _releve = preload("res://tests/releve.gd").new()

func _init() -> void:
	_jouer(OS.get_cmdline_user_args())

func _jouer(a: PackedStringArray) -> void:
	await process_frame
	var P: GDScript = load("res://coeur/partie.gd")
	var boss: Array = load("res://coeur/loufoques.gd").BOSS
	var tous: Array = load("res://coeur/loufoques.gd").ORDRE + load("res://coeur/mercenaires.gd").ORDRE
	P.auto_au_depart = true
	var bons := 0
	for graine in range(int(a[0]), int(a[0]) + int(a[1])):
		var r := RandomNumberGenerator.new()
		r.seed = graine
		var tirage: Array = tous.duplicate()
		P.equipe = []
		P.adversaires = []
		for i in 6:
			(P.equipe if i < 3 else P.adversaires).append(tirage.pop_at(r.randi() % tirage.size()))
		P.boss = boss[graine / 2 % boss.size()] if graine % 2 else "" # une fois sur deux
		P.difficulte = graine % 3
		P.graine = graine
		P.carte = Scene3D.CARTES.keys()[graine % Scene3D.CARTES.size()]
		change_scene_to_file("res://vue/combat_3d.tscn")
		await process_frame
		await process_frame
		var s := current_scene
		var t := 0.0
		if a.size() > 2: # les cadrages du choix de l'action, que le mode AUTO ne montre pas
			for x in s.combat.camps[0]:
				s.camera.couper()
				s.camera.plan_choix(s.acteurs[x])
				_releve.noter(root.get_camera_3d())
			s.camera.couper()
			s.camera.plan_large()
		while t < 420.0 and not s.has_meta("fini"):
			await process_frame
			t += root.get_process_delta_time()
			if a.size() > 2:
				_releve.noter(root.get_camera_3d())
		var ok: bool = s.has_meta("fini") and s.combat.gagnant() != -1
		bons += int(ok)
		print("%s graine %d sur %s : %s contre %s, %d tours, %d s, gagnant %d" % ["OK  " if ok else "RATÉ", graine, P.carte, P.equipe, P.boss if P.boss else P.adversaires, s.combat.tours, t, s.combat.gagnant()])
	print("%d combats complets sur %s" % [bons, a[1]])
	if a.size() > 2:
		_releve.ecrire(a[2])
	quit(0 if bons == int(a[1]) else 1)

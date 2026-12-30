extends SceneTree
## Clique partout sur l'écran d'accueil et vérifie que l'équipe suit, puis lance un combat.
## godot --headless --path . --audio-driver Dummy --fixed-fps 20 -s tests/accueil.gd [-- relevé.json]
## Le relevé garde tous les cadrages vus, voir releve.gd.

var _releve = preload("res://tests/releve.gd").new()
var _erreurs := 0

func _init() -> void:
	_jouer()

func _clic(point: Vector2) -> void:
	for enfonce in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = enfonce
		e.position = point
		e.global_position = point
		root.push_input(e, true)
		await process_frame

func _verifier(quoi: String, vrai: bool) -> void:
	_erreurs += int(not vrai)
	print("ok   " if vrai else "FAUX ", quoi)

func _attendre(duree: float) -> void:
	var t := 0.0
	while t < duree:
		await process_frame
		t += root.get_process_delta_time()

func _jouer() -> void:
	await process_frame
	change_scene_to_file("res://vue/accueil.tscn")
	await process_frame
	await process_frame
	var s := current_scene
	var case_de := func(id: String) -> Vector2: return s._cases[id].get_global_rect().get_center()
	await _attendre(1.0)
	_verifier("équipe de départ %s" % [s._equipe], s._equipe == ["biscoteau", "jarre", "baguette"])
	_verifier("un portrait par perso, tous avec une image", s._cases.size() == Loufoques.ORDRE.size() + Mercenaires.ORDRE.size() and s._cases.values().all(func(b): return b.get_child(0).texture != null))
	var ecran := root.get_visible_rect()
	_verifier("tous les boutons sont dans l'écran", (s._cases.values() + [s._go] + s._boutons_difficulte + s._boutons_boss.values()).all(func(b): return ecran.encloses(b.get_global_rect())))
	var bouton: Button = s.find_children("*", "Button", true, false).filter(func(b): return b.text == "CREDITS")[0]
	await _clic(bouton.get_global_rect().get_center())
	_verifier("les crédits s'ouvrent, tout tient dans l'écran", s._credits.visible and s._credits.find_children("*", "Label", true, false).all(func(l): return ecran.encloses(l.get_global_rect())))
	await _clic(case_de.call("jarre"))
	_verifier("un clic referme les crédits sans toucher à l'équipe", not s._credits.visible and s._equipe == ["biscoteau", "jarre", "baguette"])
	await _clic(case_de.call("jarre"))
	_verifier("retirer un membre vide sa place", s._equipe == ["biscoteau", "", "baguette"] and s._go.disabled)
	await _clic(case_de.call("larsen"))
	_verifier("le suivant prend la place vide", s._equipe == ["biscoteau", "larsen", "baguette"] and not s._go.disabled)
	await _clic(case_de.call("moustique"))
	_verifier("équipe pleine : le plus ancien sort", s._equipe == ["moustique", "larsen", "baguette"])
	for id in s._cases:
		var avant: Array = s._equipe.duplicate()
		await _clic(case_de.call(id))
		_verifier("clic sur %s, fiche affichée" % id, (id in s._equipe) != (id in avant) and s._nom.text != "")
		if "" in s._equipe:
			await _clic(case_de.call(id))
	await _attendre(0.6)
	_verifier("trois recrues sur le terrain", s.find_children("*", "Node3D", false, false).filter(func(n): return n is Modele).size() == 3)
	for i in 3:
		await _clic(s.camera.unproject_position(s._figurines[i].milieu()))
		_verifier("toucher la recrue %d montre sa fiche" % i, s._nom.text == Mercenaires.fiche(s._equipe[i]).nom)
	for forme in [Vector2i(1280, 720), Vector2i(1560, 720), Vector2i(1024, 768), Vector2i(1720, 720)]:
		root.size = forme
		await process_frame
		await process_frame
		var libre: float = root.get_visible_rect().size.x - s.PANNEAU
		var bords: Array = s.PLACES.map(func(p): return s.camera.unproject_position(p + Vector3.UP).x)
		_verifier("fenêtre %s : recrues de %d à %d dans %d points" % [forme, bords[0], bords[2], libre], bords[0] > 60 and bords[2] < libre - 60 and absf(bords[1] - libre / 2.0) < 30.0)
		_releve.noter(s.camera)
	if OS.get_cmdline_user_args():
		_releve.ecrire(OS.get_cmdline_user_args()[0])
	await _clic(s._boutons_difficulte[2].get_global_rect().get_center())
	_verifier("difficulté changée", Partie.difficulte == 2)
	var voulue: Array = s._equipe.duplicate()
	await _clic(s._go.get_global_rect().get_center())
	await _attendre(0.5)
	_verifier("combat lancé avec %s" % [voulue], current_scene.scene_file_path.ends_with("combat_3d.tscn") and Partie.equipe == voulue)
	print("%d erreur(s)" % _erreurs)
	quit(_erreurs)

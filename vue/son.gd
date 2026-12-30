extends Node
## Voix, bruitages et musiques officiels de TF2. Accessible partout sous le nom `Son`.

const CANAUX := 14
const VARIANTES := 4

var coupe := false:
	set(v):
		coupe = v
		AudioServer.set_bus_mute(0, v)

var _bruits: Array[AudioStreamPlayer] = []
var _voix: Array[AudioStreamPlayer] = []
var _continu: AudioStreamPlayer
var _musique: AudioStreamPlayer
var _titre := ""
var _suivant := 0
var _derniere := {} ## personnage -> moment de sa dernière réplique (ms)
var _cache := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	coupe = "muet" in OS.get_cmdline_user_args() # bouton « Sans le son » de la page web
	for x in [["Musique", -13.0], ["Bruits", -7.0], ["Voix", -1.0]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, x[0])
		AudioServer.set_bus_volume_db(i, x[1])
	for i in CANAUX:
		_bruits.append(_canal("Bruits"))
	for i in 3:
		_voix.append(_canal("Voix"))
	_musique = _canal("Musique")
	_continu = _canal("Bruits")

func _canal(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func _son(chemin: String) -> AudioStream:
	if not _cache.has(chemin):
		var complet := "res://sons/%s.ogg" % chemin
		_cache[chemin] = load(complet) if ResourceLoader.exists(complet) else null
	return _cache[chemin]

func bruit(nom: String, volume := 0.0, variation := 0.05) -> void:
	var s := _son("bruits/" + nom)
	if s == null:
		return
	var p := _bruits[_suivant]
	_suivant = (_suivant + 1) % CANAUX
	p.stream = s
	p.volume_db = volume
	p.pitch_scale = randf_range(1.0 - variation, 1.0 + variation)
	p.play()

## Son continu sur un canal à lui : le suivant le remplace, donc deux rafales ne se superposent jamais. À finir par `lacher`.
func tenir(nom: String, en_boucle := true) -> void:
	var s := _son("bruits/" + nom)
	if s is AudioStreamOggVorbis:
		s.loop = en_boucle
	_continu.stream = s
	_continu.play()

func lacher() -> void:
	_continu.stop()

func tient() -> bool:
	return _continu.playing

func _repliques(qui: String, nom: String) -> Array:
	return range(1, VARIANTES + 1).map(func(i): return "%s_%s_%d" % [qui, nom, i]).filter(func(x): return ResourceLoader.exists("res://sons/voix/%s.ogg" % x))

## Fait parler un personnage et rend la durée de la réplique, 0 s'il se tait. Il ne se coupe pas la parole, sauf si c'est important.
## Un loufoque a ses répliques à lui pour certains moments et celles de son mercenaire pour le reste. La clé `voix` de sa recette règle sa hauteur de voix, sauf pour les moments `intactes`.
func voix(qui: String, nom: String, chance := 1.0, important := false) -> float:
	if randf() > chance:
		return 0.0
	var maintenant := Time.get_ticks_msec()
	if not important and maintenant - _derniere.get(qui, -9999) < 900:
		return 0.0
	var choix := _repliques(qui, nom)
	if choix.is_empty() and not Silhouettes.particularite(qui, "voix_a_lui", false):
		choix = _repliques(Silhouettes.classe(qui), nom)
	if choix.is_empty():
		return 0.0
	var p: AudioStreamPlayer
	for x in _voix:
		if important and x.playing and x.get_meta("qui", "") == qui: # il s'interrompt lui-même au lieu de parler deux fois en même temps
			x.stop()
	for x in _voix:
		if not x.playing:
			p = x
			break
	if p == null:
		if not important:
			return 0.0
		p = _voix[0]
	_derniere[qui] = maintenant
	p.set_meta("qui", qui)
	p.stream = _son("voix/" + choix.pick_random())
	p.pitch_scale = 1.0 if nom in Silhouettes.particularite(qui, "intactes", []) else Silhouettes.particularite(qui, "voix", 1.0)
	p.play()
	return p.stream.get_length() / p.pitch_scale

## Coupe toutes les répliques en cours.
func taire() -> void:
	for x in _voix:
		x.stop()

func musique(nom: String, en_boucle := true) -> void:
	if nom == _titre and _musique.playing:
		return
	_titre = nom
	var s := _son("musiques/" + nom)
	if s is AudioStreamOggVorbis:
		s.loop = en_boucle
	_musique.stream = s
	_musique.play()

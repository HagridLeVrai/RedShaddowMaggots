class_name Combat
extends RefCounted
## Les règles du combat au tour par tour.
##
## Déroulé d'un tour :
##   var acteur = combat.prochain()          # avance l'ordre de jeu
##   combat.lancer(acteur, action, cible)    # choisit l'action
##   combat.frapper(moment) x nombre de coups
##   combat.conclure()
## Chaque étape range ce qui s'est passé dans `journal`, que la vue lit avec vider_journal().

enum Moment { RATE, BON, PARFAIT }

const MINICRIT := 1.35
const CRITIQUE := 1.8
const PARADE := {Moment.RATE: 1.0, Moment.BON: 0.65, Moment.PARFAIT: 0.25}
const ATTAQUE_MOMENT := {Moment.RATE: 0.75, Moment.BON: 1.0, Moment.PARFAIT: CRITIQUE}
const SURPLUS_MAX := 1.5
const FORCE := 2.7 ## réglage général de la durée des combats
const RAGE := 1.2 ## attaque d'un boss passé sous la moitié de ses PV
const MORT_SUBITE := 36 ## à partir de ce tour : plus de soins, et les dégâts grimpent

var camps: Array = [[], []]
var actif: Combattant
var journal: Array = []
var hasard := RandomNumberGenerator.new()
var tours := 0

var _action: Dictionary
var _cibles: Array = []
var _principale: Combattant
var _coup := 0
var _crit_touche := {}
var _double := false
var _saute := false

func _init(joueurs: Array, adversaires: Array, graine := 0) -> void:
	camps = [joueurs, adversaires]
	if graine != 0:
		hasard.seed = graine
	else:
		hasard.randomize()
	for c in tous():
		c.initiative = hasard.randf_range(0.0, 25.0)

func tous() -> Array:
	return camps[0] + camps[1]

func vivants(camp: int) -> Array:
	return camps[camp].filter(func(c): return c.vivant())

## -1 tant que le combat continue, sinon le camp gagnant.
func gagnant() -> int:
	if vivants(1).is_empty():
		return 0
	if vivants(0).is_empty():
		return 1
	return -1

func vider_journal() -> Array:
	var j := journal
	journal = []
	return j

func _note(type: String, qui: Combattant, plus := {}) -> void:
	var e := {"type": type, "qui": qui}
	e.merge(plus)
	journal.append(e)

# --- Ordre de jeu -----------------------------------------------------------

## Avance jusqu'au prochain combattant et règle son début de tour.
## Rend null s'il perd son tour ou si le combat vient de finir : il suffit de rappeler prochain().
func prochain() -> Combattant:
	actif = _avancer()
	tours += 1
	_saute = false
	if tours == MORT_SUBITE:
		_note("mort_subite", actif)
	_debut_de_tour(actif)
	if gagnant() != -1:
		return null
	if not actif.vivant():
		return null
	if _saute:
		_fin_de_tour(actif)
		return null
	return actif

func _avancer() -> Combattant:
	var vus := vivants(0) + vivants(1)
	var temps := INF
	for c in vus:
		temps = minf(temps, maxf(0.0, 100.0 - c.initiative) / c.vitesse)
	var choisi: Combattant
	for c in vus:
		c.initiative += c.vitesse * temps
		if c.initiative >= 99.999 and (choisi == null or c.initiative > choisi.initiative):
			choisi = c
	choisi.initiative -= 100.0
	choisi.initiative = maxf(choisi.initiative, 0.0)
	return choisi

## L'ordre des prochains tours, sans rien modifier.
func prevision(nombre: int) -> Array:
	var vus := vivants(0) + vivants(1)
	var jauges := {}
	for c in vus:
		jauges[c] = c.initiative
	var ordre := []
	while ordre.size() < nombre and not vus.is_empty():
		var temps := INF
		for c in vus:
			temps = minf(temps, maxf(0.0, 100.0 - jauges[c]) / c.vitesse)
		var choisi: Combattant
		for c in vus:
			jauges[c] += c.vitesse * temps
			if jauges[c] >= 99.999 and (choisi == null or jauges[c] > jauges[choisi]):
				choisi = c
		jauges[choisi] = maxf(jauges[choisi] - 100.0, 0.0)
		ordre.append(choisi)
	return ordre

func _debut_de_tour(c: Combattant) -> void:
	_note("tour", c)
	# Les bombes posées par ce Demoman sautent maintenant.
	if c.classe == "demoman":
		for e in vivants(1 - c.camp):
			if e.a("bombes") and e.etats.bombes.auteur == c:
				var force: float = e.etats.bombes.valeur
				e.etats.erase("bombes")
				_blesser(e, _degats(c, e, force, Moment.BON, {}), c, "bombe")
	if c.a("brulure"):
		_blesser(c, maxf(1.0, roundf(c.pv_max * 0.045 * _part(c))), null, "brulure")
	if c.vivant() and c.tourelle > 0:
		var cible := _plus_faible(ciblables(c, {"cible": "ennemi"}))
		if cible:
			_note("tourelle_tire", c, {"cible": cible})
			_blesser(cible, _degats(c, cible, 0.22 + 0.16 * c.tourelle, Moment.BON, {}), c, "tourelle")
	if c.vivant() and c.a("etourdi"):
		_note("saute", c)
		_saute = true

func _fin_de_tour(c: Combattant) -> void:
	for id in c.recharges.keys():
		c.recharges[id] -= 1
		if c.recharges[id] <= 0:
			c.recharges.erase(id)
	for nom in c.etats.keys():
		if nom == "bombes":
			continue
		c.etats[nom].tours -= 1
		if c.etats[nom].tours <= 0:
			c.etats.erase(nom)
			_note("etat_fini", c, {"etat": nom})
	if c.pv > c.pv_max: # le surplus de soin s'évapore
		c.pv = maxf(c.pv_max, c.pv - c.pv_max * 0.1)

# --- Actions ----------------------------------------------------------------

## Qui peut être choisi comme cible principale de cette action.
func ciblables(auteur: Combattant, action: Dictionary) -> Array:
	match action.cible:
		"soi":
			return [auteur]
		"allie", "allies":
			return vivants(auteur.camp)
	var ennemis := vivants(1 - auteur.camp)
	if action.cible == "ennemis":
		return ennemis
	var provocateurs := ennemis.filter(func(e): return e.a("provocation"))
	if not provocateurs.is_empty():
		return provocateurs
	var visibles := ennemis.filter(func(e): return not e.a("invisible"))
	return visibles if not visibles.is_empty() else ennemis

func lancer(auteur: Combattant, action: Dictionary, cible: Combattant) -> Array:
	assert(auteur == actif and auteur.disponible(action))
	assert(cible in ciblables(auteur, action))
	_action = action
	_principale = cible
	_coup = 0
	_crit_touche = {}
	_double = false
	_cibles = [cible]
	if action.cible in ["ennemis", "allies"]:
		_cibles = ciblables(auteur, action)
	if action.get("uber", false):
		auteur.uber = 0.0
	elif action.has("recharge"):
		auteur.recharges[action.id] = action.recharge + 1 # ce tour compte déjà pour un
	if auteur.a("invisible") and not action.coups.is_empty():
		auteur.etats.erase("invisible")
		_double = true
		_note("etat_fini", auteur, {"etat": "invisible"})
	if action.has("loterie"):
		var lot: Dictionary = action.loterie[hasard.randi() % action.loterie.size()]
		_action = action.merged(lot, true)
		_action.coups = action.coups.map(func(x): return x * lot.force)
	_note("action", auteur, {"action": _action, "cibles": _cibles})
	return _cibles

## L'action en train d'être jouée. Avec une loterie, c'est celle du lot tiré.
func en_cours() -> Dictionary:
	return _action

## Un coup de l'action. `moment` vient du joueur : bon moment pour attaquer si l'auteur est à lui,
## bon moment pour parer sinon. `adresse` est le moment de l'autre camp.
func frapper(moment: int, adresse: int = Moment.BON) -> void:
	var force: float = _action.coups[_coup]
	_coup += 1
	var offensif := moment if actif.camp == 0 else adresse
	var defensif := adresse if actif.camp == 0 else moment
	if actif.camp == 0:
		defensif = Moment.RATE # l'adversaire ne pare pas, il encaisse
	for cible in _cibles:
		if not cible.vivant():
			continue
		_toucher(cible, force, offensif, defensif)
	if _action.has("eclats") and _principale:
		for voisin in vivants(_principale.camp):
			if voisin != _principale and absi(voisin.rang - _principale.rang) == 1:
				_toucher(voisin, force * _action.eclats, Moment.BON, defensif)

func _toucher(cible: Combattant, force: float, offensif: int, defensif: int) -> void:
	if cible.a("esquive"):
		_note("esquive", cible)
		return
	if _action.has("crit_si") and cible.a(_action.crit_si):
		offensif = Moment.PARFAIT
	if _double:
		force *= 2.0
	var degats := _degats(actif, cible, force, offensif, _action) * float(PARADE[defensif])
	var mini := (actif.a("minicrits") or cible.a("trempe")) and offensif != Moment.PARFAIT
	if mini:
		degats *= MINICRIT
	if offensif == Moment.PARFAIT:
		_crit_touche[cible] = true
	if defensif == Moment.PARFAIT:
		cible.gagner_uber(6.0)
	var reels := _blesser(cible, degats, actif, "coup", {
		"critique": offensif == Moment.PARFAIT, "minicrit": mini, "rate": offensif == Moment.RATE, "parade": defensif})
	if _action.has("vol") and reels > 0.0:
		_soigner(actif, reels * _action.vol, false)
	if _action.has("acheve") and cible.vivant() and not cible.boss and not cible.a("invulnerable") and cible.pv < cible.pv_max * _action.acheve and offensif != Moment.RATE:
		_note("acheve", cible)
		_blesser(cible, cible.pv, actif, "acheve")

func conclure() -> void:
	for effet in _action.get("effets", []):
		for cible in beneficiaires(actif, effet, _cibles):
			if cible.vivant() or effet.type == "trophee":
				_appliquer_effet(effet, cible)
	if not _action.coups.is_empty():
		actif.gagner_uber(22.0)
	else:
		actif.gagner_uber(0.0 if _action.get("uber", false) else 28.0)
	if actif.vivant():
		_fin_de_tour(actif)

## Qui reçoit un effet : les cibles de l'action, sauf s'il vise son auteur ou son équipe.
func beneficiaires(auteur: Combattant, effet: Dictionary, cibles: Array) -> Array:
	match effet.get("sur", ""):
		"soi":
			return [auteur]
		"equipe":
			return vivants(auteur.camp)
	return cibles

# --- Calculs ----------------------------------------------------------------

func _degats(auteur: Combattant, cible: Combattant, force: float, moment: int, action: Dictionary) -> float:
	var reduction := 1.0 if action.get("perce", false) else 100.0 / (100.0 + cible.defense * 0.8)
	var m: float = ATTAQUE_MOMENT[moment]
	if moment == Moment.PARFAIT:
		m += action.get("bonus_critique", 0.0)
	if tours >= MORT_SUBITE:
		force *= 1.0 + 0.12 * (tours - MORT_SUBITE + 1)
	return auteur.attaque * FORCE * force * reduction * m * avantage(auteur, cible) * hasard.randf_range(0.95, 1.05)

static func avantage(auteur: Combattant, cible: Combattant) -> float:
	if Mercenaires.AVANTAGE[auteur.role] == cible.role:
		return 1.25
	if Mercenaires.AVANTAGE[cible.role] == auteur.role:
		return 0.8
	return 1.0

func _blesser(cible: Combattant, degats: float, auteur: Combattant, source: String, plus := {}) -> float:
	if not cible.vivant():
		return 0.0
	if cible.a("invulnerable"):
		_note("invulnerable", cible)
		return 0.0
	degats = minf(maxf(1.0, roundf(degats)), cible.pv)
	cible.pv -= degats
	cible.gagner_uber(60.0 * degats / cible.pv_max)
	var infos := {"valeur": degats, "source": source, "auteur": auteur}
	infos.merge(plus)
	_note("degats", cible, infos)
	if not cible.vivant():
		cible.pv = 0.0
		cible.etats.clear()
		cible.tourelle = 0
		cible.uber = 0.0
		_note("mort", cible, {"auteur": auteur})
	elif cible.boss and not cible.rage and cible.pv < cible.pv_max / 2.0: # à la moitié, il s'énerve et rejoue bientôt
		cible.rage = true
		cible.attaque *= RAGE
		cible.initiative = maxf(cible.initiative, 80.0)
		for nom in Combattant.MALUS:
			if cible.etats.erase(nom):
				_note("etat_fini", cible, {"etat": nom})
		_note("rage", cible)
	return degats

func _soigner(cible: Combattant, valeur: float, surplus: bool) -> void:
	if tours >= MORT_SUBITE:
		return
	var plafond := cible.pv_max * (SURPLUS_MAX if surplus else 1.0)
	var avant := cible.pv
	cible.pv = maxf(cible.pv, minf(plafond, roundf(cible.pv + valeur)))
	if cible.pv > avant:
		_note("soin", cible, {"valeur": cible.pv - avant})

func _appliquer_effet(effet: Dictionary, cible: Combattant) -> void:
	if effet.get("si_critique", false) and not _crit_touche.has(cible):
		return
	var hostile := cible.camp != actif.camp
	if hostile and (cible.a("invulnerable") or cible.a("esquive")):
		return
	if cible.boss and hostile and effet.type == "etourdi": # un boss ne perd pas son tour, il prend seulement du retard
		effet = {"type": "initiative", "valeur": -30.0}
	match effet.type:
		"soin":
			_soigner(cible, cible.pv_max * effet.valeur * _part(cible), effet.get("surplus", false))
		"initiative":
			cible.initiative = maxf(0.0, cible.initiative + effet.valeur)
			_note("initiative", cible, {"valeur": effet.valeur})
		"recul":
			var perte := minf(roundf(cible.pv_max * effet.valeur), actif.pv - 1.0)
			if perte > 0.0:
				_blesser(actif, perte, null, "recul")
		"dissipe":
			for nom in Combattant.BONUS:
				if cible.etats.erase(nom):
					_note("etat_fini", cible, {"etat": nom})
		"purge":
			for nom in Combattant.MALUS:
				if cible.etats.erase(nom):
					_note("etat_fini", cible, {"etat": nom})
		"tourelle":
			cible.tourelle = mini(3, maxi(cible.tourelle + 1, int(effet.valeur)))
			_note("tourelle", cible, {"valeur": cible.tourelle})
		"trophee":
			if not cible.vivant():
				actif.attaque *= 1.0 + effet.valeur
				_note("trophee", actif)
		"bombes":
			cible.etats.bombes = {"tours": 99, "valeur": effet.valeur, "auteur": actif}
			_note("etat", cible, {"etat": "bombes"})
		_:
			var tours_etat: int = effet.tours + (1 if cible == actif else 0) # le tour en cours ne compte pas
			cible.etats[effet.type] = {"tours": tours_etat, "valeur": effet.get("valeur", 0.0)}
			_note("etat", cible, {"etat": effet.type})

## Ce qui se compte en % des PV serait démesuré sur un boss.
func _part(c: Combattant) -> float:
	return Combattant.BOSS_POURCENT if c.boss else 1.0

func _plus_faible(liste: Array) -> Combattant:
	var choisi: Combattant
	for c in liste:
		if choisi == null or c.pv < choisi.pv:
			choisi = c
	return choisi

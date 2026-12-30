class_name Cerveau
## Choisit l'action et la cible d'un combattant dirigé par l'ordinateur.

static func choisir(combat: Combat, c: Combattant) -> Dictionary:
	var meilleur := {}
	var meilleure_note := -INF
	for action in c.actions:
		if not c.disponible(action):
			continue
		for cible in combat.ciblables(c, action):
			var n := _note(combat, c, action, cible) + combat.hasard.randf_range(0.0, 0.25)
			if n > meilleure_note:
				meilleure_note = n
				meilleur = {"action": action, "cible": cible}
	return meilleur

static func _note(combat: Combat, c: Combattant, action: Dictionary, cible: Combattant) -> float:
	var note := 0.0
	var force := 0.0
	for x in action.coups:
		force += x
	if action.has("loterie"): # en moyenne sur les lots
		force *= action.loterie.reduce(func(total, lot): return total + lot.force, 0.0) / action.loterie.size()
	if force > 0.0:
		var cibles: Array = combat.ciblables(c, action) if action.cible == "ennemis" else [cible]
		for e: Combattant in cibles:
			if e.a("invulnerable") or e.a("esquive"):
				continue
			var degats: float = c.attaque * Combat.FORCE * force * 100.0 / (100.0 + e.defense * 0.8) * Combat.avantage(c, e)
			note += minf(degats, e.pv) / 250.0
			if degats >= e.pv:
				note += 1.0
	var touches: Array = combat.ciblables(c, action) if action.cible in ["ennemis", "allies"] else [cible]
	for effet in action.get("effets", []):
		for x: Combattant in combat.beneficiaires(c, effet, touches):
			note += _note_effet(combat, c, effet, x)
	if action.get("uber", false):
		note += 0.5
	return note

static func _note_effet(combat: Combat, c: Combattant, effet: Dictionary, x: Combattant) -> float:
	match effet.type:
		"soin":
			if combat.tours < Combat.MORT_SUBITE:
				return minf(1.0 - x.pv / x.pv_max, effet.valeur) * 5.0 * (0.5 if x.boss else 1.0) - 0.35
		"invulnerable", "esquive":
			return 1.2 if x == c or x.pv < x.pv_max * 0.7 else 0.5
		"trempe":
			return 0.6 if not x.a("trempe") else 0.1
		"minicrits", "bombes":
			return 0.6
		"etourdi":
			return 0.2 if effet.get("si_critique", false) else 1.0
		"initiative":
			return absf(effet.valeur) / 100.0
		"tourelle":
			return 1.4 if c.tourelle < 3 else -1.0
		"invisible":
			return 1.1
		"brulure":
			return 0.3 if not x.a("brulure") else 0.0
		"provocation":
			return 0.4
		"purge", "dissipe":
			var liste: Array = Combattant.MALUS if effet.type == "purge" else Combattant.BONUS
			return 0.35 * liste.filter(func(etat): return x.a(etat)).size()
	return 0.0

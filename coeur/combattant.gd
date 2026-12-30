class_name Combattant
extends RefCounted
## L'état d'un mercenaire pendant un combat. Aucune notion d'affichage ici.

const BONUS := ["esquive", "minicrits", "invulnerable", "invisible", "provocation"]
const MALUS := ["brulure", "etourdi", "trempe", "bombes"]

const BOSS_POURCENT := 0.3 ## part des effets en % des PV (soins, feu) qui marche sur un boss

var classe: String
var nom: String
var titre: String ## sa devise, chez les loufoques
var role: String
var camp: int ## 0 = joueur (RED), 1 = adversaire (BLU)
var rang: int ## place dans son équipe
var niveau := 1
var taille := 1.0
var boss := false ## seul contre toute une équipe, voir promouvoir()
var rage := false ## un boss passé sous la moitié de ses PV

var pv_max: float
var pv: float
var attaque: float
var defense: float
var vitesse: float

var initiative := 0.0 ## 0 à 100, joue à 100
var uber := 0.0 ## 0 à 100
var tourelle := 0 ## niveau de la tourelle de l'Engineer, 0 = aucune
var etats := {} ## nom -> {"tours": int, "valeur": float}
var recharges := {} ## id d'action -> tours restants
var actions: Array = []

func _init(p_classe: String, p_camp: int, p_rang: int, p_niveau := 1, p_nom := "") -> void:
	var f := Mercenaires.fiche(p_classe)
	classe = p_classe
	camp = p_camp
	rang = p_rang
	niveau = p_niveau
	nom = p_nom if p_nom != "" else f.nom
	titre = f.get("titre", "")
	role = f.role
	taille = f.taille
	actions = f.actions
	var k := 1.0 + 0.08 * (niveau - 1)
	pv_max = roundf(f.pv * k)
	pv = pv_max
	attaque = f.attaque * k
	defense = f.defense * k
	vitesse = f.vitesse

## En fait un boss : beaucoup de PV, il joue plus souvent, et certains effets marchent moins bien sur lui (voir Combat).
func promouvoir() -> Combattant:
	boss = true
	var f: Dictionary = Mercenaires.fiche(classe).get("boss", {})
	pv_max = roundf(pv_max * f.get("pv", 3.0))
	pv = pv_max
	vitesse *= f.get("vitesse", 1.9)
	return self

func vivant() -> bool:
	return pv > 0.0

func a(etat: String) -> bool:
	return etats.has(etat)

func action(id: String) -> Dictionary:
	for x in actions:
		if x.id == id:
			return x
	return {}

func disponible(x: Dictionary) -> bool:
	if x.get("uber", false):
		return uber >= 100.0
	return recharges.get(x.id, 0) == 0

func gagner_uber(quantite: float) -> void:
	uber = clampf(uber + quantite, 0.0, 100.0)

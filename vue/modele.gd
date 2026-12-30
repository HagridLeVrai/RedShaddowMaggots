class_name Modele
extends Node3D
## Ce que la vue attend d'un personnage affiché. Le modèle regarde vers +Z, pieds à l'origine.

const COULEURS := [Color("b8383b"), Color("5885a2")]

static func pour(classe: String, camp: int) -> Modele:
	return ModeleTF2.creer(classe, camp)

const RAIDEUR := 260.0
const FREIN := 7.0

var hauteur := 1.8
var grandeur := 1.0 ## échelle voulue en ce moment
var _taille := 1.0 ## échelle normale de ce personnage
var materiaux: Array[ShaderMaterial] = []
var _etirement := 0.0 ## ressort vertical : 0 = au repos, -0.8 = crêpe, 1 = deux fois plus haut
var _elan := 0.0
var _aplati := 0.0 ## secondes à rester en crêpe

## Pose ou animation tenue : "repos", "court", "vise", "arme_melee", "frappe", "lance", "boit",
## "soigne", "construit", "crie", "saute", "touche", "mort", "victoire".
func jouer(_nom: String, _vivacite := 10.0) -> void:
	pass

## Secousse du tir, 1 = normale.
func recul(_force := 1.0) -> void:
	pass

## Bout de l'arme, dans le monde : départ des balles et des roquettes.
func bouche() -> Vector3:
	return global_position + Vector3.UP * hauteur * 0.6

func centre() -> Vector3:
	return global_position + Vector3.UP * hauteur * 0.55

## Mi-hauteur du corps, étirement du moment compris.
func milieu() -> Vector3:
	return global_position + Vector3.UP * hauteur * 0.5 * ampleur()

## Plus grand que nature, comme les boss. À appeler avant de l'ajouter à la scène.
func agrandir(fois: float) -> void:
	grandeur *= fois
	_taille *= fois

## Taille du moment par rapport à la taille normale : 1 au repos.
func ampleur() -> float:
	return scale.y / _taille

func lueur(couleur: Color, force: float) -> void:
	for m in materiaux:
		m.set_shader_parameter("lueur", Color(couleur, force))

func fondu(valeur: float) -> void:
	for m in materiaux:
		m.set_shader_parameter("fondu", valeur)

## Fait vibrer le corps comme un ressort. Négatif : il s'écrase d'abord, positif : il s'allonge.
func rebondir(force: float) -> void:
	_elan += force

## Réduit en crêpe pendant un moment, puis remis debout par le ressort.
func aplatir(duree: float) -> void:
	_aplati = duree

func _ressort(delta: float) -> void:
	if _aplati > 0.0:
		_aplati -= delta
		_etirement = lerpf(_etirement, -0.85, 1.0 - exp(-delta * 45.0))
		_elan = 0.0
	else:
		_elan -= (_etirement * RAIDEUR + _elan * FREIN) * minf(delta, 0.05)
		_etirement = clampf(_etirement + _elan * minf(delta, 0.05), -0.85, 1.0)
	scale = grandeur * Vector3(1.0 - _etirement * 0.5, 1.0 + _etirement, 1.0 - _etirement * 0.5)

## Tire une tête pendant un moment : {expression: dose}.
func grimacer(_expressions: Dictionary, _duree: float) -> void:
	pass

## Fait bouger la bouche le temps d'une réplique.
func parler(_duree: float) -> void:
	pass

## Étire un membre jusqu'à un point du monde, puis le ramène.
func etirer_vers(_membre: String, _but: Vector3, _aller: float, _retour: float) -> void:
	pass

## Où regarder pour un gros plan.
func visage() -> Vector3:
	return global_position + Vector3.UP * hauteur * 0.9

## Bout de l'arme de mêlée.
func bouche_melee() -> Vector3:
	return bouche()

extends Node
## Sur le web, sons et cartes arrivent dans un second paquet, car un seul fichier serait trop lourd à héberger.
## La page le télécharge avec le jeu, il reste à l'ouvrir avant tout le reste. Ailleurs, tout est déjà dans le jeu.

const PAQUET := "/donnees.pck"

func _init() -> void:
	if OS.has_feature("web") and FileAccess.file_exists(PAQUET):
		ProjectSettings.load_resource_pack(PAQUET, false)

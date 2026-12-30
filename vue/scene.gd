class_name Scene3D
extends Node3D
## Base commune des écrans 3D : lumière, ciel et décor, un morceau de carte officielle.

const CARTES := {"2fort": "2Fort", "badwater": "Badwater", "goldrush": "Gold Rush"} ## dossier -> nom affiché

var lieu := "" ## nom de la carte tirée au sort

func planter_le_decor() -> void:
	var choisie: String = Partie.carte if Partie.carte in CARTES else CARTES.keys().pick_random()
	var carte := Carte.creer(choisie)
	lieu = CARTES[choisie]
	add_child(carte)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = carte.ciel()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9b4c8")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	carte.brumer(env)
	var soleil := DirectionalLight3D.new()
	soleil.light_color = Color("fff0d2")
	soleil.basis = Basis.looking_at(carte.sens_du_soleil())
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 26.0
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	soleil.shadow_blur = 1.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	add_child(soleil)

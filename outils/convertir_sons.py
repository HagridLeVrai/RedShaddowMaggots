"""Copie les voix, bruitages et musiques officiels de TF2 dans sons/ (format ogg pour le poids, contenu inchangé).
Usage : python3 -I outils/convertir_sons.py RACINE_TF [mots]   (avec des mots, seulement les sons dont le nom en contient un)"""
import os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

racine = os.path.join(sys.argv[1], "sound")
sortie = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sons")
CLASSES = "scout soldier pyro demoman heavy engineer medic sniper spy".split()
# nom dans le jeu : (catégories officielles essayées dans l'ordre, nombre)
VOIX = {"oui": (["yes"], 2), "choisi": (["battlecry"], 3), "uber": (["activatecharge", "battlecry"], 2), "mal": (["painsharp"], 4),
        "aie": (["painsevere"], 3), "mort": (["paincrticialdeath"], 3), "joie": (["cheers"], 4), "tristesse": (["jeers"], 3),
        "rire": (["laughshort"], 3), "tue": (["specialcompleted", "positivevocalization"], 4), "bien_vu": (["niceshot"], 1),
        "merci": (["thanks"], 1), "feu": (["autoonfire"], 2), "soin": (["medic"], 1)}
BRUITS = {
    "fusil_scout": "weapons/scatter_gun_shoot", "fusil_engineer": "weapons/shotgun_shoot", "fusil_medic": "weapons/syringegun_shoot",
    "fusil_sniper": "weapons/sniper_shoot", "fusil_spy": "weapons/revolver_shoot", "roquette": "weapons/rocket_shoot",
    "grenade": "weapons/grenade_launcher_shoot", "colle": "weapons/stickybomblauncher_shoot", "minigun": "weapons/minigun_shoot",
    "minigun_monte": "weapons/minigun_wind_up", "minigun_tourne": "weapons/minigun_spin", "minigun_descend": "weapons/minigun_wind_down", "flammes": "weapons/flame_thrower_start",
    "flammes_boucle": "weapons/flame_thrower_loop", "souffle": "weapons/flame_thrower_airblast", "feu": "player/fire", "explosion1": "weapons/explode1", "explosion2": "weapons/explode2",
    "explosion3": "weapons/explode3", "bombe1": "weapons/pipe_bomb1", "bombe2": "weapons/pipe_bomb2", "tourelle": "weapons/sentry_shoot",
    "tourelle_finie": "weapons/sentry_finish", "tourelle_casse": "weapons/sentry_explode", "bocal": "weapons/jar_explode",
    "batte": "weapons/bat_hit", "fouet": "weapons/cbar_miss1", "couteau": "weapons/blade_hit1", "hache": "weapons/axe_hit_flesh1", "bouteille": "weapons/bottle_hit_flesh1",
    "cle": "weapons/wrench_hit_build_success1", "rayon": "weapons/medigun_heal", "rayon_plein": "weapons/medigun_charged",
    "crit1": "player/crit_hit", "crit2": "player/crit_hit2", "crit_recu": "player/crit_received1", "invulnerable": "player/invulnerable_on", "invulnerable_fin": "player/invulnerable_off",
    "invisible": "player/spy_cloak", "visible": "player/spy_uncloak", "canette_ouvre": "player/pl_scout_dodge_can_open", "canette_boit": "player/pl_scout_dodge_can_drink",
    "saut": "player/pl_scout_jump1", "clairon": "weapons/buff_banner_horn_red", "touche": "ui/hitsound", "tue": "ui/killsound", "clic": "ui/buttonclick", "survol": "ui/buttonrollover",
    "pas1": "player/footsteps/dirt1", "pas2": "player/footsteps/dirt2", "pas3": "player/footsteps/dirt3", "pas4": "player/footsteps/dirt4"}
# Répliques officielles qui collent aux personnages loufoques : (perso, moment) -> fichiers de vo/
VOIX_LOUFOQUES = {
    "jarre": {"choisi": ["sniper_jaratetoss01", "sniper_jaratetoss02", "sniper_jaratetoss03"], "uber": ["sniper_item_birdhead_jarate01", "sniper_jaratetoss03"]},
    "tete": {"choisi": ["demoman_gibberish01", "demoman_gibberish04", "demoman_gibberish09"], "uber": ["demoman_sf13_spell_bombhead01", "demoman_gibberish11"], "joie": ["demoman_gibberish12", "demoman_gibberish13"]},
    "biscoteau": {"choisi": ["soldier_robot04", "soldier_weapon_taunts01", "soldier_weapon_taunts03"], "uber": ["soldier_robot12", "soldier_hat_taunts15"]},
    "baguette": {"choisi": ["heavy_fairyprincess03"], "uber": ["heavy_fairyprincess11", "heavy_fairyprincess16"], "joie": ["heavy_fairyprincess13", "heavy_fairyprincess14", "heavy_fairyprincess17", "heavy_fairyprincess01"]}, # « choisi » : sa réplique fétiche, dite aussi pendant son vœu
    "zygo": {"choisi": ["engineer_laughevil02", "engineer_laughevil05", "engineer_laughhappy01"], "uber": ["engineer_laughlong01", "engineer_laughlong02"], "joie": ["engineer_laughhappy02", "engineer_laughhappy03"], "tue": ["engineer_laughevil01", "engineer_laughevil03"]},
    "moustique": {"choisi": ["scout_apexofjump01", "scout_apexofjump02", "scout_apexofjump03"], "uber": ["scout_item_haunthat_scared01", "scout_item_haunthat_domination01"]},
    "allo": {"choisi": ["heavy_yell1", "heavy_yell5", "heavy_yell9"], "uber": ["heavy_singing01", "heavy_singing03"]},
    "gateau": {"choisi": ["spy_item_unicorn_round_start01", "spy_item_unicorn_round_start03", "spy_item_unicorn_round_start05"], "uber": ["spy_item_unicorn_backstab01", "spy_stabtaunt10"]},
    "botte": {"choisi": ["soldier_item_maggot_round_start01", "soldier_item_maggot_round_start03", "soldier_item_maggot_idle04"], "uber": ["soldier_item_maggot_domination01", "soldier_robot20"]},
    "colombe": {"choisi": ["medic_item_birdhead_round_start01", "medic_item_birdhead_round_start03", "medic_item_birdhead_round_start07"], "uber": ["medic_item_birdhead_domination01", "medic_item_zombiebird_round_start02"], "tue": ["medic_item_birdhead_domination02"]},
    "pootis": {"choisi": ["heavy_needdispenser01"]}, # sa phrase, aussi dite pendant ses attaques (« replique » dans sa fiche)
    "tele": {"choisi": ["engineer_item_unicorn_round_start01", "engineer_item_unicorn_round_start02", "engineer_wranglekills01"], "uber": ["engineer_item_unicorn_domination01", "engineer_wranglekills03"]},
}
# Voix du robot, de Miss Pauling et de Saxton Hale (cartes Versus Saxton Hale), par dossier.
_MVM, _PLNG, _HALE = "vo/mvm/mght/heavy_mvm_m_", "vo/pauling/plng_", "../vsh/sound/mvm/saxton_hale_ml_2025_1/"
VOIX_SPECIALES = {
    "robotor": (_MVM, {"oui": ["yes01", "yes02"], "choisi": ["battlecry01", "battlecry03", "battlecry05"], "uber": ["activatecharge01", "activatecharge03"], "mal": ["painsharp01", "painsharp03", "painsharp05"], "aie": ["painsevere01", "painsevere02"],
        "mort": ["paincrticialdeath01", "paincrticialdeath02"], "joie": ["cheers02", "cheers05"], "tristesse": ["jeers02", "jeers05"], "rire": ["laughshort01", "laughshort02"], "tue": ["specialcompleted03", "specialcompleted06", "positivevocalization01"], "merci": ["thanks01"], "feu": ["autoonfire01"]}),
    "pauling": (_PLNG, {"oui": ["contract_complete_allclass_02", "contract_complete_allclass_08"], "choisi": ["give_bigcontract_allclass_01", "give_bigcontract_allclass_02", "contract_50_allclass_03"], "uber": ["give_bigcontract_allclass_07", "contract_complete_allclass_18"],
        "mal": ["contract_fail_allclass_10", "contract_fail_allclass_08"], "mort": ["contract_fail_allclass_02", "contract_fail_allclass_12"], "joie": ["contract_complete_allclass_17", "contract_complete_allclass_21", "contract_complete_allclass_23"], "tristesse": ["contract_fail_allclass_09", "contract_fail_allclass_14"],
        "tue": ["contract_complete_allclass_11", "contract_complete_allclass_13", "contract_complete_allclass_19"], "bien_vu": ["contract_complete_allclass_10"]}),
    "hale": (_HALE, {"oui": ["count1_01", "high5_01"], "choisi": ["round_start_01", "dash_b_02", "charge_a_02"], "uber": ["rage_03", "rage_05"], "mal": ["stabbed_02", "stabbed_03"], "aie": ["stabbed_04", "stabbed_06"], "mort": ["stabbed_07"],
        "joie": ["hale_win_01", "hale_win_04", "hale_win_05"], "tristesse": ["bailout_03"], "rire": ["laugh_01"], "tue": ["kill_generic_01", "kill_generic_02", "kill_generic_08"], "bien_vu": ["hale_win_06"]}),
}
BRUITS.update({
    "baffe1": "weapons/slap_hit1", "baffe2": "weapons/slap_hit3", "poele": "weapons/pan/melee_frying_pan_01", "poing": "weapons/boxing_gloves_hit1", "applaudit": "player/taunt_hard_clap1",
    "ressort1": "player/taunt_springrider_squeak1", "ressort2": "player/taunt_springrider_squeak3", "ressort3": "player/taunt_springrider_squeak5",
    "elastique": "player/taunt_rubberglove_stretch", "claque": "player/taunt_rubberglove_snap", "accordeon": "player/taunt_surgeons_squeezebox_draw_accordion",
    "ecrase": "player/fall_damage_dealt", "pietine": "player/taunt_foot_stomp", "tombe": "player/taunt_yeti_ground_pound", "enclume": "player/taunt_tank_drop",
    "klaxon": "player/taunt_bumper_car_horn", "cloche": "player/taunt_sfx_bell_single", "sonnerie": "ui/duel_challenge", "alarme": "ui/rd_2base_alarm",
    "neige": "ui/tv_static", "chaine1": "ui/tv_tune", "chaine2": "ui/tv_tune2", "chaine3": "ui/tv_tune3", "fete": "player/taunt_party_trick", "cadeau": "ui/item_gift_wrap_unwrap",
    "magie": "weapons/rainblower/rainblower_start", "licorne": "player/taunt_pyro_balloonicorn", "aile": "player/taunt_broom_fly", "rot": "player/taunt_burp", "donk": "player/doubledonk",
    "file": "player/cyoa_pda_fly_swoosh", "carton": "ui/mm_medal_spin_hit", "caisse": "ui/item_store_add_to_cart", "chair": "player/pl_fleshbreak"})
MUSIQUES = {"accueil": "ui/gamestartup1", "combat1": "ui/gamestartup5", "combat2": "ui/gamestartup8", "victoire": "ui/mm_match_end_red_win_music", "defaite": "ui/mm_match_end_lose_music_casual"}

def trouver(chemin):
    for e in (".wav", ".mp3"):
        if os.path.exists(os.path.join(racine, chemin + e)):
            return os.path.join(racine, chemin + e)
    return None

taches, manque = [], []
vo = sorted(os.listdir(os.path.join(racine, "vo")))
for c in CLASSES:
    for nom, (cats, n) in VOIX.items():
        for cat in cats:
            l = [f for f in vo if re.fullmatch(c + "_" + cat + r"_?\d+\.(mp3|wav)", f)]
            if l:
                break
        if not l:
            manque.append(c + " " + nom)
        pas = max(1, len(l) // n)
        for i, f in enumerate(l[::pas][:n]):
            taches.append((os.path.join(racine, "vo", f), "voix/%s_%s_%d.ogg" % (c, nom, i + 1), "0", "1"))
for perso, moments in VOIX_LOUFOQUES.items():
    for nom, fichiers in moments.items():
        for i, f in enumerate(fichiers):
            if trouver("vo/" + f):
                taches.append((trouver("vo/" + f), "voix/%s_%s_%d.ogg" % (perso, nom, i + 1), "0", "1"))
            else:
                manque.append(f)
for perso, (debut, moments) in VOIX_SPECIALES.items():
    for nom, fichiers in moments.items():
        for i, f in enumerate(fichiers):
            if trouver(debut + f):
                taches.append((trouver(debut + f), "voix/%s_%s_%d.ogg" % (perso, nom, i + 1), "0", "1"))
            else:
                manque.append(debut + f)
for i in range(1, 4):
    taches.append((trouver("vo/heavy_sandwichtaunt%02d" % i), "voix/heavy_sandwich_%d.ogg" % i, "0", "1"))
for nom, f in BRUITS.items():
    p = trouver(f)
    if p:
        taches.append((p, "bruits/%s.ogg" % nom, "3", "1"))
    else:
        manque.append(f)
for nom, f in MUSIQUES.items():
    taches.append((trouver(f), "musiques/%s.ogg" % nom, "0", "2"))

if len(sys.argv) > 2: # seulement les sons dont le nom contient un de ces mots
    taches = [t for t in taches if any(x in t[1] for x in sys.argv[2:])]

def convertir(t):
    os.makedirs(os.path.dirname(os.path.join(sortie, t[1])), exist_ok=True)
    r = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", t[0], "-map", "0:a", "-map_metadata", "-1", "-ac", t[3], "-ar", "44100", "-c:a", "libvorbis", "-q:a", t[2], os.path.join(sortie, t[1])], capture_output=True, text=True)
    return r.stderr
with ThreadPoolExecutor(4) as e:
    err = [x for x in e.map(convertir, taches) if x]
print(len(taches), "sons,", "manquants :", manque, "erreurs :", err[:3])

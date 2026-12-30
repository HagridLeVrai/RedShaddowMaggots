#!/usr/bin/env python3
"""Convertit tout ce dont le jeu a besoin : convertir_tout.py RACINE_TF [nom...]
RACINE_TF = le dossier extrait de TF2 qui contient models/ et materials/."""
import json, os, sys
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tf2_vers_glb as t

DEST = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'modeles')
A = 'weapons/c_models/'

# Pour chaque classe : arme de tir, arme de mêlée, et quelle séquence officielle joue quel rôle.
# Un geste (« delta » dans tf2_vers_glb.py --lister) se pose toujours sur une pose debout, « stand_MELEE+taunt_laugh » : seul, il commence et finit couché.
def base(tir='PRIMARY', attaque=None, melee='melee_swing', touche='a_flinch01', **plus):
    r = {
        'repos': f'stand_{tir}', 'court': f'run_{tir}@move_x=1', 'tir': f'stand_{tir}+{attaque or "AttackStand_" + tir}',
        'touche': f'stand_{tir}+{touche}', 'melee_repos': 'stand_MELEE', 'melee_court': 'run_MELEE@move_x=1', 'melee': f'stand_MELEE+{melee}',
        'mort': 'primary_death_headshot', 'victoire': 'competitive_winnerstate_idle',
        'defaite': 'competitive_loserstate_idle', 'pret': 'selectionmenu_anim01', 'rire': 'stand_MELEE+taunt_laugh',
        'sonne': f'stand_{tir}+primary_stun_middle', 'crie': f'stand_{tir}+gesture_{tir}_cheer',
    }
    r.update(plus)
    return {k: v for k, v in r.items() if v}

CLASSES = {
    'scout': ('scout', [A + 'c_scattergun', A + 'c_bat'], base(saute='jump_float_PRIMARY', boit='stand_MELEE+taunt04')),
    'soldier': ('soldier', [A + 'c_rocketlauncher/c_rocketlauncher', A + 'c_shovel/c_shovel'],
                base(melee='Attack_Stand_MELEE', pret='selectionmenu_anim0l', saute='a_jumpfloat_MELEE', clairon='stand_MELEE+item1_buglecall_red', discours='stand_PRIMARY+taunt02')),
    'pyro': ('pyro', [A + 'c_flamethrower/c_flamethrower', A + 'c_fireaxe_pyro/c_fireaxe_pyro'],
             base(melee='AttackStand_MELEE', saute='a_jumpfloat_PRIMARY', souffle='stand_PRIMARY+AttackStand_PRIMARY_alt',
                  # hache tenue à deux mains : seul le bras gauche la lâche pour acclamer (le geste complet couche la hache à travers l'épaule)
                  hache_crie='stand_MELEE+layer_gesture_MELEE_cheer_armL', hache_touche='stand_MELEE+a_flinch01')),
    'demoman': ('demo', [A + 'c_grenadelauncher/c_grenadelauncher', A + 'c_bottle/c_bottle', A + 'c_stickybomb_launcher/c_stickybomb_launcher'],
                base(tir='SECONDARY', saute='a_jumpfloat_SECONDARY', colle='stand_PRIMARY+AttackStand_PRIMARY')),
    'heavy': ('heavy', [A + 'c_minigun/c_minigun', None, A + 'c_sandwich/c_sandwich'],
              dict(base(melee='AttackStand_MELEE_R', touche='PRIMARY_flinch', saute='jumpfloat_PRIMARY', vise='stand_deployed_PRIMARY', mange='stand_MELEE+taunt04'),
                   tir='stand_deployed_PRIMARY+AttackStand_PRIMARY',
                   # ses poings sont son arme de mêlée : pour tenir un manche, il faut les poses des armes communes à toutes les classes
                   manche_repos='stand_MELEE_ALLCLASS', manche_court='run_MELEE_ALLCLASS@move_x=1', manche='stand_MELEE_ALLCLASS+attackStand_MELEE_ALLCLASS', manche_saute='jumpfloat_MELEE_ALLCLASS',
                   manche_touche='stand_MELEE_ALLCLASS+MELEE_ALLCLASS_flinch', manche_crie='stand_MELEE_ALLCLASS+gesture_MELEE_cheer')),
    'engineer': ('engineer', [A + 'c_shotgun/c_shotgun', A + 'c_wrench/c_wrench'],
                 base(saute='a_jumpfloat_PRIMARY', construit='stand_PDA+pda_fire')),
    'medic': ('medic', [A + 'c_syringegun/c_syringegun', A + 'c_bonesaw/c_bonesaw', A + 'c_medigun/c_medigun'],
              base(saute='jump_float_PRIMARY', soigne='stand_SECONDARY+AttackStand_SECONDARY')),
    'sniper': ('sniper', [A + 'c_sniperrifle/c_sniperrifle', A + 'c_machete/c_machete', A + 'urinejar'],
               base(saute='a_jumpfloat_PRIMARY', vise='stand_deployed_PRIMARY', lance='stand_ITEM1+item1_fire')),
    'spy': ('spy', [A + 'c_revolver/c_revolver', A + 'c_knife/c_knife'],
            base(tir='SECONDARY', saute='a_jumpfloat_SECONDARY', disparait='stand_PDA', crabe='crouch_PDA@body_pitch=90', crabe_court='crouch_walk_PDA@move_y=1;body_pitch=90')),
}
# Personnages officiels qui ne sont pas des classes : même squelette, moins d'animations. RACINE_TF doit alors contenir aussi models/bots, models/vsh...
def _bot(**plus):
    r = {'repos': 'stand_PRIMARY', 'vise': 'stand_deployed_PRIMARY', 'court': 'run_PRIMARY@move_x=1', 'tir': 'stand_deployed_PRIMARY+AttackStand_PRIMARY', 'touche': 'stand_PRIMARY+PRIMARY_flinch',
         'melee_repos': 'stand_MELEE', 'melee_court': 'run_MELEE@move_x=1', 'melee': 'stand_MELEE+AttackStand_MELEE_R', 'saute': 'jumpfloat_PRIMARY', 'sonne': 'stand_PRIMARY+primary_stun_middle', 'mort': 'primary_death_headshot',
         'crie': 'stand_PRIMARY+taunt02', 'victoire': 'stand_PRIMARY+taunt04', 'defaite': 'stand_LOSER', 'rire': 'stand_PRIMARY+taunt01'}
    r.update(plus)
    return r

ASSIS = 'taunt_vehicle_moped_start#60-140'
SPECIAUX = {
    'robot': ('models/bots/heavy_boss/bot_heavy_boss.mdl', _bot()),
    'hale': ('models/vsh/player/saxton_hale.mdl', {
        'repos': 'stand_MELEE', 'court': 'run_MELEE@move_x=1', 'melee_repos': 'stand_MELEE', 'melee_court': 'run_MELEE@move_x=1', 'melee': 'stand_MELEE+attackstand_melee_r', 'touche': 'stand_MELEE+a_flinch01',
        'saute': 'jump_float_MELEE', 'sonne': 'primary_stun_middle', 'mort': 'primary_death_headshot', 'crie': 'stand_MELEE+gesture_MELEE_cheer', 'rire': 'stand_MELEE+taunt_laugh', 'victoire': 'stand_MELEE+taunt_laugh', 'defaite': 'stand_LOSER'}),
    # Miss Pauling : modèle de fan de Crazyb2000 (Steam Workshop 297189835), mouvements du Scout sur son scooter officiel. Voir greffe.py.
    'pauling': ('models/player/hwm/misspauling.mdl', {
        'melee_repos': ASSIS + '!', 'melee_court': 'taunt_vehicle_moped_wheely#20-54!', 'melee': ASSIS + '|stand_MELEE+melee_swing!GP', 'touche': ASSIS + '|stand_MELEE+a_flinch01!GP',
        'sonne': ASSIS + '|primary_stun_middle!P', 'crie': ASSIS + '|stand_MELEE+gesture_MELEE_cheer!P', 'victoire': 'taunt_vehicle_moped_wheely#10-80!',
        'defaite': ASSIS + '|stand_LOSER!P', 'rire': ASSIS + '|taunt_laugh!P', 'pret': ASSIS + '|stand_MELEE+gesture_MELEE_go!DP'}, 'models/player/scout.mdl',
        {'taille': 1.4, 'os': 'prop_bone_5', 'neutre': 'taunt_vehicle_moped_start#60', 'assise': (3, 0, 0), 'pieds': (13.5, 3.5, 6), 'genoux': 0.12}),
    # Modèles de fans venus du Workshop de Source Filmmaker (racine = l'atelier : ses fichiers mélangés à ceux de TF2).
    # Les deux Pyros ont exactement le squelette officiel : pas d'animations ici, le jeu leur prête celles de la classe (clé « modele » des recettes).
    'costaud': ('models/player/buffpyro.mdl', None), # 216023500
    'pyrof': ('models/alaxe/tf2/actors/female_pyro.mdl', None), # 2858113067
    # 3618625017, en version torse nu, et cinq fois moins de triangles que l'original.
    'torse_nu': ('models/soldier_casual/soldier_casual_sfw.mdl', {
        'melee_repos': 'stand_MELEE', 'melee_court': 'run_MELEE@move_x=1', 'melee': 'stand_MELEE+Attack_Stand_MELEE', 'saute': 'a_jumpfloat_MELEE', 'touche': 'stand_MELEE+a_flinch01', 'sonne': 'stand_MELEE+primary_stun_middle',
        'crie': 'stand_MELEE+gesture_MELEE_cheer', 'rire': 'stand_MELEE+taunt_laugh', 'pret': 'selectionmenu_anim0l', 'victoire': 'competitive_winnerstate_idle#0-150', 'defaite': 'competitive_loserstate_idle#0-120'}, 'models/player/soldier.mdl'),
}
REGLAGES = { # en plus, pour convertir() : taille des textures, choix dans chaque groupe du corps, habillage BLU, allègement
    # costaud partage la texture officielle du Pyro : la laisser en 1024, sinon celle du Pyro rétrécit aussi
    'robot': {'cote_max': 512},
    'pyrof': {'cote_max': 512},
    'torse_nu': {'cote_max': 512, 'corps': [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0], 'bleu': 2, 'opaque': True,
                 'allege': {'nails': 0.45, 'teeth': 0.17, 'eyeball': 0.16, 'dogtags': 0.06, 'hand': 0.2, 'torso': 0.13, 'pants': 0.4}},
}
# Grimaces : chaque forme du jeu mélange des expressions officielles, dont le nom change d'une classe à l'autre.
PAUPIERES = {f'CloseLid{h}{c}': 1 for h in ('Up', 'Lo') for c in 'LR'}
def grimaces(rire='happyBig', sourire='happySmall', colere='mad', douleur='painBig', peur='scared', special='specialAction01', ah='AH', oo='OO', gentil=None):
    r = {'rire': {rire: 1}, 'sourire': {sourire: 1}, 'colere': {colere: 1}, 'douleur': {douleur: 1}, 'peur': {peur: 1}, 'special': {special: 1},
            'ah': {ah: 1}, 'oo': {oo: 1}, 'paupieres': PAUPIERES}
    if gentil: # un vrai sourire, les yeux ouverts : le sourire de combat du Heavy fronce les sourcils
        r['gentil'] = gentil
    return r

GRIMACES = {
    'scout': grimaces(), 'soldier': grimaces(), 'spy': grimaces(oo='WQ'), 'medic': grimaces(ah='openJaw', rire='evilSmile'), 'sniper': grimaces(ah='MouthWide'),
    'engineer': grimaces(ah='AH2'), 'demoman': grimaces('evilHappy', 'happy', douleur='pain', special='screamingUpper', ah='openJaw'),
    'heavy': grimaces('happybig02', 'happysmall02', gentil={'happy1': 1, 'CloseLidUpL': -0.3, 'CloseLidUpR': -0.3}, douleur='painbig', peur='upperSuprise1', special='actionfire02', ah='AIY', oo='WQU'), 'pyro': None,
    'hale': grimaces('happy1', douleur='painbig'),
    'pauling': {'rire': {'smilefull': 1, 'openjaw': 0.5, 'openupperlip': 0.7, 'cheekv': 0.6, 'raisebrowin': 0.3}, 'sourire': {'smilefull': 0.7, 'cheekv': 0.4, 'dimple': 0.3},
                'colere': {'frown': 1, 'innersquint': 0.6, 'compresslips': 0.7, 'wrinklenose': 0.3}, 'douleur': {'frown': 0.7, 'closelidup': 0.6, 'outersquint': 0.8, 'platysmus': 0.7, 'openlips': 0.6, 'wrinklenose': 0.5},
                'peur': {'raisebrowin': 1, 'browoutv': 0.7, 'openjaw': 0.4, 'platysmus': 0.4, 'closelidup': -0.2}, 'special': {'frown': 0.5, 'smilefull': 0.6, 'cheekv': 0.3},
                'ah': {'openjaw': 0.6, 'openlips': 0.4, 'openupperlip': 0.3}, 'oo': {'puckerlips': 0.8, 'funnellipup': 0.4, 'funnelliplo': 0.4, 'openjaw': 0.2}, 'paupieres': {'closelidup': 1, 'closelidlo': 0.4}},
}
OBJETS = {
    'roquette': 'weapons/w_models/w_rocket', 'grenade': 'weapons/w_models/w_grenade_grenadelauncher', 'bombe': 'weapons/w_models/w_stickybomb',
    'tourelle1': 'buildables/sentry1', 'tourelle2': 'buildables/sentry2', 'tourelle3': 'buildables/sentry3',
    'chantier1': 'buildables/sentry1_heavy', 'chantier2': 'buildables/sentry2_heavy', 'chantier3': 'buildables/sentry3_heavy', # modèles officiels de la construction
    'medikit': 'items/medkit_medium', 'munitions': 'items/ammopack_medium',
}
# Cosmétiques et accessoires des personnages loufoques et de leurs attaques (vue/silhouettes.gd, coeur/loufoques.gd).
# Leur nom dans le jeu est « dossier__fichier ».
LOUFOQUES = '''
player/items/sniper/straw_hat player/items/demo/demo_afro player/items/soldier/soldier_hood player/items/soldier/hwn_soldier_misc1
player/items/heavy/heavy_fairy_tutu player/items/heavy/heavy_fairy_wings player/items/heavy/heavy_fairy_tiara
player/items/engineer/drg_brainiac_hair player/items/engineer/hwn_engineer_hat player/items/all_class/xms_furcap_heavy player/items/all_class/sd_glasses_heavy
player/items/pyro/boot_hat player/items/pyro/traffic_cone player/items/medic/archimedes
items/medkit_large_bday items/target_duck props_2fort/telephone001 props_2fort/cow001_reference props_gameplay/orange_cone001
buildables/dispenser_light workshop/player/items/heavy/hw2013_heavy_robin/hw2013_heavy_robin workshop/player/items/scout/spr17_pocket_pauling/spr17_pocket_pauling weapons/w_models/w_cigarette_case player/items/pyro/mtp_bubble_wand player/items/pyro/skull_horns_b player/items/taunts/scooter/scooter props_spytech/tv001 props_spytech/siren001 props_spytech/wall_clock props_foliage/cactus01 props_farm/wooden_barrel props_farm/lamp002 props_2fort/weathervane001 props_2fort/metalbucket001 props_2fort/mop_and_bucket props_gameplay/barbell props_spytech/safe props_forest/kitchen_stove props_forest/dove props_mining/sign001
'''.split()
OBJETS.update({'__'.join(p.split('/')[-2:]): p for p in LOUFOQUES})
T = {'repos': 'aim_nat', 'tir': 'aim_nat+fire', 'eteinte': 'idle_off'}
ANIMS_OBJETS = {'props_forest__dove': {'vole': 'fly_cycle'}, 'tourelle1': T, 'tourelle2': T, 'tourelle3': T, 'chantier1': {'monte': 'build'}, 'chantier2': {'monte': 'upgrade'}, 'chantier3': {'monte': 'upgrade'}}


GRIMACES['torse_nu'] = GRIMACES['pauling'] # les mêmes muscles : les deux modèles viennent de la version détaillée des visages de Valve


def classe(args):
    racine, nom = args
    fichier, armes, anims = CLASSES[nom]
    r = {nom: t.convertir(racine, f'models/player/{fichier}.mdl', os.path.join(DEST, nom + '.glb'), 1024, None, anims, None, GRIMACES[nom])}
    for arme in armes:
        if arme:
            court = os.path.basename(arme)
            r[court] = t.convertir(racine, f'models/{arme}.mdl', os.path.join(DEST, court + '.glb'), 512)
    return r


def special(args):
    racine, nom = args
    fichier, anims, *donneur = SPECIAUX[nom]
    return {nom: t.convertir(racine, fichier, os.path.join(DEST, nom + '.glb'), anims=anims, formes=GRIMACES.get(nom), donneur=donneur[0] if donneur else None, monture=donneur[1] if len(donneur) > 1 else None, **REGLAGES.get(nom, {}))}


def objet(args):
    racine, nom = args
    return {nom: t.convertir(racine, f'models/{OBJETS[nom]}.mdl', os.path.join(DEST, nom + '.glb'), 512, None, ANIMS_OBJETS.get(nom))}


def main():
    racine, voulus = sys.argv[1], sys.argv[2:]
    os.makedirs(DEST, exist_ok=True)
    with ProcessPoolExecutor() as p:
        futurs = [p.submit(special, (racine, n)) for n in SPECIAUX if n in voulus or not voulus] + [p.submit(classe, (racine, n)) for n in CLASSES if not voulus or n in voulus] + [p.submit(objet, (racine, n)) for n in OBJETS if not voulus or n in voulus]
        for f in futurs:
            for nom, r in f.result().items():
                print(f"{nom:24} {r['triangles']:6} triangles {r['os']:3} os {len(r['animations']):3} anims {r['octets'] / 1e6:5.1f} Mo", '; '.join(j for j in r['journal'] if 'workshop' not in j))


if __name__ == '__main__':
    main()

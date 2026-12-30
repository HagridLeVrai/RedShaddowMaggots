"""Prête les mouvements officiels d'une classe à un modèle de fan qui n'en a pas.

Certains modèles du Steam Workshop ont le squelette de TF2 (bip_*), mais avec d'autres axes, d'autres
proportions et aucune animation. On compare les deux poses au repos pour savoir comment tourner chaque os,
puis on rejoue les séquences du donneur. Le modèle est mis à la taille de ses jambes à lui, ce qui laisse
les accessoires officiels (scooter...) à leur vraie taille.

Dans une recette de mouvement, en plus de « + » et « @ » :
  base|haut      le tronc, la tête et les bras jouent `haut`, le reste garde `base` (rire assis sur un scooter)
  nom#40-90      seulement ces images, raccordées pour tourner en boucle
  ...!  ou  !GP  mains et pieds restent où le donneur les pose (G et D : mains gauche et droite, P : pieds)
"""
import numpy as np
import tf2_vers_glb as t

COUCHE = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)  # Z en haut -> rangé couché, hauteur en Y, comme les classes de Valve
DEVANT = np.array([[0, 0, 1], [1, 0, 0], [0, 1, 0]], float)  # du modèle couché vers un modèle debout qui regarde vers X
MEMBRES = ['bip_hip', 'bip_knee', 'bip_upperArm', 'bip_lowerArm'] + [f'bip_{d}_{n}' for d in ('thumb', 'index', 'middle', 'ring', 'pinky') for n in (0, 1)]
SUITE = {'bip_hip': 'bip_knee', 'bip_knee': 'bip_foot', 'bip_upperArm': 'bip_lowerArm', 'bip_lowerArm': 'bip_hand'}
AJOUTS = ['prop_bone', 'prop_bone_1', 'prop_bone_2', 'prop_bone_3', 'prop_bone_4', 'prop_bone_5', 'prop_bone_6', 'weapon_bone', 'weapon_bone_L']


def unite(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def pivot(a, b):
    """Plus courte rotation qui amène la direction a sur la direction b (matrices, une par image)."""
    a, b = np.broadcast_arrays(unite(np.asarray(a, float)), unite(np.asarray(b, float)))
    q = np.concatenate([np.cross(a, b), 1 + (a * b).sum(-1, keepdims=True)], -1)
    return t.quat_mat(unite(q))


def repos(mdl):
    return [np.linalg.inv(np.vstack([b['lie'], [0, 0, 0, 1]])) for b in mdl.bones]


class Greffe:
    def __init__(self, mdl, donneur, monture=None):
        self.d, self.monture = donneur, monture
        gd, gm = repos(donneur), repos(mdl)
        nom = lambda m, n: m.index[n.lower()]
        jambe = lambda m, g: np.linalg.norm(g[nom(m, 'bip_hip_L')][:3, 3] - g[nom(m, 'bip_knee_L')][:3, 3]) + np.linalg.norm(g[nom(m, 'bip_knee_L')][:3, 3] - g[nom(m, 'bip_foot_L')][:3, 3])
        self.taille = e = jambe(donneur, gd) / jambe(mdl, gm)
        for g in gm:  # même façon de ranger le modèle que Valve, à la taille du donneur
            g[:3, :3], g[:3, 3] = COUCHE @ g[:3, :3], COUCHE @ g[:3, 3] * e
        for b, g in zip(mdl.bones, gm):
            b['regle'] = None
            m = g if b['parent'] < 0 else np.linalg.inv(gm[b['parent']]) @ g
            b['pos'], b['quat'] = m[:3, 3], t.mat_quat(m[:3, :3])
            b['lie_neuf'] = np.linalg.inv(g)[:3]
        # Rotation constante entre l'os du donneur et le nôtre
        self.lien, vers = {}, {}
        bout = 'pinky' if 'bip_pinky_0_l' in mdl.index else 'middle'  # certains modèles n'ont que trois doigts
        for c in 'LR':
            h = lambda m, g, n: g[nom(m, f'bip_{n}_0_{c}')][:3, 3] - g[nom(m, f'bip_hand_{c}')][:3, 3]
            repere = lambda m, g: self._repere(h(m, g, 'middle'), h(m, g, 'index') - h(m, g, bout))
            vers[c] = repere(donneur, gd) @ repere(mdl, gm).T
        for k, b in enumerate(mdl.bones):
            i = donneur.index.get(b['nom'].lower())
            if i is None:
                continue
            tour, court, c = np.eye(3), b['nom'][:-2], b['nom'][-1]
            court = {m.lower(): m for m in MEMBRES}.get(court.lower(), court)
            suite = SUITE.get(court) or (court[:-1] + str(int(court[-1]) + 1) if court in MEMBRES else '')
            if court == 'bip_hand':
                tour = vers[c]
            elif court in MEMBRES and f'{suite}_{c}'.lower() in mdl.index:
                de = lambda m, g, j: g[nom(m, f'{suite}_{c}')][:3, 3] - g[j][:3, 3]
                avant = vers[c] if court not in SUITE else np.eye(3)
                tour = pivot(avant @ de(mdl, gm, k), de(donneur, gd, i)) @ avant
            elif court[4:-2] in ('thumb', 'index', 'middle', 'ring', 'pinky') and c + court[4:-2] in self.__dict__.get('tour_avant', {}):  # dernière phalange : suit la précédente
                tour = self.tour_avant[c + court[4:-2]]
            if court[4:-2] in ('thumb', 'index', 'middle', 'ring', 'pinky'):
                self.__dict__.setdefault('tour_avant', {})[c + court[4:-2]] = tour
            self.lien[k] = (i, gd[i][:3, :3].T @ tour @ gm[k][:3, :3])
        # Os du donneur qui portent les accessoires : on les ajoute tels quels
        self.ajouts = {}
        for n in AJOUTS:
            i = donneur.index.get(n.lower())
            if i is None or n.lower() in mdl.index:
                continue
            mere = mdl.index[donneur.bones[donneur.bones[i]['parent']]['nom'].lower()]
            g = gd[i].copy()
            m = np.linalg.inv(gm[mere]) @ g
            mdl.index[n.lower()] = len(mdl.bones)
            self.ajouts[len(mdl.bones)] = i
            mdl.bones.append({'nom': n, 'parent': mere, 'pos': m[:3, 3], 'quat': t.mat_quat(m[:3, :3]), 'lie': np.linalg.inv(g)[:3], 'lie_neuf': np.linalg.inv(g)[:3], 'regle': None, 'drapeaux': 0})
            gm.append(g)
        self.mdl = mdl
        self.droit = {k: gm[k][:3, :3] for k in range(len(gm))}
        self.membre = {mdl.index[f'{a}_{c}'.lower()]: gm[mdl.index[f'{b}_{c}'.lower()]][:3, 3] - gm[mdl.index[f'{a}_{c}'.lower()]][:3, 3] for a, b in SUITE.items() for c in 'LR'}

    @staticmethod
    def _cadre(x, z):
        """Repère dont le premier axe suit x et le deuxième reste le plus près possible de z."""
        x = unite(x)
        z = unite(z - (z * x).sum(-1, keepdims=True) * x)
        return np.stack([x, z, np.cross(x, z)], -1)

    @staticmethod
    def _repere(a, b):
        x = unite(a)
        z = unite(np.cross(x, b))
        return np.stack([x, np.cross(z, x), z], 1)

    def _monde(self, piste):
        gr, gp = [], []
        for k, b in enumerate(self.d.bones):
            r, p = t.quat_mat(piste['rot'][k]), piste['pos'][k]
            if b['parent'] >= 0:
                r, p = gr[b['parent']] @ r, gp[b['parent']] + np.einsum('nij,nj->ni', gr[b['parent']], p)
            gr.append(r); gp.append(p)
        return gr, gp

    def rejouer(self, piste, tenir='', appui=None):
        """Piste du donneur -> piste du modèle. `appui` : la pose où les membres tenus se posent, si ce n'est pas la même. `tenir` : les membres (G, D, P) qui restent là où le donneur les met (guidon, plancher)."""
        d, m, n = self.d, self.mdl, piste['n']
        gr, gp = self._monde(piste)
        ar, ap = self._monde(appui) if appui else (gr, list(gp))  # où les mains et les pieds s'appuient
        R, P = [None] * len(m.bones), [None] * len(m.bones)

        def calculer(depuis=0):
            for k in range(depuis, len(m.bones)):
                b = m.bones[k]
                if k in self.ajouts and m.bones[k]['nom'].startswith('prop'):
                    R[k], P[k] = gr[self.ajouts[k]], gp[self.ajouts[k]]
                    continue
                if k in fixes:
                    R[k] = fixes[k]
                elif k in self.lien:
                    i, c = self.lien[k]
                    R[k] = gr[i] @ c
                elif k in self.ajouts:
                    R[k] = gr[self.ajouts[k]]
                else:
                    R[k] = R[b['parent']] @ t.quat_mat(b['quat'])
                P[k] = gp[self.lien[k][0]] if b['parent'] < 0 else P[b['parent']] + R[b['parent']] @ b['pos']
        fixes, sol = {}, None
        if self.monture:  # tout ce qui touche la monture grandit avec elle
            e, x = self.monture['taille'], d.index[self.monture['os']]
            sol = gr[x] @ self.neutre.T
            for i, b in enumerate(d.bones):
                if b['nom'].startswith('prop_bone'):
                    gp[i] = gp[i] * e
            decale = gp[d.index['bip_pelvis']] * (e - 1) + sol @ np.array(self.monture['assise'], float)
            for i, b in enumerate(d.bones):
                if not b['nom'].startswith('prop_bone'):
                    gp[i] = gp[i] + decale
        calculer()
        for haut, milieu, bout, paume in (('bip_upperArm', 'bip_lowerArm', 'bip_hand', 'bip_middle_0'), ('bip_hip', 'bip_knee', 'bip_foot', None)):
            for c in 'LR':
                if (('G' if c == 'L' else 'D') if paume else 'P') not in tenir:
                    continue
                a, b, f = (m.index[f'{x}_{c}'.lower()] for x in (haut, milieu, bout))
                ia, ib, jf = (d.index[f'{x}_{c}'.lower()] for x in (haut, milieu, bout))
                grand = self.monture['taille'] if self.monture else 1
                but, coude = ap[jf] * grand, ap[ib] - ap[ia]
                if paume:  # la paume serre le guidon, pas le poignet
                    x, y = m.index[f'{paume}_{c}'.lower()], d.index[f'{paume}_{c}'.lower()]
                    for k in range(f, len(m.bones)):  # la main et ses doigts
                        if k in self.lien and (k == f or m.bones[k]['parent'] in fixes and m.bones[k]['parent'] >= f):
                            fixes[k] = ar[self.lien[k][0]] @ self.lien[k][1]
                    but = but + (ap[y] - ap[jf]) * 0.8 * grand - fixes[f] @ m.bones[x]['pos'] * 0.8
                elif self.monture:  # pieds à plat sur le plancher, genoux serrés
                    cote = 1 if c == 'L' else -1
                    px, py, pz = self.monture['pieds']
                    y = d.index[self.monture['os']]
                    but = gp[y] + sol @ np.array([px, cote * py, pz], float)
                    coude = sol @ np.array([1, cote * self.monture['genoux'], 1.0])
                    fixes[f] = sol @ DEVANT @ self.droit[f]
                l1, l2 = np.linalg.norm(m.bones[b]['pos']), np.linalg.norm(m.bones[f]['pos'])
                v = but - P[a]
                dist = np.clip(np.linalg.norm(v, axis=1), abs(l1 - l2) + 0.1, (l1 + l2) * 0.995)[:, None]
                self.manque = max(getattr(self, 'manque', 0), (np.linalg.norm(v, axis=1) - (l1 + l2)).max())
                axe = unite(v)
                cote = unite(coude - (coude * axe).sum(1, keepdims=True) * axe)
                x = (l1 ** 2 - l2 ** 2 + dist ** 2) / (2 * dist)
                joint = P[a] + axe * x + cote * np.sqrt(np.maximum(l1 ** 2 - x ** 2, 0))
                if self.monture and not paume:  # le genou plie dans son plan, sans tordre la cuisse
                    fin, plan = P[a] + axe * dist, np.cross(cote, axe)
                    for k, v in ((a, joint - P[a]), (b, fin - joint)):
                        fixes[k] = self._cadre(v, plan) @ self._cadre(self.membre[k], np.array([1.0, 0, 0])).T @ self.droit[k]
                else:
                    fixes[a] = pivot(P[b] - P[a], joint - P[a]) @ R[a]
                    fixes[b] = pivot(P[f] - P[b], P[a] + axe * dist - joint) @ R[b]
        calculer()
        sortie = {'n': n, 'ips': piste['ips'], 'boucle': piste['boucle'], 'pos': {}, 'rot': {}}
        for k, b in enumerate(m.bones):
            if b['parent'] < 0:
                r, p = R[k], P[k]
            else:
                inv = np.swapaxes(R[b['parent']], 1, 2)
                r, p = inv @ R[k], np.einsum('nij,nj->ni', inv, P[k] - P[b['parent']])
            sortie['rot'][k], sortie['pos'][k] = np.array([t.mat_quat(x) for x in r]), p
        return sortie


def boucler(piste, a, b, fondu=10):
    """Garde les images a à b et fond les dernières dans celles qui précèdent a : la boucle ne saute pas."""
    fondu = min(fondu, a, (b - a) // 2)
    w = np.concatenate([np.zeros(b - a + 1 - fondu), np.linspace(0, 1, fondu + 1)[1:]])[:, None]
    avant = np.clip(np.arange(a, b + 1) - (b - a), 0, None)
    r = dict(piste, n=b - a + 1, boucle=True, pos={}, rot={})
    for k in piste['pos']:
        r['pos'][k] = piste['pos'][k][a:b + 1] * (1 - w) + piste['pos'][k][avant] * w
        r['rot'][k] = t.fondre(piste['rot'][k][a:b + 1], piste['rot'][k][avant], w)
    return r


def monter(donneur, biblio, recette, journal, greffe):
    if greffe.monture and not hasattr(greffe, 'neutre'):  # la monture à l'arrêt : sert à savoir de combien elle se cabre
        nom, image = greffe.monture['neutre'].split('#')
        p = t.composer(donneur, biblio, nom, journal)
        k, greffe.neutre = donneur.index[greffe.monture['os']], np.eye(3)
        while k >= 0:
            greffe.neutre, k = t.quat_mat(p['rot'][k][int(image)]) @ greffe.neutre, donneur.bones[k]['parent']
    recette, _, tenir = recette.partition('!')
    tenir = tenir or ('GDP' if _ else '')
    pistes = []
    for morceau in recette.split('|'):
        morceau, _, images = morceau.partition('#')
        p = t.composer(donneur, biblio, morceau, journal)
        if p is None:
            return None
        pistes.append(boucler(p, *(int(x) for x in images.split('-'))) if images else p)
    p, appui = pistes[0], None
    if len(pistes) > 1:
        bas, haut = pistes
        p = dict(haut, pos={}, rot={})
        quand = np.arange(haut['n']) % bas['n']
        appui = {x: {k: v[quand] for k, v in bas[x].items()} for x in ('pos', 'rot')}
        tronc = {donneur.index['bip_spine_0']}
        for k, b in enumerate(donneur.bones):
            if b['parent'] in tronc:
                tronc.add(k)
        for k in haut['pos']:
            for x in ('pos', 'rot'):
                p[x][k] = haut[x][k] if k in tronc else bas[x][k][quand]
        k = donneur.index['bip_spine_0']  # le dos garde l'inclinaison de la séquence du haut, même si le bassin est assis en arrière
        assise, debout = (t.quat_mat(x['rot'][donneur.bones[k]['parent']]) for x in (p, haut))
        p['rot'][k] = np.array([t.mat_quat(m) for m in np.swapaxes(assise, 1, 2) @ debout @ t.quat_mat(haut['rot'][k])])
    return greffe.rejouer(p, tenir, appui)


def completer(melange, noms):
    """Expressions façon Source Filmmaker : ajoute à un mélange de muscles les retouches prévues par l'auteur quand plusieurs jouent ensemble."""
    noms = set(noms)
    dose = {k.lower(): v for k, v in melange.items()}
    sortie = {}
    for n in noms:
        double = n[-1] in 'lr' and n[:-1] + 'l' in noms and n[:-1] + 'r' in noms
        parts = (n[:-1] if double else n).replace('-', '_').split('_')
        v = 1.0
        for p in parts:
            v *= dose.get(p, dose.get(p + n[-1], 0.0) if double else 0.0)
        if v:
            sortie[n] = v
    return sortie

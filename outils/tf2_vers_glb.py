#!/usr/bin/env python3
"""Convertit un modèle Source (TF2, .mdl version 44 à 49) en .glb lisible par Godot.

Écrit pour ce projet, sans dépendance à part numpy et Pillow. Les fichiers de Valve sont lus tels
quels : ni la forme, ni les textures, ni les mouvements ne sont retouchés. Seuls l'unité
(1 unité Source = 2,2 cm, pour des mercenaires d environ 1,80 m) et les axes (Z en haut vers Y en haut) changent.

  tf2_vers_glb.py RACINE models/player/soldier.mdl --lister
  tf2_vers_glb.py RACINE models/player/soldier.mdl -o soldier.glb --anims "repos=stand_PRIMARY,court=run_PRIMARY"
  options : --texture 1024, --corps 0,1,0 (choix des bodygroups)
À côté du .glb : textures/ et une fiche .json (réglages des matières et textures de l'équipe BLU).
RACINE est le dossier extrait qui contient models/ et materials/.
"""
import argparse, io, json, math, os, re, struct, subprocess, sys, tempfile
import numpy as np
from PIL import Image

ECHELLE = 0.022
AXES = np.array([[0, 1, 0], [0, 0, 1], [1, 0, 0]], float)  # x avant -> z, y gauche -> x, z haut -> y


# --- Petits calculs -----------------------------------------------------------------------------

def quat_mul(a, b):
    ax, ay, az, aw = np.moveaxis(np.asarray(a, float), -1, 0)
    bx, by, bz, bw = np.moveaxis(np.asarray(b, float), -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


def quat_mat(q):
    q = np.asarray(q, float)
    q = q / np.linalg.norm(q, axis=-1, keepdims=True)
    x, y, z, w = np.moveaxis(q, -1, 0)
    return np.stack([np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1),
                     np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
                     np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)], -2)


def mat_quat(m):
    t = np.trace(m)
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return np.array([(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4])
    i = int(np.argmax(np.diag(m)))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = math.sqrt(max(1e-12, 1 + m[i, i] - m[j, j] - m[k, k])) * 2
    q = np.zeros(4)
    q[i], q[j], q[k], q[3] = s / 4, (m[j, i] + m[i, j]) / s, (m[k, i] + m[i, k]) / s, (m[k, j] - m[j, k]) / s
    return q


def euler_quat(e):
    """Angles Source en radians (roulis x, tangage y, lacet z)."""
    e = np.asarray(e, float) * 0.5
    (sr, sp, sy), (cr, cp, cy) = np.moveaxis(np.sin(e), -1, 0), np.moveaxis(np.cos(e), -1, 0)
    return np.stack([sr * cp * cy - cr * sp * sy, cr * sp * cy + sr * cp * sy,
                     cr * cp * sy - sr * sp * cy, cr * cp * cy + sr * sp * sy], -1)


# --- Lecture du .mdl ----------------------------------------------------------------------------

class Mdl:
    def __init__(self, chemin):
        self.d = d = open(chemin, 'rb').read()
        self.chemin = chemin
        if d[:4] != b'IDST':
            raise SystemExit(f'{chemin} : pas un modèle Source')
        self.version = self.i(4)
        n = lambda o: (self.i(o), self.i(o + 4))
        self.bones = [self._bone(n(156)[1] + 216 * k) for k in range(self.i(156))]
        self.index = {b['nom'].lower(): k for k, b in enumerate(self.bones)}
        nb, o = n(180)
        self.anims = [self._anim(o + 100 * k) for k in range(nb)]
        nb, o = n(188)
        self.seqs = [self._seq(o + 212 * k) for k in range(nb)]
        nb, o = n(204)
        self.textures = [self.s(o + 64 * k + self.i(o + 64 * k)) for k in range(nb)]
        nb, o = n(212)
        self.dossiers = [self.s(self.i(o + 4 * k)).replace('\\', '/') for k in range(nb)]
        refs, familles, o = self.i(220), self.i(224), self.i(228)
        self.peaux = [list(struct.unpack_from(f'<{refs}h', d, o + 2 * refs * k)) for k in range(familles)]
        nb, o = n(232)
        self.corps = [self._corps(o + 16 * k) for k in range(nb)]
        nb, o = n(300)
        self.params = [(self.s(o + 20 * k + self.i(o + 20 * k)), self.f(o + 20 * k + 8, 2)) for k in range(nb)]
        nb, o = n(336)
        self.inclus = [self.s(o + 8 * k + self.i(o + 8 * k + 4)).replace('\\', '/') for k in range(nb)]
        nb, o = n(240)
        self.attaches = []
        for k in range(nb):
            p = o + 92 * k
            self.attaches.append({'nom': self.s(p + self.i(p)), 'os': self.i(p + 8), 'm': np.array(self.f(p + 12, 12)).reshape(3, 4)})
        self.blocs = [(self.i(self.i(356) + 8 * k), self.i(self.i(356) + 8 * k + 4)) for k in range(self.i(352))]
        self.nom_ani = self.s(self.i(348)) if self.i(352) else ''
        self._ani = None
        nb, o = n(260)
        self.expressions = [self.s(o + 4 * k + self.i(o + 4 * k)) for k in range(nb)]

    def i(self, o): return struct.unpack_from('<i', self.d, o)[0]
    def f(self, o, n): return struct.unpack_from(f'<{n}f', self.d, o)
    def s(self, o):
        return self.d[o:self.d.index(b'\0', o)].decode('latin1')

    def _bone(self, o):
        b = {'nom': self.s(o + self.i(o)), 'parent': self.i(o + 4), 'pos': np.array(self.f(o + 32, 3)), 'quat': np.array(self.f(o + 44, 4)),
             'rot': np.array(self.f(o + 60, 3)), 'epos': np.array(self.f(o + 72, 3)), 'erot': np.array(self.f(o + 84, 3)),
             'lie': np.array(self.f(o + 96, 12)).reshape(3, 4), 'drapeaux': self.i(o + 160), 'regle': None}
        if self.i(o + 164) == 2 and self.i(o + 168):  # os d'appoint, piloté par un autre os
            p = o + self.i(o + 168)
            controle, nombre, t = self.i(p), self.i(p + 4), p + self.i(p + 8)
            b['regle'] = (controle, [(self.f(t + 48 * k, 1)[0], np.array(self.f(t + 48 * k + 4, 4)), np.array(self.f(t + 48 * k + 20, 3)),
                                      np.array(self.f(t + 48 * k + 32, 4))) for k in range(nombre)])
        return b

    def _anim(self, o):
        return {'o': o, 'nom': self.s(o + self.i(o + 4)), 'ips': self.f(o + 8, 1)[0], 'drapeaux': self.i(o + 12), 'images': self.i(o + 16),
                'bloc': self.i(o + 52), 'debut': self.i(o + 56), 'sections': self.i(o + 80), 'par_section': self.i(o + 84)}

    def _seq(self, o):
        larg, haut = self.i(o + 68), self.i(o + 72)
        t = o + self.i(o + 60)
        poids = o + self.i(o + 156)
        couches = o + self.i(o + 152)
        return {'nom': self.s(o + self.i(o + 4)), 'activite': self.s(o + self.i(o + 8)), 'drapeaux': self.i(o + 12), 'grille': (larg, haut),
                'anims': list(struct.unpack_from(f'<{larg * haut}h', self.d, t)), 'params': (self.i(o + 76), self.i(o + 80)),
                'debut': self.f(o + 84, 2), 'fin': self.f(o + 92, 2),
                'poids': np.array(self.f(poids, len(self.bones))) if self.i(o + 156) else np.ones(len(self.bones)),
                'couches': [struct.unpack_from('<hhi4f', self.d, couches + 24 * k) for k in range(self.i(o + 148))]}

    def _corps(self, o):
        nb, m = self.i(o + 4), o + self.i(o + 12)
        return {'nom': self.s(o + self.i(o)), 'modeles': [self._modele(m + 148 * k) for k in range(nb)]}

    def _modele(self, o):
        maillages, m = [], o + self.i(o + 76)
        for k in range(self.i(o + 72)):
            p = m + 116 * k
            maillages.append({'matiere': self.i(p), 'nb': self.i(p + 8), 'decalage': self.i(p + 12), 'oeil': self.i(p + 24) == 1, 'num': self.i(p + 28),
                              'flex': (self.i(p + 16), p + self.i(p + 20))})
        yeux, e = [], o + self.i(o + 104)
        for k in range(self.i(o + 100)):
            p = e + 172 * k
            yeux.append({'os': self.i(p + 4), 'centre': np.array(self.f(p + 8, 3)), 'z': self.f(p + 20, 1)[0], 'rayon': self.f(p + 24, 1)[0],
                         'haut': np.array(self.f(p + 28, 3)), 'avant': np.array(self.f(p + 40, 3)), 'iris': self.f(p + 60, 1)[0]})
        return {'nom': self.d[o:o + 64].split(b'\0')[0].decode('latin1'), 'maillages': maillages, 'nb': self.i(o + 80),
                'premier': self.i(o + 84) // 48, 'yeux': yeux}

    def deformations(self, maillage):
        """Expressions officielles du visage : {nom: (déplacements[n,3], normales[n,3])} pour un maillage."""
        r, (nb, o) = {}, maillage['flex']
        for k in range(nb):
            p = o + 60 * k
            nv, v, paire, pas = self.i(p + 20), p + self.i(p + 24), self.i(p + 28), 18 if self.d[p + 32] == 1 else 16
            a = np.frombuffer(self.d, np.dtype({'names': ['i', 'cote', 'd', 'n'], 'formats': ['<u2', 'u1', ('<f2', 3), ('<f2', 3)],
                                                'offsets': [0, 3, 4, 10], 'itemsize': pas}), nv, v)
            for numero, part in ((self.i(p), 1 - a['cote'] / 255.0), (paire, a['cote'] / 255.0)) if paire else ((self.i(p), np.ones(nv)),):
                dep, nor = r.setdefault(self.expressions[numero].lower(), (np.zeros((maillage['nb'], 3)), np.zeros((maillage['nb'], 3))))
                dep[a['i']] += a['d'].astype(float) * part[:, None]
                nor[a['i']] += a['n'].astype(float) * part[:, None]
        return r

    # Mouvements ---------------------------------------------------------------------------------
    def _donnees(self, bloc):
        if bloc == 0:
            return self.d, 0
        if self._ani is None:
            c = self.chemin[:-4] + '.ani'
            if not os.path.exists(c):
                raise FileNotFoundError(f'mouvements rangés dans {os.path.basename(c)}, absent')
            self._ani = open(c, 'rb').read()
        return self._ani, self.blocs[bloc][0]

    def images(self, a):
        """Rend {os: (positions[n,3], quats[n,4])} et l'ensemble des os vraiment animés."""
        n = max(1, a['images'])
        pos, rot, vus = {}, {}, set()
        delta = bool(a['drapeaux'] & 4)
        for k, b in enumerate(self.bones):
            pos[k] = np.tile(np.zeros(3) if delta else b['pos'], (n, 1))
            rot[k] = np.tile(np.array([0, 0, 0, 1.0]) if delta else b['quat'], (n, 1))
        if a['drapeaux'] & 0x20:
            return pos, rot, vus
        if a['sections'] and a['par_section']:
            pas = a['par_section']
            table = a['o'] + a['sections']
            morceaux = []
            for s in range(n // pas + 2):
                debut = s * pas
                if debut >= n:
                    break
                bloc, deb = self.i(table + 8 * s), self.i(table + 8 * s + 4)
                morceaux.append((debut, min(pas, n - debut), bloc, deb))
            premier = self.i(table + 4)
            for debut, combien, bloc, deb in morceaux:
                d, base = self._donnees(bloc)
                o = base + deb if bloc else a['o'] + a['debut'] + deb - premier
                self._bloc(d, o, combien, debut, delta, pos, rot, vus)
        else:
            d, base = self._donnees(a['bloc'])
            self._bloc(d, base + a['debut'] if a['bloc'] else a['o'] + a['debut'], n, 0, delta, pos, rot, vus)
        return pos, rot, vus

    def _bloc(self, d, o, n, debut, delta, pos, rot, vus):
        while True:
            k, dr, suite = struct.unpack_from('<BBh', d, o)
            if k == 255:
                return
            b = self.bones[k]
            p = o + 4
            z = slice(debut, debut + n)
            vus.add(k)
            if dr & 0x02:
                rot[k][z] = self._quat48(d, p); p += 6
            elif dr & 0x20:
                rot[k][z] = self._quat64(d, p); p += 8
            elif dr & 0x08:
                rot[k][z] = euler_quat(self._courbes(d, p, n) * b['erot'] + (0 if dr & 0x10 else b['rot'])); p += 6
            elif dr & 0x10:
                rot[k][z] = [0, 0, 0, 1]
            if dr & 0x01:
                pos[k][z] = np.frombuffer(d, '<f2', 3, p).astype(float)
            elif dr & 0x04:
                pos[k][z] = self._courbes(d, p, n) * b['epos'] + (0 if dr & 0x10 else b['pos'])
            elif dr & 0x10:
                pos[k][z] = 0
            if not suite:
                return
            o += suite

    def _courbes(self, d, p, n):
        r = np.zeros((n, 3))
        for axe, dec in enumerate(struct.unpack_from('<3h', d, p)):
            if dec <= 0:
                continue
            q, f = p + dec, 0
            while f < n:
                valides, total = d[q], d[q + 1]
                if total == 0:
                    break
                v = np.frombuffer(d, '<i2', valides, q + 2)
                bout = min(total, n - f)
                r[f:f + min(valides, bout), axe] = v[:bout]
                if bout > valides:
                    r[f + valides:f + bout, axe] = v[-1] if valides else 0
                f += total
                q += 2 + 2 * valides
        return r

    @staticmethod
    def _quat48(d, p):
        x, y, z = struct.unpack_from('<3H', d, p)
        v = [(x - 32768) / 32768, (y - 32768) / 32768, ((z & 0x7fff) - 16384) / 16384]
        w = math.sqrt(max(0, 1 - sum(c * c for c in v)))
        return v + [-w if z >> 15 else w]

    @staticmethod
    def _quat64(d, p):
        e = struct.unpack_from('<Q', d, p)[0]
        v = [((e >> (21 * k) & 0x1fffff) - 1048576) / 1048576.5 for k in range(3)]
        w = math.sqrt(max(0, 1 - sum(c * c for c in v)))
        return v + [-w if e >> 63 else w]


# --- Sommets et triangles -----------------------------------------------------------------------

def lire_vvd(chemin):
    d = open(chemin, 'rb').read()
    lods, = struct.unpack_from('<i', d, 12)
    total = struct.unpack_from('<8i', d, 16)[0]
    nb_fix, o_fix, o_som = struct.unpack_from('<3i', d, 48)
    t = np.dtype([('poids', '<f4', 3), ('os', 'u1', 3), ('nb', 'u1'), ('pos', '<f4', 3), ('nor', '<f4', 3), ('uv', '<f4', 2)])
    if not nb_fix:
        return np.frombuffer(d, t, total, o_som)
    brut = np.frombuffer(d, t, (len(d) - o_som) // t.itemsize if total == 0 else total, o_som)
    parts = [struct.unpack_from('<3i', d, o_fix + 12 * k) for k in range(nb_fix)]
    return np.concatenate([brut[s:s + n] for _, s, n in parts])  # niveau de détail 0 = tous les morceaux


def lire_vtx(chemin):
    try:
        return _lire_vtx(chemin, 25)
    except (ValueError, IndexError, struct.error):
        return _lire_vtx(chemin, 33)  # fichiers compilés pour Source Filmmaker : deux nombres de plus par groupe


def _lire_vtx(chemin, groupe):
    """Rend [corps][modèle][maillage] -> indices de triangles dans les sommets du maillage (détail maximal)."""
    d = open(chemin, 'rb').read()
    i = lambda o: struct.unpack_from('<i', d, o)[0]
    sortie, c0 = [], i(32)
    for c in range(i(28)):
        pc = c0 + 8 * c
        modeles = []
        for m in range(i(pc)):
            pm = pc + i(pc + 4) + 8 * m
            maillages = []
            if i(pm):
                pl = pm + i(pm + 4)
                for x in range(i(pl)):
                    px = pl + i(pl + 4) + 9 * x
                    tri = [np.zeros(0, np.int64)]
                    for g in range(i(px)):
                        pg = px + i(px + 4) + groupe * g
                        nv, ov, ni, oi = struct.unpack_from('<4i', d, pg)
                        ind = np.frombuffer(d, '<u2', ni, pg + oi)
                        som = np.frombuffer(d, np.dtype([('p', 'u1', 4), ('v', '<u2'), ('b', 'u1', 3)]), nv, pg + ov)['v']
                        tri.append(som[ind].astype(np.int64))
                    maillages.append(np.concatenate(tri))
            modeles.append(maillages)
        sortie.append(modeles)
    return sortie


# --- Textures et matières -----------------------------------------------------------------------

def lire_vtf(chemin):
    d = open(chemin, 'rb').read()
    entete = struct.unpack_from('<I', d, 12)[0]
    l, h = struct.unpack_from('<HH', d, 16)
    images = struct.unpack_from('<H', d, 24)[0]
    fmt, mips = struct.unpack_from('<iB', d, 52)
    taille = {0: lambda a, b: a * b * 4, 1: lambda a, b: a * b * 4, 2: lambda a, b: a * b * 3, 3: lambda a, b: a * b * 3, 5: lambda a, b: a * b,
              6: lambda a, b: a * b * 2, 11: lambda a, b: a * b * 4, 12: lambda a, b: a * b * 4, 16: lambda a, b: a * b * 4,
              13: lambda a, b: max(1, (a + 3) // 4) * max(1, (b + 3) // 4) * 8, 20: lambda a, b: max(1, (a + 3) // 4) * max(1, (b + 3) // 4) * 8,
              14: lambda a, b: max(1, (a + 3) // 4) * max(1, (b + 3) // 4) * 16, 15: lambda a, b: max(1, (a + 3) // 4) * max(1, (b + 3) // 4) * 16,
              24: lambda a, b: a * b * 8}
    if fmt not in taille:
        raise ValueError(f'{chemin} : format de texture {fmt} non géré')
    n = taille[fmt](l, h)
    brut = d[len(d) - n * max(1, images):][:n]  # l'image la plus grande est à la fin du fichier
    if fmt in (13, 20):
        return Image.frombytes('RGBA', (l, h), brut, 'bcn', 1)
    if fmt == 14:
        return Image.frombytes('RGBA', (l, h), brut, 'bcn', 2)
    if fmt == 15:
        return Image.frombytes('RGBA', (l, h), brut, 'bcn', 3)
    if fmt == 5:
        return Image.frombytes('L', (l, h), brut).convert('RGBA')
    if fmt == 6:
        return Image.frombytes('LA', (l, h), brut).convert('RGBA')
    if fmt == 24:
        a = np.frombuffer(brut, '<f2').reshape(h, l, 4)
        return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA')
    a = np.frombuffer(brut, np.uint8).reshape(h, l, -1)
    ordre = {0: [0, 1, 2, 3], 1: [3, 2, 1, 0], 2: [0, 1, 2], 3: [2, 1, 0], 11: [1, 2, 3, 0], 12: [2, 1, 0, 3], 16: [2, 1, 0]}[fmt]
    return Image.fromarray(np.ascontiguousarray(a[:, :, ordre])).convert('RGBA')


def trouver(racine, chemin):
    """Les chemins de Source ignorent la casse, pas Linux."""
    ici = racine
    for part in chemin.replace('\\', '/').lower().split('/'):
        if not part:
            continue
        p = os.path.join(ici, part)
        if not os.path.exists(p):
            suite = [x for x in (os.listdir(ici) if os.path.isdir(ici) else []) if x.lower() == part]
            if not suite:
                return None
            p = os.path.join(ici, suite[0])
        ici = p
    return ici


def lire_vmt(racine, chemin, profondeur=0):
    p = trouver(racine, chemin)
    if not p:
        return None
    t = open(p, encoding='latin1').read()
    t = re.sub(r'//[^\n]*', '', t)
    r = {'shader': (re.findall(r'^\s*"?([\w$]+)"?', t) or ['?'])[0].lower()}
    for c, v1, v2 in re.findall(r'"?([$%\w]+)"?[ \t]+(?:"([^"\n]*)"|([^\s"{}]+))', t):
        r.setdefault(c.lower(), (v1 or v2).strip())
    if r['shader'] == 'patch' and 'include' in r and profondeur < 4:
        base = lire_vmt(racine, r['include'], profondeur + 1) or {}
        base.update({k: v for k, v in r.items() if k not in ('shader', 'include')})
        return base
    return r


def reduire(im, cote):
    """Réduit une image. Le canal alpha de TF2 sert souvent de masque : les couleurs qu'il cache doivent rester intactes."""
    if max(im.size) <= cote:
        return im
    if im.mode != 'RGBA':
        im.thumbnail((cote, cote), Image.LANCZOS)
        return im
    rvb, a = im.convert('RGB'), im.getchannel('A')
    rvb.thumbnail((cote, cote), Image.LANCZOS)
    r = rvb.convert('RGBA')
    r.putalpha(a.resize(rvb.size, Image.LANCZOS))
    return r


def teindre(im, couleur, masque, remplace):
    """Peinture d'origine d'un objet de TF2 ($colortint_base), mélangée comme le fait le jeu officiel."""
    a = np.asarray(im.convert('RGBA'), np.float32) / 255
    lin, t = a[..., :3] ** 2.2, np.asarray(couleur, np.float32) ** 2.2
    peint = lin * t * (1 - remplace) + t * remplace
    part = a[..., 3:] if masque else 1.0
    r = (lin + (peint - lin) * part) ** (1 / 2.2)
    return Image.fromarray(np.dstack([(np.clip(r, 0, 1) * 255 + 0.5).astype(np.uint8), (a[..., 3] * 255 + 0.5).astype(np.uint8)]), 'RGBA')


# --- Assemblage ---------------------------------------------------------------------------------

class Glb:
    def __init__(self):
        self.bin = bytearray()
        self.j = {'asset': {'version': '2.0', 'generator': 'tf2_vers_glb'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [],
                  'accessors': [], 'bufferViews': [], 'materials': [], 'textures': [], 'images': [], 'samplers': [{'magFilter': 9729, 'minFilter': 9987}]}

    def vue(self, octets, cible=None):
        while len(self.bin) % 4:
            self.bin.append(0)
        v = {'buffer': 0, 'byteOffset': len(self.bin), 'byteLength': len(octets)}
        if cible:
            v['target'] = cible
        self.bin += octets
        self.j['bufferViews'].append(v)
        return len(self.j['bufferViews']) - 1

    def acces(self, a, sorte, bornes=False, cible=None):
        types = {'f': 5126, 'H': 5123, 'I': 5125, 'B': 5121}
        x = {'bufferView': self.vue(a.tobytes(), cible), 'componentType': types[a.dtype.char], 'count': len(a), 'type': sorte}
        if bornes:
            x['min'], x['max'] = np.atleast_1d(a.min(0)).tolist(), np.atleast_1d(a.max(0)).tolist()
        self.j['accessors'].append(x)
        return len(self.j['accessors']) - 1

    def ecrire(self, chemin):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.j['buffers'] = [{'byteLength': len(self.bin)}]
        j = json.dumps({k: v for k, v in self.j.items() if v != []}, ensure_ascii=False).encode()
        j += b' ' * (-len(j) % 4)
        with open(chemin, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(self.bin)))
            f.write(struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(self.bin), 0x004E4942) + self.bin)


def matieres(g, racine, mdl, cote_max, dossier, journal, bleue=1, opaque=False):
    """Matières du glb (équipe RED) ; les réglages et la variante BLU partent dans la fiche .json à côté."""
    sortie, images, fiche = {}, {}, {}
    peaux = mdl.peaux or [list(range(len(mdl.textures)))]
    prefixe = os.path.basename(mdl.chemin)[:-4]

    def lire(num):
        nom = mdl.textures[num]
        for d in mdl.dossiers + ['']:
            vmt = lire_vmt(racine, f'materials/{d}/{nom}.vmt')
            if vmt:
                return vmt
        journal.append(f'matière absente : {nom}')
        return {}

    def image(chemin, alpha=False, cote=None, peinture=None):
        if not chemin:
            return None
        cle = (chemin.lower().replace('\\', '/').removesuffix('.vtf'), alpha, peinture)
        if cle not in images:
            p = trouver(racine, f'materials/{cle[0]}.vtf')
            if not p:
                journal.append(f'texture absente : {chemin}')
                images[cle] = None
                return None
            im = lire_vtf(p)
            if peinture:
                im = teindre(im, *peinture)
            im = reduire(im if alpha else im.convert('RGB'), cote or cote_max)
            nom = '_'.join(cle[0].split('/')[-2:]) + ('_%02x%02x%02x' % tuple(round(255 * c) for c in peinture[0]) if peinture else '')
            nom += '.png' if alpha or max(im.size) <= 256 else '.jpg'
            os.makedirs(os.path.join(dossier, 'textures'), exist_ok=True)
            im.save(os.path.join(dossier, 'textures', nom), quality=95)
            images[cle] = 'textures/' + nom
        return images[cle]

    def peinture(vmt):
        """Couleur de base des objets à peindre : (couleur, limitée au masque alpha, part de remplacement) ou None."""
        c = vmt.get('$colortint_base') or (vmt.get('$color2') if '$colortint_tmp' not in vmt else None)
        n = [float(x) for x in re.findall(r'[-.\d]+', c or '')]
        if len(n) != 3:
            return None
        n = tuple(x / 255 for x in n) if '{' in c else tuple(n)
        masque = vmt.get('$blendtintbybasealpha') == '1'
        remplace = float((re.findall(r'[.\d]+', vmt.get('$blendtintcoloroverbase', '')) or [0])[0]) if masque else 0.0
        return None if min(n) > 0.99 and not remplace else (n, masque, remplace)

    def couleur(vmt):
        return vmt.get('$iris') or vmt.get('$basetexture')

    def matiere(ref):
        num = peaux[0][ref]
        if num in sortie:
            return sortie[num]
        vmt = lire(num)
        nom = f'{prefixe}_{os.path.basename(mdl.textures[num])}'.lower()
        transparent = not opaque and (vmt.get('$translucent') == '1' or vmt.get('$additive') == '1')
        additif = vmt.get('$additive') == '1' # verre et liquides : le jeu les rend translucides, l'alpha règle leur densité
        braise = vmt.get('$selfillum') == '1' and vmt.get('$blendtintbybasealpha') != '1' # l'alpha dit ce qui brille
        alpha = transparent or vmt.get('$alphatest') == '1' or braise
        rouge = image(couleur(vmt), alpha, None, peinture(vmt))
        bleu = rouge
        if len(peaux) > bleue and peaux[bleue][ref] != num:
            v2 = lire(peaux[bleue][ref])
            bleu = image(couleur(v2), alpha, None, peinture(v2)) or rouge
        nombre = lambda c, d: float((re.findall(r'[-.\d]+', vmt.get(c, '')) or [d])[0])
        fiche[nom] = {'rouge': rouge, 'bleu': bleu, 'degrade': image(vmt.get('$lightwarptexture'), cote=256), 'oeil': vmt.get('shader') == 'eyerefract',
                      'phong': nombre('$phongboost', 1) if vmt.get('$phong') == '1' else 0.0, 'exposant': nombre('$phongexponent', 20),
                      'lisere': nombre('$rimlightboost', 1) if vmt.get('$rimlight') == '1' else 0.0, 'melange': transparent, 'additif': additif, 'decoupe': vmt.get('$alphatest') == '1',
                      'deux_faces': vmt.get('$nocull') == '1', 'lumineux': vmt.get('shader') == 'unlitgeneric', 'braise': braise}
        m = {'name': nom, 'pbrMetallicRoughness': {'metallicFactor': 0.0, 'roughnessFactor': 1.0}}
        if rouge:
            g.j['images'].append({'uri': rouge, 'name': os.path.basename(rouge)})
            g.j['textures'].append({'source': len(g.j['images']) - 1, 'sampler': 0})
            m['pbrMetallicRoughness']['baseColorTexture'] = {'index': len(g.j['textures']) - 1}
        if transparent:
            m['alphaMode'] = 'BLEND'
        elif vmt.get('$alphatest') == '1':
            m['alphaMode'] = 'MASK'
        if vmt.get('$nocull') == '1':
            m['doubleSided'] = True
        g.j['materials'].append(m)
        sortie[num] = len(g.j['materials']) - 1
        return sortie[num]
    return matiere, fiche


def convertir(racine, chemin, sortie, cote_max=1024, corps=None, anims=None, journal=None, formes=None, donneur=None, monture=None, allege=None, bleu=1, opaque=False):
    """donneur = modèle officiel qui prête ses mouvements à un modèle de fan (voir greffe.py), monture = le véhicule sur lequel il est assis ; ses recettes de mouvements ont trois signes de plus, expliqués là-bas.
    allege = {début du nom d'une matière ou d'un morceau du corps: part de triangles à garder} (voir alleger.mjs), bleu = numéro de l'habillage BLU, opaque = ignore la transparence.
    formes = {nom: {expression officielle: dose}} : grimaces gardées, sans retouche, pour que le jeu les dose."""
    journal = journal if journal is not None else []
    p = trouver(racine, chemin)
    if not p:
        raise SystemExit(f'introuvable : {chemin}')
    mdl = Mdl(p)
    greffe, axes, taille = None, AXES, ECHELLE
    if donneur:
        import greffe as gr
        greffe = gr.Greffe(mdl, Mdl(trouver(racine, donneur)), monture)
        axes, taille = AXES @ gr.COUCHE, ECHELLE * greffe.taille
    vvd = lire_vvd(p[:-4] + '.vvd')
    vtx = lire_vtx(next(p[:-4] + s for s in ('.dx90.vtx', '.dx80.vtx', '.sw.vtx') if os.path.exists(p[:-4] + s)))
    g = Glb()
    J = g.j

    # Squelette : les os gardent leurs axes, seules les racines sont tournées
    os_monde = []
    for b in mdl.bones:
        m = np.eye(4)
        m[:3, :3], m[:3, 3] = quat_mat(b['quat']), b['pos']
        os_monde.append(m if b['parent'] < 0 else os_monde[b['parent']] @ m)
    racine_n = {'name': os.path.basename(chemin)[:-4], 'children': []}
    J['nodes'].append(racine_n)
    J['scenes'][0]['nodes'] = [0]

    def local(b, pos, quat):
        pos = np.asarray(pos, float) * ECHELLE
        if b['parent'] < 0:
            return pos @ AXES.T, quat_mul(np.broadcast_to(QA, np.shape(quat)), quat)
        return pos, np.asarray(quat, float)

    QA = mat_quat(AXES)
    for k, b in enumerate(mdl.bones):
        t, q = local(b, b['pos'], b['quat'])
        J['nodes'].append({'name': b['nom'], 'translation': t.tolist(), 'rotation': (q / np.linalg.norm(q)).tolist()})
        mere = racine_n if b['parent'] < 0 else J['nodes'][1 + b['parent']]
        mere.setdefault('children', []).append(1 + k)
    for a in mdl.attaches:  # points d'attache : main, bouche du canon, chapeau...
        J['nodes'].append({'name': 'attache_' + a['nom'], 'translation': (a['m'][:, 3] * ECHELLE).tolist(), 'rotation': mat_quat(a['m'][:, :3]).tolist()})
        J['nodes'][1 + a['os']].setdefault('children', []).append(len(J['nodes']) - 1)
    inverses = []
    for b in mdl.bones:  # « lie » : du modèle vers l'os, dans les unités de Source
        r, t = b.get('lie_neuf', b['lie'])[:, :3], b.get('lie_neuf', b['lie'])[:, 3]
        m = np.eye(4)
        m[:3, :3], m[:3, 3] = r @ AXES.T, t * ECHELLE
        inverses.append(m.T.ravel())
    J['skins'] = [{'joints': [1 + k for k in range(len(mdl.bones))], 'inverseBindMatrices': g.acces(np.array(inverses, np.float32), 'MAT4'), 'skeleton': 0}]

    # Maillages
    matiere, fiche = matieres(g, racine, mdl, cote_max, os.path.dirname(sortie) or '.', journal, bleu, opaque)
    triangles = 0
    for c, (corps_mdl, corps_vtx) in enumerate(zip(mdl.corps, vtx)):
        choix = corps[c] if corps and c < len(corps) else 0
        if choix < 0 or choix >= len(corps_mdl['modeles']):
            continue
        modele, mail_vtx = corps_mdl['modeles'][choix], corps_vtx[choix]
        prims, visage = [], []
        for maillage, ind in zip(modele['maillages'], mail_vtx):
            if not len(ind) or (greffe and mdl.textures[mdl.peaux[0][maillage['matiere']]] == 'tongue'):  # la langue du modèle de fan n'a pas de texture
                continue
            if allege:
                noms = corps_mdl['nom'].lower(), mdl.textures[mdl.peaux[0][maillage['matiere']]].lower()
                part = next((v for k, v in allege.items() if noms[1].startswith(k)), next((v for k, v in allege.items() if noms[0].startswith(k)), 1.0))
                if part < 1:
                    ind = alleger(vvd['pos'], ind + maillage['decalage'] + modele['premier'], part) - maillage['decalage'] - modele['premier']
            uniques, idx = np.unique(ind + maillage['decalage'] + modele['premier'], return_inverse=True)
            s = vvd[uniques]
            poids = s['poids'].astype(np.float32).copy()
            for n in (1, 2):
                poids[s['nb'] < n + 1, n] = 0
            poids /= np.maximum(poids.sum(1, keepdims=True), 1e-6)
            joints = np.where(poids > 0, s['os'], 0)
            uv = s['uv'].copy()
            if maillage['oeil'] and maillage['num'] < len(modele['yeux']):
                uv = uv_oeil(modele['yeux'][maillage['num']], mdl.bones, s['pos'])
            tri = idx.reshape(-1, 3)[:, ::-1]  # Source tourne dans l'autre sens
            triangles += len(tri)
            att = {'POSITION': g.acces((s['pos'] @ axes.T * taille).astype(np.float32), 'VEC3', True, 34962),
                   'NORMAL': g.acces(normer(s['nor'] @ axes.T).astype(np.float32), 'VEC3', False, 34962),
                   'TEXCOORD_0': g.acces(uv.astype(np.float32), 'VEC2', False, 34962),
                   'JOINTS_0': g.acces(np.pad(joints, ((0, 0), (0, 1))).astype(np.uint16), 'VEC4', False, 34962),
                   'WEIGHTS_0': g.acces(np.pad(poids, ((0, 0), (0, 1))).astype(np.float32), 'VEC4', False, 34962)}
            ind_a = g.acces(tri.ravel().astype(np.uint32), 'SCALAR', False, 34963)
            prim = {'attributes': att, 'indices': ind_a, 'material': matiere(maillage['matiere'])}
            muscles = mdl.deformations(maillage) if formes and maillage['flex'][0] else {}
            if greffe and not any(gr.completer(x, muscles) for x in formes.values()):
                muscles = {}  # des mains retouchées par l'auteur, sans rapport avec le visage
            if muscles:
                ici = uniques - maillage['decalage'] - modele['premier']
                prim['targets'] = []
                for melange in formes.values():
                    melange = gr.completer(melange, muscles) if greffe else melange
                    dep, nor = np.zeros((len(ici), 3)), np.zeros((len(ici), 3))
                    for expression, dose in melange.items():
                        if expression.lower() in muscles:
                            a, b = muscles[expression.lower()]
                            dep += a[ici] * dose
                            nor += b[ici] * dose
                    prim['targets'].append({'POSITION': g.acces((dep @ axes.T * taille).astype(np.float32), 'VEC3', True, 34962),
                                            'NORMAL': g.acces((nor @ axes.T).astype(np.float32), 'VEC3', False, 34962)})
            (visage if muscles else prims).append(prim)
        for morceaux, prefixe in ((prims, 'corps_'), (visage, 'visage_')):
            if not morceaux:
                continue
            m = {'name': prefixe + corps_mdl['nom'], 'primitives': morceaux}
            if morceaux is visage:
                m['weights'], m['extras'] = [0.0] * len(formes), {'targetNames': list(formes)}
            J['meshes'].append(m)
            J['nodes'].append({'name': prefixe + corps_mdl['nom'], 'mesh': len(J['meshes']) - 1, 'skin': 0})
            racine_n['children'].append(len(J['nodes']) - 1)

    faites = []
    if anims:
        J['animations'] = []
        joueur = greffe.d if greffe else mdl
        biblio = bibliotheque(racine, joueur, journal)
        for nom, recette in anims.items():
            piste = gr.monter(joueur, biblio, recette, journal, greffe) if greffe else composer(joueur, biblio, recette, journal)
            if piste is None:
                continue
            ajouter_animation(g, mdl, nom, piste, local)
            faites.append(f"{nom} ({piste['n']} images)")
    g.ecrire(sortie)
    json.dump({'matieres': fiche}, open(sortie[:-4] + '.json', 'w'), ensure_ascii=False, indent=1)
    return {'triangles': triangles, 'os': len(mdl.bones), 'animations': faites, 'journal': journal, 'octets': os.path.getsize(sortie)}


def alleger(pos, ind, part):
    uniques, idx = np.unique(ind, return_inverse=True)
    with tempfile.TemporaryDirectory() as d:
        pos[uniques].astype(np.float32).tofile(d + '/positions.bin')
        idx.astype(np.uint32).tofile(d + '/indices.bin')
        open(d + '/part.txt', 'w').write(str(part))
        subprocess.run(['node', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'alleger.mjs'), d], check=True, stdout=subprocess.DEVNULL)
        return uniques[np.fromfile(d + '/nouveaux.bin', np.uint32)]


def normer(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)


def uv_oeil(oeil, bones, pos):
    """Source projette l'iris sur l'œil ; on calcule la même projection, regard droit devant."""
    m = np.linalg.inv(np.vstack([bones[oeil['os']]['lie'], [0, 0, 0, 1]]))  # de l'os vers la pose des sommets
    centre = m[:3, :3] @ oeil['centre'] + m[:3, 3]
    haut, avant = m[:3, :3] @ oeil['haut'], m[:3, :3] @ oeil['avant']
    droite = np.cross(avant, haut)
    droite /= np.linalg.norm(droite)
    haut = np.cross(droite, avant)
    haut /= np.linalg.norm(haut)
    k = oeil['iris'] if oeil['iris'] else 1.0
    r = pos - centre
    return np.stack([0.5 - r @ droite * k, 0.5 - r @ haut * k], 1)


# --- Mouvements ---------------------------------------------------------------------------------

def bibliotheque(racine, mdl, journal):
    """Toutes les séquences accessibles depuis ce modèle, y compris celles des modèles inclus."""
    sortie, faits, pile = {}, set(), [mdl]
    while pile:
        m = pile.pop(0)
        for s in m.seqs:
            if not s['drapeaux'] & 0x800 and s['anims'] and 0 <= max(s['anims']) < len(m.anims):
                sortie.setdefault(s['nom'].lower(), (m, s))
        for inc in m.inclus:
            if inc.lower() in faits:
                continue
            faits.add(inc.lower())
            p = trouver(racine, inc)
            if p:
                pile.append(Mdl(p))
            else:
                journal.append(f'modèle inclus absent : {inc}')
    return sortie


def case(m, s, demandes):
    """Case de la grille de mélange la plus proche des paramètres demandés (0 par défaut)."""
    pos = []
    for axe in (0, 1):
        n = s['grille'][axe]
        if n < 2:
            pos.append(0)
            continue
        num = s['params'][axe]
        nom = m.params[num][0].lower() if 0 <= num < len(m.params) else ''
        v = demandes.get(nom, 0.0)
        a, b = s['debut'][axe], s['fin'][axe]
        pos.append(int(round(np.clip((v - a) / (b - a) if b != a else 0, 0, 1) * (n - 1))))
    return s['anims'][pos[1] * s['grille'][0] + pos[0]]


def composer(mdl, biblio, recette, journal):
    """« base+geste@move_x=1;body_yaw=0 » : une séquence complète, puis des gestes joués par-dessus.
    La durée est celle du dernier morceau ; une base en boucle continue de tourner dessous."""
    demandes = {}
    if '@' in recette:
        recette, reste = recette.split('@', 1)
        demandes = {k.lower(): float(v) for k, v in (x.split('=') for x in reste.split(';'))}
    morceaux = []
    for nom in recette.split('+'):
        if nom.lower() not in biblio:
            journal.append(f'séquence absente : {nom}')
            return None
        morceaux.append(biblio[nom.lower()])
    if morceaux[0][1]['drapeaux'] & 4:
        journal.append(f'geste sans pose debout dessous, le corps sera couché : {recette}')
    m, s = morceaux[-1]
    a = m.anims[case(m, s, demandes)]
    n, ips, duree = max(1, a['images']), a['ips'], duree_de(a)
    piste = {'n': n, 'ips': ips, 'boucle': len(morceaux) == 1 and bool(s['drapeaux'] & 1),
             'pos': {k: np.tile(b['pos'], (n, 1)) for k, b in enumerate(mdl.bones)}, 'rot': {k: np.tile(b['quat'], (n, 1)) for k, b in enumerate(mdl.bones)}}
    temps = np.arange(n) / max(ips, 1.0)
    try:
        for m, s in morceaux:
            d = duree_de(m.anims[case(m, s, demandes)])
            cycle = temps / d if d > 0 else np.zeros(n)
            superposer(mdl, piste, m, s, cycle % 1.0 if s['drapeaux'] & 1 and d < duree - 1e-6 or cycle.max() > 1.0001 else np.clip(cycle, 0, 1), np.ones(n), demandes)
    except FileNotFoundError as e:
        journal.append(f'{recette} : {e}')
        return None
    appoints(mdl, piste)
    return piste


def duree_de(a):
    return (max(1, a['images']) - 1) / max(a['ips'], 1.0)


def superposer(mdl, piste, m, s, cycle, force, demandes, profondeur=0):
    """Ajoute une séquence à la pose, comme le moteur Source : mélange, ou addition si elle est « delta »."""
    a = m.anims[case(m, s, demandes)]
    if 'cache' not in a:
        a['cache'] = m.images(a)
    pos, rot, vus = a['cache']
    f = cycle * (max(1, a['images']) - 1)
    i = np.floor(f + 1e-6).astype(int)
    j, r = np.minimum(i + 1, max(1, a['images']) - 1), np.clip(f - i, 0, 1)[:, None]
    delta = bool((a['drapeaux'] | s['drapeaux']) & 4)
    neutre = np.array([0, 0, 0, 1.0])
    for k, b in enumerate(m.bones):
        ici = mdl.index.get(b['nom'].lower())
        if ici is None or s['poids'][k] <= 0 or (delta and k not in vus):
            continue
        w = (force * s['poids'][k])[:, None]
        p = pos[k][i] * (1 - r) + pos[k][j] * r
        q = fondre(rot[k][i], rot[k][j], r)
        if delta:
            piste['pos'][ici] = piste['pos'][ici] + p * w
            q = fondre(neutre, q, w)
            piste['rot'][ici] = quat_mul(piste['rot'][ici], q) if s['drapeaux'] & 0x10 else quat_mul(q, piste['rot'][ici])
        else:
            piste['pos'][ici] = piste['pos'][ici] * (1 - w) + p * w
            piste['rot'][ici] = fondre(piste['rot'][ici], q, w)
    if profondeur > 3:
        return
    for num, _, dr, debut, sommet, queue, fin in s['couches']:
        if not 0 <= num < len(m.seqs):
            continue
        c, w = cycle, force
        if debut != fin:
            monte = np.clip((cycle - debut) / max(sommet - debut, 1e-6), 0, 1) if sommet != debut else (cycle >= debut).astype(float)
            baisse = np.clip((fin - cycle) / max(fin - queue, 1e-6), 0, 1) if fin != queue else (cycle < fin).astype(float)
            w = np.minimum(monte, baisse)
            if dr & 0x40:
                w = w * w * (3 - 2 * w)
            w = w * force
            if not dr & 0x4000:
                c = np.clip((cycle - debut) / (fin - debut), 0, 1)
        superposer(mdl, piste, m, m.seqs[num], c, w, demandes, profondeur + 1)


def fondre(a, b, w):
    a, b = np.broadcast_arrays(np.asarray(a, float), np.asarray(b, float))
    s = np.where((a * b).sum(-1, keepdims=True) < 0, -1.0, 1.0)
    q = a * (1 - w) + b * s * w
    return q / np.maximum(np.linalg.norm(q, axis=-1, keepdims=True), 1e-9)


def appoints(mdl, piste):
    """Os d'appoint (avant-bras, épaules...) : Source les calcule en jeu, ici on les fige dans la piste."""
    for k, b in enumerate(mdl.bones):
        if not b['regle'] or not b['regle'][1]:
            continue
        controle, declencheurs = b['regle']
        q = piste['rot'][controle]
        q = q / np.linalg.norm(q, axis=1, keepdims=True)
        poids = np.stack([np.clip(1 - 2 * np.arccos(np.clip(np.abs(q @ t[1]), 0, 1)) * t[0], 0, None) for t in declencheurs], 1)
        somme = poids.sum(1, keepdims=True)
        vide = somme[:, 0] <= 0.001
        poids[vide] = 0
        poids[vide, 0] = 1
        poids /= np.maximum(poids.sum(1, keepdims=True), 1e-9)
        rot, pos, ref = np.zeros((len(q), 4)), np.zeros((len(q), 3)), declencheurs[0][3]
        for n, t in enumerate(declencheurs):
            rot += poids[:, n:n + 1] * (t[3] if t[3] @ ref >= 0 else -t[3])
            pos += poids[:, n:n + 1] * t[2]
        piste['rot'][k] = rot / np.maximum(np.linalg.norm(rot, axis=1, keepdims=True), 1e-9)
        piste['pos'][k] = pos


def ajouter_animation(g, mdl, nom, piste, local):
    n = piste['n']
    temps = g.acces((np.arange(n) / max(piste['ips'], 1.0)).astype(np.float32), 'SCALAR', True)
    un = g.acces(np.zeros(1, np.float32), 'SCALAR', True)
    an = {'name': nom + ('-loop' if piste['boucle'] else ''), 'samplers': [], 'channels': []}
    for k, b in enumerate(mdl.bones):
        pos, rot = local(b, piste['pos'][k], piste['rot'][k])
        rot = rot / np.linalg.norm(rot, axis=1, keepdims=True)
        signe = np.cumprod(np.where((rot[1:] * rot[:-1]).sum(1) < 0, -1, 1)) if n > 1 else np.array([])
        rot[1:] *= signe[:, None] if n > 1 else 1
        for chemin, v, sorte in (('translation', pos, 'VEC3'), ('rotation', rot, 'VEC4')):
            fixe = np.ptp(v, axis=0).max() < 1e-5
            an['samplers'].append({'input': un if fixe else temps, 'output': g.acces((v[:1] if fixe else v).astype(np.float32), sorte), 'interpolation': 'LINEAR'})
            an['channels'].append({'sampler': len(an['samplers']) - 1, 'target': {'node': 1 + k, 'path': chemin}})
    g.j['animations'].append(an)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('racine'); a.add_argument('modele'); a.add_argument('-o', '--sortie')
    a.add_argument('--lister', action='store_true'); a.add_argument('--anims', default='')
    a.add_argument('--texture', type=int, default=1024); a.add_argument('--corps', default='')
    x = a.parse_args()
    if x.lister:
        m = Mdl(trouver(x.racine, x.modele))
        journal = []
        print(f"version {m.version}, {len(m.bones)} os, peaux {len(m.peaux)}, inclus {m.inclus}, .ani {m.nom_ani or 'non'}")
        print('corps :', ', '.join(f"{c['nom']}[{len(c['modeles'])}]" for c in m.corps))
        print('attaches :', ', '.join(t['nom'] for t in m.attaches))
        print('textures :', ', '.join(m.textures))
        for nom, (mm, s) in sorted(bibliotheque(x.racine, m, journal).items()):
            if not s['anims'] or max(s['anims']) >= len(mm.anims):
                continue
            an = mm.anims[s['anims'][0]]
            print(f"  {s['nom']:42} {s['activite']:44} {s['grille'][0]}x{s['grille'][1]} {an['images']:4} img {an['ips']:.0f} ips{' delta' if an['drapeaux'] & 4 else ''}{' boucle' if s['drapeaux'] & 1 else ''}")
        print('\n'.join(journal))
        return
    anims = dict(y.split('=', 1) for y in x.anims.split(',') if y)
    r = convertir(x.racine, x.modele, x.sortie or os.path.basename(x.modele)[:-4] + '.glb', x.texture, [int(c) for c in x.corps.split(',')] if x.corps else None, anims)
    print(json.dumps(r, ensure_ascii=False, indent=1))


if __name__ == '__main__':
    main()

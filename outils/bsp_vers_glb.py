#!/usr/bin/env python3
"""Convertit une zone d'une carte Source (TF2, .bsp version 20) en .glb lisible par Godot.

Écrit pour ce projet, avec numpy et Pillow. La carte est lue telle quelle : murs, terrain, objets posés, textures
et lumière précalculée par Valve. On garde seulement ce qui se trouve près du point choisi, pour le poids.

  bsp_vers_glb.py RACINE maps/ctf_2fort.bsp --infos
  bsp_vers_glb.py RACINE maps/ctf_2fort.bsp -o carte.glb --centre 0,0,0 --rayon 2500 --tourne 90 [--vues relevé.json ...]
Le point choisi devient l'origine du .glb. À côté : textures/, <carte>_lumiere.png (cartes de lumière) et une fiche .json.
Dans la fiche, chaque matière dit quelle texture prendre ; la lumière est rangée dans UV2 (murs) ou dans la couleur des sommets (objets).
Avec --vues (relevé de caméra écrit par tests/combat_complet.gd), seuls les triangles visibles pendant les combats sont gardés, et chaque
texture prend la taille à laquelle on la voit. Il faut alors le module Python moderngl et un écran (xvfb-run -a python3 ... sur un serveur).
"""
import argparse, io, json, lzma, math, os, re, struct, sys, zipfile
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tf2_vers_glb import AXES, ECHELLE, Glb, Mdl, reduire, lire_vmt, lire_vtf, lire_vvd, normer, trouver

FACE = np.dtype([('plan', '<u2'), ('cote', 'u1'), ('noeud', 'u1'), ('arete', '<i4'), ('nb', '<i2'), ('texinfo', '<i2'), ('disp', '<i2'), ('brume', '<i2'),
                 ('styles', 'u1', 4), ('lumiere', '<i4'), ('aire', '<f4'), ('lmin', '<i4', 2), ('ltaille', '<i4', 2), ('orig', '<i4'),
                 ('nbprim', '<u2'), ('prim', '<u2'), ('lissage', '<u4')])
REMPLACE = {'skybox/farm_fields001': 'nature/grass_02'}  # champs lointains de 2Fort : pas dans l'extraction, une herbe officielle les remplace
IGNORE = ('skybox/cloud', 'models/props_skybox/sun_')  # nuages qui défilent et rayons de soleil, collés à plat devant le ciel
INVISIBLE = 0x2 | 0x4 | 0x40 | 0x80 | 0x100 | 0x200  # ciel, déclencheurs, nodraw, hint, skip
SURDEBIT = 4.0  # la lumière va de 0 à 4, rangée en racine carrée sur 8 bits


def delzma(d):
    """Les morceaux compressés de Valve : « LZMA », taille finale, taille compressée, 5 octets de réglages."""
    if d[:4] != b'LZMA':
        return d
    fin, comp = struct.unpack_from('<II', d, 4)
    r = d[12]
    filtre = {'id': lzma.FILTER_LZMA1, 'dict_size': struct.unpack_from('<I', d, 13)[0], 'lc': r % 9, 'lp': r // 9 % 5, 'pb': r // 45}
    return lzma.LZMADecompressor(lzma.FORMAT_RAW, filters=[filtre]).decompress(d[17:17 + comp], fin)


class Bsp:
    def __init__(self, chemin):
        self.d = open(chemin, 'rb').read()
        if self.d[:4] != b'VBSP':
            raise SystemExit(f'{chemin} : pas une carte Source')
        self.nom = os.path.basename(chemin)[:-4]
        self.version, = struct.unpack_from('<i', self.d, 4)
        self.table = [struct.unpack_from('<iiii', self.d, 8 + 16 * k) for k in range(64)]
        f = lambda n, t: np.frombuffer(self.lump(n), t)
        self.plans = f(1, '<f4').reshape(-1, 5)[:, :4]
        self.sommets = f(3, '<f4').reshape(-1, 3)
        self.texdata = f(2, np.dtype([('refl', '<f4', 3), ('nom', '<i4'), ('l', '<i4'), ('h', '<i4'), ('vl', '<i4'), ('vh', '<i4')]))
        self.texinfo = f(6, np.dtype([('tex', '<f4', (2, 4)), ('lum', '<f4', (2, 4)), ('drapeaux', '<i4'), ('data', '<i4')]))
        self.aretes = f(12, '<u2').reshape(-1, 2)
        self.suite = f(13, '<i4')
        self.modeles = f(14, np.dtype([('min', '<f4', 3), ('max', '<f4', 3), ('origine', '<f4', 3), ('tete', '<i4'), ('face', '<i4'), ('nb', '<i4')]))
        self.hdr = self.table[53][1] > 0 and self.table[8][1] == 0
        self.faces = f(58 if self.hdr and self.table[58][1] else 7, FACE)
        self.lumiere = self.lump(53 if self.hdr else 8)
        noms, tab = self.lump(43), f(44, '<i4')
        self.noms = [noms[o:noms.index(b'\0', o)].decode('latin1').lower() for o in tab]
        self.dispinfo = np.frombuffer(self.lump(26), np.dtype([('depart', '<f4', 3), ('som', '<i4'), ('tri', '<i4'), ('puissance', '<i4'), ('reste', 'u1', 152)]))
        self.dispsom = f(33, np.dtype([('v', '<f4', 3), ('dist', '<f4'), ('alpha', '<f4')]))
        self.entites = [dict(re.findall(r'"([^"]*)"\s+"([^"]*)"', b)) for b in re.findall(r'\{(.*?)\}', self.lump(0).decode('latin1'), re.S)]
        self.feuilles = self._feuilles()
        self.noeuds = f(5, np.dtype([('plan', '<i4'), ('enfants', '<i4', 2), ('b', '<i2', 6), ('face', '<u2'), ('nb', '<u2'), ('zone', '<i2'), ('p', '<i2')]))
        self.paquet = zipfile.ZipFile(io.BytesIO(self.lump(40))) if self.table[40][1] > 22 else None
        self.objets = self._objets()

    def lump(self, n):
        o, t, _, _ = self.table[n]
        return delzma(self.d[o:o + t])

    def _feuilles(self):
        d = self.lump(10)
        pas = 32 if self.table[10][2] >= 1 or len(d) % 56 else 56
        t = np.dtype({'names': ['contenu', 'zone', 'min', 'max'], 'formats': ['<i4', '<u2', ('<i2', 3), ('<i2', 3)], 'offsets': [0, 6, 8, 14], 'itemsize': pas})
        return np.frombuffer(d, t, len(d) // pas)

    def feuille(self, p):
        n = 0
        while n >= 0:
            x = self.noeuds[n]
            pl = self.plans[x['plan']]
            n = int(x['enfants'][0 if np.dot(pl[:3], p) >= pl[3] else 1])
        return -1 - n

    def _objets(self):
        """Objets posés sur la carte (static props)."""
        o0 = self.table[35][0]
        nb, = struct.unpack_from('<i', self.d, o0)
        e = [struct.unpack_from('<iHHii', self.d, o0 + 4 + 16 * k) for k in range(nb)]
        for k, (ident, drap, version, ofs, taille) in enumerate(e):
            if ident != 0x73707270:
                continue
            d = delzma(self.d[ofs:ofs + taille] if not drap & 1 else self.d[ofs:(e[k + 1][3] if k + 1 < nb else o0 + self.table[35][1])])
            n, = struct.unpack_from('<i', d, 0)
            noms = [d[4 + 128 * i:132 + 128 * i].split(b'\0')[0].decode('latin1') for i in range(n)]
            p = 4 + 128 * n
            p += 4 + 2 * struct.unpack_from('<i', d, p)[0]
            nbo, = struct.unpack_from('<i', d, p)
            pas = (len(d) - p - 4) // max(1, nbo)
            r = []
            for i in range(nbo):
                q = p + 4 + pas * i
                v = struct.unpack_from('<6f3HBBi', d, q)
                r.append({'modele': noms[v[6]], 'pos': np.array(v[:3]), 'angles': np.array(v[3:6]), 'peau': v[11], 'num': i})
            return r
        return []

    def polygone(self, f):
        s = self.suite[f['arete']:f['arete'] + f['nb']]
        return self.sommets[np.where(s >= 0, self.aretes[np.abs(s), 0], self.aretes[np.abs(s), 1])]


def rotation(angles):
    t, l, r = np.radians(angles)  # tangage, lacet, roulis
    (st, sl, sr), (ct, cl, cr) = np.sin([t, l, r]), np.cos([t, l, r])
    return np.array([[ct * cl, sr * st * cl - cr * sl, cr * st * cl + sr * sl],
                     [ct * sl, sr * st * sl + cr * cl, cr * st * sl - sr * cl],
                     [-st, sr * ct, cr * ct]])


def vtx_ordonne(chemin):
    """Comme lire_vtx, mais garde l'ordre des sommets de la carte graphique : la lumière précalculée suit cet ordre."""
    d = open(chemin, 'rb').read()
    i = lambda o: struct.unpack_from('<i', d, o)[0]
    r, c0 = [], i(32)
    for c in range(i(28)):
        pc = c0 + 8 * c
        mods = []
        for m in range(i(pc)):
            pm = pc + i(pc + 4) + 8 * m
            mails = []
            if i(pm):
                pl = pm + i(pm + 4)
                for x in range(i(pl)):
                    px = pl + i(pl + 4) + 9 * x
                    som, tri, base = [], [], 0
                    for g in range(i(px)):
                        nv, ov, ni, oi = struct.unpack_from('<4i', d, px + i(px + 4) + 25 * g)
                        pg = px + i(px + 4) + 25 * g
                        som.append(np.frombuffer(d, np.dtype([('p', 'u1', 4), ('v', '<u2'), ('b', 'u1', 3)]), nv, pg + ov)['v'].astype(np.int64))
                        tri.append(np.frombuffer(d, '<u2', ni, pg + oi).astype(np.int64) + base)
                        base += nv
                    mails.append((np.concatenate(som or [np.zeros(0, np.int64)]), np.concatenate(tri or [np.zeros(0, np.int64)])))
            mods.append(mails)
        r.append(mods)
    return r


class Atlas:
    """Range les petites cartes de lumière dans une seule image."""
    def __init__(self):
        self.pieces = []

    def ajouter(self, a):
        self.pieces.append(a)
        return len(self.pieces) - 1

    def ranger(self, utiles):
        surface = sum((self.pieces[k].shape[0] + 2) * (self.pieces[k].shape[1] + 2) for k in utiles) * 1.15
        cote = 256
        while cote * cote < surface or any(self.pieces[k].shape[1] + 2 > cote for k in utiles):
            cote *= 2
        while True:
            places, x, y, rang = {}, 0, 0, 0
            for k in sorted(utiles, key=lambda k: -self.pieces[k].shape[0]):
                h, l = self.pieces[k].shape[:2]
                if x + l + 2 > cote:
                    x, y, rang = 0, y + rang, 0
                rang = max(rang, h + 2)
                places[k] = (x + 1, y + 1)
                x += l + 2
            if y + rang <= cote:
                break
            cote *= 2
        im = np.zeros((cote, cote, 3), np.float32)
        for k, (x, y) in places.items():
            h, l = self.pieces[k].shape[:2]
            im[y - 1:y + h + 1, x - 1:x + l + 1] = np.pad(self.pieces[k], ((1, 1), (1, 1), (0, 0)), 'edge')
        haut = max(4, -(-(y + rang) // 4) * 4)
        return places, im[:haut], cote, haut


def encoder(l):
    return (np.sqrt(np.clip(l / SURDEBIT, 0, 1)) * 255 + 0.5).astype(np.uint8)


class Convertisseur:
    def __init__(self, racine, bsp, centre, rayon, tourne, cote_max):
        self.racine, self.bsp, self.centre, self.rayon, self.cote_max = racine, bsp, np.array(centre, float), rayon, cote_max
        a = math.radians(tourne)
        self.tour = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
        self.atlas = Atlas()
        self.lots = {}  # matière -> morceaux de maillage
        self.vmts, self.journal, self.modeles = {}, [], {}
        self.besoin = {}  # texture -> taille utile en pixels, connue après elaguer()
        ciel = next((e for e in bsp.entites if e.get('classname') == 'sky_camera'), None)
        self.boite_ciel = None
        if ciel:
            self.o_ciel = np.array(ciel['origin'].split(), float)
            self.k_ciel = float(ciel.get('scale', 16))
            zone = bsp.feuilles[bsp.feuille(self.o_ciel)]['zone'] & 511
            f = bsp.feuilles[(bsp.feuilles['zone'] & 511 == zone) & (bsp.feuilles['contenu'] & 1 == 0)]
            self.boite_ciel = (f['min'].min(0), f['max'].max(0))

    def vmt(self, nom):
        nom = re.sub(r'^maps/[^/]+/(.+?)(_-?\d+_-?\d+_-?\d+)$', r'\1', nom)  # copies faites par le compilateur pour les reflets
        nom = re.sub(r'^maps/[^/]+/(.+?)_wvt_patch$', r'\1', nom)
        nom = REMPLACE.get(nom, nom)
        if nom not in self.vmts:
            v = lire_vmt(self.racine, f'materials/{nom}.vmt')
            if v is None and self.bsp.paquet:
                v = self._du_paquet(nom)
            if v is None:
                self.journal.append(f'matière absente : {nom}')
            self.vmts[nom] = v or {}
        return nom, self.vmts[nom]

    def _du_paquet(self, nom):
        for x in self.bsp.paquet.namelist():
            if x.lower() == f'materials/{nom}.vmt':
                t = self.bsp.paquet.read(x).decode('latin1')
                r = {c.lower(): (a or b).strip() for c, a, b in re.findall(r'"?([$%\w]+)"?[ \t]+(?:"([^"\n]*)"|([^\s"{}]+))', t)}
                if 'include' in r:
                    r = {**(lire_vmt(self.racine, r['include']) or {}), **r}
                return r
        return None

    def placer(self, p, ciel):
        if ciel:
            p = (p - self.o_ciel) * self.k_ciel
        return (p - self.centre) @ self.tour.T @ AXES.T * ECHELLE

    def dans_ciel(self, p):
        return self.boite_ciel is not None and bool(np.all(p >= self.boite_ciel[0] - 1) and np.all(p <= self.boite_ciel[1] + 1))

    def garde(self, p):
        c = p.mean(0)
        if self.dans_ciel(c):
            return 'ciel'
        d = np.linalg.norm(np.clip(self.centre, p.min(0), p.max(0))[:2] - self.centre[:2])
        return 'proche' if d < self.rayon else None

    def ajouter(self, cle, pos, nor, uv, tri, lum=None, couleur=None, melange=None):
        self.lots.setdefault(cle, []).append((pos, nor, uv, tri, lum, couleur, melange))

    def murs(self, origines):
        b = self.bsp
        for num, m in enumerate(b.modeles):
            if num not in origines:
                continue
            for k in range(m['face'], m['face'] + m['nb']):
                f = b.faces[k]
                ti = b.texinfo[f['texinfo']]
                nom = b.noms[b.texdata[ti['data']]['nom']]
                if ti['drapeaux'] & INVISIBLE or nom.startswith(('tools/',) + IGNORE):
                    continue
                pol = b.polygone(f) + origines[num]
                ou = self.garde(pol)
                if not ou:
                    continue
                self.face(f, ti, nom, pol, ou == 'ciel', origines[num])

    def face(self, f, ti, nom, pol, ciel, origine):
        b = self.bsp
        plan = b.plans[f['plan']][:3]  # déjà tourné vers l'extérieur : le compilateur range les plans par paires opposées
        td = b.texdata[ti['data']]
        larg, haut = int(f['ltaille'][0]) + 1, int(f['ltaille'][1]) + 1
        if f['lumiere'] >= 0 and len(b.lumiere) and f['styles'][0] != 255:
            q = np.frombuffer(b.lumiere, np.dtype([('c', 'u1', 3), ('e', 'i1')]), larg * haut, f['lumiere'])
            lum = (q['c'] / 255.0 * np.exp2(q['e'].astype(np.float32))[:, None]).reshape(haut, larg, 3).astype(np.float32)
        else:
            lum = np.full((1, 1, 3), 1.0 if ti['drapeaux'] & 0x400 else 0.35, np.float32)
        piece = self.atlas.ajouter(lum)
        brut = pol - origine
        if f['disp'] >= 0:
            di = b.dispinfo[f['disp']]
            n = 2 ** int(di['puissance']) + 1
            debut = int(np.argmin(np.linalg.norm(brut - di['depart'], axis=1)))
            c = np.roll(brut, -debut, 0)
            v, u = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n), indexing='ij')
            u, v = u.ravel()[:, None], v.ravel()[:, None]
            plat = (c[0] * (1 - v) + c[1] * v) * (1 - u) + (c[3] * (1 - v) + c[2] * v) * u
            ds = b.dispsom[di['som']:di['som'] + n * n]
            pos = plat + ds['v'] * ds['dist'][:, None]
            i = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)).ravel()
            pair = ((i // n + i % n) % 2 == 0)[:, None]
            tri = np.where(pair, np.stack([i, i + n, i + n + 1, i, i + n + 1, i + 1], 1), np.stack([i, i + n, i + 1, i + 1, i + n, i + n + 1], 1)).reshape(-1, 3)
            fn = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
            if (fn @ plan).sum() < 0:
                tri, fn = tri[:, ::-1], -fn
            nor = np.zeros_like(pos)
            for q in range(3):
                np.add.at(nor, tri[:, q], fn)
            nor = normer(nor)
            luv = np.hstack([u * (larg - 1), v * (haut - 1)]) + 0.5
            melange = ds['alpha'] / 255.0
            base = plat
        else:
            pos = base = brut
            nb = len(pos)
            tri = np.stack([np.zeros(nb - 2, int), np.arange(1, nb - 1), np.arange(2, nb)], 1)
            fn = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]]).sum(0)
            if fn @ plan < 0:
                tri = tri[:, ::-1]
            nor = np.tile(plan, (nb, 1))
            luv = base @ ti['lum'][:, :3].T + ti['lum'][:, 3] - f['lmin'] + 0.5
            melange = np.zeros(nb)
        uv = (base @ ti['tex'][:, :3].T + ti['tex'][:, 3]) / np.maximum([td['l'], td['h']], 1)
        uv -= np.floor(uv.mean(0))
        cle = (self.vmt(nom)[0], 'mur', ciel)
        self.ajouter(cle, self.placer(pos + origine, ciel), nor @ self.tour.T @ AXES.T, uv, tri, (piece, luv), None, melange)

    # --- objets ---
    def modele(self, chemin):
        c = chemin.lower().replace('\\', '/')
        if c not in self.modeles:
            p = trouver(self.racine, c)
            r = None
            if p and os.path.exists(p[:-4] + '.vvd') and os.path.exists(p[:-4] + '.dx90.vtx'):
                mdl = Mdl(p)
                r = (mdl, lire_vvd(p[:-4] + '.vvd'), vtx_ordonne(p[:-4] + '.dx90.vtx'))
            else:
                self.journal.append(f'objet absent : {c}')
            self.modeles[c] = r
        return self.modeles[c]

    def lumiere_objet(self, num):
        """Lumière par sommet calculée par Valve, rangée dans la carte."""
        if not self.bsp.paquet or num is None:
            return None
        for nom in (f'sp_{num}.vhv', f'sp_hdr_{num}.vhv'):
            try:
                d = self.bsp.paquet.read(nom)
            except KeyError:
                continue
            version, _, _, taille, _, nb = struct.unpack_from('<6I', d, 0)
            r = []
            for k in range(nb):
                lod, n, o = struct.unpack_from('<3I', d, 40 + 28 * k)
                if lod == 0:
                    a = np.frombuffer(d, np.uint8, n * taille, o).reshape(n, taille)[:, [2, 1, 0]]
                    r.append((a / 255.0 * 2.0) ** 2.2)
            return r
        return None

    def objets(self, liste):
        for o in liste:
            m = self.modele(o['modele'])
            if not m:
                continue
            mdl, vvd, vtx = m
            R = rotation(o['angles'])
            ciel = self.dans_ciel(o['pos'])
            if not ciel and np.linalg.norm(o['pos'][:2] - self.centre[:2]) > self.rayon:
                continue
            lums, n = self.lumiere_objet(o['num']), 0
            peau = mdl.peaux[min(o['peau'], len(mdl.peaux) - 1)] if mdl.peaux else list(range(len(mdl.textures)))
            for corps_mdl, corps_vtx in zip(mdl.corps, vtx):
                for x, (modele, mails) in enumerate(zip(corps_mdl['modeles'], corps_vtx)):
                    for maillage, (som, tri) in zip(modele['maillages'], mails):
                        c = lums[n] if lums and n < len(lums) and len(lums[n]) == len(som) else None
                        n += 1
                        if x or not len(tri):
                            continue
                        s = vvd[som + maillage['decalage'] + modele['premier']]
                        nom = next((q for q in (f'models/{d}{mdl.textures[peau[maillage["matiere"]]]}'.lower().replace('models/models/', 'models/').replace('//', '/')
                                                for d in mdl.dossiers) if trouver(self.racine, f'materials/{q}.vmt')), None)
                        if nom is None:
                            nom = f'{mdl.dossiers[0] if mdl.dossiers else ""}{mdl.textures[peau[maillage["matiere"]]]}'.lower()
                        if nom.startswith(IGNORE):
                            continue
                        if c is None:
                            c = np.full((len(som), 3), 0.6)
                        self.ajouter((self.vmt(nom)[0], 'objet', ciel), self.placer(s['pos'] @ R.T + o['pos'], ciel), normer(s['nor'] @ R.T @ self.tour.T @ AXES.T),
                                     s['uv'], tri.reshape(-1, 3)[:, ::-1], None, c)

    # --- allègement ---
    def genre(self, mat):
        """(transparent, découpé, base, braise) d'une matière."""
        v = self.vmts.get(mat, {})
        base = v.get('$basetexture') or (v.get('%tooltexture') if v.get('shader') != 'water' else None)
        return v.get('$translucent') == '1' or v.get('$additive') == '1', v.get('$alphatest') == '1', base, v.get('$selfillum') == '1'

    def elaguer(self, vues, large=1152, haut=480, marge=1.12):
        """Dessine la carte depuis tous les cadrages relevés et ne garde que les triangles vus. L'image est plus large que celle du jeu, par prudence."""
        import moderngl
        vues = np.array(vues)
        x, y, z, w = vues[:, 3:7].T
        avant = np.stack([-2 * (x * z + w * y), -2 * (y * z - w * x), 2 * (x * x + y * y) - 1], 1)
        _, un = np.unique(np.concatenate([np.round(vues[:, :3] / 0.33), np.round(avant / 0.1), np.round(vues[:, 7:] / 8)], 1), axis=0, return_index=True)
        cles = sorted(self.lots, key=lambda c: self.rang(c[0]))
        sommets, rangs, comptes, table = [], [], [0, 0, 0], []
        for num, cle in enumerate(cles):
            for k, (pos, nor, uv, tri, *_) in enumerate(self.lots[cle]):
                a = np.zeros(tri.size, [('p', '<f4', 3), ('uv', '<f4', 2), ('m', '<i4')])
                a['p'], a['uv'], a['m'] = pos[tri.ravel()], uv[tri.ravel()], num
                sommets.append(a)
                comptes[self.rang(cle[0])] += len(tri)
                table.append((cle, k, len(tri)))
        ctx = moderngl.create_context(standalone=True, require=430)
        prog = ctx.program(vertex_shader='''#version 430
            uniform mat4 mvp; in vec3 p; in vec2 uv; in int m; out vec2 t; flat out int mat; invariant gl_Position;
            void main() { gl_Position = mvp * vec4(p, 1.0); t = uv; mat = m; }''', fragment_shader='''#version 430
            layout(early_fragment_tests) in; uniform int debut; in vec2 t; flat in int mat;
            layout(std430, binding = 0) buffer V { uint vus[]; }; layout(std430, binding = 1) buffer D { uint densite[]; };
            void main() {
                vus[debut + gl_PrimitiveID] = 1u;
                float pas = min(length(dFdx(t)), length(dFdy(t)));
                atomicMax(densite[mat], uint(min(1.0 / max(pas, 1e-5), 1e5)));
            }''')
        fond = ctx.program(vertex_shader='''#version 430
            uniform mat4 mvp; in vec3 p; invariant gl_Position; void main() { gl_Position = mvp * vec4(p, 1.0); }''',
            fragment_shader='#version 430\nvoid main() {}')
        vbo = ctx.buffer(np.concatenate(sommets).tobytes())
        vus, densite = ctx.buffer(reserve=4 * sum(comptes)), ctx.buffer(reserve=4 * len(cles))
        vus.clear(); densite.clear()
        vus.bind_to_storage_buffer(0); densite.bind_to_storage_buffer(1)
        vao, vao0 = ctx.vertex_array(prog, [(vbo, '3f 2f 1i', 'p', 'uv', 'm')]), ctx.vertex_array(fond, [(vbo, '3f 12x', 'p')])
        cible = ctx.framebuffer([ctx.renderbuffer((large, haut))], ctx.depth_renderbuffer((large, haut)))
        cible.use()
        ctx.enable(moderngl.DEPTH_TEST)
        ctx.depth_func = '<='
        parts = [(0, comptes[0], True), (comptes[0], comptes[1], False), (comptes[0] + comptes[1], comptes[2], False)]  # murs simples, deux faces, ajourés
        for v in vues[un]:
            q = v[3:7]
            X, Y, Z, W = q
            R = np.array([[1 - 2 * (Y * Y + Z * Z), 2 * (X * Y - Z * W), 2 * (X * Z + Y * W)], [2 * (X * Y + Z * W), 1 - 2 * (X * X + Z * Z), 2 * (Y * Z - X * W)],
                          [2 * (X * Z - Y * W), 2 * (Y * Z + X * W), 1 - 2 * (X * X + Y * Y)]])
            V = np.eye(4)
            V[:3, :3], V[:3, 3] = R.T, -R.T @ v[:3]
            f = 1 / math.tan(math.radians(v[7] * marge) / 2)
            n, l = 0.15, 6000.0
            P = np.array([[f * haut / large, 0, 0, 0], [0, f, 0, 0], [0, 0, (l + n) / (n - l), 2 * l * n / (n - l)], [0, 0, -1, 0]])
            m = (P @ V).T.astype('f4').tobytes()
            prog['mvp'].write(m)
            fond['mvp'].write(m)
            cible.depth_mask = True
            cible.clear(depth=1.0)
            for d, nb, dos in parts[:2]:
                (ctx.enable if dos else ctx.disable)(moderngl.CULL_FACE)
                vao0.render(moderngl.TRIANGLES, nb * 3, d * 3)
            cible.depth_mask = False
            for d, nb, dos in parts:
                (ctx.enable if dos else ctx.disable)(moderngl.CULL_FACE)
                prog['debut'].value = d
                vao.render(moderngl.TRIANGLES, nb * 3, d * 3)
        vus, dens = np.frombuffer(vus.read(), '<u4') > 0, np.frombuffer(densite.read(), '<u4')
        lots, o = {}, 0
        for cle, k, nb in table:
            pos, nor, uv, tri, lum, col, mel = self.lots[cle][k]
            tri = tri[vus[o:o + nb]]
            o += nb
            if len(tri):
                g, tri = np.unique(tri, return_inverse=True)
                p = lambda a: None if a is None else a[g]
                lots.setdefault(cle, []).append((pos[g], nor[g], uv[g], tri.reshape(-1, 3), (lum[0], lum[1][g]) if lum else None, p(col), p(mel)))
        for cle, d in zip(cles, dens):
            base = self.vmts.get(cle[0], {})
            for t in (base.get('$basetexture'), base.get('$basetexture2')):
                if t:
                    t = t.lower().replace('\\', '/').removesuffix('.vtf')
                    self.besoin[t] = max(self.besoin.get(t, 0), int(d) * 1080 / haut)  # pour un écran de 1080 lignes
        self.lots = lots
        self.journal.append(f'{len(un)} cadrages dessinés, {vus.sum()} triangles vus sur {len(vus)}')

    def rang(self, mat):
        """0 : murs pleins, 1 : pleins des deux côtés, 2 : ce qui laisse voir derrière."""
        v = self.vmts.get(mat, {})
        tr, dec, _, _ = self.genre(mat)
        return 2 if tr or dec or v.get('shader') == 'water' else int(v.get('$nocull') == '1')

    # --- écriture ---
    def image(self, chemin, dossier, alpha):
        cle = chemin.lower().replace('\\', '/').removesuffix('.vtf')
        if (cle, alpha) in self.images:
            return self.images[cle, alpha]
        p = trouver(self.racine, f'materials/{cle}.vtf')
        if not p:
            self.journal.append(f'texture absente : {cle}')
            self.images[cle, alpha] = None
            return None
        im = lire_vtf(p)
        cote = self.cote_max
        while self.besoin and cote > 64 and cote / 2 >= self.besoin.get(cle, 0) * 0.8:
            cote //= 2
        im = reduire(im, cote)
        nom = cle.replace('/', '_') + ('.png' if alpha else '.jpg')
        (im if alpha else im.convert('RGB')).save(os.path.join(dossier, 'textures', nom), quality=92)
        self.images[cle, alpha] = 'textures/' + nom
        return self.images[cle, alpha]

    def soleil(self):
        e = next((e for e in self.bsp.entites if e.get('classname') == 'light_environment'), None)
        if not e:
            return None
        a = vecteur(e.get('angles'))
        t, l = math.radians(-float(e.get('pitch', -a[0]) or 0)), math.radians(a[1])
        d = np.array([math.cos(t) * math.cos(l), math.cos(t) * math.sin(l), -math.sin(t)]) @ self.tour.T @ AXES.T  # sens dans lequel va la lumière
        nombres = lambda c: [float(x) for x in e.get(c, '255 255 255 200').split()]
        return {'direction': d.tolist(), 'couleur': nombres('_light')[:3], 'force': nombres('_light')[-1], 'ambiance': nombres('_ambient')[:3], 'force_ambiance': nombres('_ambient')[-1]}

    def brume(self, classe='env_fog_controller'):
        """Brume de la carte, ou du paysage lointain avec la classe sky_camera. La brume par défaut de la carte porte l'option 1."""
        l = [e for e in self.bsp.entites if e.get('classname') == classe]
        e = next((e for e in l if e.get('spawnflags') == '1'), l[0] if l else None)
        if not e or e.get('fogenable', '1') == '0':
            return None
        return {'couleur': [float(x) for x in e.get('fogcolor', '255 255 255').split()], 'debut': float(e.get('fogstart', 0)) * ECHELLE,
                'fin': float(e.get('fogend', 20000)) * ECHELLE, 'densite': float(e.get('fogmaxdensity', 1) or 1)}

    def panorama(self, nom, dossier, large=2048):
        """Assemble les 6 faces officielles du ciel en une seule image panoramique."""
        faces = {}
        for f in ('rt', 'lf', 'bk', 'ft', 'up', 'dn'):
            v = lire_vmt(self.racine, f'materials/skybox/{nom}{f}.vmt')
            p = trouver(self.racine, f"materials/{(v.get('$basetexture') or f'skybox/{nom}{f}')}.vtf") if v else None
            if p:
                im = lire_vtf(p).convert('RGB')
                faces[f] = np.asarray(im)
        if 'rt' not in faces or 'ft' not in faces:
            self.journal.append(f'ciel absent : {nom}')
            return None
        haut = large // 2
        lon, lat = np.meshgrid((np.arange(large) + 0.5) / large * 2 * np.pi, np.pi / 2 - (np.arange(haut) + 0.5) / haut * np.pi)
        # Direction Godot de chaque point du panorama, ramenée dans les axes de la carte
        g = np.stack([-np.sin(lon) * np.cos(lat), np.sin(lat), np.cos(lon) * np.cos(lat)], -1)
        s = g @ AXES @ self.tour
        x, y, z = s[..., 0], s[..., 1], s[..., 2]
        r = np.zeros((haut, large, 3), np.uint8)
        ax, ay, az = np.abs(x), np.abs(y), np.abs(z)
        # face : (condition, profondeur, horizontale vers la droite, verticale vers le bas)
        cas = {'rt': ((ax >= ay) & (ax >= az) & (x > 0), ax, -y, -z), 'lf': ((ax >= ay) & (ax >= az) & (x <= 0), ax, y, -z),
               'bk': ((ay > ax) & (ay >= az) & (y > 0), ay, x, -z), 'ft': ((ay > ax) & (ay >= az) & (y <= 0), ay, -x, -z),
               'up': ((az > ax) & (az > ay) & (z > 0), az, -y, x), 'dn': ((az > ax) & (az > ay) & (z <= 0), az, -y, -x)}
        for f, (c, m, u, v) in cas.items():
            if f not in faces:
                continue
            im = faces[f]
            h, l = im.shape[:2]
            px = np.clip(((u[c] / m[c] + 1) / 2 * l).astype(int), 0, l - 1)
            # Les faces de côté n'ont souvent que leur moitié haute
            py = (v[c] / m[c] + 1) / 2 * l
            py = np.clip(py.astype(int), 0, h - 1)
            r[c] = im[py, px]
        nom_f = 'textures/ciel_' + nom + '.jpg'
        Image.fromarray(r).save(os.path.join(dossier, nom_f), quality=90)
        return nom_f

    def ecrire(self, sortie):
        dossier = os.path.dirname(os.path.abspath(sortie))
        os.makedirs(os.path.join(dossier, 'textures'), exist_ok=True)
        self.images = {}
        places, im, larg, haut = self.atlas.ranger({l[4][0] for lots in self.lots.values() for l in lots if l[4]})
        nom_lum = os.path.basename(sortie)[:-4] + '_lumiere.png'
        Image.fromarray(encoder(im)).save(os.path.join(dossier, nom_lum))
        g, fiche, total = Glb(), {}, 0
        J = g.j
        J['nodes'].append({'name': os.path.basename(sortie)[:-4], 'children': []})
        J['scenes'][0]['nodes'] = [0]
        for (mat, sorte, ciel), lots in sorted(self.lots.items()):
            v = self.vmts.get(mat, {})
            nom = f'{mat.replace("/", "_")}__{sorte}'
            transparent, decoupe, base, braise = self.genre(mat)  # braise : l'alpha dit ce qui brille
            t1 = self.image(base, dossier, transparent or decoupe or braise) if base else None
            t2 = self.image(v['$basetexture2'], dossier, False) if v.get('$basetexture2') else None
            if nom not in fiche:
                fiche[nom] = {'image': t1, 'image2': t2, 'sorte': sorte, 'melange': transparent, 'decoupe': decoupe, 'deux_faces': v.get('$nocull') == '1',
                              'eau': v.get('shader') == 'water', 'lumineux': v.get('shader') == 'unlitgeneric', 'braise': braise, 'numero': len(J['materials'])}
                J['materials'].append({'name': nom, 'pbrMetallicRoughness': {'metallicFactor': 0.0, 'roughnessFactor': 1.0}})
            pos, nor, uv, tri, lum, col, n = [], [], [], [], [], [], 0
            for p, no, u, t, l, c, me in lots:
                pos.append(p); nor.append(no); uv.append(u); tri.append(t + n)
                n += len(p)
                if l:
                    x, y = places[l[0]]
                    lum.append((l[1] + [x, y]) / [larg, haut])
                    col.append(np.repeat((np.clip(me, 0, 1) * 255)[:, None], 4, 1).astype(np.uint8))
                else:
                    col.append(np.hstack([encoder(c), np.full((len(p), 1), 255, np.uint8)]))
            tri = np.concatenate(tri)
            total += len(tri)
            f32 = lambda a: np.concatenate(a).astype(np.float32)
            att = {'POSITION': g.acces(f32(pos), 'VEC3', True, 34962), 'NORMAL': g.acces(f32(nor), 'VEC3', False, 34962), 'TEXCOORD_0': g.acces(f32(uv), 'VEC2', False, 34962)}
            if lum:
                att['TEXCOORD_1'] = g.acces(f32(lum), 'VEC2', False, 34962)
            att['COLOR_0'] = g.acces(np.concatenate(col), 'VEC4', False, 34962)
            J['accessors'][-1]['normalized'] = True
            # Godot attend le sens inverse de glTF : c'est l'import qui s'en charge, on écrit donc en sens glTF (antihoraire vu de face)
            ind = g.acces(tri.ravel().astype(np.uint32), 'SCALAR', False, 34963)
            J['meshes'].append({'name': nom, 'primitives': [{'attributes': att, 'indices': ind, 'material': fiche[nom]['numero']}]})
            J['nodes'].append({'name': ('ciel_' if ciel else '') + nom, 'mesh': len(J['meshes']) - 1})
            J['nodes'][0]['children'].append(len(J['nodes']) - 1)
        g.ecrire(sortie)
        monde = self.bsp.entites[0]
        json.dump({'carte': self.bsp.nom, 'ciel': self.panorama(monde.get('skyname', ''), dossier), 'soleil': self.soleil(), 'brume': self.brume(), 'brume_ciel': self.brume('sky_camera'), 'lumiere': nom_lum, 'surdebit': SURDEBIT, 'matieres': fiche}, open(sortie[:-4] + '.json', 'w'), ensure_ascii=False, indent=1)
        return {'triangles': total, 'matieres': len(fiche), 'lumiere': (larg, haut), 'octets': os.path.getsize(sortie),
                'textures': sum(os.path.getsize(os.path.join(dossier, x)) for x in {i for i in self.images.values() if i})}


def vecteur(t):
    return np.array([float(x) for x in t.split()]) if t else np.zeros(3)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('racine')
    a.add_argument('carte')
    a.add_argument('-o', '--sortie')
    a.add_argument('--infos', action='store_true')
    a.add_argument('--centre', default='0,0,0')
    a.add_argument('--rayon', type=float, default=2500)
    a.add_argument('--tourne', type=float, default=0, help='degrés, autour de la verticale')
    a.add_argument('--texture', type=int, default=512)
    a.add_argument('--vues', nargs='*', default=[])
    x = a.parse_args()
    b = Bsp(trouver(x.racine, x.carte))
    if x.infos or not x.sortie:
        from collections import Counter
        print(f'{b.nom} version {b.version}, {len(b.faces)} faces, {len(b.dispinfo)} terrains, {len(b.objets)} objets posés, lumière {"HDR" if b.hdr else "LDR"} {len(b.lumiere)} octets')
        print('taille :', b.modeles[0]['min'], b.modeles[0]['max'], 'ciel :', b.entites[0].get('skyname'))
        print(Counter(e.get('classname') for e in b.entites).most_common(40))
        for e in b.entites:
            if e.get('classname') in ('team_control_point', 'item_teamflag', 'sky_camera', 'light_environment', 'info_observer_point', 'env_fog_controller'):
                print({k: v for k, v in e.items() if k in ('classname', 'origin', 'targetname', 'angles', '_light', 'pitch', 'scale', 'fogcolor', 'fogstart', 'fogend', 'point_printname', 'TeamNum')})
        return
    c = Convertisseur(x.racine, b, [float(v) for v in x.centre.split(',')], x.rayon, x.tourne, x.texture)
    origines = {0: np.zeros(3)}
    mobiles = []
    for e in b.entites:
        n = e.get('model', '')
        if n.startswith('*') and e.get('classname') in ('func_brush', 'func_door', 'func_door_rotating', 'func_illusionary', 'func_wall', 'func_tracktrain', 'func_breakable', 'func_lod', 'func_movelinear'):
            origines[int(n[1:])] = vecteur(e.get('origin'))
        elif n.lower().endswith('.mdl') and e.get('classname', '').startswith('prop_'):
            mobiles.append({'modele': n, 'pos': vecteur(e.get('origin')), 'angles': vecteur(e.get('angles')), 'peau': int(e.get('skin', 0) or 0), 'num': None})
    c.murs(origines)
    c.objets(b.objets + mobiles)
    if x.vues:
        c.elaguer([v for f in x.vues for v in json.load(open(f))])
    r = c.ecrire(x.sortie)
    print(json.dumps(r, ensure_ascii=False))
    from collections import Counter
    for j, n in Counter(c.journal).most_common(40):
        print('  ', j, f'x{n}' if n > 1 else '')


if __name__ == '__main__':
    main()

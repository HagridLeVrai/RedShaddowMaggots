"""vpk.py <dir.vpk> <regex> : dit dans quel morceau est chaque fichier. Avec -x <dossier des morceaux> <sortie> : les extrait."""
import sys,struct,re,os
def lire(p):
    b=open(p,'rb').read(); sig,ver,taille=struct.unpack('<III',b[:12]); i=28 if ver==2 else 12; r=[]
    def mot():
        nonlocal i
        j=b.index(b'\0',i); s=b[i:j].decode('latin1'); i=j+1; return s
    while True:
        ext=mot()
        if not ext: break
        while True:
            d=mot()
            if not d: break
            while True:
                n=mot()
                if not n: break
                crc,pre,arch,off,lon,_=struct.unpack('<IHHIIH',b[i:i+18]); i+=18; avant=b[i:i+pre]; i+=pre
                r.append((f'{d}/{n}.{ext}' if d.strip() else f'{n}.{ext}',arch,off,lon,avant))
    return r
if __name__=='__main__':
    l=[x for x in lire(sys.argv[1]) if re.search(sys.argv[2],x[0],re.I)]
    if len(sys.argv)>4:
        base=os.path.basename(sys.argv[1]).replace('_dir.vpk','')
        racine=os.path.realpath(sys.argv[5])
        with open(sys.argv[1],'rb') as f: _,ver,taille=struct.unpack('<III',f.read(12)); debut=taille+(28 if ver==2 else 12)
        for n,a,o,t,av in l:
            c=os.path.realpath(os.path.join(racine,n)); assert c.startswith(racine+os.sep)
            os.makedirs(os.path.dirname(c),exist_ok=True)
            d=b''
            if t: # sinon tout le fichier tient dans l'index
                with open(sys.argv[1] if a==0x7fff else os.path.join(sys.argv[4],f'{base}_{a:03d}.vpk'),'rb') as f: f.seek(o+(debut if a==0x7fff else 0)); d=f.read(t)
            open(c,'wb').write(av+d)
        print(len(l),'fichiers')
    else:
        for n,a,o,t,av in l: print(a,o,t,n)

"""Makes every theme picture: python3 build.py <folder with 3D renders> <output folder> [theme id ...]"""
import base64,json,os,re,subprocess,sys,time,shutil
import xml.etree.ElementTree as ET
HERE=os.path.dirname(os.path.abspath(__file__)); R3,OUT=map(os.path.abspath,sys.argv[1:3]); ONLY=sys.argv[3:]
ns={}; exec(open(HERE+'/scenes.py').read(),ns); S,m,W,H=ns['S'],ns['m'],ns['W'],ns['H']
IDS=dict(zip(S,['kota','taman','laut','gunung','benang','meja','bakso','mendung','balon','piksel','kapur','cat-air','kertas','komik','anime']))
LIGHT={
'kota':{'#0f1c42':'#bfe0fb','#1c2f60':'#dcedfb','#152650':'#abcbee','#24407a':'#6d97d3','#1a3162':'#5480c0','#ffc857':'#fff2b8','#0a1433':'#a8cbea','#ffe3a0':'#ffcf47','#efc877':'#ffe08a','#f4efe2':'#ffffff','#c9c3b4':'#d5d9e2'},
'taman':{'#0c3a2d':'#e4f2d6','#0a3126':'#d6ebc4','#07241b':'#b4d99a','#7fd0e8':'#2f9fcc','#fff0d8':'#ffffff','#f7dcb8':'#ffdca6'},
'laut':{'#08323f':'#bfe9ec','#083040':'#d4f1ee','#6fd6d8':'#ffffff','#58c3c6':'#3fb4c0','#c9f5ee':'#2a93a6','#06252f':'#f3deac','#ffb74a':'#ff8f5a'},
'gunung':{'#43162b':'#ffe2cf','#511a2f':'#ffd8c2','#5a1d30':'#ffdcc8','#8f3036':'#ffbb9b','#c04a3b':'#ff9f7d','#2c0c1d':'#f0ad90','#35101f':'#f7c0a3','#ffd9a8':'#fff6ea','#7a2537':'#b5473f'},
'benang':{'#191a2b':'#e9e4f7','#0d0e1b':'#cfc6ea','#1a1b2e':'#bdb2df','#fff6dd':'#8d7cc8'},
'meja':{'#3b2219':'#f6e7d2','#44281d':'#f0dcc0','#1d0f0a':'#ddb98c','#f3dcb4':'#c98f5a','#fff4dd':'#a87f5c','#e9e2d6':'#8d99a6','#c9bfae':'#6f7b88','#ffd98a':'#ffc23d'},
'bakso':{'#0b2a30':'#d5efe9','#0e333a':'#c6e8e0','#05171b':'#9fd3c6','#ffd166':'#ffb01f'},
'mendung':{'#560f1d':'#fbe9d7','#64121f':'#f8ddc6','#2c0610':'#eab79c','#f2b84b':'#c0392b'},
'balon':{'#1c3552':'#bfe3fb','#23415f':'#cdeafc','#2b4c6c':'#b2daf5','#0b1a2b':'#a5d29a','#dfeaf2':'#ffffff','#f6e7c8':'#8a6a45'},
'piksel':{'#152238':'#9fdcf7','#1a2b47':'#b4e5f9','#274570':'#7cc8ea','#0a1220':'#8fd08a'},
'kapur':{'#1c2b27':'#f7f3e8','#f4f1e6':'#5b6470','#ffd65c':'#e39a00','#ff9aa8':'#e5486a','#8fd8c4':'#1c9c86','#ffb347':'#f0781e','"#ffffff"':'"#333333"'},
'cat-air':{'#0b2738':'#e3f1ef','#081c2a':'#b7dadb','#bfeef0':'#3d9aa8','#fff4e4':'#ffffff'},
'kertas':{'#1d2b4a':'#f4ecdc','#a83f5c':'#ef8f9a','#04101c':'#5a3a28','flood-opacity=".75"':'flood-opacity=".45"'},
'komik':{'#12204d':'#fff6d6','#1b2f6b':'#ffdf8a','#070b19':'#8fdcf0'},
'anime':{'#0f1f52':'#7cc4f5','#1b2f6a':'#a5d8f8','#2b3a78':'#d3ecfb','#ffd27a':'#ffffff','#ff8f5e':'#ffe9c4','#c2527f':'#ffd7c9','#4a3c86':'#cfe8fa','#6a5a9a':'#93bfe4','#d9788c':'#cbe1f5','#ffb48e':'#ffffff','#fff0cf':'#ffffff','#141f4c':'#6d9ac4','#0a1430':'#3b5876','#0a1431':'#a9d39b','#1f3270':'#b9e1f9'},
}
def png(name): return 'data:image/png;base64,'+base64.b64encode(open(f'{R3}/{name}.png','rb').read()).decode()
def im(name,extra=''): return f'<image href="{png(name)}" width="{W}" height="{H}"{extra}/>'
SHELF={('desa','sun'):83,('desa','c1'):84,('desa','c2'):84,('clay','fish'):181,('clay','yarn'):181,('clay','cactus'):181,('balon','love'):84,('neon','ring1'):83.5,('neon','ring2'):83.5}
SHADE={'desa':('#04121c',.18),'balon':('#14020c',.36)}
def scene3(i,mode):
    src={'clay':'clay','voksel':'voksel','desa':'desa','balon-3d':'balon','neon':'neon'}[i]
    o=im(f'{src}-{mode}')
    if mode=='dark' and src in SHADE:
        c,a=SHADE[src]; o+=f'<defs><linearGradient id="sh"><stop offset=".34" stop-color="{c}" stop-opacity="0"/><stop offset=".5" stop-color="{c}" stop-opacity="{a}"/></linearGradient></defs><rect width="382" height="100" fill="url(#sh)"/>'
    if src=='neon' and mode=='light': o+='<rect width="382" height="226" fill="#fbf1ff" opacity=".55"/>'
    if src=='neon': o+='<defs><filter id="glow" x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation="5"/></filter></defs>'
    for n,anims,pivot in json.load(open(f'{R3}/{src}.json')):
        q=f'{src}-{mode}-{n}'; g=im(q)
        if src=='neon': g=im(q,' filter="url(#glow)" opacity=".85"')+im(q,' filter="url(#glow)" opacity=".5"')+g
        # Shelves in front of a part: it ends at the shelf's edge.
        y=SHELF.get((src,n)); o+=m(g,*anims,pivot=pivot,clip=y and [[0,0],[W,0],[W,y],[0,y]])
    return o
def scene(i,mode):
    names={v:k for k,v in IDS.items()}
    if i not in names: return scene3(i,mode)
    t=S[names[i]]
    if mode=='light':
        for a,b in LIGHT[i].items():
            assert a in t,(i,a); t=t.replace(a,b.replace('#','#\0'))   # \0 stops a new color from being replaced again
        t=t.replace('\0','')
    return t
def split(t):
    out=[]
    for q in re.split('(\x01.*?\x03)',t,flags=re.S):
        if q[:1]=='\x01': j,k=q[1:-1].split('\x02'); out.append((json.loads(j),k))
        elif re.search('<',re.sub(r'<defs>.*?</defs>|<clipPath.*?</clipPath>','',q,flags=re.S)): out.append((None,q))
    return out
def svg(body,defs=''): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">{defs}{body}</svg>'
ALL=[i for i in list(IDS.values())+['clay','voksel','desa','balon-3d','neon'] if not ONLY or i in ONLY]
cols=[]
for i in ALL:
    for mode in('dark','light'):
        t=scene(i,mode); defs=''.join(re.findall(r'<defs>.*?</defs>|<clipPath.*?</clipPath>',t,flags=re.S)); parts=split(t); still=''
        for n,(a,k) in enumerate(parts):
            ET.fromstring(svg(k).replace('href=','x='))
            c=a and a['clip']; still+=f'<clipPath id="K{n}"><path d="M{"L".join(f"{x} {y}" for x,y in c)}Z"/></clipPath><g clip-path="url(#K{n})">{k}</g>' if c else k
        cols.append((i,mode,[svg(still,defs)]+[svg(k,defs) for _,k in parts],[a for a,_ in parts]))
tmp=OUT+'-tmp'; shutil.rmtree(tmp,ignore_errors=True); os.makedirs(tmp); jobs=[]; plan=[]
for p in range(0,len(cols),4):
    page=cols[p:p+4]; rows=max(len(c[2]) for c in page); h=''
    for x,(i,mode,cells,anims) in enumerate(page):
        for y,c in enumerate(cells): h+=f'<img style="left:{x*W}px;top:{y*H}px" src="data:image/svg+xml;base64,{base64.b64encode(c.encode()).decode()}">'
        plan.append(dict(page=f'{tmp}/{p}.png',col=x,id=i,mode=mode,layers=anims))
    open(f'{tmp}/{p}.html','w').write(f'<style>body{{margin:0}}img{{position:absolute;width:{W}px;height:{H}px}}</style>{h}'); jobs.append((p,rows))
json.dump(plan,open(tmp+'/plan.json','w'))
def shoot(p,rows): return subprocess.Popen(['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome','--headless=new','--disable-gpu','--hide-scrollbars','--force-device-scale-factor=2','--default-background-color=00000000','--virtual-time-budget=8000',f'--user-data-dir={tmp}/prof{p}',f'--window-size={4*W},{rows*H}',f'--screenshot={tmp}/{p}.png',f'file://{tmp}/{p}.html'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
live=[]; t0=time.time()
while (jobs or live) and time.time()-t0<240:
    while jobs and len(live)<4: j=jobs.pop(0); live.append((j,shoot(*j)))
    time.sleep(.4)
    for q in live[:]:
        f=f'{tmp}/{q[0][0]}.png'
        if os.path.exists(f):
            a=os.path.getsize(f); time.sleep(.5)
            if a and a==os.path.getsize(f): q[1].kill(); q[1].wait(); live.remove(q)
for q in live: q[1].kill(); print('no picture for page',q[0])
subprocess.check_call([HERE+'/cut',tmp+'/plan.json',OUT]); shutil.rmtree(tmp,ignore_errors=True); print('done',round(time.time()-t0),'s')

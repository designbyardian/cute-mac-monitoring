import math,random,json
W,H=382,226
def flower(x,y,r,c,c2,heart,rot=0,n=6):
    p=''.join(f'<ellipse cx="0" cy="{-r*.62}" rx="{r*.34}" ry="{r*.42}" fill="{c if i%2 else c2}" transform="rotate({rot+i*360/n})"/>' for i in range(n))
    return f'<g transform="translate({x} {y})">{p}<circle r="{r*.27}" fill="{heart}"/></g>'
def leaf(x,y,l,a,c,v): return f'<g transform="translate({x} {y}) rotate({a})"><path d="M0 0Q{l*.32} {-l*.5} 0 {-l}Q{-l*.32} {-l*.5} 0 0Z" fill="{c}"/><path d="M0 0V{-l*.85}" stroke="{v}" stroke-width=".9"/></g>'
def stars(seed,n,box,c='#fff',o=.7):
    r=random.Random(seed);x0,y0,x1,y1=box
    return ''.join(f'<circle cx="{r.uniform(x0,x1):.1f}" cy="{r.uniform(y0,y1):.1f}" r="{r.choice([.6,.8,1.1])}" fill="{c}" opacity="{o}"/>' for _ in range(n))
S={}
def m(markup,*anims,pivot=None,hot=None,clip=None):
    """Marks a part that moves. Everything between two moving parts becomes one still picture.
    Moves: sway deg s | bob dx dy s | rise dx dy s | drift dx s | spin s | blink low s | flicker s | beat scale s
           | flap low s | hop dx dy s | path s x y x y ...     A trailing @n delays the start.
    hot: what changes while the Mac is too hot, as [degrees, dx, dy, opacity]."""
    return '\x01'+json.dumps(dict(anims=anims,pivot=pivot,hot=hot,clip=clip))+'\x02'+markup+'\x03'
def oval(cx,cy,rx,ry,n=40): return [[round(cx+rx*math.cos(2*math.pi*i/n),1),round(cy+ry*math.sin(2*math.pi*i/n),1)] for i in range(n)]
# 1 kota
r=random.Random(4); b=''; lit=['','']; nw=0
for x,w,t in [(140,20,138),(162,17,122),(181,24,146),(246,19,132),(267,22,116),(291,18,142)]:
    b+=f'<rect x="{x}" y="{t}" width="{w}" height="{226-t}" fill="#24407a"/><rect x="{x+w-4}" y="{t}" width="4" height="{226-t}" fill="#1a3162"/>'
    for yy in range(t+5,174,7):
        for xx in range(x+3,x+w-6,5):
            if r.random()<.62:
                nw+=1; q=f'<rect x="{xx}" y="{yy}" width="3" height="4" fill="#ffc857"/>'
                if nw%5<2: lit[nw%5]+=q
                else: b+=q
S['Kota malam']=f'''<defs><linearGradient id="a" x2="0" y2="1"><stop stop-color="#0f1c42"/><stop offset="1" stop-color="#1c2f60"/></linearGradient></defs>
<rect width="{W}" height="{H}" fill="url(#a)"/>{m(stars(2,12,(150,104,310,120)),'blink .25 3.4')}{m(stars(3,5,(4,4,20,40))+stars(5,4,(108,4,130,60)),'blink .3 4.6')}
<circle cx="62" cy="50" r="56" fill="#ffe3a0" opacity=".14"/>{m('<circle cx="62" cy="50" r="47" fill="#ffe3a0"/><circle cx="30" cy="38" r="6" fill="#efc877"/><circle cx="98" cy="56" r="5" fill="#efc877"/><circle cx="28" cy="62" r="3.5" fill="#efc877"/>','sway 14 16',pivot=(62,50))}
<path d="M0 134h20v-10h16v14h22v-20h18v14h20v-8h20v16h40v96H0zM310 134h14v-16h20v10h14v-14h16v8h20v104H310z" fill="#152650"/>{b}{m(lit[0],'blink .05 7')}{m(lit[1],'blink .05 9@4')}
<path d="M221 176L224.500 126H229.500L233 176Z" fill="#f4efe2"/><path d="M227 176V126H229.500L233 176Z" fill="#c9c3b4"/><path d="M216 160h22l-4 5h-14z" fill="#f4efe2"/><rect x="221.500" y="122" width="11" height="4" rx="1" fill="#f4efe2"/>{m('<path d="M227 107c5 6 6 9 4 13q-4 4-8 0c-2-4 3-6 4-13z" fill="#ffb52e"/>','sway 7 .9','beat 1.14 .7',pivot=(227,121))}
<path d="M0 84L30 79H92L134 102H0Z" fill="#0a1433"/><path d="M0 178H382V226H0Z" fill="#0a1433"/>'''
# 2 taman
def bloom(stem,fl,base,sway,hot): return m(f'<path d="{stem}" stroke="#54b87c" stroke-width="2.500" fill="none"/>'+fl,sway,pivot=base,hot=hot)
S['Taman bunga']=f'''<rect width="{W}" height="{H}" fill="#0c3a2d"/><path d="M124 0H382V80Q250 120 124 84Z" fill="#0a3126"/>
{m(flower(62,50,62,'#f28b94','#e5707f','#ffd27a',30,8),'sway 9 9',pivot=(62,50))}
{leaf(168,186,62,-22,'#2f8a5b','#1d6843')}{leaf(196,188,50,16,'#3da36c','#1d6843')}{leaf(238,188,56,-18,'#2f8a5b','#1d6843')}{leaf(262,188,64,20,'#3da36c','#1d6843')}{leaf(300,188,44,10,'#2f8a5b','#1d6843')}{leaf(146,186,40,-24,'#3da36c','#1d6843')}
{bloom('M172 182Q168 160 172 146',flower(172,143,21,'#ffc34d','#f5a92e','#8a3d1c',10),(172,184),'sway 5 3.6',[24,-4,9,1])}{bloom('M282 182Q276 164 282 146',flower(281,144,23,'#f28b94','#e5707f','#ffd27a',18),(282,184),'sway 5 4.2@1',[-30,8,9,1])}{bloom('M222 182Q228 160 220 134',flower(220,130,25,'#fff0d8','#f7dcb8','#f28b3a',0),(222,184),'sway 4 5@.6',[12,0,15,1])}
{m('<g transform="translate(252 116) rotate(-14)"><path d="M0 0C-3-11-13-10-11-3C-10 2-4 2 0 0C-7 2-8 9-3 8C0 7 0 3 0 0C3-11 13-10 11-3C10 2 4 2 0 0C7 2 8 9 3 8C0 7 0 3 0 0" fill="#7fd0e8"/><path d="M0-4V6" stroke="#0a2a21" stroke-width="1.400"/></g>','flap .35 .42','path 13 0 0 14 6 32 -2 44 8 24 12 4 4 -18 2 -52 -2 -66 6 -40 8 -14 -4',hot=[0,40,-60,0])}
<path d="M0 86Q20 74 42 82Q62 74 84 82Q106 78 136 102H0Z" fill="#07241b"/><path d="M0 102H132Q144 140 132 180H0Z" fill="#0a3126"/>
<path d="M0 180Q30 172 60 179T130 179T200 179T270 179T382 176V226H0Z" fill="#07241b"/>'''
# 3 laut
def fish(x,y,s,c,d,f=1): return f'<g transform="translate({x} {y}) scale({s*f} {s})"><path d="M-13 0L-23-8Q-20 0-23 8Z" fill="{d}"/><path d="M-3-8Q2-16 8-7Z" fill="{d}"/><ellipse rx="15" ry="9.500" fill="{c}"/><path d="M3-9Q-2 0 3 9L-2 9.200Q-7 0-2-9.200Z" fill="#fff3df"/><circle cx="8.500" cy="-2" r="2.300" fill="#fff"/><circle cx="9" cy="-2" r="1.300" fill="#10222b"/></g>'
S['Bawah laut']=f'''<defs><linearGradient id="c" x2="0" y2="1"><stop stop-color="#08323f"/><stop offset="1" stop-color="#083040"/></linearGradient></defs><rect width="{W}" height="{H}" fill="url(#c)"/>
<path d="M130 0H160L120 226H60ZM210 0H226L214 226H170ZM290 0H330L340 226H270Z" fill="#6fd6d8" opacity=".05"/>
<circle cx="62" cy="50" r="48" fill="#58c3c6"/><circle cx="62" cy="50" r="48" fill="none" stroke="#c9f5ee" stroke-width="2"/><path d="M24 38Q30 18 48 11" stroke="#fff" stroke-width="4" stroke-linecap="round" fill="none"/>{m('<circle cx="116" cy="22" r="4" fill="none" stroke="#c9f5ee" stroke-width="1.500"/>','rise 3 -18 4')}{m('<circle cx="8" cy="20" r="3" fill="none" stroke="#c9f5ee" stroke-width="1.500"/>','rise 2 -16 5@2')}
{m('<path d="M148 184Q140 166 148 154T146 130" stroke="#36b083" stroke-width="5" stroke-linecap="round" fill="none"/>','sway 6 3.8',pivot=(148,184))}{m('<path d="M156 184Q163 168 156 158T160 142" stroke="#36b083" stroke-width="5" stroke-linecap="round" fill="none"/>','sway 8 3.1@.7',pivot=(156,184))}
<path d="M288 182V150M288 170Q276 168 276 154M288 164Q301 162 301 146M276 160Q269 158 269 150" stroke="#ff7d6b" stroke-width="6" stroke-linecap="round" fill="none"/>
{m(fish(208,126,1.05,'#ff9a3c','#ec6f24'),'path 9 0 0 12 -4 24 0 12 5 -8 3 -18 -3','sway 4 1.6')}{m(fish(252,142,.7,'#ffd152','#eeae27'),'path 7 0 0 10 4 4 9 -10 5 -8 -3','sway 5 1.3')}{m(fish(196,158,.72,'#ffd152','#eeae27',-1),'path 8 0 0 -10 3 -18 -2 -4 -6 10 -2','sway 5 1.5')}
{''.join(m(f'<circle cx="{x}" cy="{y}" r="{q}" fill="none" stroke="#c9f5ee" stroke-width="1.300"/>',a) for x,y,q,a in [(236,170,3,'rise 4 -58 5'),(244,168,1.8,'rise -4 -54 4@1.5'),(178,168,2,'rise 5 -50 6@3'),(264,166,2.4,'rise 3 -52 5.5@2.4')])}
<path d="M226 180l3.500-8 3.500 8 8 .5-6 5 2 8-7.500-4.500-7.500 4.500 2-8-6-5z" fill="#ffb74a" transform="translate(5 -4) scale(.98)"/>
<path d="M0 86Q30 76 62 82Q104 84 136 102H0Z" fill="#06252f"/><path d="M0 182Q60 170 130 179T250 178T382 174V226H0Z" fill="#06252f"/>'''
# 4 senja
S['Gunung senja']=f'''<rect width="{W}" height="{H}" fill="#43162b"/><path d="M0 60Q90 40 180 66T382 58V226H0Z" fill="#511a2f"/><path d="M0 104H382V226H0Z" fill="#5a1d30"/>
<defs><linearGradient id="a"><stop offset=".08" stop-color="#8f3036" stop-opacity="0"/><stop offset=".4" stop-color="#8f3036"/><stop offset=".68" stop-color="#8f3036"/><stop offset="1" stop-color="#8f3036" stop-opacity="0"/></linearGradient><linearGradient id="c"><stop offset=".1" stop-color="#c04a3b" stop-opacity="0"/><stop offset=".42" stop-color="#c04a3b"/><stop offset=".64" stop-color="#c04a3b"/><stop offset=".95" stop-color="#c04a3b" stop-opacity="0"/></linearGradient></defs><path d="M118 180V128Q176 104 226 112T336 122V180Z" fill="url(#a)"/><path d="M118 180V146Q184 126 226 134T336 144V180Z" fill="url(#c)"/>
<circle cx="62" cy="50" r="58" fill="#ffb04f" opacity=".2"/>{m('<circle cx="62" cy="50" r="48" fill="#ffb04f"/>','beat 1.05 5')}<circle cx="62" cy="50" r="38" fill="#ffc977"/>
<path d="M150 180Q196 160 219 120H237Q260 160 308 180Z" fill="#ef7f45"/><path d="M228 120H237Q260 160 308 180H222Q236 150 228 120Z" fill="#7a2537"/><path d="M219 120H237L243 131L237 128L232 134L227 128L221 134L213 131Z" fill="#fff0da"/>
{''.join(m('<path transform="translate(0 6)" d="M228 115q-6-1-5-5q-6-7 3-7q4-5 9-1q9-2 7 5q-1 5-8 4q-2 4-6 4z" fill="#ffd9a8"/>',f'rise {dx} -13 5@{d}',hot=[0,0,-5,1]) for dx,d in ((9,0),(-7,1.7),(4,3.4)))}
{m('<path d="M262 108q4-4 7 0q3-4 7 0" stroke="#3a1024" stroke-width="1.600" fill="none"/>','drift 60 16')}{m('<path d="M280 118q3-3 5 0q2-3 5 0" stroke="#3a1024" stroke-width="1.600" fill="none"/>','drift 46 13@5')}
{m('<path d="M298 184Q301 164 296 146" stroke="#2c0c1e" stroke-width="3" fill="none"/><path d="M296 146Q284 138 279 148Q288 143 296 146Q286 146 285 156Q290 148 296 146Q306 136 311 147Q303 142 296 146Q306 147 306 156Q302 148 296 146Q297 136 290 134Q293 140 296 146" fill="#2c0c1e" stroke="#2c0c1e" stroke-width="1.500"/>','sway 4 3.4',pivot=(298,184))}
<path d="M0 88Q40 74 78 82Q108 86 136 102H0Z" fill="#2c0c1d"/><path d="M0 180Q80 168 170 178T382 172V226H0Z" fill="#35101f"/><path d="M0 200Q90 190 180 202T382 194V226H0Z" fill="#2c0c1d"/>'''
# 5 benang
import itertools
yarn=''.join(f'<path d="M{62-47} {50+o}Q62 {50+o-26} {62+47} {50+o}" />' for o in range(-40,70,9))
yarn2=''.join(f'<path d="M{62+o} 2Q{62+o+22} 50 {62+o} 98"/>' for o in range(-52,-14,8))
S['Planet benang']=f'''<defs><clipPath id="y"><circle cx="62" cy="50" r="48"/></clipPath><clipPath id="p"><circle cx="212" cy="136" r="19"/></clipPath></defs>
<rect width="{W}" height="{H}" fill="#191a2b"/>{stars(8,14,(140,103,312,176),'#fff6dd',.9)}{m(stars(18,13,(140,103,312,176),'#fff6dd',.9),'blink .1 2.8')}{m(stars(9,12,(2,2,130,74),'#fff6dd',.9),'blink .2 3.6')}
{m(f'<circle cx="62" cy="50" r="48" fill="#ee5d43"/><g clip-path="url(#y)" fill="none" stroke="#ff9478" stroke-width="2.200">{yarn}<g stroke="#c43f2d">{yarn2}</g></g>','sway 16 8',pivot=(62,50))}
<path d="M100 78C140 82 146 112 152 142C160 170 204 176 238 164C254 158 258 150 252 142C246 134 252 124 268 122C284 120 298 130 304 138C296 148 280 156 266 152C254 148 252 146 246 152" fill="none" stroke="#ff7a5f" stroke-width="2.800" stroke-linecap="round" stroke-linejoin="round"/><circle cx="290" cy="134" r="2" fill="#fff6dd"/>
{m('<circle cx="212" cy="136" r="19" fill="#38b6a6"/><g clip-path="url(#p)"><path d="M190 126Q212 134 234 124V132Q212 142 190 134ZM190 146Q212 154 234 144V149Q212 159 190 151Z" fill="#7fe0cd"/><path d="M224 110Q236 136 214 158H240V110Z" fill="#1f7f79" opacity=".55"/></g> <path d="M194 143Q176 154 184 157Q200 160 226 144Q247 131 240 126Q237 124 230 127" fill="none" stroke="#ffd37a" stroke-width="3.200" stroke-linecap="round"/>','bob 0 -5 4.4','sway 5 6.2')}
<path d="M0 86Q34 76 66 82Q106 86 136 102H0Z" fill="#0d0e1b"/><path d="M0 182Q90 168 180 178T382 174V226H0Z" fill="#0d0e1b"/><g fill="#1a1b2e"><ellipse cx="150" cy="188" rx="12" ry="2.500"/><ellipse cx="300" cy="184" rx="14" ry="2.500"/><ellipse cx="40" cy="190" rx="10" ry="2"/></g>'''

def base(c): return f'<path d="M0 84Q30 74 62 78T108 80Q124 86 138 102H0Z" fill="{c}"/>'
# 6 meja kerja
rain=[''.join(f'<path d="M{x} {y}l-4 9"/>' for x,y in q) for q in ([(28,20),(56,4),(100,22),(20,48),(84,2)],[(42,4),(78,4),(108,40),(94,12),(30,38)])]
S['Meja kerja hujan']=f'''<rect width="{W}" height="{H}" fill="#3b2219"/><path d="M0 104H382V180H0Z" fill="#44281d"/>
<circle cx="62" cy="50" r="52" fill="#f3dcb4"/><circle cx="62" cy="50" r="46" fill="#6fa9bd"/><path d="M16 56Q30 44 40 52V30h12v-10h14v18h14v-8h14v22q8-4 14 4V96H16Z" fill="#477f96"/>{''.join(m(f'<g stroke="#d9f0f4" stroke-width="1.800" stroke-linecap="round">{q}</g>',f'rise -8 22 .9@{d}',clip=oval(62,50,46,46)) for q,d in ((rain[0],0),(rain[1],.45)))}<path d="M60 4h4v92h-4z" fill="#f3dcb4"/>
{m('<path d="M176 132L146 178H214Z" fill="#ffd98a" opacity=".32"/>','blink .55 4')}<path d="M154 178V146L172 122" stroke="#e9b44c" stroke-width="3.500" stroke-linecap="round" stroke-linejoin="round" fill="none"/><path d="M165 118L182 128Q186 136 178 140L160 130Q158 122 165 118Z" fill="#e85d3f"/><circle cx="172" cy="137" r="4" fill="#fff1c4"/><rect x="144" y="174" width="20" height="4" rx="2" fill="#e85d3f"/>
<rect x="196" y="136" width="58" height="38" rx="3" fill="#e9e2d6"/><rect x="199" y="139" width="52" height="32" rx="1" fill="#17353a"/>{m('<circle cx="246" cy="145" r="3" fill="#5fd6b0"/>','beat 1.9 1.4','blink .35 1.4')}<path d="M204 164l9-8 8 4 10-13 8 6 7-8" stroke="#5fd6b0" stroke-width="2.400" fill="none" stroke-linecap="round" stroke-linejoin="round"/><path d="M190 174h70l3 4h-76z" fill="#c9bfae"/>
<path d="M268 160h16v14q0 4-4 4h-8q-4 0-4-4z" fill="#f3dcb4"/><path d="M284 163q7 0 6 6t-7 5" stroke="#f3dcb4" stroke-width="2.400" fill="none"/>{''.join(m(f'<path d="M{x} 158q-4-5 0-9t0-9" stroke="#fff4dd" stroke-width="1.800" fill="none" stroke-linecap="round" opacity=".9"/>',f'rise 2 -13 3@{d}') for x,d in ((273,0),(280,1.5)))}
{m('<g transform="translate(-4 0) translate(303 178) scale(.86) translate(-303 -178)">'+leaf(303,162,38,-28,'#3f9e6a','#22694a')+'</g>','sway 4 3.4',pivot=(299,164))}<g transform="translate(-4 0) translate(303 178) scale(.86) translate(-303 -178)">{leaf(303,162,44,2,'#58bd82','#22694a')}</g>{m('<g transform="translate(-4 0) translate(303 178) scale(.86) translate(-303 -178)">'+leaf(303,162,34,30,'#3f9e6a','#22694a')+'</g>','sway 5 3@1',pivot=(299,164))}<g transform="translate(-4 0) translate(303 178) scale(.86) translate(-303 -178)"><path d="M294 160h19l-3 18h-13z" fill="#e85d3f"/><rect x="292" y="158" width="23" height="5" rx="1" fill="#c74730"/></g>
{base('#1d0f0a')}<path d="M0 178H382V226H0Z" fill="#1d0f0a"/>'''
# 7 kaki lima
def seg(i,n,r):
    a,b=2*math.pi*i/n,2*math.pi*(i+1)/n
    return f'<path d="M62 50L{62+r*math.cos(a):.1f} {50+r*math.sin(a):.1f}A{r} {r} 0 0 1 {62+r*math.cos(b):.1f} {50+r*math.sin(b):.1f}Z" fill="{["#e8433a","#fff0d2"][i%2]}"/>'
aw=''.join(f'<path d="M{166+i*13} 122h13v13a6.500 6.500 0 0 1-13 0z" fill="{["#e8433a","#fff0d2"][i%2]}"/>' for i in range(10))
bulbs=''.join(m(f'<circle cx="{x}" cy="{y}" r="6" fill="#ffd166" opacity=".25"/><circle cx="{x}" cy="{y}" r="2.800" fill="#ffd166"/>',f'blink .3 2.2@{x%3*.7:.1f}') for x,y in [(152,113),(180,115),(208,113),(236,110),(264,113),(292,115),(312,112)])
S['Gerobak bakso']=f'''<rect width="{W}" height="{H}" fill="#0b2a30"/><path d="M0 104H382V180H0Z" fill="#0e333a"/>
{m(''.join(seg(i,12,53) for i in range(12))+'<circle cx="62" cy="50" r="53" fill="none" stroke="#b52d2b" stroke-width="2.500"/>','spin 50',pivot=(62,50))}
<path d="M140 104Q166 116 194 112T250 106T318 108" stroke="#5d7f80" stroke-width="1.200" fill="none"/>{bulbs}
<path d="M172 128V150M290 128V150" stroke="#c98a4b" stroke-width="4"/><rect x="176" y="134" width="62" height="17" fill="#bfe6e2"/><g fill="#c78a5c"><circle cx="186" cy="147" r="4"/><circle cx="195" cy="147" r="4"/><circle cx="204" cy="147" r="4"/><circle cx="190" cy="141" r="4"/><circle cx="199" cy="141" r="4"/></g><path d="M214 151q0-8 8-8t8 8z" fill="#fff0d2"/><path d="M215 146q3-7 6-2q4-6 7 1" stroke="#f0b429" stroke-width="2" fill="none"/>
{''.join(m(f'<path d="M{x} 150q-3-3 0-6t0-6" stroke="#ffffff" stroke-width="1.700" fill="none" stroke-linecap="round"/>',f'rise 1 -9 2.8@{d}') for x,d in ((241,0),(246,1.4)))}<path d="M250 141h28v10h-28z" fill="#c9d3d6"/><path d="M247 138h34v4h-34z" fill="#eef3f4"/>{aw}
<rect x="166" y="151" width="130" height="22" rx="2" fill="#1f9e8a"/><rect x="166" y="151" width="130" height="4" fill="#ffd166"/><text x="222" y="168.500" font-family="Futura,system-ui" font-weight="700" font-size="12" letter-spacing="1.500" text-anchor="middle" fill="#fff0d2">BAKSO</text>
<g fill="#f7e3bd" stroke="#13262a" stroke-width="3"><circle cx="190" cy="173" r="7"/><circle cx="272" cy="173" r="7"/></g>
<path d="M303 178v-11h8v11M301 167h12" stroke="#e8433a" stroke-width="3.500" fill="none" stroke-linecap="round"/>
{base('#05171b')}<rect y="102" width="138" height="6" fill="#0e333a"/><path d="M0 180H382V226H0Z" fill="#05171b"/>'''
# 8 mega mendung
cl=['#14285e','#1f4796','#3b78c9','#83b8ea','#fff5e2']
def scal(r,n,rot): 
    p=[(62+r*math.cos(rot+2*math.pi*i/n),50+r*math.sin(rot+2*math.pi*i/n)) for i in range(n)]; q=2*r*math.sin(math.pi/n)/1.75
    return f'M{p[0][0]:.1f} {p[0][1]:.1f}'+''.join(f'A{q:.1f} {q:.1f} 0 0 1 {x:.1f} {y:.1f}' for x,y in p[1:]+p[:1])+'Z'
def cloud(x,y,s,f=1):
    o=''
    for i,c in enumerate(cl):
        k=s*(1-i*.17); o+=f'<path transform="translate({x} {y-i*1.6*s}) scale({k*f:.3f} {k:.3f})" fill="{c}" d="M-44 16Q-54 16-50 7Q-46 0-37 2Q-38-10-26-11Q-20-24-6-20Q4-28 14-18Q28-20 28-7Q40-9 42 1Q56 2 58 12Q50 8 45 14Q40 20 30 16Z"/>'
    return o
S['Mega mendung']=f'''<rect width="{W}" height="{H}" fill="#560f1d"/><path d="M0 104H382V180H0Z" fill="#64121f"/>
{m(''.join(f'<path d="{scal(r,9,.2)}" fill="{c}"/>' for r,c in zip([54,48,42,36,30],cl)),'sway 12 10',pivot=(62,50))}
{m(cloud(192,156,.95),'bob 5 0 6')}{m(cloud(268,130,.72,-1),'bob -7 0 7')}{m(cloud(284,164,.56),'bob -6 0 5')}{m(cloud(184,121,.42,-1),'bob 9 0 6.5')}
{m('<path fill="none" stroke="#f2b84b" stroke-width="1.500" stroke-linecap="round" d="M222 112q6-6 12 0M226 172q5-5 10 0M150 134q4-4 8 0M306 146q4-4 8 0"/>','bob 0 -2.5 3')}
{base('#2c0610')}<rect y="102" width="138" height="12" fill="#64121f"/><path d="M0 182Q22 174 44 182T88 182T132 182T176 182T220 182T264 182T308 182T382 180V226H0Z" fill="#2c0610"/>'''
# 9 balon udara
def balloon(x,y,s,a,b,d): 
    return f'<g transform="translate({x} {y}) scale({s})"><path d="M-9 19L-5 31M9 19L5 31M0 21V31" stroke="#f6e7c8" stroke-width="1.200"/><path d="M0-24C16-24 24-12 22 0C20 11 11 16 8 22H-8C-11 16-20 11-22 0C-24-12-16-24 0-24Z" fill="{a}"/><path d="M0-24C11-22 14-10 13 0C12 11 7 16 5 22H-5C-7 16-12 11-13 0C-14-10-11-22 0-24Z" fill="{b}"/><path d="M0-24C5-20 5-8 5 0C5 11 2 17 2 22H-2C-2 17-5 11-5 0C-5-8-5-20 0-24Z" fill="{a}"/><path d="M12-20C24-12 24 6 8 22L9 18C18 8 20-8 12-20Z" fill="{d}" opacity=".45"/><rect x="-6" y="31" width="12" height="8" rx="2" fill="#b9763c"/><rect x="-6.500" y="30" width="13" height="2.500" rx="1" fill="#e2a35c"/></g>'
cld=lambda x,y,s,o=1:f'<path transform="translate({x} {y}) scale({s})" opacity="{o}" d="M-20 6Q-26 6-25 0T-15-5Q-12-14-2-11Q8-17 13-6Q24-7 24 1T18 6Z" fill="#dfeaf2"/>'
S['Balon udara']=f'''<rect width="{W}" height="{H}" fill="#1c3552"/><path d="M0 104H382V182H0Z" fill="#23415f"/><path d="M0 146Q90 130 180 148T382 140V182H0Z" fill="#2b4c6c"/>
<clipPath id="y"><circle cx="62" cy="50" r="52"/></clipPath>{m('<g clip-path="url(#y)"><rect width="124" height="104" fill="#ff8a5c"/><ellipse cx="62" cy="50" rx="38" ry="54" fill="#fff0d0"/><ellipse cx="62" cy="50" rx="24" ry="54" fill="#ff8a5c"/><ellipse cx="62" cy="50" rx="9" ry="54" fill="#fff0d0"/></g>','sway 7 7',pivot=(62,50))}
{m(cld(168,122,.62),'bob 12 0 11')}{m(cld(296,164,.6),'bob -12 0 9')}{m(cld(236,168,.8,.9),'bob 14 0 13')}
{m(balloon(200,137,.86,'#f7c548','#e8743b','#9c3d1c'),'bob 0 -6 4.4','sway 2.5 4.4')}{m(balloon(254,129,.6,'#4cc3b0','#fff0d0','#175f5a'),'bob 0 -6 3.6@1','sway 2.5 3.6@1')}{m(balloon(294,131,.78,'#f0616d','#ffd9c2','#8d2338'),'bob 0 -6 5@2','sway 2.5 5@2')}{m(balloon(158,152,.42,'#fff0d0','#f0616d','#8d2338'),'bob 0 -6 3.2@.5','sway 2.5 3.2@.5')}
{base('#0b1a2b')}<path d="M0 182L34 176L70 182L120 174L168 182L214 175L262 183L312 174L382 181V226H0Z" fill="#0b1a2b"/>'''
# 10 piksel
P={'y':'#ffd23f','o':'#f08a24','g':'#b9c2cf','p':'#ff8fa3','k':'#10131a','w':'#ffffff','r':'#ff4d5e','b':'#8a4b2a','h':'#fff3b0','d':'#7c8798'}
def spr(x,y,s,m): return f'<g transform="translate({x} {y})" shape-rendering="crispEdges">'+''.join(f'<rect x="{i*s}" y="{j*s}" width="{s}" height="{s}" fill="{P[c]}"/>' for j,l in enumerate(m) for i,c in enumerate(l) if c in P)+'</g>'
mouse=['.......gg.gg.','.......gpggp.','p....ggggggg.','p...gggggkgg.','p..gggggggggp','.pggggggggggg','..gggggggggg.','...d.d..d.d..']
cheese=['......yy..','....yyyyy.','..yyyoyyyy','yyyyyyyyyy','hhhhhhhhhh','yyoyyyyoyy','yyyyyoyyyy']
heart=['.rr.rr.','rwrrrrr','rrrrrrr','.rrrrr.','..rrr..','...r...']
coin=['.yyy.','yhyyo','yhyyo','yhyyo','.ooo.']
px=6; sun=''
for j in range(-9,9):
    for i in range(-9,9):
        if (i+.5)**2+(j+.5)**2<78 and not(j in(3,6)): sun+=f'<rect x="{62+i*px}" y="{50+j*px}" width="{px}" height="{px}" fill="{["#ffd23f","#ff9f43","#ff6b57"][0 if j<-3 else 1 if j<2 else 2]}"/>'
def plat(x,y,n): return ''.join(f'<rect x="{x+i*12}" y="{y}" width="12" height="9" fill="#2fbf71"/><rect x="{x+i*12}" y="{y+3}" width="12" height="6" fill="#a4582f"/><rect x="{x+i*12+3}" y="{y+3}" width="3" height="3" fill="#2fbf71"/><rect x="{x+i*12+8}" y="{y+6}" width="3" height="2" fill="#7a3d20"/>' for i in range(n))
S['Gim piksel']=f'''<rect width="{W}" height="{H}" fill="#152238"/><g shape-rendering="crispEdges"><path d="M0 104H382V182H0Z" fill="#1a2b47"/></g>{m(sun,'hop 0 3 2.4')}<g shape-rendering="crispEdges">
<path d="M138 182V158h12v-9h12v-9h12v9h12v12h24v-9h12v-12h12v-9h12v9h12v12h12v9h24v12h24v9z" fill="#274570"/>{plat(150,168,6)}{plat(250,150,5)}</g>
{m(spr(163,144,3,mouse),'hop 9 -3 1.6')}{m(spr(265,129,3,cheese),'hop 0 -3 1.2')}{m(spr(214,132,3,coin),'flap .15 1.3')}{m(spr(233,120,3,coin),'flap .15 1.3@.4')}{m(spr(150,110,3,heart),'beat 1.16 .9')}{m(spr(175,110,3,heart),'beat 1.16 .9@.3')}
<g shape-rendering="crispEdges"><path d="M0 84H12V78H108V84H120V90H126V96H132V102H0Z" fill="#0a1220"/><rect y="102" width="138" height="6" fill="#1a2b47"/><path d="M0 182H382V226H0Z" fill="#0a1220"/></g>'''

R=random.Random(7)
# 11 kapur
def ch(d,c='#f4f1e6',w=2,f='none',o=.92): return f'<path d="{d}" fill="{f}" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" opacity="{o}"/>'
def k(q,*a,**w): q=f'<g filter="url(#chalk)">{q}</g>'; return m(q,*a,**w) if a else q
rays=''.join(ch(f'M{62+math.cos(a)*r1:.0f} {48+math.sin(a)*r1:.0f}L{62+math.cos(a)*r2:.0f} {48+math.sin(a)*r2:.0f}',c,2.4) for i in range(22) for a in [math.pi+i*math.pi/21*1.0] for r1,r2,c in [((50,62,'#ffd65c'),(50,57,'#ff9aa8'))[i%2]])
hatch=''.join(ch(f'M{x} 122l-7 14','#ffb347',1.1,o=.6) for x in range(196,222,5))
S['Coretan kapur']=f'''<defs><filter id="chalk" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".9" numOctaves="2" seed="3" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="2.2" result="d"/><feColorMatrix in="n" values="0 0 0 0 1 0 0 0 0 1 0 0 0 0 1 0 0 0 -5 3.3" result="m"/><feComposite in="d" in2="m" operator="in"/></filter>
<filter id="dust"><feTurbulence type="fractalNoise" baseFrequency=".012 .03" numOctaves="4" seed="8"/><feColorMatrix values="0 0 0 0 .75 0 0 0 0 .85 0 0 0 0 .8 .5 0 0 0 -.17"/></filter></defs>
<rect width="{W}" height="{H}" fill="#1c2b27"/><rect width="{W}" height="{H}" filter="url(#dust)" opacity=".28"/>
{k(rays,'sway 5 5',pivot=(62,48))}{k(ch('M8 66Q0 44 10 26M116 66Q124 44 114 26','#8fd8c4',2)+ch('M31 22a3 3 0 1 1-5 3a6 6 0 1 0 11-2a9 9 0 1 0-16 6','#ffd65c',2)+ch('M95 31q-8-8-3-12q4-2 5 3q3-6 7-3q4 5-9 12','#ff9aa8',2)+ch('M24 62l5 5 5-5M92 64l5 5 5-5','#8fd8c4',2),'blink .45 3')}
{k(ch('M186 134Q202 114 226 128Q232 132 236 136Q230 142 226 146Q202 158 186 134ZM188 134L172 122Q176 134 172 148Z','#ffb347',2.4)+hatch+ch('M224 134h.5','#ffffff',4)+ch('M214 124Q208 136 214 148','#ffb347',1.8),'bob 7 -3 3.6','sway 4 2.3')}
{k(ch('M243 134a3 3 0 1 0 .1 0','#8fd8c4',1.6),'rise 3 -22 3.6')}{k(ch('M250 130a2 2 0 1 0 .1 0','#8fd8c4',1.6),'rise -2 -20 3@1.4')}
{k(ch('M284 128a19 19 0 1 0 .1 0','#ff9aa8',2.4)+ch('M267 142Q284 130 301 144M266 150Q284 138 302 152M272 160Q286 148 299 158M276 130Q268 148 278 164M288 128Q282 146 290 166','#ff9aa8',1.6),'sway 14 4',pivot=(284,147))}{k(ch('M270 162Q250 176 236 166T206 170T170 164T146 172','#ff9aa8',2))}
{k(ch('M150 116l3 6 7 1-5 4 1 7-6-3-6 3 1-7-5-4 7-1z','#ffd65c',1.8),'sway 16 2.6','beat 1.12 1.9')}{k(ch('M160 156q-6-8-10-2t10 12q14-7 10-13t-10 3','#f4f1e6',1.8),'beat 1.15 1.1')}
{k(ch('M254 158l5-5 5 5 5-5','#ffd65c',1.8),'blink .1 1.6')}'''
# 12 cat air
def wash(d,c,o,k): return ''.join(f'<path d="{d}" fill="{c}" opacity="{o}" filter="url(#wc{(k+i)%3})"/>' for i in range(3))
def koi(x,y,s,rot,c): return f'<g transform="translate({x} {y}) rotate({rot}) scale({s})">'+wash('M-26 0Q-14-13 8-10Q24-8 28 0Q24 8 8 10Q-14 13-26 0Z','#fff4e4',.6,0)+wash('M-24 0Q-40-14-46-10Q-40-2-42 6Q-36 6-24 0Z','#ffd9c0',.45,1)+wash('M4-9Q2-20-8-21Q-6-14-8-9ZM4 9Q2 20-8 21Q-6 14-8 9Z','#ffd9c0',.4,2)+wash('M12-9Q24-7 26 0Q18 5 10 0ZM-14-8Q-2-13 4-5Q0 5-12 4Z',c,.5,1)+'<circle cx="22" cy="-4" r="1.500" fill="#1a2030"/><circle cx="22" cy="4" r="1.500" fill="#1a2030"/></g>'
pad=lambda x,y,r,a:f'<g transform="translate({x} {y}) rotate({a})">'+wash(f'M0 0L{r} {-r*.25}A{r} {r} 0 1 0 {r} {r*.25}Z','#58b98a',.42,0)+'</g>'
lot=lambda x,y,s:f'<g transform="translate({x} {y}) scale({s})">'+''.join(f'<g transform="rotate({a})">{wash("M0 0Q7-9 0-19Q-7-9 0 0Z","#ff9db4",.36,i)}</g>' for i,a in enumerate((-70,-42,-14,14,42,70)))+'<circle r="3" cy="-3" fill="#ffd76a" opacity=".9"/></g>'
wcf=''.join(f'<filter id="wc{i}" x="-30%" y="-30%" width="160%" height="160%"><feTurbulence type="fractalNoise" baseFrequency="{.035+.02*i}" numOctaves="4" seed="{5+i*9}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="{5+2.500*i}" result="d"/><feGaussianBlur in="d" stdDeviation=".25" result="b"/><feColorMatrix in="n" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2.2 0 0 0 -.2" result="m"/><feComposite in="b" in2="m" operator="in"/></filter>' for i in range(3))
S['Cat air']=f'''<defs>{wcf}<filter id="grain"><feTurbulence type="fractalNoise" baseFrequency=".7" numOctaves="3"/><feColorMatrix values="0 0 0 0 1 0 0 0 0 1 0 0 0 0 1 .5 0 0 0 -.2"/></filter><filter id="pool"><feTurbulence type="fractalNoise" baseFrequency=".011 .016" numOctaves="5" seed="12"/><feColorMatrix values="0 0 0 0 .16 0 0 0 0 .50 0 0 0 0 .58 2.2 0 0 0 -.85"/></filter></defs>
<rect width="{W}" height="{H}" fill="#0b2738"/><rect width="{W}" height="{H}" filter="url(#pool)" opacity=".12"/>
{wash('M-6 74Q-14 10 30-6Q90-20 122 14Q138 52 118 80Q60 84-6 74Z','#ff8d6b',.42,0)}{wash('M10 60Q6 20 44 8Q90 2 108 34Q112 62 96 72Q40 76 10 60Z','#ffc46b',.42,1)}
{''.join(m(f'<ellipse cx="226" cy="142" rx="{x}" ry="{y}" fill="none" stroke="#bfeef0" opacity=".5" stroke-width="1.200" filter="url(#wc0)"/>',f'beat 1.12 {d}',f'blink .1 {d}') for x,y,d in ((50,24,4),(74,35,4)))}
{m(pad(286,162,12,-60),'sway 8 6')}{m(koi(208,132,.95,-16,'#f2502e'),'path 11 0 0 16 -5 30 0 18 6 -4 5 -12 1','sway 5 1.9')}{m(koi(248,156,.72,164,'#f59a23'),'path 10 0 0 -14 4 -30 1 -20 -5 2 -4 10 -1','sway 6 1.7')}{m(pad(160,160,16,30)+lot(164,152,.9),'bob 0 -2 4','sway 4 5')}{m(pad(298,124,15,150)+lot(300,122,.72),'bob 0 2 4.6','sway 4 5.4')}
<path d="M-5 80Q40 74 80 78T130 92L140 106H-5Z" fill="#081c2a"/><path d="M0 181Q90 175 178 181T382 178V226H0Z" fill="#081c2a" opacity=".85"/><rect width="{W}" height="{H}" filter="url(#grain)" opacity=".12"/>'''
# 13 potongan kertas: a dark sheet with two openings, brighter sheets inside
def blob(cx,cy,rx,ry,seed,n=11,j=.09):
    r=random.Random(seed); p=[(cx+rx*(1+r.uniform(-j,j))*math.cos(2*math.pi*i/n),cy+ry*(1+r.uniform(-j,j))*math.sin(2*math.pi*i/n)) for i in range(n)]
    d=f'M{p[0][0]:.1f} {p[0][1]:.1f}'
    for i in range(n):
        a,b,c,e=p[i-1],p[i],p[(i+1)%n],p[(i+2)%n]; d+=f'C{b[0]+(c[0]-a[0])/6:.1f} {b[1]+(c[1]-a[1])/6:.1f} {c[0]-(e[0]-b[0])/6:.1f} {c[1]-(e[1]-b[1])/6:.1f} {c[0]:.1f} {c[1]:.1f}'
    return d+'Z'
def sheet(cat_,gap_,c): return f'<path filter="url(#cut)" fill-rule="evenodd" fill="{c}" d="M-20-20H412V246H-20Z{blob(*cat_)}{blob(*gap_)}"/>'
S['Potongan kertas']=f'''<defs><filter id="cut" filterUnits="userSpaceOnUse" x="-60" y="-60" width="480" height="350"><feDropShadow dx="1.500" dy="3" stdDeviation="2.600" flood-color="#04101c" flood-opacity=".75"/></filter><filter id="fib"><feTurbulence type="fractalNoise" baseFrequency=".5 .9" numOctaves="3"/><feColorMatrix values="0 0 0 0 1 0 0 0 0 1 0 0 0 0 1 .6 0 0 0 -.24"/></filter></defs>
<rect x="3" width="376" height="190" fill="#ffe2a8"/>{m('<circle cx="262" cy="130" r="13" fill="#fff8e6" filter="url(#cut)"/>','bob 0 -4 6')}
{sheet((62,38,41,36,1),(228,136,58,27,2),'#ffb27a')}{sheet((62,38,47,41,3),(228,137,65,31,4),'#ee7f6d')}
{m('<path filter="url(#cut)" d="M134 168Q150 156 168 166T186 164T222 162T258 164T300 160T330 162V190H134Z" fill="#2f9aa0"/>','bob 7 0 4.4')}
{m('<g filter="url(#cut)" transform="translate(206 150) rotate(-5)"><path d="M-22 0H22L12 13H-12Z" fill="#fffaf0"/><path d="M0-22L15 0H0Z" fill="#fffaf0"/><path d="M0-22L-15 0H0Z" fill="#e6dccb"/><path d="M-22 0H22L18 5H-18Z" fill="#e6dccb"/></g>','sway 7 3.2','bob 5 -2 4.8',pivot=(206,160))}
{m('<path filter="url(#cut)" d="M130 174Q150 164 172 172T194 171T240 169T290 170T334 169V192H130Z" fill="#1f7884"/>','bob -7 0 3.8')}
{sheet((62,37,52,44.500,5),(228,138,72,34.500,6),'#a83f5c')}{sheet((62,36,57,47,7),(228,139,79,37.500,8),'#1d2b4a')}
<rect width="{W}" height="{H}" filter="url(#fib)" opacity=".14"/>'''
# 14 komik
def dots(x0,y0,x1,y1,st,f,c): 
    o=''; j=0; y=y0
    while y<=y1:
        x=x0+(st/2 if j%2 else 0)
        while x<=x1:
            r=f(x,y)
            if r>.25: o+=f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.2f}"/>'
            x+=st
        y+=st*.86; j+=1
    return f'<g fill="{c}">{o}</g>'
def star(cx,cy,rx,ry,n,k,seed): 
    r=random.Random(seed); return 'M'+'L'.join(f'{cx+rx*q*math.cos(a):.1f} {cy+ry*q*math.sin(a):.1f}' for i in range(2*n) for a in [math.pi*i/n-.1] for q in [(r.uniform(.9,1.06) if i%2==0 else k)])+'Z'
wed=''.join(f'<path d="M62 52L{62+170*math.cos(a):.0f} {52+170*math.sin(a):.0f}L{62+170*math.cos(a+.16):.0f} {52+170*math.sin(a+.16):.0f}Z"/>' for i in range(20) for a in [i*math.pi/10])
BO='\x01'+json.dumps(dict(anims=['beat .95 1.6'],pivot=[226,145],hot=None,clip=[[136,104],[318,104],[312,180],[130,180]]))+'\x02'
MO='\x01'+json.dumps(dict(anims=['sway 3.5 1.1','beat 1.06 1.6'],pivot=[226,145],hot=None,clip=None))+'\x02'; BC='\x03'
S['Komik pop-art']=f'''<rect width="{W}" height="{H}" fill="#12204d"/>{dots(136,4,352,100,7,lambda x,y:max(0,(x-250)/100*1.5),'#1b2f6b')}
<clipPath id="pan1"><path d="M0 0H128L120 100H0Z"/></clipPath><g clip-path="url(#pan1)"><rect width="130" height="102" fill="#ffd21f"/></g>{m(f'<g fill="#ff4b3a">{wed}</g>','spin 44',pivot=(62,52),clip=[[0,0],[128,0],[120,100],[0,100]])}<g clip-path="url(#pan1)">{dots(0,0,130,100,6,lambda x,y:max(0,2.6-math.hypot(x-62,y-50)/26) ,'#fff3b0')}</g>
<path d="M128 0L120 102" stroke="#070b18" stroke-width="4"/>
<path d="M136 104H318L312 180H130Z" fill="#23b5d3"/><clipPath id="pan2"><path d="M136 104H318L312 180H130Z"/></clipPath><g clip-path="url(#pan2)">{dots(130,104,320,182,6.5,lambda x,y:max(0,(y-112)/68*3),'#0f7fb0')}
</g>{BO}<path d="{star(226,145,86,42,15,.72,4)}" fill="#070b18" transform="translate(4 4)"/><path d="{star(226,145,86,42,15,.72,4)}" fill="#ff4b3a" stroke="#070b18" stroke-width="3" stroke-linejoin="round"/><path d="{star(226,145,70,32,15,.74,9)}" fill="#ffd21f" stroke="#070b18" stroke-width="2.200" stroke-linejoin="round"/>{BC}{MO}
<g transform="translate(226 153) rotate(-7) skewX(-8)" font-family="Impact,'Arial Black'" font-size="29" text-anchor="middle" letter-spacing="1"><text x="2.500" y="2.500" fill="#070b18" stroke="#070b18" stroke-width="5" stroke-linejoin="round">MEONG!</text><text fill="#fff" stroke="#070b18" stroke-width="4" stroke-linejoin="round" paint-order="stroke">MEONG!</text></g>{BC}
<path d="M136 104L130 180M318 104L312 180" stroke="#070b18" stroke-width="3.500"/>
<path d="M0 82L112 78L124 90L136 102V104H0Z" fill="#070b19"/><path d="M0 104H136L130 180H0ZM318 104H382V180H312Z" fill="#12204d"/><path d="M0 179H382V226H0Z" fill="#070b19"/>'''
R=random.Random(7)
def puff(seed,cx,by,w,h,n,cols):
    r=random.Random(seed); pts=[]
    for i in range(n):
        t=r.uniform(-1,1); top=(1-abs(t)**1.7)*h; y=r.uniform(0,1)**.8*top; pts.append((cx+t*w,by-y,(.16+.2*(1-y/(h+1)))*h+2*r.random()))
    o=''
    for (c,dx,dy,k) in cols:
        o+=f'<g fill="{c}">'+''.join(f'<circle cx="{x+dx*q:.1f}" cy="{y+dy*q:.1f}" r="{q*k:.1f}"/>' for x,y,q in pts)+'</g>'
    return o
sh=lambda a,b,c,d:[(a,0,0,1.06),(b,-.10,-.12,.92),(c,-.22,-.26,.70),(d,-.34,-.40,.42)]
warm_=sh('#6a5a9a','#d9788c','#ffb48e','#fff0cf'); cool_=sh('#35508c','#5a78b4','#8fa9d6','#d5e2f4')
pole=lambda x,y,k:f'<g stroke="#0a1430" stroke-width="{2.2*k}" stroke-linecap="square"><path d="M{x} {y}V180"/><path d="M{x-9*k} {y+5*k}H{x+9*k}M{x-7*k} {y+11*k}H{x+7*k}" stroke-width="{1.5*k}"/></g>'
wire=lambda x1,y1,x2,y2,s:f'<path d="M{x1} {y1}Q{(x1+x2)/2} {(y1+y2)/2+s} {x2} {y2}"/>'
r=random.Random(21); town=''; x=132
while x<326:
    w=r.choice([9,12,15,18]); h=r.randint(5,17); town+=f'<path d="M{x} 182V{178-h}'+(f'l{w/2} -5l{w/2} 5' if r.random()<.6 else f'h{w}')+'V182Z"/>'; x+=w-1
wins=''.join(f'<rect x="{r.randint(150,308)}" y="{r.randint(169,175)}" width="2" height="2"/>' for _ in range(16))
S['Anime senja']=f'''<defs><linearGradient id="a" x2="0" y2="1"><stop stop-color="#0f1f52"/><stop offset=".5" stop-color="#1b2f6a"/><stop offset="1" stop-color="#2b3a78"/></linearGradient>
<radialGradient id="c" gradientUnits="userSpaceOnUse" cx="228" cy="184" r="96" gradientTransform="translate(228 184) scale(1 .82) translate(-228 -184)"><stop stop-color="#ffd27a"/><stop offset=".3" stop-color="#ff8f5e"/><stop offset=".62" stop-color="#c2527f" stop-opacity=".85"/><stop offset="1" stop-color="#4a3c86" stop-opacity="0"/></radialGradient>
<clipPath id="y"><path d="M0 0H134Q130 60 138 102H0Z"/></clipPath><clipPath id="p"><path d="M0 104H382V182H0Z"/></clipPath><filter id="blm" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="5"/></filter></defs>
<rect width="{W}" height="{H}" fill="url(#a)"/><rect width="{W}" height="182" fill="url(#c)"/>
{stars(31,34,(140,3,352,100),'#dfe8ff',.05)}{m(stars(33,16,(2,2,130,40),'#fff',.95),'blink .2 3')}
{m(puff(5,56,92,46,72,46,warm_),'bob 5 0 9',clip=[[0,0],[134,0],[132,60],[138,102],[0,102]])}
{m(puff(9,262,176,42,50,34,warm_),'bob -7 0 12',clip=[[0,104],[382,104],[382,182],[0,182]])}{m(puff(12,172,178,26,26,20,warm_),'bob 7 0 10',clip=[[0,104],[382,104],[382,182],[0,182]])}
{m('<circle cx="214" cy="164" r="17" fill="#ffe9a8" opacity=".8" filter="url(#blm)"/>','blink .5 3.4','beat 1.25 3.4')}<circle cx="214" cy="164" r="10" fill="#fffbe6"/>
{m('<g stroke="#fff" stroke-linecap="round"><path d="M176 109L196 118" stroke-width="1.600"/><path d="M196 118L200 119.800" stroke-width="2.600"/></g>','rise 62 28 2.6')}
<g fill="#141f4c">{town}</g>{m(f'<g fill="#ffd978">{wins}</g>','blink .25 5')}
{pole(158,122,1)}{pole(300,114,1.15)}<g fill="none" stroke="#0a1430" stroke-width=".9">{wire(149,127,290,120,13)}{wire(167,127,310,120,13)}{wire(151,133,292,127,13)}</g>
<g fill="#0a1430"><path d="M226 182V164H262V182Z"/><path d="M221 166L228 157H260L267 166Z"/><path d="M250 158q-1-7 3-9l0-5 3 2.500h3l3-2.500 0 5q2 4-1 6l1 3z"/></g>{m('<path d="M251 157q-7 1-6-6" fill="none" stroke="#0a1430" stroke-width="1.700" stroke-linecap="round"/>','sway 22 1.8',pivot=(251,157))}
<path d="M0 86Q30 76 62 79T112 82Q124 88 138 102H0Z" fill="#0a1431"/><path d="M0 179H382V226H0Z" fill="#0a1431"/><path d="M0 102H138V106H0Z" fill="#1f3270"/>'''

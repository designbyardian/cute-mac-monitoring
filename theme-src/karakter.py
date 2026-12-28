# Builds the 3D heads in assets/karakter from one front picture each. Run from the project folder:
#   /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P theme-src/karakter.py -- [id ...]
import bpy, json, os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', 'assets', 'karakter')
# Pupils as fractions of the picture's width, where the mouth meets the nose line, and half the width of the skull.
HEADS = {
    'match-on':     dict(file='../assets/head.png', hot='../assets/head-hot.png'),
    'kucing-putih': dict(eyes=(728, 1318, 1108), mouth=886, skull=.86, ink=.1, lower=1),
    'shiba':        dict(eyes=(731, 1315, 1112), mouth=900, skull=.93, ink=.1),
    'pudel':        dict(eyes=(745, 1295, 1113), mouth=923, skull=.66, ink=.1),
    'panda':        dict(eyes=(745, 1296, 1113), mouth=925, skull=.95, ink=.82),
    'rubah':        dict(eyes=(745, 1296, 1112), mouth=939, skull=.84, ink=.1, lower=4),
}
W, H, STEP = 618, 507, 2
C = (3.86, 276, 272, 315.7, 253.8, 64)   # the widget's camera
Q = 1030 / 618                            # drawing units of the face per pixel
EYE_L, EYE_R, EYE_Y = (632 - 285) / Q, (970 - 285) / Q, (683 - 195) / Q

def load(path):
    im = bpy.data.images.load(path); w, h = im.size
    return np.array(im.pixels[:], 'f').reshape(h, w, 4)[::-1].copy()
def save(path, a):
    im = bpy.data.images.new('x', a.shape[1], a.shape[0], alpha=True); im.pixels = np.clip(a, 0, 1)[::-1].astype('f').ravel()
    im.filepath_raw = path; im.file_format = 'PNG'; im.save()
def blur(a, s):
    if s < .3: return a
    r = int(3 * s) + 1; k = np.exp(-.5 * (np.arange(-r, r + 1) / s) ** 2); k /= k.sum()
    for ax in (0, 1):
        p = [(r, r) if i == ax else (0, 0) for i in range(a.ndim)]; b = np.pad(a, p, 'edge')
        a = sum(w * np.take(b, range(i, i + a.shape[ax]), ax) for i, w in enumerate(k))
    return a
def sample(a, x, y):
    x = np.clip(x, 0, a.shape[1] - 1.01); y = np.clip(y, 0, a.shape[0] - 1.01); i = x.astype(int); j = y.astype(int); f = (x - i)[..., None]; g = (y - j)[..., None]
    return (a[j, i] * (1 - f) + a[j, i + 1] * f) * (1 - g) + (a[j + 1, i] * (1 - f) + a[j + 1, i + 1] * f) * g
def grow(m): return m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
def spread(rgb, ok, n):
    rgb = rgb * ok[..., None]; ok = ok.copy()
    for _ in range(n):
        s = np.zeros_like(rgb); c = np.zeros(ok.shape)
        for d in ((0, 1), (0, -1), (1, 0), (-1, 0)): z = np.roll(ok, d, (0, 1)); s += np.roll(rgb, d, (0, 1)) * z[..., None]; c += z
        new = ~ok & (c > 0); rgb[new] = s[new] / c[new][:, None]; ok |= new
    return rgb

def build(name, o):
    cat = 'hot' in o; a = load(os.path.join(HERE, o.get('file', f'karakter/{name}.png')))
    if cat: sc, ex, ey = 1., EYE_L, EYE_Y
    else:
        f = a.shape[1] / 2048; l, r, ey = (v * f for v in o['eyes']); sc = (EYE_R - EYE_L) / (r - l); ex = l
    px, py = np.meshgrid(np.arange(-45, W + 45, STEP), np.arange(-45, H + 45, STEP)); h, w = px.shape
    def at(img, x, y):
        big = np.pad(img, ((60, 60), (60, 60), (0, 0))); return sample(big, (x - EYE_L) / sc + ex + 60, (y - EYE_Y) / sc + ey + 60)
    soft = lambda img, s: np.concatenate([blur(img[..., :3] * img[..., 3:], s), blur(img[..., 3:], s)], 2)   # colors weighted by coverage
    def flat(p): return np.concatenate([p[..., :3] / np.maximum(p[..., 3:], 1e-3), p[..., 3:]], 2)
    s = .45 * STEP / sc if not cat else .4
    c = flat(at(soft(a, s), px, py)); A = c[..., 3]; mask = A > .5
    inner = A > .985
    for _ in range(1 if cat else 2): inner = ~grow(~inner)
    rgb = spread(c[..., :3], inner | (mask & ~grow(grow(inner))), 40)
    # the skull, without thin whiskers
    body = mask.copy()
    for _ in range(5): body = ~grow(~body)
    for _ in range(5): body = grow(body)
    body &= mask
    mid = (EYE_L + EYE_R) / 2; col = np.abs(px - mid) < 12; top, bot = py[body & col].min(), py[body & col].max(); half = np.abs(px - mid)[body].max() * o.get('skull', .93)
    e = 2.3; rr = (np.abs(px - mid) / half) ** e + (np.abs(py - (top + bot) / 2) / ((bot - top) / 2)) ** e; dome = np.clip(1 - rr, 0, 1) ** (1 / e)
    dist = np.zeros((h, w)); m = body.copy()
    for _ in range(40): dist += m; m = ~grow(~m)
    puff = .2 * np.sqrt(1 - (1 - np.clip(dist * STEP / 45, 0, 1)) ** 2)
    k = 14; height = np.log(np.exp(k * .62 * dome) + np.exp(k * puff)) / k - np.log(2) / k
    my = (o.get('mouth', 862) - 195) / Q
    height += .11 * np.exp(-((px - mid) / 62) ** 2 - ((py - my + 6) / 40) ** 2) + .04 * np.exp(-((px - mid) / 24) ** 2 - ((py - my + 34) / 15) ** 2)
    hat = np.zeros((h, w), bool)
    if cat:   # the brim of the cap stands out over the face
        hat = body & (rgb[..., 1] > rgb[..., 0] * 1.15) & (rgb[..., 1] > rgb[..., 2] * 1.1) & (py < 260)
        for _ in range(3): hat = ~grow(~hat)   # not the dark lashes, which look a little green
        for _ in range(3): hat = grow(hat)
        hat &= body
        brim = 185 + 26 * ((px - mid) / 215) ** 2; height += .2 * np.exp(-((py - brim) / 34) ** 2) * (np.abs(px - mid) < 225) * dome ** .5 * blur(hat.astype(float), 2)
    height = blur(height, 1.6) * np.clip(dist / 3, 0, 1) ** .5
    front = .05 - height; back = .08 + .5 * dome
    # hot colors: red fur, eyes unchanged
    ax, ay = px * Q + 285, py * Q + 195
    d2 = [((ax - cx) / 128) ** 2 + ((ay - 684) / 102) ** 2 for cx in (622, 980)]; eye = np.minimum(*d2) < 1
    if cat: hot = spread(flat(at(soft(load(os.path.join(HERE, o['hot'])), s), px, py))[..., :3], inner | (mask & ~grow(grow(inner))), 40)
    else:
        lum = (rgb * [.45, .4, .15]).sum(2, keepdims=True); hot = np.clip(lum * [1.02, .33, .27] + rgb * [.08, .03, .03], 0, 1)
        # the eyeball keeps its colors, with a soft border
        ball = np.min([((ax - cx) / 88) ** 2 + ((ay - 683) / 76) ** 2 for cx in (632, 970)], 0); hot += (rgb - hot) * np.clip((1.12 - ball) * 8, 0, 1)[..., None]
    # fur for a shut eye, blended in from around it
    lid = np.zeros((h, w, 4)); fur = []
    for d in d2:
        ins = (d < 1) & body & ~hat; ring = (d >= 1) & (d < 1.35) & body & ~hat
        ring &= rgb.max(2) < .4 if name == 'panda' else rgb.max(2) > .3
        i, r = np.where(ins), np.where(ring); r = tuple(v[::3] for v in r)
        wt = 1 / ((((px[i][:, None] - px[r]) ** 2 + (py[i][:, None] - py[r]) ** 2)) ** 1.3 + 20)
        q = (wt[..., None] * rgb[r]).sum(1) / wt.sum(1)[:, None]; v = d[i]; fur.append(q.mean(0))
        q = q * (1 - .14 * np.clip((ay[i] - 684) / 100, -1, 1) * (1 - v) + .04 * (1 - v))[:, None]
        lid[i[0], i[1], :3] = q; lid[i[0], i[1], 3] = np.clip((1 - v) * 6, 0, 1)
    whisk = mask & ~grow(body) if cat else np.zeros((h, w), bool)
    if cat:
        wm = (rgb.min(2) > .66) & (py > 335) & (np.abs(px - 308) > 80); whisk |= wm
    ahead = (hat | whisk).astype(float)
    calm = blur(np.where(eye[..., None], np.mean(fur, 0), rgb), 14 / STEP) * .82; calm_hot = blur(np.where(eye[..., None], np.mean(hot[body & ~eye], 0), hot), 14 / STEP) * .82

    def model(yy, px, py):   # a picture point at a known depth, back to the model
        k = C[0] / (C[0] + yy); return np.stack([(px - C[3]) / (k * C[1]), yy, -(py - C[4] - C[5] * yy) / (k * C[2])], -1)
    b8 = lambda z: np.clip(z * 255 + .5, 0, 255).astype('u1')
    T = np.dtype([('p', '<f4', 3), ('c', 'u1', 4), ('h', 'u1', 4), ('l', 'u1', 4)]); V, I, base = [], [], 0
    # The back comes first: the soft rim of the front is blended over it.
    for yy, cold, warm, use_lid, flag, cover in ((back, calm, calm_hot, lid * 0, ahead * 0, blur(body.astype(float), 1.5) * A), (front, rgb, hot, lid, ahead, A)):
        if yy is back:   # seen only as a rim, so a coarse sheet is enough
            g = (slice(None, None, 3),) * 2; yy, cold, warm, use_lid, flag, cover, px_, py_ = (z[g] for z in (yy, cold, warm, use_lid, flag, cover, px, py))
        else: px_, py_ = px, py
        cols = yy.shape[1]; near = grow(grow(cover > .02)); quad = near[:-1, :-1] & near[1:, :-1] & near[:-1, 1:] & near[1:, 1:]; i, j = np.where(quad); n = lambda y, x: y * cols + x
        t = np.concatenate([np.stack([n(i, j), n(i + 1, j), n(i, j + 1)], 1), np.stack([n(i, j + 1), n(i + 1, j), n(i + 1, j + 1)], 1)])
        use, inv = np.unique(t.ravel(), return_inverse=True); v = np.zeros(len(use), T)
        v['p'] = model(yy, px_, py_).reshape(-1, 3)[use]; v['c'][:, :3] = b8(cold).reshape(-1, 3)[use]; v['c'][:, 3] = b8(flag).ravel()[use]
        v['h'][:, :3] = b8(warm).reshape(-1, 3)[use]; v['h'][:, 3] = b8(cover).ravel()[use]; v['l'] = b8(use_lid).reshape(-1, 4)[use]
        V.append(v); I.append(inv + base); base += len(use)
    d = os.path.join(OUT, name); os.makedirs(d, exist_ok=True); V, I = np.concatenate(V), np.concatenate(I).astype('<u4')
    with open(d + '/model.bin', 'wb') as f: f.write(np.array([len(V), len(I)], '<u4').tobytes()); f.write(V.tobytes()); f.write(I.tobytes())

    # flat pieces of the face that the drawn eyes, mouth and cheeks lie on
    planes = {}
    for part, cx, cy, rx, ry in (('leftEye', 632, 683, 90, 80), ('rightEye', 970, 683, 90, 80), ('mouth', 801, 38 + o.get('mouth', 862), 110, 60), ('leftCheek', 566, 822, 60, 45), ('rightCheek', 1036, 822, 60, 45)):
        x0, y0 = (cx - 285) / Q, (cy - 195) / Q; q = body & (((ax - cx) / rx) ** 2 + ((ay - cy) / ry) ** 2 < 1)
        f = np.linalg.lstsq(np.c_[np.ones(q.sum()), px[q] - x0, py[q] - y0], front[q], rcond=None)[0]; pts = []
        for dx, dy in ((0, 0), (30, 0), (0, 30)):
            yy = f[0] + f[1] * dx + f[2] * dy; k = C[0] / (C[0] + yy); pts.append([round(float(z), 4) for z in ((x0 + dx - C[3]) / (k * C[1]), yy, -(y0 + dy - C[4] - C[5] * yy) / (k * C[2]))])
        planes[part] = pts
    fur = np.mean(fur, 0); info = dict(planes=planes, mouth=o.get('mouth', 862) - 862, ink=o.get('ink', .1), lower=o.get('lower', 0))
    if not cat: info.update(fur=[round(float(z), 3) for z in fur], furHot=[round(float(z), 3) for z in np.clip((fur * [.45, .4, .15]).sum() * np.array([1.02, .33, .27]) + fur * [.08, .03, .03], 0, 1)])
    json.dump(info, open(d + '/info.json', 'w'))
    if not cat:
        X, Y = np.meshgrid(np.arange(W), np.arange(H)); save(d + '/head.png', flat(at(soft(a, .35 / sc), X, Y)))
    print('JADI', name, len(V), len(I) // 3, os.path.getsize(d + '/model.bin') // 1000, 'KB', info['mouth'], info.get('fur'))
for n in (sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []) or HEADS: build(n, HEADS[n])

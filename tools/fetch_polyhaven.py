"""Download CC0 assets from Poly Haven into assets/. Usage: python tools/fetch_polyhaven.py <project_root>"""
import json, os, sys, urllib.request, concurrent.futures as cf
ROOT = sys.argv[1]
UA = {'User-Agent': 'godot-asset-fetch'}
HDRIS = ['rogland_moonlit_night', 'qwantani_night_puresky', 'qwantani_moonrise_puresky', 'stierberg_sunrise', 'winter_evening', 'kloppenheim_02_puresky']
TEXTURES = ['snow_02', 'snow_field_aerial', 'rock_face_03', 'cliff_side', 'weathered_planks', 'castle_brick_07', 'brown_planks_04', 'roof_planks', 'rocky_terrain_02']
MODELS = ['fir_tree_01', 'pine_tree_01', 'fir_sapling_medium', 'pine_sapling_medium', 'boulder_01', 'rock_moss_set_01', 'mountainside', 'tree_stump_01',
          'dead_tree_trunk', 'wooden_lantern_01', 'stone_fire_pit', 'wooden_crate_01', 'wine_barrel_01', 'modular_fort_01', 'gothic_statue', 'namaqualand_cliff_01', 'street_lamp_02', 'large_castle_door']
TEXMAPS = {'Diffuse': 'diff', 'nor_gl': 'nor_gl', 'Rough': 'rough', 'arm': 'arm', 'Displacement': 'disp'}

def j(u): return json.load(urllib.request.urlopen(urllib.request.Request(u, headers=UA)))
def dl(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 0: return
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    data = urllib.request.urlopen(urllib.request.Request(url, headers=UA)).read()
    open(dest, 'wb').write(data)

jobs = []
for h in HDRIS:
    f = j(f'https://api.polyhaven.com/files/{h}')
    jobs.append((f['hdri']['2k']['hdr']['url'], f'{ROOT}/assets/hdri/{h}.hdr'))
for t in TEXTURES:
    f = j(f'https://api.polyhaven.com/files/{t}')
    for k, short in TEXMAPS.items():
        if k in f:
            jobs.append((f[k]['2k']['jpg']['url'] if 'jpg' in f[k]['2k'] else f[k]['2k']['png']['url'], f'{ROOT}/assets/textures/{t}/{t}_{short}.jpg'))
for m in MODELS:
    f = j(f'https://api.polyhaven.com/files/{m}')
    g = f['gltf']['1k']['gltf']
    jobs.append((g['url'], f'{ROOT}/assets/models/{m}/{m}.gltf'))
    for rel, inc in g.get('include', {}).items():
        jobs.append((inc['url'], f'{ROOT}/assets/models/{m}/{rel}'))
print(len(jobs), 'files')
with cf.ThreadPoolExecutor(12) as ex:
    for fut in cf.as_completed([ex.submit(dl, u, d) for u, d in jobs]):
        if fut.exception(): print('ERR', fut.exception())
print('done')

"""Run from tests/Drill after ColorBuild.py. Optional arguments restrict the series IDs."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'dcu/gallerylib')
from PIL import Image,ImageDraw
tiles=Path('dcu/Color/tiles/OSM')
tiles.mkdir(exist_ok=True,parents=True)
# Local diagnostic raster, independent of external map services.
for z in range(3):
    for x in range(2**z):
        for y in range(2**z):
            im=Image.new('RGB',(256,256),(195+20*(x%2),218,225+15*(y%2)))
            d=ImageDraw.Draw(im)
            for i in range(0,256,32):
                d.line((0,i,256,i),'white')
                d.line((i,0,i,256),'white')
            d.text((106,115),f'{z}/{x}/{y}',fill='#254970')
            im.save(tiles/f'{z}_{x}_{y}.png')
out=Path('ColorGallery/images')
out.mkdir(exist_ok=True,parents=True)
ids=Path('dcu/Color/ids.txt').read_text().splitlines()
def probe(framework,key):
    prefix=str(out/f'{framework}-{key}-')
    try:
        r=subprocess.run([str(Path('Color'+framework+'.exe').resolve()),key,prefix,'all'],
                         capture_output=True,timeout=12)
        lines=r.stdout.decode('latin1').splitlines()
        status=str(r.returncode)
    except subprocess.TimeoutExpired as e:
        lines=(e.stdout or b'').decode('latin1').splitlines()
        status='timeout'
    rows={}
    for line in lines:
        fields=line.split('\t')
        if len(fields)==8:
            rows[fields[0]]=fields[1:]
        elif len(fields)>=3 and fields[1]=='error':
            rows[fields[0]]=line[6+len(fields[0]):].strip()
    if 'unavailable' in lines: status='unavailable'
    Path(prefix+'log.json').write_text(json.dumps(dict(status=status,rows=rows)))
    print(framework,key,status,len(rows),[k for k,v in rows.items() if isinstance(v,str)],flush=True)
for framework in ['VCL','FMX']:
    for key in ids:
        if len(sys.argv)>1 and key not in sys.argv[1:]: continue
        probe(framework,key)

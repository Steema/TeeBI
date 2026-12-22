"""Assemble the offline comparison, including the unmodified first-pass errors."""
from pathlib import Path
import csv, json, re, sys, hashlib
sys.path.insert(0,'dcu/gallerylib')
from PIL import Image,ImageChops
out=Path('ColorGallery')
ids=Path('dcu/Color/ids.txt').read_text().splitlines()
server=Path('../../server/BI.Web.Common.Chart.pas').read_text('latin1')
names=re.findall("'(T\\w+)'",server.split('SeriesClasses : array')[1].split(');')[0])
families={
 'Barres':'bar horizbar bar3d barjoin imagebar doublehorizbar tornado equalizer errorbar error bullet vertbullet',
 'Línies i àrees':'line horizline fastline area horizarea bezier histogram horizhistogram volume boolean binary slope',
 'Punts':'point mypoint imagepoint deltapoint arrow bubble bubble3d bubblecloud point3d errorpoint errorpoint3d vector3d gantt',
 'Circulars':'pie donut activitygauge polar polarbar radar rose windrose polargrid polarcontour smith ternary',
 'Estadística':'box horizbox violin horizviolin beeswarm horizbeeswarm',
 'Finances':'candle bigcandle darvas equivolume highlow highlowline kagi renko pointfigure',
 'Superfícies i mapes':'surface isosurface trisurface tower waterfall colorgrid contour map world gisraster tagcloud',
 'Composició':'pyramid volumepipe funnel org treemap squarifiedmap chord sankey',
 'Indicadors':'gauge circulargauge clockgauge knobgauge lineargauge numericgauge calendar chartshape'}
groups={key:g for g,keys in families.items() for key in keys.split()}
assert sorted(groups)==sorted(ids)
data=[]
matrix=[]
def read(f,k):
    stem=f+'-'+k+'-'
    path=out/'images'/stem
    raw=json.loads(Path(str(path)+'log.json').read_text())
    rows=raw['rows']
    bitmaps={}
    for mode,v in rows.items():
        rec=[f,k,'standard',mode]
        if isinstance(v,str):
            matrix.append(rec+['error']+['']*8+[v])
            continue
        png=Path(str(path)+mode+'.png')
        with Image.open(png) as im:
            im.load()
            rgb=Image.new('RGB',im.size,'white')
            rgba=im.convert('RGBA')
            rgb.paste(rgba,mask=rgba.getchannel('A'))
            bitmaps[mode]=rgb
        matrix.append(rec+['ok']+v+[hashlib.sha256(rgb.tobytes()).hexdigest(),''])
    if not rows: matrix.append([f,k,'standard','',raw['status']]+['']*9)
    def delta(a,b):
        if a not in bitmaps or b not in bitmaps:return None
        diff=ImageChops.difference(bitmaps[a],bitmaps[b])
        r,g,b=diff.split()
        return diff.width*diff.height-ImageChops.lighter(ImageChops.lighter(r,g),b).histogram()[0]
    return dict(stem=stem,rows=rows,status=raw['status'],px=delta('off','on'),
                noise=delta('base','repeat'),multi=delta('multi','multiOn'),
                theme=delta('themeOff','themeOn'),source=delta('fromOff','convert'))
for k,name in zip(ids,names,strict=True):
    item=dict(id=k,name=name,group=groups[k])
    for f in ['VCL','FMX']:
        item[f]=read(f,k)
    data.append(item)
with (out/'measurements.csv').open('w',newline='',encoding='utf-8-sig') as file:
    w=csv.writer(file)
    w.writerow('platform series backend test result initial before after points seriesCount range_palette first12_native_colors rgb_sha256 error'.split())
    w.writerows(matrix)
with (out/'comparison.csv').open('w',newline='',encoding='utf-8-sig') as file:
    w=csv.writer(file)
    w.writerow('class framework capture single_px repeat_px multi_px theme_px conversion_px'.split())
    for item in data:
        for f in ['VCL','FMX']:
            r=item[f]
            w.writerow([item['name'],f,r['stem'],r['px'],r['noise'],r['multi'],r['theme'],r['source']])
for f in ['VCL','FMX']:
    a=[i[f] for i in data]
    print(f,'compared',sum(x['px']!=None for x in a),'unstable',[x['stem'] for x in a if x['noise']])
    print('stable changes',sum(bool(x['px']) and x['noise']==0 for x in a))
    print('identical',sum(x['px']==0 and x['noise']==0 for x in a))
print('images',sum(v[4]=='ok' for v in matrix),'errors',sum(v[4]=='error' for v in matrix))
(out/'data.js').write_text('const data='+json.dumps(data,ensure_ascii=False)+';',encoding='utf8')

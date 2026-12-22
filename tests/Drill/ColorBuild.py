"""Build the two Win32 probes from the BIWeb catalogue. Run from tests/Drill."""
from pathlib import Path
import re, shutil, subprocess, sys
root=Path(sys.argv[1] if len(sys.argv)>1 else 'C:/Root/TeeChartVCL/sources9')
server=Path('../../server/BI.Web.Common.Chart.pas').read_text('latin1')
def strings(name):
    return re.findall("'(\\w+)'",server.split(name+' : array')[1].split(');')[0])
ids,names=strings('SeriesIDs'),strings('SeriesClasses')
assert len(ids)==len(names)==len(set(ids))==91
def write(name,data):
    if not Path(name).exists() or Path(name).read_text()!=data:
        Path(name).write_text(data)
for framework in ('VCL','FMX'):
    f=framework=='FMX'
    prefix='FMXTee' if f else 'VCLTee'
    units=server.split('FMXBI.Chart.Geo,' if f else 'VCLTee.ArrowCha,')[1].split('{$ENDIF}')[0]
    units=('' if f else 'VCLTee.ArrowCha,')+units.replace('VCLBI.Chart.Geo,','')
    units=[u.strip() for u in units.split(',') if u.strip()]
    if f: units+=['TeeGIS']
    registry=[]
    for key,name in zip(ids,names):
        unavailable=f and key in 'barjoin bigcandle binary boolean gauge imagebar mypoint'.split()
        registry.append("  if ID='%s' then Exit(%s);"%(key,'nil' if unavailable else name))
    write('ColorTypes'+framework+'.inc','\n'.join(registry)+'\n')
    write('ColorUnits'+framework+'.inc',',\n  '.join(units)+',\n')
    out=Path('dcuFMX' if f else 'dcu')/'Color'
    out.mkdir(exist_ok=True,parents=True)
    lib=root/'Compiled/Delphi37.win32/Lib'
    args=[shutil.which('dcc32'),'-Q','-B','-N0'+str(out),'-NSSystem;Winapi;Vcl;Data;Xml;System.Win;Vcl.Imaging;Data.Win;Web;Soap;'+prefix,
          '-U'+str(root/framework)+';'+str(lib),'-R'+';'.join(map(str,[root,root/framework,root/'TeeWorld',root/framework/'TeeWorld',lib]))]
    if f: args+=['-DFMX','-U'+str(root)]
    subprocess.run(args+['Color'+framework+'.dpr'],check=True)
    for test in (['EqualizerTest','SlopeTest'] + ([] if f else ['TriSurfaceTest'])):
        subprocess.run(args+['-E'+str(out),test+'.dpr'],check=True)
        subprocess.run([str((out/(test+'.exe')).resolve())],check=True)
Path('dcu/Color/ids.txt').write_text('\n'.join(ids))

# Galeria de color de TeeChart

Obriu [la galeria](ColorGallery/index.html) directament al navegador. No cal servidor.
Seleccioneu una fitxa per comparar dos assajos, canviar de sèrie amb les fletxes o ampliar una imatge.
La matriu ordena els resultats per nom, família o diferència visual.

## Reproducció

Executeu des de tests/Drill amb Python 3.10 o posterior, dcc32 de RAD Studio 13 al PATH i TeeChart Pro disponible.
ColorBuild.py accepta com a argument el directori sources9. Crea els .inc amb les referències directes a classes a partir del registre de BIWeb i compila els dos projectes. No modifica les fonts de TeeChart.

```powershell
python -m pip install --target dcu/gallerylib pillow
python ColorBuild.py
python ColorRun.py
python ColorReport.py
node CheckColorGallery.cjs
```

L'última prova necessita Playwright i Chrome. Per repetir només algunes sèries, passeu els identificadors a ColorRun.py, per exemple `python ColorRun.py bar slope`, i torneu a executar ColorReport.py. Cada executable treballa per línia d'ordres, per exemple `.\ColorVCL.exe bar dcu/Color/exemple- on`. El prefix de sortida ha d'incloure un directori existent.

## Interpretació

Cada procés prova una classe. Cada assaig usa un formulari nou, RandSeed 12345 i FillSampleValues del tipus. El cas GISRaster fa servir una graella local sintètica. La comparació de colors explícits alterna cian i magenta als punts no nuls. Les proves de canvi de tipus parteixen d'una sèrie Bar, o Line per convertir a Bar. La conversió pot perdre valors o generar una sèrie buida. Consulteu points i seriesCount a measurements.csv.

Les columnes initial, before i after corresponen a la creació i associació al gràfic abans de carregar les dades, just abans de dibuixar i després de dibuixar. En les conversions, initial correspon a l'origen. A les proves dobles les dues sèries són del mateix tipus. range_palette indica UseColorRange i UsePalette en aquest ordre. Els colors són les primeres 12 lectures de ValueColor en hexadecimal natiu. Els píxels RGB es comparen exactament sobre blanc. La diferència inclou canvis de geometria, text i antialiàsing. No és una puntuació estètica.

## Resultats de la primera execució

VCL té 47 parelles diferents i 44 idèntiques. FMX té 44 diferents i 40 idèntiques. Totes les parelles de control són idèntiques en la via de captura emprada. No hi ha divergències en la classificació dels 84 tipus comuns. Una prova amb un joc de dades i un tema addicional no demostra una regla universal.

- Bullet i VertBullet només mostren diferència amb Flat entre els dos estils provats. HighLowLine presenta el comportament invers.
- Sankey activa la propietat durant el dibuix fins i tot a la prova off. Ternary ho fa en la conversió fromOff.
- TriSurface VCL inicialment fallava en 10 de 16 assajos. Després de corregir el pinzell de degradat de GDI+, la fitxa utilitza la captura estàndard en els 16 casos. ColorBuild.py també executa TriSurfaceTest.dpr per verificar els colors interpolats d’un triangle RGB.
- Equalizer FMX fallava en els 13 assajos durant el primer dibuix. Ara prepara els marcadors abans del càlcul dels eixos. La galeria ja no reintenta cap captura. ColorBuild.py executa EqualizerTest.dpr en FMX i VCL per comprovar el primer fotograma, el descens dels pics, el buidatge i la recàrrega.
- Les conversions de Bar a Slope abans provocaven EDivByZero. Quan no hi ha grups de classificació, Slope mostra una línia amb les coordenades XY originals. SlopeTest.dpr comprova els dos valors de ColorEachPoint, la selecció, els rànquings i la còpia.
- BarJoin, BigCandle, Binary, Boolean, Gauge, ImageBar i MyPoint queden fora de la compilació FMX d'aquest banc. No hi ha unitats FMX generades equivalents a les VCL instal·lades. La compilació directa de TeeDigitalSeries.pas amb FMX tampoc resol crHandPoint. Això no implica que siguin impossibles en altres versions.

La galeria és una prova local de TeeChart. No s'ha aplicat cap política de color a TeeBI ni s'ha publicat al web.

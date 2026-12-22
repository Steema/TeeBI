# TeeChart VCL i FMX · Una font comuna per a TCustomTeePanel

16 de desembre de 2026 · Estudi d’arquitectura · Sense canvis al codi font

## Petició original

> Estudia la millor arquitectura per incorporar una font comuna a TCustomTeePanel, heretada per defecte per tots els elements del gràfic. Analitza les classes de fonts existents i els mecanismes de notificació de canvis. Estudia un mecanisme similar a ParentFont. Permet conservar personalitzacions individuals. Evita duplicar propietats de fonts en el streaming DFM, FMX i TEE. Garanteix la compatibilitat amb gràfics existents. Compara alternatives i proposa la més senzilla, eficient i compatible amb VCL i FMX. De moment, no modifiquis cap codi.

## Recomanació

Evolucionar el mecanisme `DefaultFont` existent amb herència selectiva per atributs. Cada element manté la seva instància independent de `TTeeFont` amb els valors efectius. Quan canvia la font comuna, cada element actualitza únicament els atributs heretats.

Això permet canviar la família tipogràfica de tot el gràfic conservant la mida del títol, el color dels eixos o la negreta d’una llegenda. El codi que mesura, dibuixa o exporta text pot continuar llegint les propietats habituals.

L’estudi es basa en la lectura estàtica de `C:\Root\TeeChartVCL\sources9`. Les línies corresponen a la versió consultada. Els fragments de proposta són orientatius i no s’han compilat.

## 1. Arquitectura actual

### TTeeFont

A `TeCanvas.pas:1434`, `TTeeFont` deriva de `TFont` i concentra bona part de les diferències entre plataformes.

| Atribut | VCL | FMX |
|---|---|---|
| Família | `Name` | `Family`, amb àlies `Name` |
| Mida | `Height`, `Size` | `Size` |
| Mida decimal | `SizeFloat` | `Size` |
| Color | `Color` | `Brush.Color` |
| Estil | `Style` | `Style` |
| Notificació | `OnChange` | `OnChanged` |

La classe també incorpora `Shadow`, `Emboss`, `OutLine`, `Brush`, `Depth`, `Quality` i `InterCharSize`. És el lloc natural per encapsular l’herència.

### La font global ja existeix

A `TeeProcs.pas:348` hi ha el camp `FGlobalFont: TTeeFont`. A la línia 625, el panell exposa la propietat pública següent.

```delphi
property DefaultFont:TTeeFont
  read GetDefaultFont write SetDefaultFont;
```

El getter de `TeeProcs.pas:3131` crea la font sota demanda o retorna la del tema.

```delphi
function TCustomTeePanel.GetDefaultFont:TTeeFont;
begin
  if Theme=nil then
  begin
    if FGlobalFont=nil then
       FGlobalFont:=TTeeFont.Create(CanvasChanged);

    result:=FGlobalFont;
  end
  else
    result:=Theme.DefaultFont;
end;
```

El panell gestiona la destrucció i la notificació. La propietat és pública i queda fora del streaming publicat ordinari.

### Herència integral existent

A `TeCanvas.pas:1514`, cada font té un indicador propi.

```delphi
property DefaultFont:Boolean
  read FDefault write SetDefault default False;
```

A `TeeProcs.pas:2669` es tria quina font utilitzar.

```delphi
procedure TCustomTeePanel.TryAssignFont(
  const AFont:TTeeFont);
begin
  if AFont.DefaultFont then
     Canvas.AssignFont(DefaultFont)
  else
     Canvas.AssignFont(AFont);
end;
```

`PrepareFont3D` aplica la mateixa política. L’editor `TeeCustomShapeEditor.pas` ja ofereix `CBDefaultFont`.

## 2. Limitacions actuals

Amb aquesta configuració, activar `Chart.Title.Font.DefaultFont` substitueix visualment la mida i la negreta del títol. Desactivar-la impedeix que el títol segueixi els canvis de família global.

```delphi
Chart.DefaultFont.Name:='Segoe UI';
Chart.DefaultFont.Size:=10;
Chart.Title.Font.Size:=16;
Chart.Title.Font.Style:=[fsBold];
```

Tampoc tots els camins passen per `TryAssignFont`.

| Unitat | Camí observat |
|---|---|
| `Chart.pas` | La llegenda utilitza `TryAssignFont` en diversos punts |
| `TeEngine.pas:23396` | `Canvas.AssignFont(IAxis.Texts.Font)` |
| `TeeDataTableTool.pas:251` | `Chart.Canvas.AssignFont(Font)` |
| `TeeSunburstSeries.pas:1444` | `AssignFont(FLabelFont)` |
| `TeeShape.pas:432` | `TryAssignFont(Font)` |

Hi ha lectures directes de mida i estil per calcular dimensions i preparar fonts temporals. Resoldre l’herència només durant el dibuix podria provocar discrepàncies entre la mesura i el text dibuixat.

A més de la infraestructura comuna de `TTeeCustomShape`, hi ha creacions independents a `TeeChordSeries`, `TeeDataTableTool`, `TeeInspector`, `TeeSankeySeries`, `TeeShape`, `TeeSunburstSeries`, `TeeTagCloud`, `TeeText3D` i `TLegendItem`. Cal distingir les fonts persistents de les temporals, les del canvas i les dels editors.

## 3. Mecanismes de notificació

El constructor de `TTeeFont` a `TeCanvas.pas:16138` connecta els esdeveniments al final de la inicialització.

```delphi
FBrush.OnChange:=ChangedEvent;

{$IFDEF FMX}
OnChanged:=ChangedEvent;
{$ELSE}
OnChange:=ChangedEvent;
{$ENDIF}
```

Molts elements creen la font amb `FFont:=TTeeFont.Create(CanvasChanged)`. Una modificació acaba en `CanvasChanged` i després en `Repaint` o `Invalidate`. El panell crida directament `Invalidate`.

A `Chart.pas:5573`, `TLegendItem.GetFont` crea la font sota demanda, copia la de la llegenda i instal·la una notificació pròpia. Cal preservar aquests gestors.

Una notificació també pot provenir del constructor, un tema, el streaming, `Assign`, la selecció, el hover, el dibuix temporal o una actualització del pare. Cal distingir aquests canvis de les personalitzacions permanents. Es proposa un comptador intern de reentrada independent dels esdeveniments públics.

## 4. Alternatives

| Opció | Avantatge | Inconvenient principal |
|---|---|---|
| A. Instància compartida | Mínim cost inicial | Una escriptura directa pot modificar tots els elements |
| B. `ParentFont` booleà | Molt simple | Un canvi de color trenca tota l’herència |
| C. Resolució en dibuixar | Canvi global barat | Cal revisar mesura, dibuix, editors i exportació |
| D. Propagació selectiva | Lectures directes coherents i herència parcial | Cal gestionar els vincles |
| E. Getters i setters redefinits | Resolució dinàmica | Depèn dels mètodes virtuals de cada plataforma |
| F. Sistema complet d’estils | Gran flexibilitat | Reforma àmplia de temes, editors, API i streaming |

**A.** Amb una instància compartida, `Chart.Title.Font.Color:=clRed` podria modificar l’objecte comú abans que el propietari pogués separar-lo. També complica la destrucció i les referències externes.

**B.** Un booleà tradicional és suficient per a l’herència integral. Resulta massa restrictiu quan es vol conservar una sola diferència.

**C.** Resoldre en dibuixar permet prescindir del registre de descendents, però les lectures de `Font.Name` podrien discrepar del resultat visible i es repetiria feina a cada repintat.

**D.** La propagació selectiva manté físicament els valors efectius en cada font. És l’opció recomanada per compatibilitat amb el codi existent.

**E.** Ocultar propietats heretades no garanteix que les referències de tipus `TFont` utilitzin els getters nous. Caldria dependre de detalls de VCL i FMX.

**F.** Estils com `Chart.TextStyles.Title`, `Axis` o `Legend` podrien ser útils en el futur, però impliquen una reforma més gran.

## 5. Arquitectura proposada

### Font del panell

Conservar la creació diferida i publicar la propietat als components corresponents.

```delphi
property DefaultFont:TTeeFont
  read GetDefaultFont
  write SetDefaultFont
  stored IsDefaultFontStored;
```

El nom evita confusions amb la propietat `Font` dels controls VCL i el seu propi `ParentFont`.

### Atributs locals

```delphi
type
  TTeeFontAttribute = (
    faName, faSize, faStyle, faColor
  );

  TTeeFontAttributes = set of TTeeFontAttribute;
```

Camps interns proposats per a `TTeeFont`:

```delphi
private
  FParentFont: TTeeFont;
  FLocalAttributes: TTeeFontAttributes;
  FUpdating: Integer;
```

| Màscara | Comportament |
|---|---|
| `[]` | Herència completa |
| `[faColor]` | Color local |
| `[faSize,faStyle]` | Mida i estil locals |
| Tots quatre atributs | Font independent |

`Height`, `Size` i `SizeFloat` representen una sola mida lògica. `Name` i `Family` representen la mateixa família. En la primera versió es mantindrien locals les ombres, el relleu, els contorns, els gradients, la transparència i altres efectes.

### API de conveniència

```delphi
public
  procedure ResetFont;
  procedure ResetAttribute(
    const Attribute:TTeeFontAttribute);

  property ParentFont:Boolean
    read GetParentFont write SetParentFont;

  property LocalAttributes:TTeeFontAttributes
    read FLocalAttributes write SetLocalAttributes;
```

Assignar `True` elimina les personalitzacions tipogràfiques. Assignar `False` fixa els valors actuals. La lectura retorna `True` quan l’herència és completa. El booleà es deriva de la màscara i no necessita persistència independent.

### Exemple d’ús

```delphi
Chart.DefaultFont.Name:='Inter';
Chart.DefaultFont.Size:=11;
Chart.DefaultFont.Color:=clBlack;

Chart.Title.Font.Size:=18;
Chart.Title.Font.Style:=[fsBold];
Chart.LeftAxis.LabelsFont.Color:=clRed;
Chart.Legend.Font.Style:=[fsItalic];
```

| Element | Família | Mida | Color | Estil |
|---|---|---:|---|---|
| Global | Inter | 11 | Negre | Normal |
| Títol | Inter | **18** | Negre | **Negreta** |
| Eix esquerre | Inter | 11 | **Vermell** | Normal |
| Llegenda | Inter | 11 | Negre | **Cursiva** |

Després d’un canvi global:

```delphi
Chart.DefaultFont.Name:='Calibri';
Chart.DefaultFont.Size:=12;
Chart.DefaultFont.Color:=clBlue;
```

| Element | Família | Mida | Color | Estil |
|---|---|---:|---|---|
| Global | Calibri | 12 | Blau | Normal |
| Títol | Calibri | **18** | Blau | **Negreta** |
| Eix esquerre | Calibri | 12 | **Vermell** | Normal |
| Llegenda | Calibri | 12 | Blau | **Cursiva** |

Per recuperar el color heretat de l’eix o tota la font del títol:

```delphi
Chart.LeftAxis.LabelsFont.ResetAttribute(faColor);
Chart.Title.Font.ParentFont:=True;
```

## 6. Jerarquia d’herència

```text
TCustomTeePanel.DefaultFont
├── Title.Font
├── SubTitle.Font
├── Foot.Font
├── SubFoot.Font
├── Legend.Font
│   └── Legend.Items[n].Font
├── LeftAxis.LabelsFont
├── LeftAxis.Title.Font
├── BottomAxis.LabelsFont
├── BottomAxis.Title.Font
├── Series[n].Marks.Font
│   └── Marks.Items[n].Font
└── Tools[n].Font
```

Una font pot tenir com a pare una altra `TTeeFont`. Els elements individuals de la llegenda poden seguir-ne la família i conservar personalitzacions pròpies.

El punt principal d’integració és `TTeeCustomShape`, que crea la font a `TeeProcs.pas:5430`. També cal revisar `SetParent`, les fonts independents, les sèries i les eines creades abans de tenir `ParentChart` i els canvis de gràfic.

## 7. Propagació eficient

Recórrer tot el gràfic obligaria el panell a conèixer tots els tipus que contenen fonts. Es proposa que cada font pare mantingui una llista privada de descendents, `FChildren: TList`, creada sota demanda.

Quan canvia `DefaultFont.Name`, cada descendent comprova `faName`. Si l’atribut és heretat, l’actualitza i propaga el canvi als seus descendents. Les notificacions s’agrupen per evitar repintats repetits.

| Operació | Cost estimat |
|---|---|
| Lectura | O(1) |
| Dibuix | Sense resolució addicional |
| Modificació local | O(1) més els descendents afectats |
| Modificació global | O(N) sobre les fonts vinculades |

Cada font necessita referències, màscara i estat intern. Cal impedir cicles, desregistrar descendents en destruir-los i gestionar l’ordre de destrucció. El cost es concentra en els canvis tipogràfics, habitualment menys freqüents que els repintats.

## 8. Detecció de modificacions locals

Una possibilitat és conservar l’últim estat conegut.

```delphi
TTeeFontState = record
  Name: String;
  Size: Single;
  Color: TColor;
  Style: TFontStyles;
end;
```

Davant d’una notificació, comparar els valors actuals amb l’estat anterior, identificar els atributs modificats, marcar com a locals els canvis externs permanents, actualitzar l’estat, propagar i executar la notificació habitual del propietari.

Les actualitzacions provinents del pare es protegeixen amb `FUpdating`. Si l’usuari assigna el mateix valor que ja té la font, el setter pot ometre la notificació. En aquest cas `LocalAttributes` permet fixar explícitament l’atribut.

Queda per verificar la intercepció real a les versions compatibles de `Vcl.Graphics.TFont` i `FMX.Graphics.TFont`, especialment el color mitjançant `Brush`.

## 9. Streaming DFM, FMX i TEE

### Reutilitzar les funcions stored

A `TeCanvas.pas:16360` les funcions actuals comparen la família i la mida amb els valors generals, i l’estil i el color amb els valors inicialitzats per l’element. A VCL es desen `Height`, `Color`, `Name` i `Style` segons els seus predicats. A FMX es desa `Family` i `Size`, amb `Name stored False`.

Exemple conceptual per a VCL:

```delphi
function TTeeFont.IsNameStored:Boolean;
begin
  if HasParentFont then
     result:=faName in FLocalAttributes
  else
     result:=Name<>GetDefaultFontName;
end;
```

Aplicar el mateix criteri als altres atributs i conservar els predicats originals en mode antic.

### Exemple de resultat desitjat

Amb una família comuna, mida i estil propis del títol i color propi de l’eix, la part tipogràfica del DFM quedaria així:

```delphi
DefaultFont.Name = 'Inter'
Title.Font.Height = -24
Title.Font.Style = [fsBold]
LeftAxis.LabelsFormat.Font.Color = clRed
```

La família comuna s’escriu una sola vegada. S’ometen les repeticions de `Title.Font.Name`, `Legend.Font.Name` i `LabelsFormat.Font.Name` de cada eix.

### Valors explícits coincidents

Si la font global i el títol tenen el mateix blau i el títol el té fixat, aquest ha de conservar-lo quan canviï el color global després de carregar el fitxer. La igualtat de valors no determina la intenció d’herència.

Pot caldre persistir una màscara compacta per als casos amb valors coincidents, defaults del framework o herència desactivada. Cal revisar els àlies `Name/Family`, `Height/Size/SizeFloat`, `Color/Brush.Color`, les directives `default` i els getters que creen objectes. `TeEngine.pas` ja declara `LabelsFont` amb `stored False` com a àlies.

### Fitxers TEE

A `TeeStore.pas:667` s’utilitza `Writer.WriteComponent(AChart)`. A la línia 446, `Reader.ReadRootComponent(AChart)`. Això permet aprofitar el streaming de components per als tres formats, sense crear un format de fonts específic per a TEE.

## 10. Compatibilitat amb gràfics existents

Canviar el default de `TTeeFont.DefaultFont` de `False` a `True` reinterpretaria els documents antics que ometen la propietat. Cal mantenir-ne el significat.

### Versió del comportament

```delphi
TTeeFontMode = (fmLegacy, fmInherited);
```

| Procedència | Mode proposat |
|---|---|
| Gràfic nou | `fmInherited` |
| DFM, FMX o TEE antic sense marcador | `fmLegacy` |
| Gràfic nou desat i recuperat | `fmInherited` |

Es proposa escriure un únic marcador per gràfic nou, fins i tot si tot conserva els valors per defecte. El panell ja implementa `DefineProperties`, `ReadState` i `Loaded`.

### Seqüència de lectura

1. Suspendre la propagació en començar la lectura.
2. Llegir propietats i fonts.
3. Determinar la versió.
4. Reconstruir vincles i atributs locals.
5. Finalitzar la càrrega i invalidar una vegada.

El resultat ha de ser independent de l’ordre de lectura de la font global i les locals. Cal provar especialment la càrrega d’un TEE sobre un gràfic ja existent.

### Migració voluntària

Una operació com `Chart.EnableFontInheritance` podria conservar com a locals les diferències necessàries per mantenir l’aparença. Les propietats omeses en un document antic no sempre permeten reconstruir la intenció original.

L’objectiu és que les versions noves llegeixin documents antics. Perquè versions antigues llegeixin documents nous amb propietats desconegudes caldria estudiar una exportació compatible.

## 11. Convivència amb DefaultFont i els temes

| Propietat | Funció |
|---|---|
| `Chart.DefaultFont` | Font comuna |
| `Element.Font.DefaultFont` | Substitució integral tradicional |
| `Element.Font.ParentFont` | Control de la nova herència |
| `Element.Font.LocalAttributes` | Personalització selectiva |

En mode antic, `TryAssignFont` i `PrepareFont3D` conservarien el comportament actual. En mode nou, les fonts ja contindrien els valors efectius.

El getter actual retorna `Theme.DefaultFont` quan existeix un tema. Per evitar que una modificació local afecti altres gràfics que comparteixen tema, es proposa la jerarquia següent en el nou mode.

```text
Theme.DefaultFont
    └── Chart.DefaultFont
            └── Element.Font
```

Cal revisar els temes que escriuen directament propietats de les fonts per evitar que aquests canvis es converteixin en personalitzacions permanents de l’usuari.

## 12. Tractament d’Assign

A `TeCanvas.pas:16177`, `TTeeFont.Assign` copia les propietats específiques de TeeChart, incloent-hi `FDefault`, i delega a `inherited`.

| Operació proposada | Comportament |
|---|---|
| `Assign` | Copiar valors preservant el vincle del destinatari |
| `AssignInherited` | Actualitzar atributs heretats sense marcar-los com a locals |
| `AssignSettings` | Copiar configuració i màscara de personalitzacions |

Les operacions auxiliars poden ser internes. Cal evitar copiar automàticament la referència al pare o la llista de descendents. Això afecta la clonació de sèries, les còpies entre gràfics, la cancel·lació en editors, les fonts temporals, la selecció, el hover i el canvas.

## 13. Compatibilitat VCL i FMX

Centralitzar a `TeCanvas.pas` les diferències de família, mida, color i notificacions. Conservar les conversions DPI pròpies de cada plataforma i utilitzar els predicats de streaming existents.

Tots els accessos es farien sobre tipus coneguts en temps de compilació, sense RTTI, `GetPropInfo`, `SetPropValue`, recorreguts genèrics de propietats publicades ni dependències de missatges exclusius de Windows com `CM_PARENTFONTCHANGED`.

## 14. Pla d’implementació i proves

| Fase | Àmbit |
|---|---|
| 1 | `TeCanvas.pas` · Atributs locals, vincles i notificacions |
| 2 | `TeeProcs.pas` · Font global, inicialització, versions i streaming |
| 3 | `TeEngine.pas` i `Chart.pas` · Eixos, llegendes, marques i sèries |
| 4 | Sèries i eines amb fonts independents |
| 5 | Editors VCL i FMX · Activar i restaurar l’herència |
| 6 | Temes i `TeeStore.pas` · Verificació de compatibilitat |
| 7 | Regressió visual, streaming i rendiment |

### Proves pendents

- [ ] Gràfics nous amb herència completa i canvis globals dels quatre atributs.
- [ ] Personalitzacions parcials i valors locals iguals als del pare.
- [ ] Restauració individual i completa de l’herència.
- [ ] Lectura de DFM, FMX i TEE antics amb comparació visual.
- [ ] Cicles successius de desament i lectura sense duplicacions.
- [ ] Càrrega d’un TEE sobre un gràfic existent.
- [ ] Canvi de `ParentChart`, canvi de tema i destrucció de temes.
- [ ] Clonació de sèries i còpies entre gràfics.
- [ ] Hover, selecció i cancel·lació dels editors.
- [ ] Escalat DPI, mides decimals i coherència entre mesura i dibuix.
- [ ] Gràfics amb moltes marques individuals i recompte de repintats.

## 15. Conclusió

La combinació recomanada és una font comuna publicada, una instància efectiva per element, una màscara de quatre atributs, un registre de descendents sota demanda i un marcador de versió per gràfic. Els efectes avançats es mantenen locals.

El benefici principal és conservar les lectures directes de `Font.Name`, `Font.Size`, `Font.Color`, `Font.Style` i les crides a `Canvas.AssignFont`. La compatibilitat visual i de streaming resta pendent de validació experimental en ambdues plataformes.

---

## Peticions de lliurament del fil

> crea un arxiu markdown amb aquest fil

> vull poder descarregar aquest arxiu aqui al mobil

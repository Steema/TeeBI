# Drill-down i Drill-up a TeeBI

Estudi de l’arquitectura actual i proposta d’implementació per a consultes, dades directes i gràfics TeeChart.

**Recomanació.** Introduir una única classe pública, `TBIDrill`, a `BI.Drill.pas`. Cada vista tindrà una sessió de navegació independent. La classe resoldrà la selecció, prepararà la vista següent i conservarà l’historial. El control visual identificarà el punt i mostrarà el resultat.

L’estudi es basa en la lectura del codi. Les signatures proposades són orientatives i encara no s’han compilat ni provat.

## 1. Arquitectura actual reutilitzable

| Unitat | Elements | Ús |
|---|---|---|
| [BI.DataItem.pas](sources/BI.DataItem.pas#L305) | `TDataItem.Master`, `TMasterDetail` | Relacions i índexs mestre-detall |
| [BI.DataSource.pas](sources/BI.DataSource.pas#L75) | `TDataCursor` | Filtres, índexs i selecció de files |
| [BI.Query.pas](sources/BI.Query.pas#L415) | `TBIQuery.CreateProvider` | Elecció entre selecció i resum |
| [BI.Summary.pas](sources/BI.Summary.pas) | `TSummary`, `TGroupBy`, `TMeasure` | Agrupacions i agregacions |
| [BI.Expression.Filter.pas](sources/BI.Expression.Filter.pas#L1399) | `TBIFilter` | Combinació de filtres |
| [BI.Expressions.pas](sources/BI.Expressions.pas#L78) | `TDataHops`, `THops` | Recorreguts entre taules |
| [BI.DataSet.pas](sources/BI.DataSet.pas#L1765) | `FilterDetail` | Exemple de navegació mestre-detall |
| [VCLBI.Chart.pas](sources/vcl/VCLBI.Chart.pas#L211) i [FMXBI.Chart.pas](sources/fmx/FMXBI.Chart.pas#L211) | `TBIChart` | Correspondència entre dades i punts |

## 2. Modalitats de navegació

### Relacions Master

```delphi
Products['CategoryID'].Master:=Categories['ID'];
OrderDetails['ProductID'].Master:=Products['ID'];
```

```text
Vendes per categoria
    └── Begudes
          └── Vendes per producte
                └── Coca-Cola
                      └── Línies de venda
```

Cada nivell conserva les restriccions anteriors. El Drill-up recupera la vista anterior, fins i tot si hi ha diversos camins possibles per arribar a la mateixa taula.

### Dimensions d’una consulta

Amb les mesures `Sum(Amount)`, `Average(Discount)` i `Count(Orders)`, es pot navegar dins d’una sola taula sense relacions `Master`.

| Nivell | Agrupació | Restriccions afegides al filtre original |
|---|---|---|
| 0 | Country | Cap |
| 1 | Region | Country = Spain |
| 2 | City | Country = Spain AND Region = Catalunya |
| 3 | Detall | Country = Spain AND Region = Catalunya AND City = Girona |

Les mesures es mantenen mentre la vista sigui agregada. L’últim pas mostra els registres que contribueixen al grup.

### Temps

`TGroupBy.DatePart` permet representar una jerarquia temporal.

```text
Any → Trimestre → Mes → Dia → Detall
```

En seleccionar 2025, es restringeixen les dates a l’interval des de l’1 de gener de 2025 inclòs fins a l’1 de gener de 2026 exclòs. Després es canvia l’agrupació a trimestre o mes. Així es conserva el context de l’any encara que el gràfic només mostri el nom del mes.

## 3. Resolució de relacions Master

[MasterDetailIndex](sources/BI.DataSource.pas#L2608) busca a la taula de destinació les columnes que apunten als mestres indicats. [CreateFilter i DetailIndex](sources/BI.DataSource.pas#L2516) permeten construir la selecció a partir de les claus. [FilterDetail](sources/BI.DataSet.pas#L1765) mostra com actualitzar el cursor quan canvia el registre mestre.

Cal distingir tres situacions.

- **Relació entre taules.** La clau de detall apunta a la clau mestra. Per baixar, cal cercar les referències inverses entre les taules disponibles.
- **Procedència d’un resultat.** [TSummary assigna Master](sources/BI.Summary.pas#L3451) a columnes resultants. El [comentari sobre HasMaster](sources/BI.Summary.pas#L3600) documenta l’ambigüitat. Una columna de resultat amb mestre no implica necessàriament un nivell navegable.
- **SelfDetail.** [TMasterDetail.GetIndex](sources/BI.DataItem.pas#L2773) recupera els intervals de detall en aquest cas específic.

Per a recorreguts com `OrderDetails → Products → Categories`, convé reutilitzar `TDataHops`. [THops.THop.Prepare](sources/BI.Expressions.pas#L1530) prepara índexs simples i compostos. Cal validar l’ordre de les claus i detectar camins ambigus o cíclics.

## 4. Consultes i agregacions

[TBIQuery.CreateProvider](sources/BI.Query.pas#L415) crea un `TSummary` quan hi ha mesures actives i un `TDataSelect` quan només hi ha dimensions actives. [TBIQuery.Assign](sources/BI.Query.pas#L623) copia dimensions, mesures, filtre, ordenació, `RemoveMissing`, `Distinct`, `MaxRows` i `StartRow`.

Exemple de consulta inicial en SQL il·lustratiu.

```sql
SELECT Category, SUM(Amount), AVG(Discount)
FROM Sales
WHERE Year = 2025
GROUP BY Category
```

Després del doble clic sobre Begudes.

```sql
SELECT Product, SUM(Amount), AVG(Discount)
FROM Sales
WHERE Year = 2025 AND Category = 'Begudes'
GROUP BY Product
```

```delphi
NextQuery.Assign(CurrentQuery);
{ Afegir la restricció del punt i substituir Category per Product }
NextData:=NextQuery.Calculate;
```

**Cal recalcular les mesures sobre les dades originals filtrades.** Per exemple, si un grup conté una venda de 100 i un altre en conté nou de 10, la mitjana conjunta és 19. Fer la mitjana de les dues mitjanes donaria 55.

Conservar les altres dimensions i la disposició de files i columnes. Si la sèrie representa un any concret, decidir si el gest selecciona tota la categoria o la intersecció de categoria i any. Per defecte, proposo seleccionar la intersecció quan es clica un punt.

Verificar les expressions calculades, l’ordenació que referencia una dimensió substituïda i la paginació. En baixar, convé començar a la primera pàgina i recuperar la pàgina anterior en pujar. La conversió de `TSummary` a `TBIQuery` deixa pendent `Having`. Si existeix aquest filtre posterior a l’agregació, cal conservar-ne explícitament la semàntica abans d’admetre la conversió.

## 5. Filtres

[TBIFilter.Filter](sources/BI.Expression.Filter.pas#L1399) combina les expressions amb `TLogicalOperand.&And`. [TBIFilter.Assign](sources/BI.Expression.Filter.pas#L1451) clona l’expressió personalitzada amb `TExpression.Clone`.

```text
Filtre efectiu = filtre original actiu
                 AND restricció del nivell 1
                 AND restricció del nivell 2
                 AND ...
```

Treballar amb expressions tipades com `TDataItemExpression`, `TLogicalExpression` i `TIsNullData`. Preservar el filtre original desactivat sense activar-lo accidentalment en afegir les restriccions de navegació. Clonar les expressions que hagin de sobreviure a la consulta que les ha generades.

| Selecció | Restricció |
|---|---|
| Categoria | Igualtat amb el valor original o la clau estable |
| Any o mes | Interval temporal dins del context anterior |
| Histograma | Límits i inclusió dels extrems segons l’agrupació original |
| Valor absent | Expressió de nul·litat |
| Clau composta | Conjunció de tots els components |
| Altres (Others) | Unió dels grups representats pel punt |

Les etiquetes poden estar arrodonides, traduïdes, truncades o repetides. La clau i el valor tipat de l’origen han de determinar el filtre.

## 6. Arquitectura proposada

```text
          TBIChart        TBIGrid       Altres controls
              └──────────────┼────────────────┘
                         TBIDrill
                ┌────────────┴────────────┐
             TBIQuery                TDataCursor
         TSummary / Select          Master / Index
                └────────────┬────────────┘
                         TDataItem
```

La unitat nova `BI.Drill.pas` seria independent de VCL, FMX i TeeChart. Es faria servir accés directe a tipus coneguts en temps de compilació, sense RTTI.

```delphi
type
  TBIDrill=class
  private
    function GetData:TDataItem;
    function GetQuery:TBIQuery;
  public
    constructor Create(const AQuery:TBIQuery); overload;
    constructor Create(const AData:TDataItem); overload;
    destructor Destroy; override;

    function CanDown(const ADimension:TDataItem;
                     const ARow:TInteger):Boolean;
    function Down(const ADimension:TDataItem;
                  const ARow:TInteger;
                  const ANext:TDataItem=nil):Boolean;
    function Up:Boolean;
    procedure Reset;

    function Level:Integer;
    function CanUp:Boolean;

    property Data:TDataItem read GetData;
    property Query:TBIQuery read GetQuery;
  end;
```

`ARow` identifica una fila del resultat actual. `ADimension` identifica l’agrupació seleccionada. El motor ha de recuperar-ne les claus originals. La signatura simple cobreix seleccions d’una fila. Per a punts compostos com Others caldrà passar internament el conjunt de files o un predicat equivalent.

```delphi
Drill.Down(Country,Row,City);  // Destinació explícita
Drill.Down(Country,Row);       // Destinació deduïda
```

## 7. Historial

Una pila privada de registres permet conservar cada estat sense afegir classes públiques.

```delphi
type
  TLevel=record
    Query : TBIQuery;
    Data : TDataItem;
    Index : TCursorIndex;
  end;
```

La sessió serà propietària de les còpies de consulta i dels resultats que creï. Les fonts externes es conservaran per referència. Cal definir qui allibera cada resultat segons el proveïdor i invalidar la sessió quan la font desaparegui o canviï. Copiar els índexs mutables que es vulguin conservar.

**Down**

1. Resoldre el punt i determinar la destinació.
2. Preparar una consulta o un cursor independent.
3. Afegir la restricció i calcular el resultat.
4. Si el pas és vàlid, apilar l’estat anterior i publicar la vista nova.
5. Davant d’un error, alliberar l’estat provisional i conservar la vista actual.

**Up** recupera l’últim estat i recalcula el resultat si cal. Elimina el nivell de la pila quan la restauració ha tingut èxit. **Reset** torna a l’arrel i allibera els estats intermedis.

Per reduir memòria, prioritzar les definicions de consulta i les expressions que permeten reconstruir els índexs. Si les dades canvien, recalcular pot donar valors diferents. L’historial proposat conserva la navegació, sense garantir una còpia històrica de totes les dades.

## 8. Integració amb TeeChart

### Correspondència entre punt i fila

`ValueIndex` és una posició dins d’una sèrie. La fila d’origen depèn de com s’ha construït el gràfic.

| Codi | Conseqüència |
|---|---|
| [FillSeries](sources/vcl/VCLBI.Chart.pas#L1365) | Pot recórrer l’índex del cursor en sentit invers |
| [Others](sources/vcl/VCLBI.Chart.pas#L1539) | Hi ha files visibles i files agrupades a `OtherRows` |
| [AddXY](sources/vcl/VCLBI.Chart.pas#L1558) | Una vista pot generar diverses sèries |
| [Separació per grups](sources/vcl/VCLBI.Chart.pas#L1736) | Cada sèrie pot tenir un índex temporal propi |
| [Fill(ACursor)](sources/vcl/VCLBI.Chart.pas#L1948) | Utilitza `ACursor.Index` |
| [Fill(ASummary)](sources/vcl/VCLBI.Chart.pas#L1962) | Allibera el resultat després d’omplir el gràfic |

El darrer cas obliga a conservar les claus necessàries o mantenir un resultat propi mentre la sessió estigui activa. Evitar referències a columnes temporals ja destruïdes.

Proposta de mètode intern per al cas simple.

```delphi
function PointToRow(const ASeries:TChartSeries;
                    const AValueIndex:Integer;
                    out ARow:TInteger):Boolean;
```

Reutilitzar `VisibleRows`, `OtherRows` i `Index` quan sigui possible. Si cada sèrie segueix un ordre diferent, registrar la correspondència en afegir els punts, només amb la navegació activa. Reconstruir-la quan es regenerin les sèries. Respectar `Tag`, coordenades i etiquetes de l’aplicació.

```text
Sèrie + ValueIndex
    → fila o conjunt de files del resultat
    → dimensió de l’eix + context de la sèrie
    → claus i agrupació originals
    → TBIDrill.Down
```

### Gestos proposats

| Acció | Efecte |
|---|---|
| Clic sobre un punt | Seleccionar |
| Doble clic sobre un punt | Baixar un nivell |
| Botó enrere o Backspace | Pujar un nivell |
| Menú contextual | Escollir dimensió de destinació |
| Acció inicial | Tornar a l’arrel |

Aprofitar `OnClickSeries` i l’esdeveniment de doble clic del gràfic amb `SeriesList.Clicked` o `Series.Clicked` si cal identificar el punt. Verificar les signatures de cada versió VCL i FMX. Preservar els gestors existents i assegurar que un doble clic només executi una navegació.

## 9. API visual mínima

```delphi
property Drill:TBIDrill read GetDrill;
```

Proposo creació diferida i activació explícita per preservar el comportament dels gràfics existents. Si cal activació al dissenyador, es pot afegir una opció booleana a `TBIChartOptions`, desactivada per defecte.

```delphi
if BIChart1.Drill.CanUp then
   BIChart1.Drill.Up;

BIChart1.Drill.Reset;
```

El control ha de refrescar la vista després d’un canvi d’estat satisfactori. Dues visualitzacions de la mateixa font han de poder navegar independentment.

## 10. TDataItem directes

Per a `Customers → Orders → OrderDetails`, amb la taula de destinació i les claus identificades, es pot obtenir l’índex de detall.

```delphi
Rows:=TDataCursor.MasterDetailIndex(Orders,CustomerKeys,SelectedRow);
```

Combinar la selecció amb les restriccions del cursor de destinació. Distingir entre absència de relació, selecció buida i cursor sense filtre per evitar mostrar totes les files accidentalment.

Per a una taula plana de vendes amb país, ciutat, producte i import, crear una consulta interna només quan es necessiti agrupar o calcular mesures. Una columna numèrica pot ser una clau. Si l’agregació és ambigua, obtenir-la de la consulta o d’una selecció explícita.

## 11. Dimensions externes

```text
                    Geography
                        ▲
                        │
Customers ◄────────── Sales ──────────► Products
                        │                   │
                        ▼                   ▼
                     Calendar           Categories
```

Des d’un país es podria navegar a regions, ciutats, clients, productes o anys. Separar la descoberta de destinacions de l’execució del pas.

```delphi
function Candidates(const AData:TDataItem):TDataArray;
```

Ordre de resolució proposat.

1. Destinació explícita indicada per l’aplicació.
2. Dimensió següent d’una jerarquia configurada amb un `TDataArray`, per exemple `[Country,Region,City,Customer]`.
3. Nivell temporal següent.
4. Relació mestre-detall inequívoca.
5. Elecció de l’usuari entre alternatives vàlides.

Mantenir la taula de fets com a origen de les mesures i comprovar que el recorregut no dupliqui registres. Una dimensió externa sense camí resoluble necessitarà una correspondència de claus o un proveïdor específic. Ajornar un model complet de metadades OLAP fins que hi hagi casos que el justifiquin.

## 12. Proves de validació

| Cas | Resultat esperat |
|---|---|
| Filtres originals actius i desactivats | Es conserva l’estat inicial |
| Diverses mesures, mitjanes i percentatges | Coincideixen amb una consulta independent sobre les files originals |
| Ordenació, ordre invers i cursor filtrat | Es recupera la fila correcta |
| Diverses sèries i dimensions de columna | Es conserva el context del punt |
| Others i histogrames | Es recuperen tots els grups o l’interval exacte |
| Dates, valors absents i etiquetes repetides | Es filtra pel valor tipat correcte |
| Claus compostes i diversos salts | Es recuperen tots els detalls sense duplicats |
| Resultat buit o error de càlcul | Es pot recuperar la vista anterior |
| Doble clic | Un únic descens |
| Diversos Up i Reset | Es restauren filtres, mesures, ordre i paginació |
| Dues vistes de la mateixa font | Historials independents |
| Canvi o destrucció de la font | Sense referències invàlides ni fuites de memòria |

## 13. Pla d’implementació

1. **Motor independent.** Crear `BI.Drill.pas`, la pila privada i les operacions Down, Up i Reset. Validar consultes amb dimensions explícites i filtres sense interfície gràfica.
2. **Dades directes.** Integrar `TDataCursor`, relacions inverses, claus compostes i `TDataHops`.
3. **TeeChart.** Resoldre punts, incorporar gestos i refrescar les vistes VCL i FMX. Provar ordenacions i múltiples sèries.
4. **Agrupacions i extensions.** Afegir dates, histogrames, Others i selecció de dimensions externes.

## 14. Abast dels canvis

| Element | Canvi previst |
|---|---|
| `BI.Drill.pas` | Una unitat independent amb una classe pública `TBIDrill` i un registre privat `TLevel` |
| `TBIChart` | Propietat `Drill`, resolució de punts i actualització de la vista |
| `TBIChartOptions` | Opció d’activació només si cal exposar-la al dissenyador |
| `TDataItem`, `TBIQuery`, `TSummary`, `TDataCursor`, `TBIFilter` | Reutilització de les API existents |

La primera fita és demostrar que baixar i tornar a pujar conserva la consulta original. La segona és garantir que cada punt representi exactament el conjunt de registres que es filtrarà.

## 15. Prova amb AdventureWorksDW i múltiples sèries

Obriu `tests/Drill/DrillComposer.exe`. El selector superior canvia la base de dades.
Amb les unitats Visualizer i Visualizer.Chart de VCL o FMX, la crida és
`Composer.Explore(Tables)`. En una sèrie temporal, l'Analyzer busca una etiqueta
única en una taula Master de 2 a 6 valors amb cobertura de totes les files.
El selector Series permet triar camps de 2 a 12 valors o None.

La mostra deriva del [ZIP oficial de Microsoft](https://github.com/Microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorksDW-data-warehouse-install-script.zip).
Per regenerar-la, executeu `ImportAdventureWorks.exe ruta_al_zip` des de
`tests/Drill`. Això substitueix els fitxers AdventureWorksDW.bi i .databi de
`sampledata`. Conserva les files de dues taules de vendes i onze dimensions,
amb les columnes que selecciona ImportAdventureWorks.dpr. Només OrderDateKey
enllaça amb DimDate per evitar camins ambigus.

| Taula | Files | Suma de SalesAmount | Combinacions d'any i categoria amb vendes |
|---|---:|---:|---:|
| FactInternetSales | 60.398 | 29.358.677,2207 | 10 |
| FactResellerSales | 60.855 | 80.450.596,9823 | 16 |

Feu doble clic a Bikes de 2013 per veure els trimestres d'aquesta categoria.
La suma dels trimestres de FactInternetSales ha de ser 15.359.502,3600.
El buit de Bikes de 2014 no té cap fila seleccionable.

## 16. Eurostat i les sèries temporals

A DrillComposer, seleccioneu Eurostat. La mostra [tour_occ_nim](https://ec.europa.eu/eurostat/databrowser/view/TOUR_OCC_NIM/default/table)
conté les pernoctacions mensuals de 2015 a 2024 a Alemanya, Espanya, França, Itàlia i Portugal.
Font Eurostat, actualització 2026-11-30. Són 600 observacions, incloses quatre estimacions
marcades amb e a Status. El primer dia identifica el mes i no representa dades diàries.
Les cinc sèries sumen 16.611.201.265 pernoctacions, de les quals 505.085.423 corresponen a Espanya el 2024.

Per regenerar la mostra, deseu la resposta de l'URL de la capçalera d'ImportEurostat.dpr
i executeu `ImportEurostat.exe tour.json` des de tests/Drill. Les revisions d'Eurostat
poden canviar els totals de referència. BIComposer tria línies en obrir una sèrie temporal
amb almenys vuit períodes diferents. L'usuari pot canviar l'estil amb el selector.

## 17. GEBCO i les quadrícules

Seleccioneu GEBCO a DrillComposer per veure el relleu de Tenerife amb Surface
o Tower (TeeChart Pro). La mostra deriva de GEBCO Compilation Group (2020),
[GEBCO 2020 Grid via NOAA ERDDAP](https://coastwatch.pfeg.noaa.gov/erddap/griddap/GEBCO_2020.html).
S'ha pres un punt de cada cinc en cada direcció. No és apta per a navegació.
Per regenerar-la, deseu el CSV indicat a ImportGEBCO.dpr i executeu
`ImportGEBCO.exe gebco.csv` des de tests/Drill.

L'Analyzer pot suggerir una segona dimensió numèrica local si forma una
quadrícula completa amb la primera i la taula té fins a 65.536 files.
FormsGridWith comprova que cada parella aparegui exactament una vegada.
TeeChart representa la mesura en vertical i la segona dimensió en profunditat.
La prova compara les 1.517 cel·les amb la taula original. Cada parella ja
identifica una fila, sense una dimensió addicional per baixar al detall.

## 18. Recomanació visual comuna

`TBIAnalyzer.Recommend(Table)` retorna un `TBIVisual` amb els camps, l'agregat,
l'agrupació anual, l'estil preferit i els estils compatibles. El registre conserva
referències als camps originals. Manteniu la font viva mentre l'utilitzeu.
`TBIAnalyzer.Visual` aplica els mateixos criteris a una selecció explícita.
Les sèries anuals de vuit anys diferents o més comencen amb línies. Una
quadrícula numèrica completa permet Surface i Tower. L'apilament requereix
una segona dimensió i una suma o recompte compatible.

Amb `BI.Web.Layout` podeu generar un disseny sense crear controls visuals.

```delphi
JSON := TBIWebLayout.Explore(Tables, '_sample_Eurostat', 'CountryCode');
```

El tercer argument és un filtre opcional. Amb un explorador obert podeu
exportar la selecció i l'estil actuals del nivell inicial.

```delphi
BIComposer1.Explore(Tables);
JSON := BIComposer1.WebLayout('_sample_Eurostat');
```

Passeu la carpeta arrel quan exploreu un contenidor. Si exploreu una taula
directament, passeu la carpeta de la taula. L'exportació de l'explorador
rebutja les mesures calculades i els nivells amb filtres de drill. La
sobrecàrrega anterior amb agregat explícit segueix disponible.

Executeu SampleLayouts.exe des de tests/Drill per regenerar els JSON. La prova
CheckWebSamples.py contrasta els dissenys publicats amb els fitxers locals,
les sèries per any i els resultats filtrats. La consulta web d'AdventureWorksDW
pot incloure Components sense cap valor en les vendes per Internet.

## 19. Detall temporal al visor de Dissenys

El generador afegeix `drill.grain` al grup del gràfic i la taula per a sumes
anuals amb una segona dimensió. El visor demana un resum per any, mes i,
quan escau, dia amb els mateixos filtres. En canviar de filtre es reinicia
la navegació. El gràfic conserva la visió anual i el panell de detall mostra
el total, la comparació i el desglossament del període escollit.

A [AdventureWorksDW](https://berneda.com/layout.php?sample=AdventureWorksDW)
feu clic a Bikes de 2013 i després a un trimestre i un mes.
A [Eurostat](https://berneda.com/layout.php?sample=Eurostat), Espanya el 2024
suma 505.085.423 pernoctacions. Les dates de primer de mes no impliquen dades
diàries. El límit de detall és mensual per a sèries de més de 25 anys.
Amb 10.000 files de resum o més el visor recupera la taula original.

Els punts SVG només obren una sèrie si l'any i l'import exportat l'identifiquen
sense ambigüitat. També es pot seleccionar la cel·la a Taula. El visor valida
l'SVG sense modificar-lo. TeeSVGCanvas omet els caràcters prohibits per XML 1.0
i codifica cada parella UTF-16 vàlida com una sola referència numèrica.
SVGXMLTest.dpr comprova el text exportat en VCL i FMX (TESTFMX).

Proves des de tests/Drill amb Chrome i Playwright disponibles per a Node:
`node CheckDashboard.cjs` i `python CheckWebSamples.py`.

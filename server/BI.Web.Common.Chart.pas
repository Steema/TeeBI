{*********************************************}
{  TeeBI Software Library                     }
{  Web Server TeeChart (VCL and Firemonkey)   }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Web.Common.Chart;

interface

uses
  System.Classes, System.NetEncoding,

  {$IFDEF FMX}
  FMXTee.Constants, FMXTee.Canvas, FMXTee.Procs, FMXTee.Chart,

  {$IF TeeMsg_TeeChartPalette='TeeChart'}
  {$DEFINE TEEPRO}
  {$ENDIF}

  {$IFDEF TEEPRO}
  FMXTee.Themes, FMXBI.PDF, FMXTee.Canvas.Javascript, FMXTee.Canvas.SVG,
  FMXTee.Store,
  {$ENDIF}

  FMXTee.Series, FMXTee.Engine, FMXBI.Chart,

  {$ELSE}

  VCL.Graphics, VCL.Controls,

  VCLTee.TeeConst, VCLTee.Chart, VCLTee.TeeExport, VCLTee.TeeBmpOptions,
  VCLTee.Series, VCLTee.TeEngine, VCLBI.Chart, VCLTee.TeeStore,

  {$IF TeeMsg_TeeChartPalette='TeeChart'}
  {$DEFINE TEEPRO}
  {$ENDIF}

  {$IFDEF TEEPRO}
  VCLTee.TeeJPEG, VCLTee.TeePNG, VCLTee.TeeThemes, VCLBI.PDF,
  VCLTee.TeeJavascript, VCLTee.TeeSVGCanvas, VCLTee.TeeSkia,
  {$ENDIF}

  {$ENDIF}

  BI.DataSource, BI.Web.Common, BI.Web.Context, BI.DataItem,
  System.UITypes;

type
  TBIWebCommonChart=record
  private
    Context : TWebContext;
    Cursor  : TDataCursor;
    Params  : TStrings;

    class function ChartFromCursor(var ACursor:TDataCursor;
                           const Params: TStrings;
                           const AWidth,AHeight:Integer;
                           const AUseTheme:Boolean=True):TBIChart; static;

    class function ChartToStream(var ACursor:TDataCursor; const Params:TStrings;
                           const AFormat:String;
                           const AWidth,AHeight:Integer):TStream; static;

    procedure DoExport(AExtension:String);
    function DoExportChart(const AFormat:String):Boolean;

    {$IFDEF TEEPRO}
    function GetBIChart:TBIChart;

    procedure ExportChartHTML5;

    {$IFNDEF FMX}
    procedure ExportChartWebP;
    {$ENDIF}

    {$ENDIF}

    class procedure GetWidthHeight(const Params:TStrings; out AWidth,AHeight:Integer); static;
  public
    class function ChartData(const AFile:String):TDataItem; static;

    class function ExportChartFile(const AContext:TWebContext; const AFile:String;
                                   const AParams:TStrings;
                                   const AFormat:String):Boolean; static;

    class function ExportChart(const AContext:TWebContext;
                               const ACursor:TDataCursor;
                               const AParams:TStrings;
                               const AFormat:String):Boolean; static;
  end;

implementation

uses
  {$IFDEF FMX}
  FMX.Graphics, FMX.Surfaces, FMXTee.Editor.Export, FMXBI.Chart.Plugin,
  {$IFDEF TEEGL_EGL}FMXTee.TeeOpenGL,{$ENDIF}

  {$IFDEF TEEPRO}
  FMXBI.Chart.Geo, FMXTee.Functions.Stats,
  FMXTee.Gauges.Circular, FMXTee.Gauges.Knob, FMXTee.Gauges.Linear,
  FMXTee.Gauges.Numeric,
  FMXTee.Series.ActivityGauge, FMXTee.Series.Arrow, FMXTee.Series.Bar3D,
  FMXTee.Series.Bezier, FMXTee.Series.BoxPlot, FMXTee.Series.Bubble,
  FMXTee.Series.Bullet, FMXTee.Series.Calendar, FMXTee.Series.Candle,
  FMXTee.Series.Chord, FMXTee.Series.Donut, FMXTee.Series.DoubleHorizBar,
  FMXTee.Series.Equalizer, FMXTee.Series.EquiVolume, FMXTee.Series.Error,
  FMXTee.Series.ErrorPoint, FMXTee.Series.Funnel, FMXTee.Series.Gantt,
  FMXTee.Series.HighLowLine, FMXTee.Series.ImagePoint, FMXTee.Series.Kagi,
  FMXTee.Series.Map, FMXTee.Series.OHLC, FMXTee.Series.Organizational,
  FMXTee.Series.Point3D, FMXTee.Series.Polar, FMXTee.Series.PolarContour,
  FMXTee.Series.PolarGrid, FMXTee.Series.Pyramid, FMXTee.Series.Renko,
  FMXTee.Series.Rose, FMXTee.Series.Sankey, FMXTee.Series.Shape,
  FMXTee.Series.Slope, FMXTee.Series.Smith, FMXTee.Series.SquarifiedMap,
  FMXTee.Series.Surface, FMXTee.Series.TagCloud, FMXTee.Series.Ternary,
  FMXTee.Series.Tornado, FMXTee.Series.TreeMap, FMXTee.Series.TriSurface,
  FMXTee.Series.VolumePipe, FMXTee.Series.World,
  {$ENDIF}
  {$ELSE}
  VCLBI.Chart.Plugin,

  {$IFDEF TEEPRO}
  VCLTee.ArrowCha, VCLTee.Bar3D, VCLTee.BigCandl, VCLTee.BubbleCh,
  VCLTee.CandleCh, VCLTee.ErrorBar, VCLTee.GanttCh, VCLTee.ImageBar,
  VCLTee.ImaPoint, VCLTee.MyPoint, VCLTee.OHLChart, VCLTee.StatChar,
  VCLTee.TeeActivityGauge, VCLTee.TeeBezie, VCLTee.TeeBoxPlot,
  VCLTee.TeeBulletSeries, VCLTee.TeeCalendar, VCLTee.TeeChordSeries,
  VCLTee.TeeCircularGauge, VCLTee.TeeDigitalSeries, VCLTee.TeeDonut,
  VCLTee.TeeDoubleHorizBar, VCLTee.TeeEqualizerSeries,
  VCLTee.TeeEquiVolume, VCLTee.TeeErrorPoint, VCLTee.TeeFunnel,
  VCLTee.TeeGauges, VCLTee.TeeGIS, VCLTee.TeeHighLowLine,
  VCLTee.TeeKagiSeries, VCLTee.TeeKnobGauge, VCLTee.TeeLinearGauge,
  VCLTee.TeeMapSeries, VCLTee.TeeNumericGauge, VCLTee.TeeOrgSeries,
  VCLTee.TeePoin3, VCLTee.TeePolar, VCLTee.TeePolarContour,
  VCLTee.TeePolarGrid, VCLTee.TeePyramid, VCLTee.TeeRenkoSeries,
  VCLTee.TeeRose, VCLTee.TeeSankeySeries, VCLTee.TeeShape,
  VCLTee.TeeSlopeSeries, VCLTee.TeeSmith, VCLTee.TeeSquarifiedMap,
  VCLTee.TeeSurfa, VCLTee.TeeTagCloud, VCLTee.TeeTernary,
  VCLTee.TeeTornadoSeries, VCLTee.TeeTreeMapSeries, VCLTee.TeeTriSurface,
  VCLBI.Chart.Geo, VCLTee.TeeVolumePipe, VCLTee.TeeWorldSeries,
  {$ENDIF}
  {$ENDIF}

  BI.Persist, BI.Arrays, BI.Web.Drill, BI.Web.Dimensions, System.JSON, System.SysUtils, System.StrUtils, SyncObjs, BI.Html;

type
  TChartAccess=class(TBIChart)
  private
    FCountedSource : TDataItem;
    FNodeURL : String;
    FCountBars : TChartSeries;
    FDrill : TWebDrill;
    FDimensions : TDimensionCursor;
    function RowOf(const Series:TChartSeries; const Point:Integer; out Row:TInteger):Boolean;
    procedure PrepareCounts(const Cursor:TDataCursor; const Params:TStrings);
    procedure PrepareLinks(const Source:TDataItem; const Params:TStrings);
    function PointLink(Series:TChartSeries; Index:Integer):String;
  protected
    procedure AddItemsCount(const AMain:TDataItem); override;
  public
    destructor Destroy; override;
  end;
  TStackAccess=class(TCustomStackSeries);
  TChartSeriesAccess=class(TChartSeries);
  TChartSeriesAccessClass=class of TChartSeriesAccess;

procedure TChartAccess.AddItemsCount(const AMain:TDataItem);
begin
  inherited;
  FCountedSource:=AMain;
end;

destructor TChartAccess.Destroy;
begin
  FDrill.Free;
  inherited;
end;

procedure TChartAccess.PrepareCounts(const Cursor:TDataCursor; const Params:TStrings);
var Detail,Labels:TDataItem;
    Values:TNativeIntArray;
    I:TInteger;
begin
  if (FDrill=nil) or (Options.Items.Y<>nil) or (RealMode<>TBIChartMode.XY) or
     (Params.Values['series']<>'') or (Params.Values['charty']<>'') or
     (Params.Values['items']<>'') or (Params.Values['filter']<>'') or
     (Params.Values['search']<>'') or (Params.Values['sort']<>'') or
     (Cursor.Index<>nil) or not FDrill.Counts(Detail,Labels,Values) then Exit;

  Clear;
  FCountBars:=Chart.NewSeries(TBarSeries);
  FCountBars.Title:=Detail.Name;
  FCountBars.ColorEachPoint:=True;
  Chart.Legend.Hide;
  Chart.Title.Caption:=Detail.Name+' / '+Cursor.Data.Name;
  for I:=0 to High(Values) do
    FCountBars.Add(Values[I],Labels.DataToString(I));
end;

function TChartAccess.RowOf(const Series:TChartSeries; const Point:Integer; out Row:TInteger):Boolean;
begin
  if Series=FCountBars then
  begin
    Row:=Point;
    Exit(True);
  end;
  result:=(Series is TCustomBarSeries) and PointToRow(Series,Point,Row);
end;

procedure TChartAccess.PrepareLinks(const Source:TDataItem; const Params:TStrings);
var Folder,UserID,Node : String;
    I,J : Integer;
    Row : TInteger;
    Field : TDataItem;
begin
  if (FDrill<>nil) or (FDimensions<>nil) then
  begin
    if FCountBars=nil then
    begin
      // Histograms and other calculated series do not identify source rows.
      if (RealMode<>TBIChartMode.XY) or (Options.Items.Y=nil) then Exit;
      for Field in Options.Items.Y do
        if Field.Parent<>Source then Exit;
    end;
    for I:=0 to Chart.SeriesCount-1 do
      for J:=0 to Chart[I].Count-1 do
        if RowOf(Chart[I],J,Row) then
        begin
          if FDimensions<>nil then
             FNodeURL:=FDimensions.Link(Row)
          else if Length(FDrill.Candidates(Row))>0 then
             FNodeURL:=TWebDrill.RowURL(Params);
          if FNodeURL<>'' then Exit;
        end;
    Exit;
  end;

  // Only a count series built directly from this node has child indices.
  if (Source=nil) or (Source<>FCountedSource) or (Chart.SeriesCount<>1) or
     (Chart[0].Count<>Source.Items.Count) then Exit;

  Folder:=Params.Values['folder'];
  if Folder='' then Exit;

  for I:=0 to Source.Items.Count-1 do
      if Chart[0].Labels[I]<>Source.Items[I].Name then Exit;

  FNodeURL:='?folder='+TNetEncoding.URL.Encode(Folder);
  UserID:=Params.Values['user_id'];
  if UserID<>'' then
     FNodeURL:=FNodeURL+'&user_id='+TNetEncoding.URL.Encode(UserID);

  FNodeURL:=FNodeURL+'&node=';
  Node:=Params.Values['node'];
  if Node<>'' then
     FNodeURL:=FNodeURL+TNetEncoding.URL.Encode(Node)+'.';
end;

function TChartAccess.PointLink(Series:TChartSeries; Index:Integer):String;
var Row:TInteger;
begin
  if FDimensions<>nil then
  begin
    if RowOf(Series,Index,Row) then Exit(FDimensions.Link(Row));
    Exit('');
  end;
  if FDrill<>nil then
  begin
    if RowOf(Series,Index,Row) and (Length(FDrill.Candidates(Row))>0) then
       Exit(FNodeURL+IntToStr(Row));
    Exit('');
  end;
  if (Series=Chart[0]) and (Index>=0) and (Index<FCountedSource.Items.Count) then
     result:=FNodeURL+IntToStr(Index)
  else
     result:='';
end;

{$IFDEF TEEPRO}
function FindThemeClass(const S:String):TChartThemeClass;
var t : Integer;
    tmp : TChartTheme;
begin
  result:=TLookoutTheme;

  if S<>'' then
  begin
    for t:=0 to ChartThemes.Count-1 do
    begin
      tmp:=ChartThemes[t].Create(nil);
      try
        if SameText(tmp.Description,S) then
           Exit(ChartThemes[t]);
      finally
        tmp.Free;
      end;
    end;
  end;
end;
{$ENDIF}

function FindSeriesClass(const AValue:String):TChartSeriesClass;
const
  SeriesIDs : array[0..90] of String=(
    'activitygauge','area','arrow','bar','bar3d','barjoin','beeswarm',
    'bezier','bigcandle','binary','boolean','box','bubble','bubble3d',
    'bubblecloud','bullet','calendar','candle','chartshape','chord',
    'circulargauge','clockgauge','colorgrid','contour','darvas','deltapoint',
    'donut','doublehorizbar','equalizer','equivolume','error','errorbar',
    'errorpoint','errorpoint3d','fastline','funnel','gantt','gauge',
    'gisraster','highlow','highlowline','histogram','horizarea','horizbar',
    'horizbeeswarm','horizbox','horizhistogram','horizline','horizviolin',
    'imagebar','imagepoint','isosurface','kagi','knobgauge','line',
    'lineargauge','map','mypoint','numericgauge','org','pie','point',
    'point3d','pointfigure','polar','polarbar','polarcontour','polargrid',
    'pyramid','radar','renko','rose','sankey','slope','smith',
    'squarifiedmap','surface','tagcloud','ternary','tornado','tower',
    'treemap','trisurface','vector3d','vertbullet','violin','volume',
    'volumepipe','waterfall','windrose','world');

  SeriesClasses : array[0..90] of String=(
    'TActivityGauge','TAreaSeries','TArrowSeries','TBarSeries',
    'TBar3DSeries','TBarJoinSeries','TBeeSwarmSeries','TBezierSeries',
    'TBigCandleSeries','TBinarySeries','TBooleanSeries','TBoxSeries',
    'TBubbleSeries','TBubble3DSeries','TBubbleCloudSeries','TBulletSeries',
    'TCalendarSeries','TCandleSeries','TChartShape','TChordSeries',
    'TCircularGauge','TClockGauge','TColorGridSeries','TContourSeries',
    'TDarvasSeries','TDeltaPointSeries','TDonutSeries',
    'TDoubleHorizBarSeries','TEqualizerSeries','TEquiVolumeSeries',
    'TErrorSeries','TErrorBarSeries','TErrorPointSeries',
    'TErrorPoint3DSeries','TFastLineSeries','TFunnelSeries','TGanttSeries',
    'TGaugeSeries','TGISRaster','THighLowSeries','THighLowLineSeries',
    'THistogramSeries','THorizAreaSeries','THorizBarSeries',
    'THorizBeeSwarmSeries','THorizBoxSeries','THorizHistogramSeries',
    'THorizLineSeries','THorizViolinSeries','TImageBarSeries',
    'TImagePointSeries','TIsoSurfaceSeries','TKagiSeries','TKnobGauge',
    'TLineSeries','TLinearGauge','TMapSeries','TMyPointSeries',
    'TNumericGauge','TOrgSeries','TPieSeries','TPointSeries',
    'TPoint3DSeries','TPointFigureSeries','TPolarSeries','TPolarBarSeries',
    'TPolarContourSeries','TPolarGridSeries','TPyramidSeries','TRadarSeries',
    'TRenkoSeries','TRoseSeries','TSankeySeries','TSlopeSeries',
    'TSmithSeries','TSquarifiedMapSeries','TSurfaceSeries','TTagCloudSeries',
    'TTernarySeries','TTornadoSeries','TTowerSeries','TTreeMapSeries',
    'TTriSurfaceSeries','TVector3DSeries','TVertBulletSeries',
    'TViolinSeries','TVolumeSeries','TVolumePipeSeries','TWaterFallSeries',
    'TWindRoseSeries','TWorldSeries');
var tmp : Integer;
begin
  result:=nil;

  tmp:=IndexText(Trim(AValue),SeriesIDs);

  if (tmp<>-1) and Assigned(TeeSeriesTypes) then
     result:=TeeSeriesTypes.Find(SeriesClasses[tmp]);
end;

procedure ApplyChartFormat(const AChart:TChart; const AParams:TStrings);

  function HasText(const ATag:String; out AText:String):Boolean;
  begin
    result:=AParams.ContainsName(ATag);

    if result then
       AText:=AParams.Values[ATag];
  end;

  procedure ShowMarks(const AValue:Boolean);
  var t : Integer;
  begin
    for t:=0 to AChart.SeriesCount-1 do
        AChart.Series[t].Marks.Visible:=AValue;
  end;

  function VariantIndex(const ASeries,AValue:String):Integer;
  begin
    case IndexText(Trim(ASeries),
           ['line','horizline','point','area','horizarea','bar','horizbar',
            'pie','fastline']) of
      0,1: result:=IndexText(Trim(AValue),
             ['stairs','points','height','hollow','colors','marks',
              'no-border','outline']);
      2: result:=IndexText(Trim(AValue),
             ['colors','marks','hollow','no-border','gradient','2d',
              'triangle','star','circle','down-triangle','cross','diamond',
              'hexagon','donut','arrow']);
      3,4: result:=IndexText(Trim(AValue),
             ['stairs','marks','colors','hollow','no-lines','stacked',
              'stacked-100','points','gradient']);
      5,6: result:=IndexText(Trim(AValue),
             ['colors','pyramid','ellipse','inverted-pyramid','stacked',
              'stacked-100','self-stack','side','side-all','self-stack-100']);
      7: result:=IndexText(Trim(AValue),
             ['patterns','exploded','shadow','marks','semi-pie','no-border',
              'dark-pen','concentric']);
      8: result:=IndexText(Trim(AValue),['marks','dotted','stairs']);
    else
      result:=-1;
    end;

    if result<>-1 then
       Inc(result); // SetSubGallery indexes start at one; zero is the original.
  end;

  {$IFDEF TEEPRO}
  // Stable wire names in TWorldMap order, including appended regional maps.
  procedure ApplyMap(const Series:TWorldSeries; const AName:String);
  const MapNames:array[0..169] of String=(
    'world','africa','asia','australia','centralamerica',
    'europe','europe15','europe27','spain','middleeast',
    'northamerica','southamerica','usa','usahawaiialaska','eurasia',
    'uk','germany','usacounties','usaalaskacounties','japan',
    'china','france','chinaprovinces','australiacounties','australiastates',
    'catalonia','argentinaprovinces','austriastates','bangladeshdivisions','bangladeshdistricts',
    'belgiumregions','belgiumprovinces','brazilstates','canadaprovinces','chileregions',
    'colombiadepartments','denmarkregions','denmarkmunicipalities','egyptgovernorates','indonesiaprovinces',
    'italyregions','mexicostates','netherlandsprovinces','newzealandregions','nigeriastates',
    'nigerialocalgovernmentareas','norwaycounties','norwaymunicipalities','pakistanprovinces','perudepartments',
    'peruprovinces','philippinesregions','polandvoivodeships','polandcounties','portugaldistricts',
    'portugalmunicipalities','southafricaprovinces','swedencounties','swedenmunicipalities','switzerlandcantons',
    'thailandprovinces','turkeyprovinces','turkeydistricts','venezuelastates','venezuelamunicipalities',
    'vietnamprovinces','indiastates','indiazones','russiasubjects','russiadistricts',
    'southkoreaprovinces','andorraparishes','brazilregions','indonesiazones','italymacroregions',
    'portugalregions','cataloniacomarques','cataloniavegueries','spainregions','germanystates',
    'japanregions','indiadistricts','southkoreadistricts','saudiarabiaregions','unitedarabemirates',
    'israeldistricts','irelandcounties','finlandregions','greeceregions','czechrepublicregions',
    'hungarycounties','romaniacounties','slovakiaregions','croatiacounties','sloveniastatisticalregions',
    'bulgariaprovinces','serbiadistricts','estoniacounties','latviamunicipalities','lithuaniacounties',
    'ukraineregions','moldovadistricts','belarusregions','albaniacounties','bosniaandherzegovinaentities',
    'montenegromunicipalities','northmacedoniastatisticalregions','kosovodistricts','icelandregions','luxembourgcantons',
    'liechtensteinmunicipalities','maltaregions','cyprusdistricts','georgiaregions','armeniaprovinces',
    'azerbaijaneconomicregions','jerseyparishes','guernseyareas','isleofmanareas','monacooutline',
    'sanmarinooutline','vaticancityoutline','gibraltaroutline','faroeislandsoutline','svalbardandjanmayenoutline',
    'eu27','euroarea','eea','efta','schengen',
    'benelux','nordic','baltic','visegrad','asean',
    'gcc','g7','g20countries','austriamunicipalities','portugalparishes',
    'perudistricts','bangladeshupazilas','egyptdistricts','philippinesprovinces','newzealandterritorialareas',
    'thailanddistricts','spainmunicipalities','italymunicipalities','italyprovinces','argentinadepartments',
    'polandmunicipalities','ghanaregions','kenyacounties','senegalregions','benindepartments',
    'cameroonregions','ethiopiaregions','gabonprovinces','lesothodistricts','namibiaregions',
    'rwandaprovinces','tanzaniaregions','togoregions','tunisiagovernorates','ugandaregions',
    'zambiaprovinces','zimbabweprovinces','eswatiniregions','algeriaprovinces48','moroccoregions');
  var Index : Integer;
  begin
    Index:=IndexText(AName,MapNames);
    if (Index>=0) and (Index<=Ord(High(TWorldMap))) then
       Series.Map:=TWorldMap(Index);
  end;
  {$ENDIF}

  procedure ApplySeriesType(const AValue,AVariant:String);
  var t : Integer;
      tmpVariant : Integer;
      tmpClass : TChartSeriesClass;
      tmpSeries : TChartSeries;
      tmpChange : Boolean;
  begin
    tmpClass:=FindSeriesClass(AValue);

    if not Assigned(tmpClass) then
      Exit;

    tmpVariant:=VariantIndex(AValue,AVariant);

    tmpChange:=False;

    for t:=0 to AChart.SeriesCount-1 do
        if AChart.Series[t].ClassType<>tmpClass then
        begin
          tmpChange:=True;
          break;
        end;

    // Runtime TeeBI charts can contain equal component names under different
    // group owners. ChangeSeriesType can move them to a common owner, where
    // restoring those names would raise EComponentError (for example Series1).
    if tmpChange then
       for t:=0 to AChart.SeriesCount-1 do
           AChart.Series[t].Name:='';

    for t:=AChart.SeriesCount-1 downto 0 do
    begin
      tmpSeries:=AChart.Series[t];

      if tmpSeries.ClassType<>tmpClass then
         ChangeSeriesType(tmpSeries,tmpClass);

      {$IFDEF TEEPRO}
      if (AChart.Series[t] is TWorldSeries) and (AVariant<>'') then
         ApplyMap(TWorldSeries(AChart.Series[t]),AVariant);
      {$ENDIF}

      if tmpVariant<>-1 then
         TChartSeriesAccessClass(tmpClass).SetSubGallery(tmpSeries,tmpVariant);
    end;
  end;

var tmpText,
    tmpVariant : String;
begin
  if HasText('series',tmpText) then
  begin
    if not HasText('variant',tmpVariant) then
       tmpVariant:='';

    ApplySeriesType(tmpText,tmpVariant);
  end;

  if AParams.Values['width']<>'' then
     AChart.Width:={$IFDEF FMX}StrToFloatDef{$ELSE}StrToIntDef{$ENDIF}(AParams.Values['width'],AChart.Width);

  if AParams.Values['height']<>'' then
     AChart.Height:={$IFDEF FMX}StrToFloatDef{$ELSE}StrToIntDef{$ENDIF}(AParams.Values['height'],AChart.Height);

  if AParams.Values['title']<>'' then
     AChart.Title.Caption:=AParams.Values['title'];

  if AParams.Values['fontzoom']<>'' then
     AChart.View3DOptions.FontZoom:=StrToIntDef(AParams.Values['fontzoom'],100); // %

  if SameText(AParams.Values['dimensions'],'2d') then
     AChart.View3D:=False
  else if MatchText(AParams.Values['dimensions'],['3d','orthogonal']) then
  begin
    AChart.View3D:=True;
    AChart.View3DOptions.Orthogonal:=SameText(AParams.Values['dimensions'],'orthogonal');
  end
  else if (AParams.Values['dimensions']='') and HasText('view3d',tmpText) then
     AChart.View3D:=StrToBoolDef(tmpText,AChart.View3D);

  if HasText('legend',tmpText) then
     AChart.Legend.Visible:=StrToBoolDef(tmpText,AChart.Legend.Visible);

  if HasText('marks',tmpText) and MatchText(tmpText,['true','false']) then
     ShowMarks(StrToBoolDef(tmpText,True));
end;

var Critical : TCriticalSection=nil;

class function TBIWebCommonChart.ChartFromCursor(var ACursor: TDataCursor;
                    const Params : TStrings;
                    const AWidth, AHeight: Integer;
                    const AUseTheme:Boolean=True): TBIChart;
var SeriesClass : TChartSeriesClass;
    Items : TBIChartItems;
    Fields,Y : TDataArray;
    Item,X,Z,Labels,Group,Colors : TDataItem;

    I,J : Integer;
    Caption : String;

  procedure SetDataTitles(const BI:TBIChart);
  var Source,Parent,Root : TDataItem;
      Columns : TBIChartItems;
  begin
    if (Params.Values['title']<>'') or (BI.Chart.SeriesCount=0) or
       (Trim(BI.Chart.Title.Caption)<>'') then Exit;

    Columns:=BI.Options.Items;
    Source:=ACursor.Data;
    // A geographic series uses the first measure, even with multiple candidates.
    if (Length(Columns.Y)=1) or ((Length(Columns.Y)>0) and
       (TChartAccess(BI).RealMode=TBIChartMode.Geographic)) then
       Source:=Columns.Y[0]
    else
    if (Length(Columns.Y)=0) and (Columns.Text<>nil) then
       Source:=Columns.Text;

    if (Source=nil) or (Trim(Source.Name)='') then Exit;
    BI.Chart.Title.Caption:=Source.Name;
    Parent:=Source.Parent;
    if Parent=nil then Exit;

    if (BI.Chart.SubTitle.Caption='') and not SameText(Parent.Name,Source.Name) then
    begin
      BI.Chart.SubTitle.Font.Color:=BI.Chart.Title.Font.Color;
      BI.Chart.SubTitle.Caption:=Parent.Name;
    end;

    Root:=Parent;
    while Root.Parent<>nil do Root:=Root.Parent;
    if (BI.Chart.Foot.Caption='') and not SameText(Root.Name,Parent.Name) and
       not SameText(Root.Name,Source.Name) then
    begin
      BI.Chart.Foot.Font.Color:=BI.Chart.Title.Font.Color;
      BI.Chart.Foot.Caption:=Root.Name;
    end;
  end;

  function Choice(const Key:String; const Values:array of String):Integer;
  begin
    result:=IndexText(Params.Values[Key],Values);
  end;

  function FindField(const Key:String):TDataItem;
  var Field : TDataItem;
  begin
    result:=nil;
    if Key<>'' then
       for Field in Fields do
           if (not Field.AsTable) and SameText(Field.Name,Key) then
              Exit(Field);
  end;

  // Only accept columns exposed by the current cursor. Invalid mappings
  // revert to the regular inference path as a single unit.
  {$IFDEF TEEPRO}
  function GeographicLabel:TDataItem;
  var Field : TDataItem;
      Context : TGeoContext;
  begin
    if TStore.DefaultName='' then Exit(nil);

    // Prefer a linked geographic key over matching the contents of text columns.
    for Field in Fields do
        if not Field.AsTable and (Field<>Y[0]) and TGeoChart.Guess(Field,nil,Context) then
           Exit(Field);

    for Field in Fields do
        if not Field.AsTable and (Field.Kind=TDataKind.dkText) and TGeoChart.Guess(nil,Field,Context) then
           Exit(Field);

    result:=nil;
  end;
  {$ENDIF}

  function MapFields:Boolean;
  var Name : String;
  begin
    result:=False;
    if ACursor.Count=0 then Exit;
    if (ACursor is TDimensionCursor) and (Params.Values['charty']='') and
       (ACursor.Data.Items.Count=2) and (Params.Values['mode']='') and
       ((Params.Values['series']='') or (SeriesClass=TBarSeries) or (SeriesClass=THorizBarSeries)) and
       (Params.Values['items']='') and ACursor.Data.Items[1].Kind.IsNumeric then
    begin
      X:=nil;
      Z:=nil;
      Group:=nil;
      Colors:=nil;
      Labels:=ACursor.Data.Items[0];
      Y.Add(ACursor.Data.Items[1]);
      Exit(True);
    end;
    if Params.Values['charty']='' then Exit;
    Fields:=ACursor.DataItems;
    if Fields=nil then Fields:=ACursor.Data.Items.AsArray;
    X:=FindField(Params.Values['chartx']);
    Z:=FindField(Params.Values['chartz']);
    Labels:=FindField(Params.Values['charttext']);
    Group:=FindField(Params.Values['chartgroup']);
    Colors:=FindField(Params.Values['chartcolors']);
    if ((X=nil) and (Params.Values['chartx']<>'')) or
       ((Z=nil) and (Params.Values['chartz']<>'')) or
       ((Labels=nil) and (Params.Values['charttext']<>'')) or
       ((Group=nil) and (Params.Values['chartgroup']<>'')) or
       ((Colors=nil) and (Params.Values['chartcolors']<>'')) then Exit;
    if (Z<>nil) and ((X=nil) or not X.Kind.IsNumeric or not Z.Kind.IsNumeric) then Exit;
    if (Colors<>nil) and not Colors.Kind.IsNumeric then Exit;
    // A single column name can itself contain commas (e.g. a year suffix).
    Item:=FindField(Params.Values['charty']);
    if Item<>nil then
    begin
      if not Item.Kind.IsNumeric then Exit;
      Y.Add(Item);
      Exit(True);
    end;

    for Name in Params.Values['charty'].Split([',']) do
    begin
      Item:=FindField(Trim(Name));
      if (Item=nil) or not Item.Kind.IsNumeric then Exit;
      Y.Add(Item);
    end;
    result:=Length(Y)>0;
  end;

begin
  result:=TChartAccess.Create(nil);
  try

    result.Chart.BufferedDisplay:=True;

    {$IFDEF TEEPRO}
    if AUseTheme then
    begin
      ApplyChartTheme(FindThemeClass(Params.Values['theme']),result.Chart);

      // Force disable bevels after applying theme
      result.Chart.BevelOuter:=bvNone;
    end;
    {$ENDIF}

    result.Width:=AWidth;
    result.Height:=AHeight;

    // Pending: change size internally at TBIChart
    result.Chart.Width:=AWidth;
    result.Chart.Height:=AHeight;

    case Choice('others',['true','false']) of
      0: result.Options.Others:=TBIChartOthers.Yes;
      1: result.Options.Others:=TBIChartOthers.No;
    end;
    case Choice('direction',['rows','columns']) of
      0: result.Options.Direction:=TBIChartDirection.Rows;
      1: result.Options.Direction:=TBIChartDirection.Columns;
    end;
    case Choice('orientation',['horizontal','vertical']) of
      0: result.Options.SeriesDirection:=TBISeriesDirection.Horizontal;
      1: result.Options.SeriesDirection:=TBISeriesDirection.Vertical;
    end;
    case Choice('mode',['xy','3d','financial','geographic']) of
      0: result.Options.Mode:=TBIChartMode.XY;
      1: result.Options.Mode:=TBIChartMode.ThreeD;
      2: result.Options.Mode:=TBIChartMode.Financial;
      3: result.Options.Mode:=TBIChartMode.Geographic;
    end;
    case Choice('xyzmode',['table','grid','xyz']) of
      0: result.Options.XYZMode:=TBIChart3DMode.Table;
      1: result.Options.XYZMode:=TBIChart3DMode.Grid;
      2: result.Options.XYZMode:=TBIChart3DMode.XYZ;
    end;
    case Choice('stacked',['none','yes','100','side','sideall','self']) of
      0: result.Options.Stacked:=TBIChartStacked.No;
      1: result.Options.Stacked:=TBIChartStacked.Yes;
      2: result.Options.Stacked:=TBIChartStacked.Stacked100;
      3: result.Options.Stacked:=TBIChartStacked.Side;
      4: result.Options.Stacked:=TBIChartStacked.SideAll;
      5: result.Options.Stacked:=TBIChartStacked.SelfStack;
    end;

    SeriesClass:=FindSeriesClass(Params.Values['series']);
    if Assigned(SeriesClass) then
    begin
      {$IFDEF TEEPRO}
      if SeriesClass.InheritsFrom(TCustom3DSeries) then
      begin
        // Suppress the auxiliary palette legend before Options.Finish creates it.
        if not StrToBoolDef(Params.Values['legend'],True) then
           result.Options.Legend:=TBIChartLegend.Hide;
        result.Options.Series3D:=SeriesClass;
        result.Options.Others:=TBIChartOthers.No;
      end
      else
      {$ENDIF}
      if (SeriesClass=TBarSeries) or (SeriesClass=THorizBarSeries) or
         SeriesClass.InheritsFrom(TPieSeries) or (SeriesClass=TLineSeries) or
         (SeriesClass=TFastLineSeries) or (SeriesClass=TAreaSeries) or
         (SeriesClass=TPointSeries) then
      begin
        result.Options.Series2D:=SeriesClass;
        if result.Options.Mode=TBIChartMode.Automatic then result.Options.Mode:=TBIChartMode.XY;
      end
      else
         result.Options.Others:=TBIChartOthers.No;
    end;

    {$IFDEF TEEPRO}
    TChartAccess(result).FDrill:=TWebDrill.Open(ACursor.Data,Params);
    if ACursor is TDimensionCursor then
      TChartAccess(result).FDimensions:=TDimensionCursor(ACursor);
    result.TrackRows:=(TChartAccess(result).FDrill<>nil) or (ACursor is TDimensionCursor);
    {$ENDIF}

    if MapFields then
    begin
      if (Group<>nil) and (result.Options.Mode=TBIChartMode.Automatic) then
         result.Options.Mode:=TBIChartMode.XY;
      {$IFDEF TEEPRO}
      if (Length(Y)=1) and (X=nil) and (Labels=nil) and (Group=nil) and (Colors=nil) and
         (result.Options.Mode in [TBIChartMode.Automatic,TBIChartMode.Geographic]) and
         ((Params.Values['series']='') or SameText(Params.Values['series'],'world')) then
         Labels:=GeographicLabel;
      {$ENDIF}
      Items:=result.Options.Items;
      Items.Clear;
      Items.X:=X;
      Items.Y:=Y;
      Items.Z:=Z;
      Items.Text:=Labels;
      Items.Group:=Group;
      Items.Colors:=Colors;
      TChartAccess(result).Index:=ACursor.Index;
      TChartAccess(result).DirectRefresh;

    end
    else
    begin
      result.Fill(ACursor,nil);
      TChartAccess(result).PrepareCounts(ACursor,Params);
    end;

    if Length(result.OtherRows)>0 then
    begin
      Caption:=Trim(Params.Values['otherlabel']);
      if (Caption<>'') and (Length(Caption)<=40) and
         (Caption.IndexOfAny(['<','>',#10,#13])<0) then
      begin
        Caption:=Caption+' ('+IntToStr(Length(result.OtherRows))+')';
        I:=Ord(result.Chart[0].YMandatory)*(result.Chart[0].Count-1);
        for J in result.VisibleRows do
            if Trim(result.Options.Items.Text.DataToString(J))=Caption then Caption:='';
        if Caption<>'' then
           result.Chart[0].Labels[I]:=Caption;
      end;
    end;
    {$IFDEF TEEPRO}
    if (result.Chart.SeriesCount=1) and (result.Chart[0] is TSurfaceSeries) and
       TSurfaceSeries(result.Chart[0]).IrregularGrid then
    begin
      result.Chart.View3DOptions.Zoom:=54;
      with TSurfaceSeries(result.Chart[0]) do
      begin
        UseColorRange:=False;
        UsePalette:=True;
        PaletteStyle:=TTeePaletteStyle.psStrong;
      end;
    end;
    {$ENDIF}
    SetDataTitles(result);
    if (ACursor is TDimensionCursor) and (TDimensionCursor(ACursor).Trail<>'') then
       result.Chart.SubTitle.Caption:=TDimensionCursor(ACursor).Trail;
    ApplyChartFormat(result.Chart,Params);
    {$IFDEF TEEPRO}
    TChartAccess(result).PrepareLinks(ACursor.Data,Params);
    {$ENDIF}
  except
    result.Free;
    raise;
  end;
end;

{$IFDEF FMX}
function ChartToImage(const AChart:TChart; const AFormat:String):TStream;
var tmpB : TBitmap;
    {$IFDEF TEEGL_EGL}
    GL : TTeeOpenGL;
    {$ENDIF}
    tmpSurface : TBitmapSurface;
    ImageFormat : String;
begin
  ImageFormat:=AFormat;
  {$IFDEF TEEGL_EGL}
  if SameText(AFormat,'opengl') then
  begin
    GL:=TTeeOpenGL.Create(AChart);
    GL.TeePanel:=AChart;
    GL.Active:=True;
    ImageFormat:='.png';
  end;
  {$ENDIF}
  tmpB:=AChart.TeeCreateBitmap(TAlphaColors.Null,AChart.GetRectangle);
  try
    tmpSurface:=TBitmapSurface.Create;
    try
      tmpSurface.Assign(tmpB);

      result:=TMemoryStream.Create;

      //XE6: AV if png is used for first time (jpg is ok, then png is ok too)
      //possible workaround: if not TBitmapCodecManager.CodecExists()...

      TBitmapCodecManager.SaveToStream(result, tmpSurface, ImageFormat, nil {SaveParams});
    finally
      tmpSurface.Free;
    end;
  finally
    tmpB.Free;
  end;
end;

{$ELSE}

function ChartToImage(const AChart:TChart; const AFormat:String):TStream;
var tmp : TTeeExportFormat;
begin
  {$IFDEF TEEPRO}
  if SameText(AFormat,'.JPG') or SameText(AFormat,'.JPEG') then
     tmp:=TJPEGExportFormat.Create
  else
  begin
    tmp:=TPNGExportFormat.Create;
    // PNG is lossless at every level. Prefer lower request latency.
    TPNGExportFormat(tmp).Compression:=3;
  end;
  {$ELSE}
     tmp:=TBMPExportFormat.Create;
  {$ENDIF}

  try
    tmp.Panel:=AChart;
    // Format.CheckSize(AWidth, AHeight);

    result:=TMemoryStream.Create;
    tmp.SaveToStream(result); // ,Options
  finally
    tmp.Free;
  end;
end;
{$ENDIF}

class function TBIWebCommonChart.ChartToStream(var ACursor:TDataCursor;
                                    const Params:TStrings;
                                    const AFormat:String;
                                    const AWidth,AHeight:Integer):TStream;
var tmp : TBIChart;
begin
  tmp:=ChartFromCursor(ACursor,Params,AWidth,AHeight);
  try
    result:=ChartToImage(tmp.Chart,AFormat);
    result.Position:=0;
  finally
    tmp.Free;
  end;
end;

class procedure TBIWebCommonChart.GetWidthHeight(const Params:TStrings; out AWidth,AHeight:Integer);

  function TryTag(const ATag:String; const ADefault:Integer):Integer;
  var tmp : String;
  begin
    tmp:=Params.Values[ATag];

    if tmp='' then
       result:=ADefault
    else
       result:=StrToIntDef(tmp,ADefault);
  end;

begin
  AWidth:=TryTag('width',800);
  AHeight:=TryTag('height',600);
end;

procedure ReturnStream(const AStream:TStream; const AContext:TWebContext; const AContentType:String);
begin
  if AContext.ContentText='' then
  begin
    AContext.ResponseStream:=AStream;

    if AContext.ResponseStream<>nil then
       AContext.ContentType:=AContentType;
  end
  else
  try
    AContext.ContentText:=AContext.ContentText+
       '<img src="data:'+AContentType+';base64,' + TBIHtmlHelper.Base64(AStream) + '" alt="Chart"/>';
  finally
    AStream.Free;
  end;
end;

procedure SetChartStyleHeader(const AContext:TWebContext; const AChart:TChart;
  const BI:TBIChart=nil; const Params:TStrings=nil);
var tmpStyle : String;
    S : TChartSeries;
    I : Integer;
    Total : Double;

  procedure AddOption(const AName,AValue:String);
  begin
    tmpStyle:=tmpStyle+'&'+AName+'='+TNetEncoding.URL.Encode(AValue);
  end;

begin
  if AChart.SeriesCount>0 then
  begin
    tmpStyle:=AChart.Series[0].ClassName;

    if (tmpStyle<>'') and (tmpStyle[1]='T') then
       Delete(tmpStyle,1,1);

    if EndsText('Series',tmpStyle) then
       Delete(tmpStyle,Length(tmpStyle)-5,6);

    tmpStyle:=LowerCase(tmpStyle);

    // Series identifier followed by URL-encoded name/value pairs.
    AddOption('view3d',BoolToStr(AChart.View3D,True));
    AddOption('marks',BoolToStr(AChart.Series[0].Marks.Visible,True));
    AddOption('legend',BoolToStr(AChart.Legend.Visible,True));
    AddOption('title',AChart.Title.Caption);

    S:=AChart[0];
    AddOption('seriescount',IntToStr(AChart.SeriesCount));
    AddOption('pointcount',IntToStr(S.Count));
    if not AChart.View3D then AddOption('dimensions','2d')
    else if AChart.View3DOptions.Orthogonal then AddOption('dimensions','orthogonal')
    else AddOption('dimensions','3d');
    if S is TCustomBarSeries then
    begin
      if S.YMandatory then AddOption('orientation','vertical')
      else AddOption('orientation','horizontal');
      case TCustomBarSeries(S).MultiBar of
        mbStacked: AddOption('stacked','yes');
        mbStacked100: AddOption('stacked','100');
        mbSide: AddOption('stacked','side');
        mbSideAll: AddOption('stacked','sideall');
        mbSelfStack: AddOption('stacked','self');
        else AddOption('stacked','none');
      end;
    end
    else if S is TCustomStackSeries then
      case TStackAccess(S).Stacked of
        cssStack: AddOption('stacked','yes');
        cssStack100: AddOption('stacked','100');
        cssOverlap: AddOption('stacked','side');
        else AddOption('stacked','none');
      end;
    if BI<>nil then
    begin
      AddOption('seriesauto',BoolToStr(FindSeriesClass(Params.Values['series'])=nil,True));
      case TChartAccess(BI).RealMode of
        TBIChartMode.XY: AddOption('mode','xy');
        TBIChartMode.Geographic: AddOption('mode','geographic');
        TBIChartMode.Financial: AddOption('mode','financial');
        TBIChartMode.ThreeD:
        begin
          AddOption('mode','3d');
          case TChartAccess(BI).RealMode3D of
            TBIChart3DMode.Table: AddOption('xyzmode','table');
            TBIChart3DMode.Grid: AddOption('xyzmode','grid');
            TBIChart3DMode.XYZ: AddOption('xyzmode','xyz');
          end;
        end;
      end;
      case TChartAccess(BI).RealDirection of
        TBIChartDirection.Rows: AddOption('direction','rows');
        TBIChartDirection.Columns: AddOption('direction','columns');
      end;
      AddOption('others',BoolToStr(Length(BI.OtherRows)>0,True));
      AddOption('othercount',IntToStr(Length(BI.OtherRows)));
      if Length(BI.OtherRows)>0 then
      begin
        AddOption('sourcecount',IntToStr(Length(BI.OtherRows)+Length(BI.VisibleRows)));
        Total:=0;
        for I:=0 to S.Count-1 do Total:=Total+S.MandatoryValueList[I];
        if Total>0 then
           AddOption('othershare',FloatToStr(S.MandatoryValueList[Ord(S.YMandatory)*(S.Count-1)]/Total,TFormatSettings.Invariant));
      end;
    end;
    AContext.SetResponseHeader('X-Chart-Style',tmpStyle);
  end;
end;

function AutoChartFormat(const Chart:TChart):String;
{$IFDEF TEEPRO}
var I : Integer;
{$ENDIF}
begin
  {$IFDEF TEEPRO}
  for I:=0 to Chart.SeriesCount-1 do
      if Chart.Series[I].Active and (Chart.Series[I] is TMapSeries) then
         Exit('.svg');
  {$ENDIF}
  result:='.png';
end;

{$IFDEF TEEPRO}
procedure ReturnSVG(const AChart:TChart; const AContext:TWebContext; const DataChart:TChartAccess=nil);
var tmpSVG : TSVGExportFormat;
    Lines : TStringList;
begin
  tmpSVG:=TSVGExportFormat.Create;
  try
    tmpSVG.Panel:=AChart;
    if (DataChart<>nil) and (DataChart.FNodeURL<>'') then
       tmpSVG.OnGetPointLink:=DataChart.PointLink;

    tmpSVG.Headless:=True;
    tmpSVG.Compact:=True;

    Lines:=tmpSVG.SVG;
    try
      if (DataChart<>nil) and (DataChart.FDimensions<>nil) then
         DataChart.FDimensions.AddUpButton(Lines);
      AContext.ContentText:=Lines.Text;
    finally
      Lines.Free;
    end;
    AContext.ContentType:='image/svg+xml';
  finally
    tmpSVG.Free;
  end;
end;

{$ENDIF}

procedure ApplyImageFontZoom(const AChart:TChart; const AParams:TStrings);
begin
  if AParams.Values['fontzoom']='' then
     AChart.View3DOptions.FontZoom:=125;
end;

procedure TBIWebCommonChart.DoExport(AExtension:String);
var w,h : Integer;
    tmp : TStream;
    tmpChart : TBIChart;
begin
  GetWidthHeight(Params,w,h);

  Critical.Enter;
  try
    tmpChart:=ChartFromCursor(Cursor,Params,w,h);
    try
      ApplyImageFontZoom(tmpChart.Chart,Params);
      SetChartStyleHeader(Context,tmpChart.Chart,tmpChart,Params);
      if SameText(AExtension,'.auto') then
         if (TChartAccess(tmpChart).FNodeURL<>'') or
            ((Cursor is TDimensionCursor) and (TDimensionCursor(Cursor).UpURL<>'')) then
            AExtension:='.svg'
         else
            AExtension:=AutoChartFormat(tmpChart.Chart);

      {$IFDEF TEEPRO}
      if SameText(AExtension,'.svg') then
      begin
        tmpChart.Chart.Color:=clNone;
        ReturnSVG(tmpChart.Chart,Context,TChartAccess(tmpChart));
        Exit;
      end;
      {$ENDIF}

      tmp:=ChartToImage(tmpChart.Chart,AExtension);
      tmp.Position:=0;
    finally
      tmpChart.Free;
    end;
  finally
    Critical.Leave;
  end;

  ReturnStream(tmp,Context,IfThen(AExtension='.jpg','image/jpeg','image/png'));
end;

{$IFDEF TEEPRO}
function TBIWebCommonChart.GetBIChart:TBIChart;
var w,h : Integer;
begin
  GetWidthHeight(Params,w,h);

  result:=ChartFromCursor(Cursor,Params,w,h{,False});



  result.Chart.Color:=clNone; //{$IFDEF FMX}TAlphaColors.White{$ELSE}clWhite{$ENDIF};
  result.Chart.View3DOptions.FontZoom:=StrToIntDef(Params.Values['fontzoom'],100); // %

  SetChartStyleHeader(Context,result.Chart,result,Params);
end;

procedure TBIWebCommonChart.ExportChartHTML5;
var tmp : TBIChart;
    tmpJS : TJavascriptExportFormat;
begin
  tmp:=GetBIChart;
  try
    // Avoid "TeeChart" title in html5 javascript chart
    if tmp.Chart.Title.Caption='' then
       tmp.Chart.Title.Caption:=' ';

    tmpJS:=TJavascriptExportFormat.Create;
    try
      // DEBUG using local js:
      //tmpJS.SourceScriptPath:='file:///C:\Root\Teechartjscript\src';

      tmpJS.Minify:=True;
      tmpJS.Panel:=tmp.Chart;

      Context.ContentText:=tmpJS.JScript.Text;
      Context.ContentType:='Content-Type: text/javascript; charset=utf-8';
    finally
      tmpJS.Free;
    end;
  finally
    tmp.Free;
  end;
end;

procedure ReturnHTML5(const AChart:TChart; const AContext:TWebContext);
var tmpJS : TJavascriptExportFormat;
begin
 // ???? Avoid "TeeChart" title in html5 javascript chart
 //  if AChart.Title.Caption='' then
//      AChart.Title.Caption:=' ';

  tmpJS:=TJavascriptExportFormat.Create;
  try
    // DEBUG using local js:
    //tmpJS.SourceScriptPath:='file:///C:\Root\Teechartjscript\src';

    tmpJS.Minify:=True;
    tmpJS.Panel:=AChart;

    AContext.ContentText:=tmpJS.JScript.Text;
    AContext.ContentType:='Content-Type: text/javascript; charset=utf-8';
  finally
    tmpJS.Free;
  end;
end;

procedure ReturnAs(const AChart:TChart; const AContext:TWebContext;
                   const AFormat:TTeeExportFormatClass;
                   const AContentType:String);
var tmp : TTeeExportFormat;
    tmpM : TMemoryStream;
begin
  tmp:=AFormat.Create;
  try
    tmp.Panel:=AChart;

    tmpM:=TMemoryStream.Create;

    tmp.SaveToStream(tmpM);

    ReturnStream(tmpM,AContext,AContentType);
  finally
    tmp.Free;
  end;
end;

{$IFNDEF FMX}
procedure ReturnWebP(const AChart:TChart; const AContext:TWebContext);
begin
  ReturnAs(AChart,AContext,TWebPExportFormat,'image/webp');
end;
{$ENDIF}

{$IFNDEF FMX}
procedure TBIWebCommonChart.ExportChartWebP;
var tmp : TBIChart;
begin
  tmp:=GetBIChart;
  try
    ReturnWebP(tmp.Chart,Context);
  finally
    tmp.Free;
  end;
end;
{$ENDIF}

{$ENDIF}

function TBIWebCommonChart.DoExportChart(const AFormat:String):Boolean;
var BI : TBIChart;
    Rows : TJSONArray;
    I,W,H : Integer;
begin
  if MatchText(Params.Values['chartdetail'],['style','others']) then
  begin
    GetWidthHeight(Params,W,H);
    Critical.Enter;
    try
      BI:=ChartFromCursor(Cursor,Params,W,H);
      try
        if SameText(Params.Values['chartdetail'],'style') then
        begin
          SetChartStyleHeader(Context,BI.Chart,BI,Params);
          Context.ContentType:='application/json';
          Context.ContentText:='{}';
          Exit(True);
        end;
        Rows:=TJSONArray.Create;
        try
          for I in BI.OtherRows do
             Rows.AddElement(TJSONObject.Create.AddPair('row',TJSONNumber.Create(I))
               .AddPair('label',BI.Options.Items.Text.DataToString(I))
               .AddPair('value',TJSONNumber.Create(BI.Options.Items.Y[0].NumberAt(I))));
          Context.ContentType:='application/json';
          Context.ContentText:=Rows.ToJSON;
        finally
          Rows.Free;
        end;
      finally
        BI.Free;
      end;
    finally
      Critical.Leave;
    end;
    Exit(True);
  end;
  result:=True;

  if SameText(AFormat,'.auto') then
     DoExport('.auto')
  else
  if SameText(AFormat,'.PNG') then
     DoExport('.png')
  {$IFDEF TEEGL_EGL}
  else if SameText(AFormat,'opengl') and SameText(Params.Values['format'],'opengl') then
     DoExport('opengl')
  {$ENDIF}
  else
  if SameText(AFormat,'.JPG') or SameText(AFormat,'.JPEG') then
     DoExport('.jpg')
  else
  {$IFDEF TEEPRO}
  if SameText(AFormat,'.HTML5') then
     ExportChartHTML5
  else
  if SameText(AFormat,'.SVG') then
     DoExport('.svg')
  else
  {$IFNDEF FMX}
  if SameText(AFormat,'.WEBP') then
     ExportChartWebP
  else
  {$ENDIF}
  {$ENDIF}
    result:=False;
end;

class function TBIWebCommonChart.ExportChart(const AContext:TWebContext;
                               const ACursor:TDataCursor;
                               const AParams:TStrings;
                               const AFormat:String):Boolean;
var tmp : TBIWebCommonChart;
begin
  tmp.Context:=AContext;
  tmp.Cursor:=ACursor;
  tmp.Params:=AParams;

  result:=tmp.DoExportChart(AFormat);
end;

class function TBIWebCommonChart.ChartData(const AFile:String):TDataItem;
begin
  result:=TBIFileSource.FromFile(AFile);
end;

function ReturnChart(const AContext: TWebContext; const AChart:TChart;
                     const AParams: TStrings;
                     AFormat: String): Boolean;

  procedure ReturnPNG;
  begin
    {$IFDEF FMX}
    ReturnStream(ChartToImage(AChart,AFormat),AContext,'image/png')
    {$ELSE}
    ReturnAs(AChart,AContext,TPNGExportFormat,'image/png')
    {$ENDIF}
  end;

begin
  ApplyChartFormat(AChart,AParams);
  SetChartStyleHeader(AContext,AChart);
  if SameText(AFormat,'.auto') then AFormat:=AutoChartFormat(AChart);
  if SameText(AFormat,'.PNG') or SameText(AFormat,'.JPG') or SameText(AFormat,'.JPEG') or
     SameText(AFormat,'.SVG') or SameText(AFormat,'opengl') then
     ApplyImageFontZoom(AChart,AParams);

  result:=True;

  if SameText(AFormat,'.PNG') then
     ReturnPNG
  {$IFDEF TEEGL_EGL}
  else if SameText(AFormat,'opengl') and SameText(AParams.Values['format'],'opengl') then
     ReturnPNG
  {$ENDIF}
  else
  if SameText(AFormat,'.JPG') or SameText(AFormat,'.JPEG') then
     {$IFDEF FMX}
     ReturnStream(ChartToImage(AChart,AFormat),AContext,'image/jpeg')
     {$ELSE}
     ReturnAs(AChart,AContext,TJPEGExportFormat,'image/jpeg')
     {$ENDIF}
  else
  {$IFDEF TEEPRO}
  if SameText(AFormat,'.HTML5') then
     ReturnHTML5(AChart,AContext)
  else
  if SameText(AFormat,'.SVG') then
     ReturnSVG(AChart,AContext)
  else
  if SameText(AFormat,'.WEBP') then
     {$IFDEF FMX}
     // Workaround, send a png:
     ReturnPNG
     {$ELSE}
     ReturnWebP(AChart,AContext)
     {$ENDIF}
  else
  {$ENDIF}
    result:=False;
end;

class function TBIWebCommonChart.ExportChartFile(const AContext: TWebContext;
  const AFile: String; const AParams: TStrings; const AFormat: String): Boolean;
var tmp : TChart;
    {$IFDEF TEEPRO}
    tmpTheme : String;
    {$ENDIF}
begin
  tmp:=TChart.Create(nil);
  try
    LoadChartFromFile(tmp,AFile);

    {$IFDEF TEEPRO}
    tmpTheme:=AParams.Values['theme'];

    if tmpTheme<>'' then
    begin
      ApplyChartTheme(FindThemeClass(tmpTheme),tmp);

      // Force disable bevels after applying theme
      tmp.BevelOuter:=bvNone;
    end;
    {$ENDIF}

    result:=ReturnChart(AContext,tmp,AParams,AFormat);
  finally
    tmp.Free;
  end;
end;

initialization
  Critical:=TCriticalSection.Create;
  RegisterTeeStandardSeries;
finalization
  Critical.Free;
end.

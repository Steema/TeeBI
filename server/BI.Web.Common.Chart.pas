{*********************************************}
{  TeeBI Software Library                     }
{  Web Server TeeChart (VCL and Firemonkey)   }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Web.Common.Chart;

interface

uses
  System.Classes,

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

    procedure DoExport(const AExtension,AContent:String);
    function DoExportChart(const AFormat:String):Boolean;

    {$IFDEF TEEPRO}
    function GetBIChart:TBIChart;

    procedure ExportChartHTML5;
    procedure ExportChartSVG;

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

  {$IFDEF TEEPRO}
  FMXTee.Functions.Stats,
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
  VCLTee.TeeVolumePipe, VCLTee.TeeWorldSeries,
  {$ENDIF}
  {$ENDIF}

  System.SysUtils, System.StrUtils, SyncObjs, BI.Html;

type
  TChartSeriesAccess=class(TChartSeries);
  TChartSeriesAccessClass=class of TChartSeriesAccess;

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

  if HasText('view3d',tmpText) then
     AChart.View3D:=StrToBoolDef(tmpText,AChart.View3D);

  if HasText('legend',tmpText) then
     AChart.Legend.Visible:=StrToBoolDef(tmpText,AChart.Legend.Visible);

  if HasText('marks',tmpText) then
     ShowMarks(StrToBoolDef(tmpText,True));
end;

var Critical : TCriticalSection=nil;

class function TBIWebCommonChart.ChartFromCursor(var ACursor: TDataCursor;
                    const Params : TStrings;
                    const AWidth, AHeight: Integer;
                    const AUseTheme:Boolean=True): TBIChart;

begin
  result:=TBIChart.Create(nil);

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

  result.Fill(ACursor,nil);

  ApplyChartFormat(result.Chart,Params);
end;

{$IFDEF FMX}
function ChartToImage(const AChart:TChart; const AFormat:String):TStream;
var tmpB : TBitmap;
    tmpSurface : TBitmapSurface;
begin
  tmpB:=AChart.TeeCreateBitmap(TAlphaColors.Null,AChart.GetRectangle);
  try
    tmpSurface:=TBitmapSurface.Create;
    try
      tmpSurface.Assign(tmpB);

      result:=TMemoryStream.Create;

      //XE6: AV if png is used for first time (jpg is ok, then png is ok too)
      //possible workaround: if not TBitmapCodecManager.CodecExists()...

      TBitmapCodecManager.SaveToStream(result, tmpSurface, AFormat, nil {SaveParams});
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

procedure SetChartStyleHeader(const AContext:TWebContext; const AChart:TChart);
var tmpStyle : String;
begin
  if AChart.SeriesCount>0 then
  begin
    tmpStyle:=AChart.Series[0].ClassName;

    if (tmpStyle<>'') and (tmpStyle[1]='T') then
       Delete(tmpStyle,1,1);

    if EndsText('Series',tmpStyle) then
       Delete(tmpStyle,Length(tmpStyle)-5,6);

    AContext.SetResponseHeader('X-Chart-Style',LowerCase(tmpStyle));
  end;
end;

procedure TBIWebCommonChart.DoExport(const AExtension,AContent:String);
var w,h : Integer;
    tmp : TStream;
    tmpChart : TBIChart;
begin
  GetWidthHeight(Params,w,h);

  Critical.Enter;
  try
    tmpChart:=ChartFromCursor(Cursor,Params,w,h);
    try
      SetChartStyleHeader(Context,tmpChart.Chart);
      tmp:=ChartToImage(tmpChart.Chart,AExtension);
      tmp.Position:=0;
    finally
      tmpChart.Free;
    end;
  finally
    Critical.Leave;
  end;

  ReturnStream(tmp,Context,AContent);
end;

{$IFDEF TEEPRO}
function TBIWebCommonChart.GetBIChart:TBIChart;
var w,h : Integer;
begin
  GetWidthHeight(Params,w,h);

  result:=ChartFromCursor(Cursor,Params,w,h{,False});

  result.Chart.Title.Caption:=Params.Values['title'];

  result.Chart.Color:=clNone; //{$IFDEF FMX}TAlphaColors.White{$ELSE}clWhite{$ENDIF};
  result.Chart.View3DOptions.FontZoom:=StrToIntDef(Params.Values['fontzoom'],100); // %

  SetChartStyleHeader(Context,result.Chart);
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

procedure ReturnSVG(const AChart:TChart; const AContext:TWebContext);
var tmpSVG : TSVGExportFormat;
begin
  tmpSVG:=TSVGExportFormat.Create;
  try
    tmpSVG.Panel:=AChart;

    tmpSVG.Headless:=True;
    tmpSVG.Compact:=True;

    AContext.ContentText:=tmpSVG.SVG.Text;
    AContext.ContentType:='image/svg+xml';
  finally
    tmpSVG.Free;
  end;
end;

{$IFNDEF FMX}
procedure ReturnWebP(const AChart:TChart; const AContext:TWebContext);
begin
  ReturnAs(AChart,AContext,TWebPExportFormat,'image/webp');
end;
{$ENDIF}

procedure TBIWebCommonChart.ExportChartSVG;
var tmp : TBIChart;
begin
  tmp:=GetBIChart;
  try
    ReturnSVG(tmp.Chart,Context);
  finally
    tmp.Free;
  end;
end;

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
begin
  result:=True;

  if SameText(AFormat,'.PNG') then
     DoExport('.png','image/png')
  else
  if SameText(AFormat,'.JPG') or SameText(AFormat,'.JPEG') then
     DoExport('.jpg','image/jpeg')
  else
  {$IFDEF TEEPRO}
  if SameText(AFormat,'.HTML5') then
     ExportChartHTML5
  else
  if SameText(AFormat,'.SVG') then
     ExportChartSVG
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
                     const AFormat: String): Boolean;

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

  result:=True;

  if SameText(AFormat,'.PNG') then
     ReturnPNG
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

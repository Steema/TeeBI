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
  {$ELSE}
  VCLBI.Chart.Plugin,
  {$ENDIF}

  System.SysUtils, System.StrUtils, SyncObjs, BI.Html;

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

  procedure ApplySeriesType(const AValue:String);
  var t : Integer;
      tmpClass : TChartSeriesClass;
      tmpSeries : TChartSeries;
  begin
    case IndexText(Trim(AValue),['bar','line','area','point','pie']) of
      0: tmpClass:=TBarSeries;
      1: tmpClass:=TLineSeries;
      2: tmpClass:=TAreaSeries;
      3: tmpClass:=TPointSeries;
      4: tmpClass:=TPieSeries;
    else
      Exit;
    end;

    for t:=AChart.SeriesCount-1 downto 0 do
    begin
      tmpSeries:=AChart.Series[t];

      if tmpSeries.ClassType<>tmpClass then
         ChangeSeriesType(tmpSeries,tmpClass);
    end;
  end;

var tmpText : String;
begin
  if HasText('series',tmpText) then
     ApplySeriesType(tmpText);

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

procedure TBIWebCommonChart.DoExport(const AExtension,AContent:String);
var w,h : Integer;
    tmp : TStream;
begin
  GetWidthHeight(Params,w,h);

  Critical.Enter;
  try
    tmp:=ChartToStream(Cursor,Params,AExtension,w,h);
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

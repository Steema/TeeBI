program ColorVCL;
{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.UITypes,
  VCLTee.TeCanvas, Vcl.Forms, Vcl.Graphics, Vcl.Imaging.pngimage, VCLTee.Chart, VCLTee.TeEngine, VCLTee.Series, VCLTee.TeeThemes,
  {$I ColorUnitsVCL.inc}
  ColorFormVCL in 'ColorFormVCL.pas' {ColorHost};

function SeriesType(const ID:string):TChartSeriesClass;
begin
  {$I ColorTypesVCL.inc}
  Result:=nil;
end;

{$I ColorProbe.inc}

program ColorFMX;
{$APPTYPE CONSOLE}
{$DEFINE TESTFMX}
uses
  System.SysUtils, System.Classes, System.UITypes,
  FMX.Forms, FMX.Graphics, FMXTee.Chart, FMXTee.Engine, FMXTee.Series, FMXTee.Themes,
  {$I ColorUnitsFMX.inc}
  ColorFormFMX in 'ColorFormFMX.pas' {ColorHost};

function SeriesType(const ID:string):TChartSeriesClass;
begin
  {$I ColorTypesFMX.inc}
  Result:=nil;
end;

{$I ColorProbe.inc}

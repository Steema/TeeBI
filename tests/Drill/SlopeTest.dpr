program SlopeTest;
{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.UITypes,
  {$IFDEF FMX}
  FMX.Forms, FMXTee.Chart, FMXTee.Engine, FMXTee.Series, FMXTee.Series.Slope,
  ColorFormFMX in 'ColorFormFMX.pas' {ColorHost};
  {$ELSE}
  Vcl.Forms, Vcl.Graphics, VCLTee.Chart, VCLTee.TeEngine, VCLTee.Series, VCLTee.TeeSlopeSeries,
  ColorFormVCL in 'ColorFormVCL.pas' {ColorHost};
  {$ENDIF}

procedure Check(OK:Boolean; const Msg:string);
begin
  if not OK then raise Exception.Create(Msg);
end;

procedure Test(Plot:TChart; Each:Boolean);
var S:TChartSeries;
    A,B:TSlopeSeries;

  procedure Draw;
  begin
    Plot.TeeCreateBitmap({$IFDEF FMX}TAlphaColors.White{$ELSE}clWhite{$ENDIF},Plot.GetRectangle).Free;
  end;

  procedure CheckRanks;
  begin
    Draw;
    Check((A.Count=6) and (A.CountLegendItems=3),'Three lines');
    Check((A.Titles.Count=2) and (A.Titles[1]='After'),'Column titles');
    Check(A.CalcYPos(0)=A.CalcYPosValue(1),'First column');
    Check(A.CalcYPos(3)=A.CalcYPosValue(2),'Second column');
  end;

begin
  S:=TBarSeries.Create(Plot);
  S.ParentChart:=Plot;
  S.ColorEachPoint:=Each;
  S.AddXY(2,30,'A');
  S.AddXY(5,-10,'B');
  S.AddXY(11,60,'C');
  ChangeSeriesType(S,TSlopeSeries);
  A:=S as TSlopeSeries;
  Draw;
  Check((A.Count=3) and (A.XValues[1]=5) and (A.YValues[1]=-10) and (A.Labels[1]='B'),'Converted data');
  Check(A.ColorEachPoint=Each,'Converted colors');
  Check((A.MinYValue=-10) and (A.MaxYValue=60),'Converted range');
  Check(A.CalcYPos(1)=A.CalcYPosValue(-10),'Converted ordinate');
  Check(A.Clicked(A.CalcXPos(1),A.CalcYPos(1))<>-1,'Hit test');
  A.Clear;
  Draw;
  A.AddTitles(['Before','After']);
  A.Add(30,60,'A');
  A.Add(10,20,'B');
  A.Add(50,40,'C');
  CheckRanks;
  B:=TSlopeSeries.Create(Plot);
  B.Assign(A);
  A.Free;
  A:=B;
  A.ParentChart:=Plot;
  CheckRanks;
  A.Free;
end;

var Host:TColorHost;
begin
  Application.Initialize;
  Host:=TColorHost.Create(nil);
  try
    Test(Host.Plot,False);
    Test(Host.Plot,True);
    Writeln('OK  Slope conversion, coordinates, hit testing, ranks and copy');
  finally
    Host.Free;
  end;
end.
